local ADDON_NAME, ns = ...
local Manage = ns.Manage or {}

ns.Manage = Manage

local QUERY_TIMEOUT = 10

local call = ns.Compat.CallAuction
local scanLocked = ns.Compat.ScanLocked
local safeText = ns.Compat.SafeText

local internal = Manage.internal or {}
local normalizeNoticeText = internal.normalizeNoticeText
local idKey = internal.idKey
local clearKindCache = internal.clearKindCache

function Manage:Init()
    if self.frame then
        return
    end

    self.active = false
    self.ownedRows = {}
    self.bidRows = {}
    self.pendingKind = nil
    self.pendingToken = nil
    self.timeoutWaitingForSent = nil
    self.requestSeq = 0
    self.lastError = nil
    self.cancelPending = nil
    self.cancelPin = nil
    self.cancelWaitingForSent = nil
    self.cancelTimerToken = 0
    self.cancelJob = nil
    self.bidPending = nil
    self.bidAwaitingConfirm = false
    self.bidWaitingForSent = nil
    self.bidTimerToken = 0
    self.refreshToken = 0
    self.ownedRebuildToken = 0
    self.ownedRebuildPending = nil
    self.ownedResyncToken = 0
    self.optimisticCancelled = self.optimisticCancelled or {}
    self.ownedTerminal = self.ownedTerminal or {}
    self.ownedSnapshots = self.ownedSnapshots or {}
    self.ownedPendingByName = self.ownedPendingByName or {}
    self.ownedNotices = self.ownedNotices or {}
    self.metaRefresh = nil
    self.metaRefreshIDs = nil

    if ns.Throttle then
        ns.Throttle:Init()
        ns.Throttle:Register("manage", function(kind)
            self:OnThrottleEvent(kind)
        end)
    end

    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event, ...)
        self:OnEvent(event, ...)
    end)
    for _, event in ipairs({
        "OWNED_AUCTIONS_UPDATED",
        "BIDS_UPDATED",
        "AUCTION_CANCELED",
        "AUCTION_HOUSE_NEW_BID_RECEIVED",
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        "AUCTION_HOUSE_SHOW_NOTIFICATION",
        "AUCTION_HOUSE_AUCTIONS_EXPIRED",
        "GET_ITEM_INFO_RECEIVED",
        "COMMODITY_SEARCH_RESULTS_UPDATED",
        "ITEM_SEARCH_RESULTS_UPDATED",
        "UI_ERROR_MESSAGE",
        "ADDON_ACTION_BLOCKED",
        "ADDON_ACTION_FORBIDDEN",
    }) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
    self:HookChat()
end

function Manage:Notify(text, isError)
    text = tostring(text or "")
    if text == "" then
        return
    end
    if ns.UI and ns.UI.SetMessage and ns.UI:IsShown() then
        ns.UI:SetMessage(text, isError)
    else
        ns:Print(text)
    end
end

function Manage:Changed(tab, reset)
    if ns.UI and ns.UI.OnManageDataChanged then
        ns.UI:OnManageDataChanged(tab, reset)
    end
end

function Manage:Touch()
    if ns.UI and ns.UI:IsShown() and ns.UI.UpdateStatus then
        ns.UI:UpdateStatus()
    end
end

function Manage:IsActive()
    return self.active and true or false
end

function Manage:GetOwnedRows()
    return self.ownedRows or {}
end

function Manage:GetBidRows()
    return self.bidRows or {}
end

function Manage:GetThrottleLabel()
    if ns.Throttle then
        local label = ns.Throttle:GetLabel()
        if self.pendingKind and label == "thr: OK" then
            return "thr: query"
        end
        return label
    end
    local auction = ns.Auction
    if not auction or type(auction.GetThrottleState) ~= "function" then
        return "thr: ?"
    end
    local ready = auction:GetThrottleState()
    if auction.IsThrottleStuck and auction:IsThrottleStuck() then
        return "thr: STUCK"
    end
    if ready == nil then
        return "thr: ?"
    end
    return ready and "thr: OK" or "thr: WAIT"
end

function Manage:OnShow()
    self:Init()
    self:HookChat()
    if ns.ProtectedActions and ns.ProtectedActions.ClearCancel then
        ns.ProtectedActions:ClearCancel()
    end
    self.active = true
    self.ownedRebuildToken = (self.ownedRebuildToken or 0) + 1
    self.ownedRebuildPending = nil
    self.ownedResyncToken = (self.ownedResyncToken or 0) + 1
    self.optimisticCancelled = self.optimisticCancelled or {}
    self.ownedTerminal = self.ownedTerminal or {}
    self.ownedSnapshots = self.ownedSnapshots or {}
    self.ownedPendingByName = self.ownedPendingByName or {}
    self.metaRefresh = nil
    self.metaRefreshIDs = nil
    self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
    self.cancelJob = nil
    self:ClearPending()
    self.ownedRows = {}
    self.bidRows = {}
    self.marketRowIndex = nil
    self.cancelPending = nil
    self.cancelWaitingForSent = nil
    self.cancelPin = nil
    self.bidPending = nil
    self.bidAwaitingConfirm = false
    self.bidWaitingForSent = nil
    if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
        ns.ProtectedActions:ClearBid()
    end
    self.lastError = nil
end

function Manage:OnClose()
    self.active = false
    self.ownedRebuildToken = (self.ownedRebuildToken or 0) + 1
    self.ownedRebuildPending = nil
    self.ownedResyncToken = (self.ownedResyncToken or 0) + 1
    self.marketResults = {}
    self.marketScan = nil
    self.marketCheckScheduled = false
    self.marketScanCompleteToken = (self.marketScanCompleteToken or 0) + 1
    if self.marketProbe then
        self.marketProbe.ignore = true
    end
    self.marketProbe = nil
    self.ownedDataAt = nil
    self.ownedTerminal = {}
    self.ownedSnapshots = {}
    self.ownedPendingByName = {}
    self.ownedNotices = {}
    clearKindCache()
    self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
    if self.cancelJob then
        self.cancelJob.token = (self.cancelJob.token or 0) + 1
        self.cancelJob.pending = {}
        self.cancelJob = nil
    end
    if ns.ProtectedActions and ns.ProtectedActions.ClearCancel then
        ns.ProtectedActions:ClearCancel()
    end
    self.metaRefresh = nil
    self.metaRefreshIDs = nil
    self:ClearPending()
    self.ownedRows = {}
    self.bidRows = {}
    self.marketRowIndex = nil
    self.cancelPending = nil
    self.cancelWaitingForSent = nil
    self.cancelPin = nil
    self.bidPending = nil
    self.bidAwaitingConfirm = false
    self.bidWaitingForSent = nil
    if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
        ns.ProtectedActions:ClearBid()
    end
end

function Manage:ClearPending()
    self.pendingKind = nil
    self.pendingToken = nil
    self.timeoutWaitingForSent = nil
end

function Manage:ArmPendingTimeout(kind, token)
    if ns.Throttle and ns.Throttle:IsQueued() then
        self.timeoutWaitingForSent = token
    else
        self.timeoutWaitingForSent = nil
        self:StartTimeout(token, kind)
    end
end

function Manage:ArmCancelJobTimeout(job)
    if not job or self.cancelJob ~= job then
        return
    end
    if ns.CancelService.PendingCount(job) <= 0 then
        return
    end
    self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
    local token = self.cancelTimerToken
    local delay = job.total > 1 and 10 or 4
    C_Timer.After(delay, function()
        if self.cancelTimerToken ~= token or self.cancelJob ~= job then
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
        if job.total > 1 then
            self:AbortCancelJob(
                string.format(
                    "Bulk cancel timed out after %d of %d; refreshing owned auctions.",
                    job.completed or 0,
                    job.total
                ),
                true
            )
        else
            self:AbortCancelJob("Cancel status unknown; refreshing owned auctions.", true)
        end
    end)
end

function Manage:ArmBidFallback(row)
    self.bidTimerToken = (self.bidTimerToken or 0) + 1
    local token = self.bidTimerToken
    C_Timer.After(2, function()
        if self.bidTimerToken ~= token then
            return
        end
        if self.bidPending == row.auctionID then
            self.bidPending = nil
            self.bidAwaitingConfirm = false
            self.bidWaitingForSent = nil
            self:RefreshBids()
        end
    end)
end

function Manage:OnThrottleEvent(kind)
    if kind == "sent" then
        if self.pendingKind and self.timeoutWaitingForSent == self.pendingToken then
            self.timeoutWaitingForSent = nil
            self:StartTimeout(self.pendingToken, self.pendingKind)
        end
        if self.cancelJob then
            self:ArmCancelJobTimeout(self.cancelJob)
        end
        if self.bidWaitingForSent then
            local row = self.bidWaitingForSent
            self.bidWaitingForSent = nil
            self:ArmBidFallback(row)
        end
        self:Touch()
    elseif kind == "dropped" then
        if self.marketProbe then
            self.marketProbe = nil
            self:ScheduleMarketCheck(1)
        end
        if self.pendingKind then
            self:ClearPending()
            self.lastError = "Auction house dropped the query; try again."
            self:Notify(self.lastError, true)
        end
        if self.cancelJob then
            local job = self.cancelJob
            local droppedKey = ns.CancelService.TakePending(job, nil)
            if droppedKey ~= nil then
                job.failed = (job.failed or 0) + 1
                self.lastError = "Auction house dropped a cancel."
                if ns.CancelService.PendingCount(job) > 0 then
                    if not job.awaitingConfirm then
                        self:ArmCancelJobTimeout(job)
                    end
                elseif not job.awaitingConfirm and job.index > job.total then
                    if job.total > 1 then
                        self:FinishCancelJob()
                    else
                        self:AbortCancelJob("Auction house dropped the cancel; try again.", true)
                    end
                end
            end
        elseif self.cancelWaitingForSent then
            self.cancelWaitingForSent = nil
            self.cancelPending = nil
            self.cancelPin = nil
            self.lastError = "Auction house dropped the cancel; try again."
            self:Notify(self.lastError, true)
        end
        if self.bidWaitingForSent then
            self.bidWaitingForSent = nil
            self.bidPending = nil
            self.bidAwaitingConfirm = false
            self.lastError = "Auction house dropped the bid; try again."
            self:Notify(self.lastError, true)
        end
        self:Touch()
    else
        self:Touch()
    end
end

function Manage:StartTimeout(token, kind)
    C_Timer.After(QUERY_TIMEOUT, function()
        if self.pendingToken ~= token or self.pendingKind ~= kind then
            return
        end
        self:ClearPending()
        self.lastError = "Auction house did not respond."
        self:Notify(self.lastError, true)
        self:Touch()
    end)
end

function Manage:CanQuery()
    if not self.active then
        return false, "Open the auction house first."
    end
    if self.pendingKind then
        return false, "An auction query is already pending."
    end
    return true
end

function Manage:RefreshOwned(silent)
    if scanLocked() then
        return false
    end
    if not silent then
        self.ownedResyncToken = (self.ownedResyncToken or 0) + 1
    end
    local ok, err = self:CanQuery()
    if not ok then
        if not silent then
            self:Notify(err, true)
        end
        return false
    end

    local nameSort = ns.Compat.EnumValue("AuctionHouseSortOrder", "Name") or 1
    local sent, sendErr = call("QueryOwnedAuctions", { { sortOrder = nameSort, reverseSort = false } })
    if not sent then
        self.lastError = "Owned query failed: " .. tostring(sendErr)
        if not silent then
            self:Notify(self.lastError, true)
        end
        return false
    end

    self.pendingKind = "owned"
    self.requestSeq = self.requestSeq + 1
    self.pendingToken = self.requestSeq
    self.lastError = nil
    self:ArmPendingTimeout("owned", self.pendingToken)
    if not silent then
        self:Notify("Loading owned auctions...")
    end
    self:Touch()
    return true
end

function Manage:MarkOptimisticallyCancelled(auctionID)
    local key = idKey(auctionID)
    if key == nil then
        return
    end
    self.optimisticCancelled = self.optimisticCancelled or {}
    self.optimisticCancelled[key] = true
end

function Manage:RequestOwnedResync(delay, attempt)
    if not self.active then
        return
    end
    self.ownedResyncToken = (self.ownedResyncToken or 0) + 1
    local token = self.ownedResyncToken
    local tries = attempt or 0
    C_Timer.After(delay or 1, function()
        if self.ownedResyncToken ~= token or not self.active then
            return
        end
        local tab = ns.UI and ns.UI.state and ns.UI.state.tab
        if tab ~= "owned" then
            return
        end
        if scanLocked() then
            return
        end
        if self.pendingKind then
            if tries < 20 then
                self:RequestOwnedResync(0.5, tries + 1)
            end
            return
        end
        self:RefreshOwned(true)
    end)
end

function Manage:RefreshBids()
    if scanLocked() then
        return false
    end
    local ok, err = self:CanQuery()
    if not ok then
        self:Notify(err, true)
        return false
    end

    local timeSort = ns.Compat.EnumValue("AuctionHouseSortOrder", "TimeRemaining") or 5
    local auctionIDs = self:GetBidAuctionIDs()
    local sent, sendErr = call("QueryBids", { { sortOrder = timeSort, reverseSort = false } }, auctionIDs)
    if not sent then
        sent, sendErr = call("QueryBids", {}, auctionIDs)
    end
    if not sent then
        self.lastError = "Bids query failed: " .. tostring(sendErr)
        self:Notify(self.lastError, true)
        return false
    end

    self.pendingKind = "bids"
    self.requestSeq = self.requestSeq + 1
    self.pendingToken = self.requestSeq
    self.lastError = nil
    self:ArmPendingTimeout("bids", self.pendingToken)
    self:Notify("Loading bids...")
    self:Touch()
    return true
end

function Manage:ScheduleCurrentRefresh()
    if not self.active then
        return
    end
    local tab = ns.UI and ns.UI.state and ns.UI.state.tab
    if tab == "owned" then
        self:RequestOwnedResync(0.5)
        return
    end
    if tab ~= "bids" or self.pendingKind then
        return
    end
    self.refreshToken = (self.refreshToken or 0) + 1
    local token = self.refreshToken
    C_Timer.After(0.5, function()
        if self.refreshToken ~= token or not self.active or self.pendingKind then
            return
        end
        self:RefreshBids()
    end)
end

function Manage:OnEvent(event, ...)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local addonName, functionName = ...
        local functionText = (safeText(functionName) or ""):lower()
        local ours = ns.ProtectedActions and ns.ProtectedActions:IsBlockedAuctionAction(addonName, functionName)
        if ours and (self.cancelJob or self.cancelPending or self.cancelWaitingForSent) then
            local detail = functionText ~= "" and (" (" .. tostring(functionName) .. ")") or ""
            self.lastError = "Protected auction action was blocked by the client" .. detail .. "."
            if self.cancelJob then
                self:AbortCancelJob(self.lastError, true)
            else
                self.cancelPending = nil
                self.cancelWaitingForSent = nil
                self.cancelPin = nil
                self:Notify(self.lastError, true)
                self:Touch()
            end
            return
        end
        if ours and (self.bidPending or self.bidAwaitingConfirm) then
            local detail = functionText ~= "" and (" (" .. tostring(functionName) .. ")") or ""
            self.lastError = "Protected auction action was blocked by the client" .. detail .. "."
            self.bidPending = nil
            self.bidAwaitingConfirm = false
            self.bidWaitingForSent = nil
            self.bidTimerToken = (self.bidTimerToken or 0) + 1
            if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                ns.ProtectedActions:ClearBid()
            end
            self:Notify(self.lastError, true)
            self:Touch()
            return
        end
        return
    end

    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_UPDATED" then
        self:OnMarketResults(event, ...)
        return
    end

    if event == "OWNED_AUCTIONS_UPDATED" then
        if not self.active then
            return
        end
        self:ScheduleOwnedRebuild()
        return
    end

    if event == "BIDS_UPDATED" then
        if not self.active then
            return
        end
        local wasPending = self.pendingKind == "bids"
        if wasPending then
            self:ClearPending()
        end
        self:BuildBidRows()
        self.lastError = nil
        local completedBid = self.bidPending ~= nil and not self.bidAwaitingConfirm
        if completedBid then
            self.bidPending = nil
            self.bidWaitingForSent = nil
            self:Notify("Bid action completed.")
            if ns.Scan and ns.Scan.NotifyAuctionAction then
                ns.Scan:NotifyAuctionAction()
            end
        elseif wasPending then
            self:Notify(string.format("%d active bids.", #self.bidRows))
        end
        if wasPending
            or completedBid
            or self.bidPending
            or (ns.UI and ns.UI.state and ns.UI.state.tab == "bids")
        then
            self:Changed("bids", true)
        end
        self:Touch()
        return
    end

    if event == "AUCTION_CANCELED" then
        local auctionID = ...
        local key = idKey(auctionID)
        local job = self.cancelJob
        if job and job.pending and next(job.pending) ~= nil then
            local confirmedKey, confirmedRow = ns.CancelService.TakePending(job, key)
            if confirmedKey ~= nil then
                self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
                job.completed = (job.completed or 0) + 1
                local optimisticID = (confirmedRow and confirmedRow.auctionID) or confirmedKey
                if self.active then
                    self:MarkOptimisticallyCancelled(optimisticID)
                    self:RemoveOwnedRowLocally(optimisticID)
                end
                local pendingCount = ns.CancelService.PendingCount(job)
                if pendingCount == 0 and not job.awaitingConfirm and job.index > job.total then
                    if job.total == 1 then
                        self:Notify("Auction cancelled.")
                    end
                    self:FinishCancelJob()
                else
                    if job.total > 1 then
                        self:Notify(string.format("Cancelled %d of %d...", job.completed, job.total))
                    end
                    if job.index <= job.total then
                        self:PromptNextCancelJob(job)
                    else
                        self:ArmCancelJobTimeout(job)
                    end
                    self:Touch()
                end
                return
            end
        end

        if self.cancelPending and idKey(self.cancelPending) == key then
            self.cancelPending = nil
            self:Notify("Auction cancelled.")
        end
        if self.active then
            self:MarkOptimisticallyCancelled(auctionID)
            self:RemoveOwnedRowLocally(auctionID)
            self:ScheduleOwnedRebuild()
            self:RequestOwnedResync(1)
        end
        self:Touch()
        return
    end

    if event == "AUCTION_HOUSE_NEW_BID_RECEIVED" then
        self:ScheduleCurrentRefresh()
        return
    end

    if event == "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION" then
        local notification, text, auctionID = ...
        local status = self:OwnedStatusForNotification(notification)
        if status then
            local normalized = normalizeNoticeText(text)
            if self:ConsumeOwnedNotice(status, normalized, auctionID) then
                self:MarkOwnedStatus(auctionID, status, normalized)
                self:ScheduleOwnedStatusRefresh()
            end
        end
        return
    end

    if event == "AUCTION_HOUSE_SHOW_NOTIFICATION" then
        local notification = ...
        if self:OwnedStatusForNotification(notification) then
            self:ScheduleOwnedStatusRefresh()
        end
        return
    end

    if event == "AUCTION_HOUSE_AUCTIONS_EXPIRED" then
        local auctionID = ...
        if self:ConsumeOwnedNotice("expired", nil, auctionID) then
            self:MarkOwnedStatus(auctionID, "expired", nil)
            self:ScheduleOwnedStatusRefresh()
        end
        return
    end

    if event == "GET_ITEM_INFO_RECEIVED" then
        if not self.active then
            return
        end
        local itemID = ...
        if type(itemID) == "number" then
            self.metaRefreshIDs = self.metaRefreshIDs or {}
            self.metaRefreshIDs[itemID] = true
        end
        if self.metaRefresh then
            return
        end
        self.metaRefresh = true
        C_Timer.After(0, function()
            self.metaRefresh = nil
            local ids = self.metaRefreshIDs
            self.metaRefreshIDs = nil
            if not self.active then
                return
            end
            local tab = ns.UI and ns.UI.state and ns.UI.state.tab
            local function matches(rows)
                if not ids or next(ids) == nil then
                    return true
                end
                for _, row in ipairs(rows) do
                    if row.itemID and ids[tonumber(row.itemID)] then
                        return true
                    end
                end
                return false
            end
            if
                #self.ownedRows > 0
                and (self.pendingKind == "owned" or tab == "owned")
                and matches(self.ownedRows)
            then
                self:BuildOwnedRows()
                if tab == "owned" then
                    self:Changed("owned", false)
                end
            end
            if #self.bidRows > 0 and (self.pendingKind == "bids" or tab == "bids") and matches(self.bidRows) then
                self:BuildBidRows()
                if tab == "bids" then
                    self:Changed("bids", false)
                end
            end
        end)
        return
    end

    if event == "UI_ERROR_MESSAGE" then
        local message = safeText(...)
        if not message or message == "" then
            return
        end
        if self.cancelJob then
            local job = self.cancelJob
            local failedKey = ns.CancelService.TakePending(job, nil)
            if failedKey ~= nil then
                job.failed = (job.failed or 0) + 1
            end
            self.lastError = message
            self:Notify(message, true)
            if job.awaitingConfirm then
                self:Touch()
                return
            end
            if ns.CancelService.PendingCount(job) > 0 then
                self:ArmCancelJobTimeout(job)
            elseif job.index <= job.total then
                self:PromptNextCancelJob(job)
            else
                self:FinishCancelJob()
            end
            self:Touch()
            return
        end
        if self.cancelPending or self.bidPending or self.pendingKind then
            self.lastError = message
            self:Notify(message, true)
            if self.cancelPending then
                self.cancelPending = nil
                self.cancelPin = nil
            end
            if self.bidPending then
                self.bidPending = nil
                self.bidAwaitingConfirm = false
                self.bidWaitingForSent = nil
                self.bidTimerToken = (self.bidTimerToken or 0) + 1
                if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                    ns.ProtectedActions:ClearBid()
                end
            end
            if self.pendingKind and message:lower():find("database", 1, true) then
                self:ClearPending()
            end
            self:Touch()
        end
        return
    end
end

function Manage:GetStatusLines()
    local cancelJob = "none"
    if self.cancelJob then
        cancelJob = string.format(
            "%d/%d pending=%d%s",
            self.cancelJob.completed or 0,
            self.cancelJob.total or 0,
            ns.CancelService.PendingCount(self.cancelJob),
            self.cancelJob.awaitingConfirm and " prompt" or ""
        )
    end
    return {
        "active=" .. tostring(self.active),
        "owned=" .. tostring(#self.ownedRows),
        "bids=" .. tostring(#self.bidRows),
        "pending=" .. tostring(self.pendingKind or "none"),
        "cancelPending=" .. tostring(self.cancelPending or "none"),
        "cancelJob=" .. cancelJob,
        "bidPending=" .. tostring(self.bidPending or "none"),
        "lastError=" .. tostring(self.lastError or "none"),
    }
end
