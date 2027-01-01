local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

local scanLocked = ns.Compat.ScanLocked

function Auction:IsOwnCancelPromptReady(job)
    if ns.CancelService.PendingCount(job) > 0 then
        return false
    end
    if ns.Compat:IsThrottled() == false then
        return false
    end
    if ns.Throttle then
        if ns.Throttle.IsQueued and ns.Throttle:IsQueued() then
            return false
        end
        if ns.Throttle.GetState then
            local state = ns.Throttle:GetState()
            if state and (state.inFlight or state.state == "sending") then
                return false
            end
        end
    end
    return true
end

function Auction:ArmOwnCancelTimeout(job)
    if not job or self.ownCancel ~= job or ns.CancelService.PendingCount(job) <= 0 then
        return
    end
    job.token = (job.token or 0) + 1
    local token = job.token
    C_Timer.After(15, function()
        if self.ownCancel ~= job or job.token ~= token then
            return
        end
        local remaining = ns.CancelService.PendingCount(job)
        if remaining <= 0 then
            return
        end
        ns.CancelService.DropPending(job)
        if job.awaitingConfirm then
            self.lastError = "Cancel status unknown; press y to continue."
            self:Notify(self.lastError, true)
            return
        end
        self:AbortOwnCancel("Cancel timed out; bulk purchase stopped.", true)
    end)
end

function Auction:FinishOwnCancellationJob(job)
    self.ownCancel = nil
    ns.CancelService.Clear(job, "done")
    if job.otherQuantity < 1 then
        self:Notify("Your listings were cancelled.")
        self:Refresh()
        self:Touch()
        return
    end
    self:StartPlannedCommodityPurchase(
        job.itemID,
        job.name,
        job.otherRows,
        job.otherQuantity,
        job.otherEstimatedTotal,
        job.otherMinPrice,
        job.otherMaxPrice
    )
end

function Auction:PromptNextOwnCancel(job)
    job = job or self.ownCancel
    if not job or self.ownCancel ~= job then
        return false
    end
    if job.awaitingConfirm then
        return false
    end
    if not self.active or not self.detail or tonumber(self.detail.itemID) ~= tonumber(job.itemID) then
        self:AbortOwnCancel("Bulk purchase stopped because the item is no longer open.", true)
        return false
    end
    local own = job.ownRows and job.ownRows[job.index]
    if not own or own.auctionID == nil then
        job.awaitingConfirm = false
        if ns.CancelService.PendingCount(job) > 0 then
            self:ArmOwnCancelTimeout(job)
            self:Touch()
        else
            self:FinishOwnCancellationJob(job)
        end
        return false
    end
    local token = ns.CancelService.BeginPrompt(job, own.auctionID)
    local function accepted(auctionID)
        if self.ownCancel ~= job or job.promptToken ~= token or not job.awaitingConfirm then
            return
        end
        local currentOwn = job.ownRows and job.ownRows[job.index]
        if not currentOwn or tonumber(currentOwn.auctionID) ~= tonumber(auctionID) then
            return
        end
        local key = tonumber(currentOwn.auctionID) or currentOwn.auctionID
        ns.CancelService.RecordPending(job, key, currentOwn)
        self:Notify(string.format("Cancelling your listing %d of %d...", job.index - 1, #job.ownRows))
        self:ArmOwnCancelTimeout(job)
        self:Touch()
    end
    local function cancelled()
        if self.ownCancel ~= job or job.promptToken ~= token then
            return
        end
        self:StopOwnCancel(job, token)
    end
    local function failed(message)
        if self.ownCancel ~= job or job.promptToken ~= token then
            return
        end
        self:AbortOwnCancel("Cancel failed: " .. tostring(message or "unknown error"), true)
    end
    return ns.ProtectedActions:ShowCancelPrompt(own.auctionID, {
        onAccepted = accepted,
        onCancelled = cancelled,
        onFailed = failed,
    })
end

function Auction:OnOwnAuctionCanceled(auctionID)
    local job = self.ownCancel
    if not job or not job.pending or next(job.pending) == nil then
        return false
    end
    local key = tonumber(auctionID) or auctionID
    local confirmedKey = ns.CancelService.TakePending(job, key)
    if confirmedKey == nil then
        return false
    end
    job.token = (job.token or 0) + 1
    local pendingCount = ns.CancelService.PendingCount(job)
    if pendingCount == 0 then
        if job.awaitingConfirm then
            self:Touch()
            return true
        end
        if job.index <= #(job.ownRows or {}) then
            self:PromptNextOwnCancel(job)
        else
            self:FinishOwnCancellationJob(job)
        end
        return true
    end
    self:ArmOwnCancelTimeout(job)
    self:Touch()
    return true
end

function Auction:StopOwnCancel(job, token)
    job = job or self.ownCancel
    if not job or self.ownCancel ~= job then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    ns.CancelService.ClearPrompt(job)
    return self:AbortOwnCancel("Bulk purchase cancelled; remaining own listings were not cancelled.", true)
end

function Auction:AbortOwnCancel(message, isError)
    local job = self.ownCancel
    if not job then
        return false
    end
    self.ownCancel = nil
    ns.CancelService.Clear(job, "aborted")
    if ns.ProtectedActions and ns.ProtectedActions.ClearCancel then
        ns.ProtectedActions:ClearCancel()
    end
    if message then
        self:Notify(message, isError)
    end
    self:Touch()
    return true
end

function Auction:CancelOwnLotsAndPurchaseSelection(plan)
    if scanLocked() then
        return false
    end
    if not plan or #plan.ownRows == 0 then
        self:Notify("No own listings were selected.", true)
        return false
    end
    if self.ownCancel then
        self:Notify("Your listings are already being cancelled.", true)
        return false
    end
    if not self.active or not self.detail or tonumber(self.detail.itemID) ~= tonumber(plan.itemID) then
        self:Notify("The selected commodity is no longer open.", true)
        return false
    end
    if self.purchase or self.quote or self.actionPending then
        self:Notify("Another auction action is in progress.", true)
        return false
    end
    local ownRows = {}
    for _, row in ipairs(plan.ownRows) do
        if row.auctionID ~= nil then
            ownRows[#ownRows + 1] = row
        end
    end
    if #ownRows == 0 then
        self:Notify("Your listing has no auction ID.", true)
        return false
    end
    self.ownCancel = ns.CancelService.NewJob(ownRows, 0, {
        itemID = plan.itemID,
        name = plan.name,
        ownRows = ownRows,
        otherRows = plan.otherRows,
        otherQuantity = plan.otherQuantity,
        otherEstimatedTotal = plan.otherEstimatedTotal,
        otherMinPrice = plan.otherMinPrice,
        otherMaxPrice = plan.otherMaxPrice,
    })
    return self:PromptNextOwnCancel()
end
