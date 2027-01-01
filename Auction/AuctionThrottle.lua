local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

local QUERY_TIMEOUT = 10
local DETAIL_REFRESH_DELAY = 0.5

function Auction:IsActive()
    return self.active and true or false
end

function Auction:IsQueryPending()
    return self.pending ~= nil
end

function Auction:Notify(text, isError)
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

function Auction:Changed(reset)
    if ns.UI and ns.UI.OnAuctionDataChanged then
        ns.UI:OnAuctionDataChanged(reset)
    end
end

function Auction:RecordHistoryView()
    if type(ns.History) ~= "table" or type(ns.History.RecordView) ~= "function" then
        return
    end
    if self.suppressHistory or self.mode ~= "detail" or not self.detail or #self.rows == 0 then
        return
    end
    pcall(
        ns.History.RecordView,
        ns.History,
        self.detail.itemID,
        self.detail.itemKey,
        self.rows,
        self.detail.isCommodity,
        self.detail.name
    )
end

function Auction:Touch()
    if ns.UI and ns.UI:IsShown() and ns.UI.UpdateStatus then
        ns.UI:UpdateStatus()
    end
end

function Auction:ClearPending()
    self.pending = nil
    self.pendingToken = nil
    self.pendingDetailReason = nil
    self.timeoutWaitingForSent = nil
end

function Auction:CancelDetailRefresh()
    self.detailRefreshSeq = (self.detailRefreshSeq or 0) + 1
end

function Auction:ScheduleDetailRefresh(reason, delay)
    self:CancelDetailRefresh()
    local seq = self.detailRefreshSeq
    local detailKey = self.detail and self.detail.keyString
    C_Timer.After(delay or DETAIL_REFRESH_DELAY, function()
        if self.detailRefreshSeq ~= seq or not self.active then
            return
        end
        if self.mode ~= "detail" or not self.detail or self.detail.keyString ~= detailKey then
            return
        end
        self:Refresh(reason)
    end)
end

function Auction:StartTimeout(token)
    C_Timer.After(QUERY_TIMEOUT, function()
        if self.pendingToken ~= token or not self.pending then
            return
        end
        local pending = self.pending
        local detailReason = self.pendingDetailReason
        self:ClearPending()
        self:ResetBrowseRequests()
        self.lastError = "Auction house did not respond."
        if pending == "detail" and detailReason == "buyout-refresh" and self.itemBuyout then
            self:AbortItemBuyout("could not refresh listings for the next purchase", true)
            return
        end
        if pending == "detail" and self.mode == "detail" and self.detail then
            if detailReason == "action" or detailReason == "verify" then
                self:Notify(self.lastError .. " Press r to refresh.", true)
            else
                self:RestoreBrowseFromDetail(self.lastError, true, false)
            end
            if ns.Actions and ns.Actions.OnAuctionFailed then
                ns.Actions:OnAuctionFailed(pending, self.lastError)
            end
            return
        end
        self:Notify(self.lastError, true)
        if ns.Actions and ns.Actions.OnAuctionFailed then
            ns.Actions:OnAuctionFailed(pending, self.lastError)
        end
        self:Touch()
    end)
end

function Auction:ArmPendingTimeout(token)
    if ns.Throttle and ns.Throttle:IsQueued() then
        self.timeoutWaitingForSent = token
    else
        self.timeoutWaitingForSent = nil
        self:StartTimeout(token)
    end
end

function Auction:ArmActionFallback()
    self.actionTimerToken = (self.actionTimerToken or 0) + 1
    local token = self.actionTimerToken
    C_Timer.After(1.5, function()
        if self.actionPending and self.actionTimerToken == token and self.active then
            self.actionPending = false
            self.actionAuctionID = nil
            self.actionKind = nil
            self.actionAwaitingConfirm = false
            self.actionWaitingForSent = nil
            if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
                ns.ProtectedActions:ClearBuyout()
            end
            if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                ns.ProtectedActions:ClearBid()
            end
            self.lastError = "Auction action was not confirmed; check the listings."
            self:Notify(self.lastError, true)
            self:ScheduleDetailRefresh("action")
            self:Touch()
        end
    end)
end

function Auction:OnThrottleEvent(kind)
    if self.itemBuyout then
        local job = self.itemBuyout
        if kind == "dropped" then
            if ns.CancelService.PendingCount(job) > 0 then
                self:AbortItemBuyout("the auction house dropped a request", true)
                return
            elseif job.awaitingConfirm then
                self:RefreshNextItemBuyoutPromptIfWaiting(job)
            end
        elseif job.awaitingConfirm and (kind == "response" or kind == "ready" or kind == "sent") then
            self:RefreshNextItemBuyoutPromptIfWaiting(job)
        end
    end
    if kind == "sent" then
        if self.pending and self.timeoutWaitingForSent == self.pendingToken then
            self.timeoutWaitingForSent = nil
            self:StartTimeout(self.pendingToken)
        end
        if self.actionPending and self.actionWaitingForSent then
            self.actionWaitingForSent = nil
            self:ArmActionFallback()
        end
        self:Touch()
    elseif kind == "dropped" then
        if self.pending then
            self:ClearPending()
            self.lastError = "Auction house dropped the query; try again."
            self:Notify(self.lastError, true)
            if ns.Actions and ns.Actions.OnAuctionFailed then
                ns.Actions:OnAuctionFailed(nil, self.lastError)
            end
        end
        if self.actionPending then
            self.actionPending = false
            self.actionAuctionID = nil
            self.actionKind = nil
            self.actionAwaitingConfirm = false
            self.actionWaitingForSent = nil
            if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
                ns.ProtectedActions:ClearBuyout()
            end
            if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                ns.ProtectedActions:ClearBid()
            end
            self.lastError = "Auction house dropped the action; try again."
            self:Notify(self.lastError, true)
        end
        self:Touch()
    else
        self:Touch()
    end
end

function Auction:RowsRevision()
    return tonumber(self.rowsRevision) or 0
end

function Auction:ItemMetaRevision()
    return tonumber(self.itemMetaRevision) or 0
end

function Auction:MarkRowsChanged()
    self.rowsRevision = (tonumber(self.rowsRevision) or 0) + 1
end

function Auction:ResetThrottleTracking()
    self.throttleDownFor = 0
    self.throttleStuck = false
    ns.Throttle:ResetStuckTracking()
end

function Auction:GetThrottleState()
    local ready = ns.Throttle:RefreshReady()
    self.throttleDownFor = ns.Throttle.downFor or 0
    self.throttleStuck = ns.Throttle.stuck and true or false
    return ready
end

function Auction:IsThrottleStuck()
    self:GetThrottleState()
    return self.throttleStuck and true or false
end

function Auction:GetThrottleLabel()
    local label = ns.Throttle:GetLabel()
    if self.pending and label == "thr: OK" then
        return "thr: query"
    end
    if self.throttleStuck then
        return "thr: STUCK"
    end
    return label
end

function Auction:PrepareForReload()
    self:AbortOwnCancel(nil)
    self:ClearPending()
    self:CancelCommodityPurchase(true)
    self:CancelItemBuyout(true)
    self:ResetThrottleTracking()
    ns.Compat:CloseAuctionHouse()
end

function Auction:CanQuery()
    if not self.active then
        return false, "Auction house is not open."
    end
    if ns.Manage and type(ns.Manage.IsMarketQueryPending) == "function" and ns.Manage:IsMarketQueryPending() then
        return false, "Market check in progress; try again."
    end
    return true
end
