local ADDON_NAME, ns = ...
local Manage = ns.Manage or {}

ns.Manage = Manage

local scanLocked = ns.Compat.ScanLocked

local internal = Manage.internal or {}
Manage.internal = internal

local idKey = internal.idKey
local activeOwnedKey = internal.activeOwnedKey
local ownedRowKey = internal.ownedRowKey
local isTerminalOwnedStatus = internal.isTerminalOwnedStatus

function Manage:IsCancelJobActive()
    return self.cancelJob ~= nil and true or false
end

function Manage:RemoveOwnedRowLocally(auctionID)
    local key = idKey(auctionID)
    if key == nil then
        return false
    end
    self.ownedTerminal = self.ownedTerminal or {}
    self.ownedSnapshots = self.ownedSnapshots or {}
    local activeKey = activeOwnedKey(key)
    self.ownedTerminal[activeKey] = nil
    self.ownedSnapshots[activeKey] = nil
    local rows = self.ownedRows or {}
    local filtered = {}
    local removedKeys = {}
    local changed = false
    for _, row in ipairs(rows) do
        local rowKey = ownedRowKey(row)
        if
            rowKey == activeKey
            or (idKey(row.auctionID) == key and not isTerminalOwnedStatus(row.status))
        then
            changed = true
            if not isTerminalOwnedStatus(row.status) then
                removedKeys[rowKey] = true
            end
        else
            filtered[#filtered + 1] = row
        end
    end
    for rowKey in pairs(removedKeys) do
        self.ownedTerminal[rowKey] = nil
        self.ownedSnapshots[rowKey] = nil
    end
    if not changed then
        return false
    end
    self.ownedRows = filtered
    local tab = ns.UI and ns.UI.state and ns.UI.state.tab
    if self.active and tab == "owned" then
        self:ApplyOwnedRows(false, tab)
    else
        self:Touch()
    end
    return true
end

function Manage:FinishCancelJob(silent)
    local job = ns.CancelService.Clear(self.cancelJob, "done")
    self.cancelJob = nil
    self.cancelPending = nil
    self.cancelWaitingForSent = nil
    self.cancelPin = nil
    self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
    if ns.ProtectedActions and ns.ProtectedActions.ClearCancel then
        ns.ProtectedActions:ClearCancel()
    end
    if job then
        if not silent and job.total > 1 then
            local text
            if (job.failed or 0) > 0 or (job.skipped or 0) > 0 then
                text = string.format(
                    "Cancelled %d of %d auctions (%d failed, %d skipped).",
                    job.completed or 0,
                    job.total,
                    job.failed or 0,
                    job.skipped or 0
                )
            else
                text = string.format("Cancelled %d of %d auctions.", job.completed or 0, job.total)
            end
            self:Notify(text, (job.completed or 0) == 0 and (job.failed or 0) > 0)
        end
        if self.active and not silent then
            self:RequestOwnedResync(1)
        end
        if (job.completed or 0) > 0 and ns.Scan and ns.Scan.NotifyAuctionAction then
            ns.Scan:NotifyAuctionAction()
        end
    end
    self:Touch()
end

function Manage:AbortCancelJob(message, isError)
    local job = ns.CancelService.Clear(self.cancelJob, "aborted")
    self.cancelJob = nil
    self.cancelPending = nil
    self.cancelWaitingForSent = nil
    self.cancelPin = nil
    self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
    if message then
        self:Notify(message, isError)
    end
    if ns.ProtectedActions and ns.ProtectedActions.ClearCancel then
        ns.ProtectedActions:ClearCancel()
    end
    if self.active then
        self:RequestOwnedResync(0)
    end
    self:Touch()
    return job ~= nil
end

function Manage:NextCancelJobRow(job)
    return ns.CancelService.NextRow(job, function(row)
        return row.view == "owned"
            and row.auctionID ~= nil
            and row.status ~= "sold"
            and row.status ~= "expired"
            and self:EnsureCancelInfo(row)
    end)
end

function Manage:PromptNextCancelJob(job)
    job = job or self.cancelJob
    if not job or self.cancelJob ~= job then
        return false
    end
    if job.awaitingConfirm then
        return false
    end
    if not self.active or scanLocked() then
        self:AbortCancelJob(
            string.format(
                "Bulk cancel stopped after %d of %d; refreshing owned auctions.",
                job.completed or 0,
                job.total
            ),
            true
        )
        return false
    end
    local row = self:NextCancelJobRow(job)
    if not row then
        job.awaitingConfirm = false
        if ns.CancelService.PendingCount(job) > 0 then
            self:ArmCancelJobTimeout(job)
            self:Touch()
        else
            self:FinishCancelJob()
        end
        return false
    end
    local ui = ns.UI
    if not ui or not ui.IsShown or not ui:IsShown() or not ui.state or ui.state.tab ~= "owned" then
        self:AbortCancelJob(
            string.format(
                "Bulk cancel stopped after %d of %d; refreshing owned auctions.",
                job.completed or 0,
                job.total
            ),
            true
        )
        return false
    end
    local token = ns.CancelService.BeginPrompt(job, row.auctionID)
    local function accepted(auctionID)
        if self.cancelJob ~= job or job.promptToken ~= token or not job.awaitingConfirm then
            return
        end
        local currentRow = job.rows and job.rows[job.index]
        if not currentRow or idKey(currentRow.auctionID) ~= idKey(auctionID) then
            return
        end
        local key = ns.CancelService.RecordPending(job, idKey(currentRow.auctionID), currentRow)
        self.cancelPending = key
        self.lastError = nil
        if job.total > 1 then
            self:Notify(string.format("Cancelling %d of %d...", job.index - 1, job.total))
        else
            self:Notify("Cancelling auction...")
        end
        self:ArmCancelJobTimeout(job)
        self:Touch()
    end
    local function cancelled()
        if self.cancelJob ~= job or job.promptToken ~= token then
            return
        end
        if job.total > 1 then
            self:StopCancelJob(job, token)
        else
            self:AbortCancelJob("Cancel cancelled.", false)
        end
    end
    local function failed(message)
        if self.cancelJob ~= job or job.promptToken ~= token then
            return
        end
        self.lastError = "Cancel failed: " .. tostring(message or "unknown error")
        self:AbortCancelJob(self.lastError, true)
    end
    return ns.ProtectedActions:ShowCancelPrompt(row.auctionID, {
        onAccepted = accepted,
        onCancelled = cancelled,
        onFailed = failed,
    })
end

function Manage:StopCancelJob(job, token)
    job = job or self.cancelJob
    if not job or self.cancelJob ~= job then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    ns.CancelService.ClearPrompt(job)
    ns.CancelService.StopRemaining(job)
    if ns.CancelService.PendingCount(job) > 0 then
        self:Notify(
            string.format("Stopped sending; waiting for %d in-flight cancel(s)...", ns.CancelService.PendingCount(job))
        )
        self:ArmCancelJobTimeout(job)
        self:Touch()
        return true
    end
    local text
    if job.total > 1 then
        text = string.format("Cancelled %d of %d auctions; stopped.", job.completed or 0, job.total)
    else
        text = "Cancel cancelled."
    end
    return self:AbortCancelJob(text, false)
end

function Manage:StartCancelJob(rows)
    if scanLocked() then
        return false
    end
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false
    end
    if self.cancelJob or self.cancelPending then
        self:Notify("A cancellation is already pending.", true)
        return false
    end
    local queue = {}
    local skipped = 0
    for _, row in ipairs(rows or {}) do
        if row and row.view == "owned" and row.auctionID ~= nil and row.status ~= "sold" and row.status ~= "expired" then
            queue[#queue + 1] = row
        else
            skipped = skipped + 1
        end
    end
    if #queue == 0 then
        self:Notify("No selected auctions can be cancelled right now.", true)
        return false
    end
    local first = queue[1]
    local pinTime
    if type(GetTime) == "function" then
        pinTime = GetTime()
    end
    local pinCursor
    if ns.UI and ns.UI.state then
        pinCursor = ns.UI.state.cursor
    end
    self.cancelPin = {
        auctionID = first.auctionID,
        cursor = pinCursor,
        time = pinTime,
    }
    local job = ns.CancelService.NewJob(queue, skipped)
    self.cancelJob = job
    self.lastError = nil
    return self:PromptNextCancelJob(job)
end

function Manage:CancelOwned(row)
    if scanLocked() then
        return false
    end
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false
    end
    if self.cancelJob or self.cancelPending then
        self:Notify("A cancellation is already pending.", true)
        return false
    end
    if not row or row.view ~= "owned" or not row.auctionID then
        self:Notify("Select an owned auction first.", true)
        return false
    end
    if row.status == "sold" then
        self:Notify("That auction is sold; collect it at the mailbox.", true)
        return false
    end
    if row.status == "expired" then
        self:Notify("That auction expired; collect it at the mailbox.", true)
        return false
    end
    if not self:EnsureCancelInfo(row) then
        self:Notify("That auction cannot be cancelled right now.", true)
        return false
    end
    return self:StartCancelJob({ row })
end

function Manage:RaiseBid(row, amount)
    if scanLocked() then
        return false
    end
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false
    end
    if self.bidPending then
        self:Notify("A bid is already pending.", true)
        return false
    end
    if not row or row.view ~= "bids" or not row.auctionID then
        self:Notify("Select a bid first.", true)
        return false
    end
    amount = math.floor(tonumber(amount) or 0)
    if amount < 1 then
        self:Notify("That auction has no valid bid price.", true)
        return false
    end
    if not ns.ProtectedActions or not ns.ProtectedActions.ShowBidPrompt then
        self:Notify("Blizzard bid confirmation is unavailable.", true)
        return false
    end
    self.bidPending = row.auctionID
    self.bidAwaitingConfirm = true
    self.bidWaitingForSent = nil
    self.lastError = nil
    local function clearBid()
        self.bidPending = nil
        self.bidAwaitingConfirm = false
        self.bidWaitingForSent = nil
        self.bidTimerToken = (self.bidTimerToken or 0) + 1
    end
    local callbacks = {
        onAccepted = function(confirmedID)
            if
                self.bidPending == nil
                or tostring(self.bidPending) ~= tostring(confirmedID)
                or not self.bidAwaitingConfirm
            then
                return
            end
            self.bidAwaitingConfirm = false
            self.lastError = nil
            self:Notify("Bid sent; refreshing...")
            if ns.Throttle and ns.Throttle:IsQueued() then
                self.bidWaitingForSent = row
            else
                self.bidWaitingForSent = nil
                self:ArmBidFallback(row)
            end
            self:Touch()
        end,
        onCancelled = function()
            if not self.bidAwaitingConfirm then
                return
            end
            clearBid()
            self:Notify("Bid cancelled.")
            self:Touch()
        end,
        onFailed = function(message)
            if not self.bidAwaitingConfirm then
                return
            end
            clearBid()
            self.lastError = "Bid failed: " .. tostring(message or "confirmation unavailable")
            self:Notify(self.lastError, true)
            self:Touch()
        end,
        onCleaned = function()
            if self.bidAwaitingConfirm then
                clearBid()
            end
        end,
    }
    local shown = ns.ProtectedActions:ShowBidPrompt(row.auctionID, amount, callbacks)
    if not shown and self.bidAwaitingConfirm then
        self:Notify("Blizzard bid confirmation is unavailable.", true)
    end
    return shown == true
end
