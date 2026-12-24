local ADDON_NAME, ns = ...
local Manage = {}

ns.Manage = Manage

local QUERY_TIMEOUT = 10
local PENDING_NOTICE_TTL = 15
local BAND_LABEL = {
    [0] = "30m",
    [1] = "2h",
    [2] = "12h",
    [3] = "2d",
}

local function getAPI()
    return rawget(_G, "C_AuctionHouse")
end

local function apiFunction(name)
    local api = getAPI()
    if api and type(api[name]) == "function" then
        return api[name]
    end
    return nil
end

local function call(name, ...)
    local fn = apiFunction(name)
    if not fn then
        return false, "missing " .. name
    end
    local ok, first, second, third = pcall(fn, ...)
    if not ok then
        return false, tostring(first)
    end
    return true, first, second, third
end

local function scanLocked()
    return ns.UI and type(ns.UI.IsScanLocked) == "function" and ns.UI:IsScanLocked() or false
end

local function safeText(value)
    local isSecret = rawget(_G, "issecretvalue")
    if type(isSecret) == "function" then
        local ok, secret = pcall(isSecret, value)
        if ok and secret then
            return nil
        end
    end
    local ok, text = pcall(tostring, value)
    return ok and text or nil
end

local function itemNameFromLink(link)
    if type(link) ~= "string" then
        return nil
    end
    return link:match("%[(.-)%]")
end

local function itemDetails(itemID, itemLink)
    local meta = ns.Auction and ns.Auction:GetItemMeta(itemID)
    if meta then
        return meta.name, meta.quality, meta.link or itemLink, meta.icon
    end

    -- GetItemMeta already attempted C_Item.GetItemInfo when itemID is numeric.
    if not (ns.Auction and type(ns.Auction.GetItemMeta) == "function" and type(itemID) == "number") then
        local getInfo = _G.C_Item and _G.C_Item.GetItemInfo or _G.GetItemInfo
        if type(getInfo) == "function" then
            local ok, name, link, quality, _itemLevel, _minLevel, _itemType, _itemSubType, _maxStack, _equipLoc,
                icon = pcall(getInfo, itemLink or itemID)
            if ok and name then
                return name, quality or 1, link or itemLink, icon
            end
        end
    end

    return itemNameFromLink(itemLink) or ("Item " .. tostring(itemID or "?")), 1, itemLink, nil
end

local kindCache = {}
local kindCacheCount = 0
local KIND_CACHE_LIMIT = 2000

local function clearKindCache()
    for key in pairs(kindCache) do
        kindCache[key] = nil
    end
    kindCacheCount = 0
end

local function itemKind(itemKey)
    if type(itemKey) ~= "table" then
        return "item"
    end
    local key = table.concat({
        tostring(itemKey.itemID or 0),
        tostring(itemKey.itemLevel or 0),
        tostring(itemKey.itemSuffix or 0),
        tostring(itemKey.battlePetSpeciesID or 0),
    }, ":")
    local cached = kindCache[key]
    if cached then
        return cached
    end
    local ok, info = call("GetItemKeyInfo", itemKey)
    if ok and type(info) == "table" then
        local kind = info.isCommodity and "commodity" or "item"
        if kindCacheCount >= KIND_CACHE_LIMIT then
            clearKindCache()
        end
        if kindCache[key] == nil then
            kindCacheCount = kindCacheCount + 1
        end
        kindCache[key] = kind
        return kind
    end
    return "item"
end

local function formatSeconds(seconds)
    seconds = tonumber(seconds)
    if not seconds or seconds <= 0 then
        return ""
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return days .. "d"
    elseif hours > 0 then
        return hours .. "h"
    elseif minutes > 0 then
        return minutes .. "m"
    end
    return "<1m"
end

local function timeText(info)
    if info.timeLeftSeconds then
        return formatSeconds(info.timeLeftSeconds)
    end
    if info.timeLeft ~= nil then
        return BAND_LABEL[tonumber(info.timeLeft) or -1] or ""
    end
    return ""
end

local function playerGUID()
    local fn = rawget(_G, "UnitGUID")
    if type(fn) ~= "function" then
        return nil
    end
    local ok, guid = pcall(fn, "player")
    return ok and guid or nil
end

local function playerName()
    local fn = rawget(_G, "UnitName")
    if type(fn) ~= "function" then
        return nil
    end
    local ok, name = pcall(fn, "player")
    return ok and name or nil
end

local function idKey(value)
    local number = tonumber(value)
    if number ~= nil then
        return number
    end
    return value
end

local function snapshotOwnedRow(row)
    local copy = {}
    for key, value in pairs(row or {}) do
        if key ~= "cancelInfoLoaded" and key ~= "cancelCost" and key ~= "canCancel" then
            copy[key] = value
        end
    end
    return copy
end

local function isTerminalOwnedStatus(status)
    return status == "sold" or status == "expired"
end

local function ownedAuctionIDUsable(auctionKey)
    return auctionKey ~= nil and not (type(auctionKey) == "number" and auctionKey <= 0)
end

local function activeOwnedKey(auctionKey, itemID, timeValue)
    if ownedAuctionIDUsable(auctionKey) then
        return "a:" .. tostring(auctionKey)
    end
    return table.concat({ "a", tostring(itemID or 0), tostring(timeValue or 0) }, ":")
end

local function terminalOwnedKey(auctionKey, status, itemID, qty, buyout, timeValue)
    local prefix = status == "expired" and "e" or "s"
    if ownedAuctionIDUsable(auctionKey) then
        return table.concat({
            prefix,
            tostring(auctionKey),
            tostring(itemID or 0),
            tostring(qty or 0),
            tostring(buyout or 0),
        }, ":")
    end
    return table.concat({
        prefix,
        "x",
        tostring(itemID or 0),
        tostring(qty or 0),
        tostring(buyout or 0),
        tostring(timeValue or 0),
    }, ":")
end

local function ownedRowKey(row)
    if row and type(row.ownedKey) == "string" then
        return row.ownedKey
    end
    local auctionKey = idKey(row and row.auctionID)
    if isTerminalOwnedStatus(row and row.status) then
        return terminalOwnedKey(auctionKey, row.status, row.itemID, row.qty, row.buyout, row.timeValue)
    end
    return activeOwnedKey(auctionKey, row and row.itemID, row and row.timeValue)
end

local function stripColorCodes(text)
    if type(text) ~= "string" then
        return nil
    end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function normalizeNoticeText(text)
    if type(text) ~= "string" then
        return nil
    end
    local plain = stripColorCodes(text)
    plain = plain:match("|h%[(.-)%]|h") or plain:match("%[(.-)%]") or plain
    plain = plain:gsub("^%s+", ""):gsub("%s+$", "")
    if plain == "" then
        return nil
    end
    return plain
end

local function escapePattern(text)
    return (text:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

local noticePatternCache = {}

local function noticePattern(format)
    if type(format) ~= "string" then
        return nil
    end
    local prefix, suffix = format:match("^(.-)%%s(.*)$")
    if not prefix then
        return nil
    end
    return "^" .. escapePattern(prefix) .. "(.+)" .. escapePattern(suffix) .. "$"
end

local function cachedNoticePattern(status, format)
    if type(format) ~= "string" then
        return nil
    end
    local cached = noticePatternCache[status]
    if cached and cached.format == format then
        return cached.pattern
    end
    local pattern = noticePattern(format)
    noticePatternCache[status] = { format = format, pattern = pattern }
    return pattern
end

local function currentClock()
    local getTime = rawget(_G, "GetTime")
    if type(getTime) == "function" then
        local ok, value = pcall(getTime)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    local timeFn = rawget(_G, "time")
    if type(timeFn) == "function" then
        local ok, value = pcall(timeFn)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    return 0
end

local function pruneOwnedPendingByName(manage)
    local pending = manage.ownedPendingByName
    if not pending then
        return
    end
    local now = currentClock()
    for nameKey, entry in pairs(pending) do
        local at = type(entry) == "table" and tonumber(entry.at) or nil
        if at and now - at > PENDING_NOTICE_TTL then
            pending[nameKey] = nil
        end
    end
end

local function rememberOwnedTerminal(terminal, rowKey, status, name, auctionID, synthetic)
    if rowKey == nil or not status then
        return
    end
    if status ~= "sold" and status ~= "expired" then
        return
    end
    if terminal[rowKey] == nil then
        terminal[rowKey] = {
            status = status,
            name = name,
            auctionID = idKey(auctionID),
            synthetic = synthetic and true or false,
        }
    end
end

local function keepPartiallySoldCommodityActive(status, apiStatus, kind, quantity)
    return status == "sold"
        and kind == "commodity"
        and (apiStatus == "active" or apiStatus == "bid")
        and (tonumber(quantity) or 0) > 0
end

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

function Manage:HookChat()
    if self.chatHooked then
        return
    end
    local hook = rawget(_G, "hooksecurefunc")
    if type(hook) ~= "function" then
        return
    end
    local count = tonumber(rawget(_G, "NUM_CHAT_WINDOWS")) or 10
    local hooked = false
    for index = 1, count do
        local frame = rawget(_G, "ChatFrame" .. tostring(index))
        if type(frame) == "table" and type(frame.AddMessage) == "function" then
            local ok = pcall(hook, frame, "AddMessage", function(_, message)
                self:OnChatLine(message)
            end)
            if ok then
                hooked = true
            end
        end
    end
    if hooked then
        self.chatHooked = true
    end
end

local function matchNotice(status, format, line)
    local pattern = cachedNoticePattern(status, format)
    if not pattern then
        return nil
    end
    local captured = line:match(pattern)
    if not captured then
        return nil
    end
    local name = normalizeNoticeText(captured)
    if name then
        return status, name
    end
    return nil
end

function Manage:MatchChatNotice(message)
    if type(message) ~= "string" then
        return nil
    end
    local line = stripColorCodes(message)
    local status, name = matchNotice("sold", rawget(_G, "ERR_AUCTION_SOLD_S"), line)
    if status then
        return status, name
    end
    return matchNotice("expired", rawget(_G, "ERR_AUCTION_EXPIRED_S"), line)
end

function Manage:OnChatLine(message)
    if not self.active then
        return
    end
    local status, name = self:MatchChatNotice(message)
    if not status or not name then
        return
    end
    if not (C_Timer and C_Timer.After) then
        return
    end
    C_Timer.After(0.1, function()
        if not self:ConsumeOwnedNotice(status, name, nil) then
            return
        end
        self:MarkOwnedStatus(nil, status, name)
        self:ScheduleOwnedStatusRefresh()
    end)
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
    self.cancelPending = nil
    self.cancelWaitingForSent = nil
    self.cancelPin = nil
    self.bidPending = nil
    self.bidWaitingForSent = nil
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
    self.marketStopped = false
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
    self.cancelPending = nil
    self.cancelWaitingForSent = nil
    self.cancelPin = nil
    self.bidPending = nil
    self.bidWaitingForSent = nil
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

    local enum = rawget(_G, "Enum")
    local nameSort = enum and enum.AuctionHouseSortOrder and enum.AuctionHouseSortOrder.Name or 1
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

function Manage:IsOptimisticallyCancelled(auctionID)
    local key = idKey(auctionID)
    return key ~= nil and self.optimisticCancelled ~= nil and self.optimisticCancelled[key] == true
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

    local enum = rawget(_G, "Enum")
    local timeSort = enum and enum.AuctionHouseSortOrder and enum.AuctionHouseSortOrder.TimeRemaining or 5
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

local MARKET_LABEL = {
    undercut = "undercut",
    competitive = "competitive",
    best = "best deals anywhere",
    pending = "checking",
    none = "no data",
}

local MARKET_TTL = 30
local MARKET_TIMEOUT = 10

local function nowSeconds()
    local fn = rawget(_G, "GetTime")
    if type(fn) == "function" then
        local ok, value = pcall(fn)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    return os.time()
end

local function ownedMarketPrice(row)
    local buyout = tonumber(row.buyout)
    if buyout and buyout > 0 then
        return buyout
    end
    if row.kind == "commodity" then
        local price = tonumber(row.price)
        if price and price > 0 then
            return price
        end
    end
    return nil
end

local function ownedMarketKeyParts(kind, itemID, itemKey)
    local key = type(itemKey) == "table" and itemKey or {}
    return table.concat({
        tostring(kind or ""),
        tostring(itemID or key.itemID or 0),
        tostring(key.itemLevel or 0),
        tostring(key.itemSuffix or 0),
        tostring(key.battlePetSpeciesID or 0),
    }, "|")
end

local function ownedMarketKey(row)
    if type(row) ~= "table" then
        return ""
    end
    local cached = row.marketKey
    if cached then
        return cached
    end
    cached = ownedMarketKeyParts(row.kind, row.itemID, row.itemKey)
    row.marketKey = cached
    return cached
end

local function marketAgeText(checkedAt)
    local age = math.max(0, nowSeconds() - (tonumber(checkedAt) or nowSeconds()))
    if age < 60 then
        return "just now"
    end
    return string.format("%dm ago", math.floor(age / 60))
end

local function marketDetailText(code, price, other, ageText)
    local money = ns.Money.Format(price)
    if code == "undercut" then
        return string.format("undercut: another seller is at %s, %s", money, ageText)
    elseif code == "competitive" then
        return string.format(
            "competitive: another seller has %s at your %s price, %s",
            tostring(other),
            ns.Money.Format(price),
            ageText
        )
    end
    return string.format("best deals anywhere: no other seller at or below %s, %s", money, ageText)
end

function Manage:SetOwnedMarketRow(row, code, price, other, checkedAt)
    row.marketCode = code
    row.marketLabel = MARKET_LABEL[code] or code
    row.marketPrice = price
    row.marketAge = checkedAt and math.max(0, nowSeconds() - checkedAt) or nil
    row.marketDetail = price and marketDetailText(code, price, other, marketAgeText(checkedAt)) or nil
end

function Manage:GetOwnedMarketRows(key)
    local rows = self.ownedRows or {}
    local cached = self.marketRowIndex
    if cached and cached.rows == rows then
        return cached.buckets[key]
    end
    local buckets = {}
    for _, row in ipairs(rows) do
        if not isTerminalOwnedStatus(row.status) and ownedMarketPrice(row) then
            local marketKey = ownedMarketKey(row)
            local bucket = buckets[marketKey]
            if not bucket then
                bucket = {}
                buckets[marketKey] = bucket
            end
            bucket[#bucket + 1] = row
        end
    end
    self.marketRowIndex = { rows = rows, buckets = buckets }
    return buckets[key]
end

function Manage:ApplyOwnedMarket(rows)
    local nowValue = nowSeconds()
    for _, row in ipairs(rows or {}) do
        row.marketCode = nil
        row.marketLabel = ""
        row.marketPrice = nil
        row.marketAge = nil
        row.marketDetail = nil
        if not isTerminalOwnedStatus(row.status) then
            local price = ownedMarketPrice(row)
            if price then
                local key = ownedMarketKey(row)
                local cached = self.marketResults and self.marketResults[key]
                local fresh = cached
                    and cached.checkedAt
                    and nowValue - cached.checkedAt <= MARKET_TTL
                local summary = cached and cached.summary and cached.summary[price]
                if summary then
                    if summary.lower then
                        self:SetOwnedMarketRow(row, "undercut", summary.lower, nil, cached.checkedAt)
                    elseif (summary.same or 0) > 0 then
                        self:SetOwnedMarketRow(row, "competitive", price, summary.same, cached.checkedAt)
                    else
                        self:SetOwnedMarketRow(row, "best", price, nil, cached.checkedAt)
                    end
                elseif cached and cached.failed and fresh then
                    self:SetOwnedMarketRow(row, "none", nil, nil, cached.checkedAt)
                else
                    self:SetOwnedMarketRow(row, "pending", nil, nil, nil)
                end
            end
        end
    end
end

function Manage:InvalidateMarketResults()
    self.marketResults = {}
end

function Manage:OwnedDataIsFresh(maxAge)
    local age = tonumber(maxAge) or 15
    return self.ownedDataAt ~= nil and nowSeconds() - self.ownedDataAt <= age
end

function Manage:ApplyOwnedMarketRows()
    if not self.active then
        return
    end
    local rows = self.ownedRows or {}
    self:ApplyOwnedMarket(rows)
    self:ScheduleMarketCheck(0)
end

function Manage:IsMarketQueryPending()
    return self.marketProbe ~= nil
end

function Manage:GetMarketScanProgress()
    local scan = self.marketScan
    if not scan or not scan.active then
        return nil
    end
    return {
        completed = scan.completed or 0,
        total = scan.total or 0,
        paused = scan.paused and true or false,
        complete = scan.complete and true or false,
        item = scan.item,
    }
end

function Manage:ResetOwnedMarket()
    self.marketScan = nil
    self.marketCheckScheduled = false
    self.marketStopped = false
    if self.marketProbe then
        self.marketProbe.ignore = true
    end
    for _, cached in pairs(self.marketResults or {}) do
        if type(cached) == "table" then
            cached.needsRefresh = true
        end
    end
end

function Manage:RefreshOwnedMarket()
    self:ResetOwnedMarket()
    self:ScheduleMarketCheck(0)
end

function Manage:StopMarketScan()
    self.marketScan = nil
    self.marketStopped = true
    if self.marketProbe then
        self.marketProbe.ignore = true
    end
    self.marketCheckScheduled = false
    local UI = ns.UI
    if UI and type(UI.Refresh) == "function" then
        pcall(UI.Refresh, UI)
    end
    return true
end

function Manage:SetMarketScanPaused(paused, reason)
    local scan = self.marketScan
    if not scan or not scan.active then
        return
    end
    local changed = scan.paused ~= paused or scan.reason ~= reason
    scan.paused = paused and true or false
    scan.reason = reason
    if changed then
        local UI = ns.UI
        if UI and type(UI.Refresh) == "function" then
            pcall(UI.Refresh, UI)
        end
    end
end

function Manage:AdvanceMarketScan()
    local scan = self.marketScan
    if not scan or not scan.active then
        return
    end
    scan.completed = math.min(scan.total or 0, (scan.completed or 0) + 1)
    if scan.completed >= (scan.total or 0) then
        scan.complete = true
        scan.paused = false
        local token = (self.marketScanCompleteToken or 0) + 1
        self.marketScanCompleteToken = token
        C_Timer.After(2, function()
            if self.marketScanCompleteToken == token and self.marketScan == scan then
                self.marketScan = nil
                local UI = ns.UI
                if UI and type(UI.Refresh) == "function" then
                    pcall(UI.Refresh, UI)
                end
            end
        end)
    end
end

function Manage:ClearMarketProbe()
    self.marketProbe = nil
end

function Manage:FinishMarketProbe()
    local probe = self.marketProbe
    self.marketProbe = nil
    self:AdvanceMarketScan()
    if probe then
        self:ApplyOwnedMarket(self:GetOwnedMarketRows(probe.key))
    else
        self:ApplyOwnedMarket(self.ownedRows or {})
    end
    local UI = ns.UI
    if UI and type(UI.Refresh) == "function" then
        pcall(UI.Refresh, UI)
    end
    self:ScheduleMarketCheck(1)
end

function Manage:OnMarketResults(event, ...)
    local probe = self.marketProbe
    if not probe then
        return
    end
    if probe.ignore then
        self.marketProbe = nil
        self:ScheduleMarketCheck(0)
        return
    end
    local kindArg = ...
    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        if probe.kind ~= "commodity" or tonumber(kindArg) ~= tonumber(probe.row.itemID) then
            return
        end
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        if probe.kind == "commodity" then
            return
        end
        if type(kindArg) == "table" then
            if ownedMarketKeyParts("item", kindArg.itemID, kindArg) ~= probe.key then
                return
            end
        end
    else
        return
    end

    local buckets = {}
    local row = probe.row
    if probe.kind == "commodity" then
        local countOk, count = call("GetNumCommoditySearchResults", row.itemID)
        count = countOk and tonumber(count) or 0
        for index = 1, count do
            local got, result = call("GetCommoditySearchResultInfo", row.itemID, index)
            if got and type(result) == "table" then
                local price = tonumber(result.unitPrice) or 0
                local quantity = tonumber(result.quantity) or tonumber(result.available) or 0
                if price > 0 and quantity > 0 then
                    buckets[#buckets + 1] = {
                        price = price,
                        quantity = quantity,
                        containsOwnerItem = result.containsOwnerItem and true or false,
                        containsAccountItem = result.containsAccountItem and true or false,
                    }
                end
            end
        end
    else
        local itemKey = row.itemKey
        local countOk, count = call("GetNumItemSearchResults", itemKey)
        count = countOk and tonumber(count) or 0
        for index = 1, count do
            local got, result = call("GetItemSearchResultInfo", itemKey, index)
            if got and type(result) == "table" then
                local price = tonumber(result.buyoutAmount) or 0
                local quantity = tonumber(result.quantity) or 1
                if price > 0 and quantity > 0 then
                    buckets[#buckets + 1] = {
                        price = price,
                        quantity = quantity,
                        containsOwnerItem = result.containsOwnerItem and true or false,
                        containsAccountItem = result.containsAccountItem and true or false,
                    }
                end
            end
        end
    end

    local ownByPrice = {}
    for _, ownedRow in ipairs(self:GetOwnedMarketRows(probe.key) or {}) do
        if not isTerminalOwnedStatus(ownedRow.status) then
            local ownPrice = ownedMarketPrice(ownedRow)
            if ownPrice then
                ownByPrice[ownPrice] = ownByPrice[ownPrice] or { quantity = 0, count = 0 }
                ownByPrice[ownPrice].quantity = ownByPrice[ownPrice].quantity + (tonumber(ownedRow.qty) or 1)
                ownByPrice[ownPrice].count = ownByPrice[ownPrice].count + 1
            end
        end
    end
    local summary = {}
    local isCommodity = probe.kind == "commodity"
    for ownPrice, own in pairs(ownByPrice) do
        local lowerPrice
        local sameOther = 0
        for _, bucket in ipairs(buckets) do
            local bucketPrice = tonumber(bucket.price) or 0
            local quantity = tonumber(bucket.quantity) or 0
            local bucketOwn = ownByPrice[bucketPrice]
            local ownAmount = bucketOwn and (isCommodity and bucketOwn.quantity or bucketOwn.count) or 0
            local other = quantity - ownAmount
            if (bucket.containsAccountItem or bucket.containsOwnerItem) and ownAmount == 0 then
                other = 0
            end
            if other > 0 then
                if bucketPrice < ownPrice and (not lowerPrice or bucketPrice < lowerPrice) then
                    lowerPrice = bucketPrice
                elseif bucketPrice == ownPrice then
                    sameOther = sameOther + other
                end
            end
        end
        summary[ownPrice] = { lower = lowerPrice, same = sameOther }
    end

    self.marketResults = self.marketResults or {}
    self.marketResults[probe.key] = {
        summary = summary,
        checkedAt = nowSeconds(),
        needsRefresh = false,
    }
    self:FinishMarketProbe()
end

function Manage:StartMarketProbe(row)
    local key = ownedMarketKey(row)
    local isCommodity = row.kind == "commodity"
    local itemKey = row.itemKey
    if type(itemKey) ~= "table" then
        return false
    end
    local sorts = isCommodity and { { sortOrder = 0, reverseSort = false } }
        or { { sortOrder = 4, reverseSort = false } }
    self.requestSeq = (self.requestSeq or 0) + 1
    local token = self.requestSeq
    self.marketProbe = {
        token = token,
        key = key,
        row = row,
        kind = isCommodity and "commodity" or "item",
    }
    local sent, err = call("SendSearchQuery", itemKey, sorts, not isCommodity)
    if not sent then
        self.marketProbe = nil
        self.marketResults = self.marketResults or {}
        if self.marketResults[key] and self.marketResults[key].buckets then
            self.marketResults[key].needsRefresh = true
        else
            self.marketResults[key] = { failed = true, checkedAt = nowSeconds(), needsRefresh = true }
        end
        self:AdvanceMarketScan()
        return false
    end
    C_Timer.After(MARKET_TIMEOUT, function()
        if self.marketProbe and self.marketProbe.token == token then
            local ignore = self.marketProbe.ignore
            self.marketProbe = nil
            if not ignore then
                self:AdvanceMarketScan()
                self:ScheduleMarketCheck(1)
            else
                self:ScheduleMarketCheck(0)
            end
        end
    end)
    return true
end

function Manage:ScheduleMarketCheck(delay)
    if type(ns.db) == "table" and ns.db.auctionatorOwnedScan == false then
        return false
    end
    if self.marketCheckScheduled or self.marketStopped then
        return false
    end
    if not self.active then
        return false
    end
    self.marketCheckScheduled = true
    local function run()
        self.marketCheckScheduled = false
        if not self.active or self.marketProbe then
            return
        end
        local UI = ns.UI
        if not UI or not UI.state or UI.state.demo or UI.state.tab ~= "owned" then
            return
        end
        if ns.Sell and (ns.Sell.form or ns.Sell.prefetch) then
            return
        end
        if ns.Compat and not ns.Compat:IsAuctionHouseOpen() then
            return
        end
        local nowValue = nowSeconds()
        self.marketResults = self.marketResults or {}
        local targets = {}
        local nextWait
        local seen = {}
        for _, row in ipairs(self.ownedRows or {}) do
            if not isTerminalOwnedStatus(row.status) and ownedMarketPrice(row) then
                local key = ownedMarketKey(row)
                if not seen[key] then
                    seen[key] = true
                    local cached = self.marketResults[key]
                    local age = cached and cached.checkedAt and (nowValue - cached.checkedAt) or nil
                    local needsRefresh = cached and cached.needsRefresh
                    if not age or age >= MARKET_TTL or needsRefresh then
                        targets[#targets + 1] = row
                    else
                        local remaining = math.max(1, MARKET_TTL - age + 0.1)
                        if not nextWait or remaining < nextWait then
                            nextWait = remaining
                        end
                    end
                end
            end
        end
        if #targets == 0 then
            if nextWait then
                self:ScheduleMarketCheck(nextWait)
            end
            return
        end

        local scan = self.marketScan
        if not scan or not scan.active or scan.complete then
            scan = { active = true, completed = 0, total = #targets, item = targets[1].name }
            self.marketScan = scan
        end
        local busyReason
        if ns.Actions and (ns.Actions.job or ns.Actions.observe or ns.Actions.activeBuy) then
            busyReason = "auction house busy"
        elseif self.pendingKind or self.cancelJob then
            busyReason = "owned query running"
        elseif ns.Auction and type(ns.Auction.IsQueryPending) == "function" and ns.Auction:IsQueryPending() then
            busyReason = "auction house busy"
        elseif ns.Sell and type(ns.Sell.IsPriceQueryPending) == "function" and ns.Sell:IsPriceQueryPending() then
            busyReason = "sell price running"
        elseif ns.Scan and type(ns.Scan.IsScanning) == "function" and ns.Scan:IsScanning() then
            busyReason = "Auctionator scan running"
        end
        if busyReason then
            self:SetMarketScanPaused(true, busyReason)
            self:ScheduleMarketCheck(1)
            return
        end
        self:SetMarketScanPaused(false, nil)
        scan.item = targets[1].name
        self:ApplyOwnedMarket(self:GetOwnedMarketRows(ownedMarketKey(targets[1])))
        if ns.UI and type(ns.UI.Refresh) == "function" then
            pcall(ns.UI.Refresh, ns.UI)
        end
        if not self:StartMarketProbe(targets[1]) then
            self:ScheduleMarketCheck(1)
        end
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, delay or 1, run)
        if ok then
            return true
        end
    end
    run()
    return true
end

function Manage:BuildOwnedRows()
    self.marketStopped = false
    self.ownedDataAt = nowSeconds()
    local rows = {}
    local seenKeys = {}
    local seenActiveIDs = {}
    local seenTerminalByID = {}
    local rowByKey = {}
    local apiTerminalByName = {}
    local optimistic = self.optimisticCancelled
    local terminal = self.ownedTerminal or {}
    local snapshots = self.ownedSnapshots or {}
    local pendingByName = self.ownedPendingByName or {}
    self.ownedSnapshots = snapshots
    self.ownedPendingByName = pendingByName
    pruneOwnedPendingByName(self)
    local ok, count = call("GetNumOwnedAuctions")
    count = ok and tonumber(count) or 0
    for index = 1, count do
        local infoOk, info = call("GetOwnedAuctionInfo", index)
        if infoOk and type(info) == "table" and info.itemKey then
            local auctionKey = idKey(info.auctionID)
            local name, quality, link, icon = itemDetails(info.itemKey.itemID, info.itemLink)
            local normalizedName = normalizeNoticeText(name)
            local nameKey = normalizedName and normalizedName:lower() or nil
            local apiStatus
            if info.status == 1 then
                apiStatus = "sold"
            elseif
                info.timeLeftSeconds ~= nil
                and (tonumber(info.timeLeftSeconds) or 0) <= 0
                and not info.bidder
            then
                apiStatus = "expired"
            elseif info.bidder and info.bidder ~= "" then
                apiStatus = "bid"
            else
                apiStatus = "active"
            end
            local kind = itemKind(info.itemKey)
            local qty = tonumber(info.quantity) or 1
            local bidAmount = tonumber(info.bidAmount) or 0
            local buyout = tonumber(info.buyoutAmount) or 0
            local timeValue = tonumber(info.timeLeftSeconds) or tonumber(info.timeLeft) or 0
            local rowKey
            if isTerminalOwnedStatus(apiStatus) then
                rowKey = terminalOwnedKey(auctionKey, apiStatus, info.itemKey.itemID, qty, buyout, timeValue)
            else
                rowKey = activeOwnedKey(auctionKey, info.itemKey.itemID, timeValue)
            end
            seenKeys[rowKey] = true
            if (apiStatus == "active" or apiStatus == "bid") and auctionKey ~= nil then
                seenActiveIDs[auctionKey] = true
            end
            if isTerminalOwnedStatus(apiStatus) and auctionKey ~= nil then
                local byStatus = seenTerminalByID[auctionKey] or {}
                local keys = byStatus[apiStatus] or {}
                keys[rowKey] = true
                byStatus[apiStatus] = keys
                seenTerminalByID[auctionKey] = byStatus
            end
            local suppressed = (apiStatus == "active" or apiStatus == "bid")
                and auctionKey ~= nil
                and optimistic
                and optimistic[auctionKey] == true
            if not suppressed then
                local status = apiStatus
                local terminalEntry = terminal[rowKey]
                if
                    terminalEntry
                    and not keepPartiallySoldCommodityActive(terminalEntry.status, apiStatus, kind, qty)
                then
                    status = terminalEntry.status
                end
                if isTerminalOwnedStatus(apiStatus) then
                    rememberOwnedTerminal(terminal, rowKey, apiStatus, normalizedName, auctionKey, false)
                    if nameKey then
                        apiTerminalByName[nameKey] = apiTerminalByName[nameKey] or {}
                        apiTerminalByName[nameKey][apiStatus] = true
                    end
                end
                local row = {
                    view = "owned",
                    ownedKey = rowKey,
                    auctionID = info.auctionID,
                    index = index,
                    itemKey = info.itemKey,
                    itemID = info.itemKey.itemID,
                    itemLink = link or info.itemLink,
                    name = name,
                    quality = quality or 1,
                    icon = icon,
                    qty = qty,
                    kind = kind,
                    price = bidAmount,
                    bidAmount = bidAmount,
                    buyout = buyout,
                    time = timeText(info),
                    timeValue = timeValue,
                    status = status,
                    bidder = info.bidder,
                }
                rows[#rows + 1] = row
                rowByKey[rowKey] = row
                snapshots[rowKey] = snapshotOwnedRow(row)
            end
        end
    end

    local priorRows = self.ownedRows or {}
    local function rowNameKey(row)
        local text = row and normalizeNoticeText(row.name)
        return text and text:lower() or nil
    end
    for nameKey, pending in pairs(pendingByName) do
        local missing = {}
        local present = {}
        local checked = {}
        local function consider(rowKey, row, isPresent)
            if rowKey == nil or checked[rowKey] then
                return
            end
            checked[rowKey] = true
            if rowNameKey(row) ~= nameKey then
                return
            end
            if terminal[rowKey] or (row and isTerminalOwnedStatus(row.status)) then
                return
            end
            local auctionKey = idKey(row and row.auctionID)
            if
                not isPresent
                and optimistic
                and auctionKey ~= nil
                and optimistic[auctionKey] == true
            then
                return
            end
            if isPresent then
                present[#present + 1] = rowKey
            else
                missing[#missing + 1] = rowKey
            end
        end
        for rowKey, row in pairs(rowByKey) do
            consider(rowKey, row, true)
        end
        for _, priorRow in ipairs(priorRows) do
            local rowKey = ownedRowKey(priorRow)
            if rowKey ~= nil and not seenKeys[rowKey] then
                consider(rowKey, snapshots[rowKey] or priorRow, false)
            end
        end
        for rowKey, snapshot in pairs(snapshots) do
            if not seenKeys[rowKey] then
                consider(rowKey, snapshot, false)
            end
        end
        local target = nil
        if #missing == 1 then
            target = missing[1]
        elseif #missing == 0 and #present == 1 then
            target = present[1]
        end
        if target then
            local snapshot = snapshots[target]
            if snapshot == nil then
                for _, priorRow in ipairs(priorRows) do
                    if ownedRowKey(priorRow) == target then
                        snapshot = snapshotOwnedRow(priorRow)
                        break
                    end
                end
            end
            local row = rowByKey[target]
            local targetAuctionID = row and row.auctionID or (snapshot and snapshot.auctionID)
            rememberOwnedTerminal(terminal, target, pending.status, pending.name, targetAuctionID, true)
            if row then
                if not keepPartiallySoldCommodityActive(pending.status, row.status, row.kind, row.qty) then
                    row.status = pending.status
                end
                row.ownedKey = target
                snapshots[target] = snapshotOwnedRow(row)
            elseif snapshot then
                snapshot.status = pending.status
                snapshot.ownedKey = target
                snapshots[target] = snapshotOwnedRow(snapshot)
            end
            pendingByName[nameKey] = nil
        elseif apiTerminalByName[nameKey] and apiTerminalByName[nameKey][pending.status] then
            pendingByName[nameKey] = nil
        end
    end

    for rowKey, entry in pairs(terminal) do
        if type(entry) == "table" and entry.synthetic then
            local auctionKey = idKey(entry.auctionID)
            local status = entry.status
            local seen = auctionKey ~= nil and seenTerminalByID[auctionKey] and seenTerminalByID[auctionKey][status]
            if seen then
                terminal[rowKey] = nil
                if not seenKeys[rowKey] then
                    snapshots[rowKey] = nil
                end
            end
        end
    end

    local appended = {}
    for _, priorRow in ipairs(priorRows) do
        local rowKey = ownedRowKey(priorRow)
        if
            rowKey ~= nil
            and not seenKeys[rowKey]
            and not appended[rowKey]
            and terminal[rowKey]
        then
            local snapshot = snapshots[rowKey] or snapshotOwnedRow(priorRow)
            local row = snapshotOwnedRow(snapshot)
            row.ownedKey = rowKey
            row.status = terminal[rowKey].status
            row.index = #rows + 1
            rows[#rows + 1] = row
            snapshots[rowKey] = snapshotOwnedRow(row)
            appended[rowKey] = true
        end
    end
    for rowKey, entry in pairs(terminal) do
        if not seenKeys[rowKey] and not appended[rowKey] then
            local snapshot = snapshots[rowKey]
            if snapshot then
                local row = snapshotOwnedRow(snapshot)
                row.ownedKey = rowKey
                row.status = entry.status
                row.index = #rows + 1
                rows[#rows + 1] = row
                snapshots[rowKey] = snapshotOwnedRow(row)
                appended[rowKey] = true
            end
        end
    end
    if optimistic then
        for auctionKey in pairs(optimistic) do
            if not seenActiveIDs[auctionKey] then
                optimistic[auctionKey] = nil
            end
        end
    end
    local activeMarketKeys = {}
    for _, row in ipairs(rows) do
        if not isTerminalOwnedStatus(row.status) and ownedMarketPrice(row) then
            activeMarketKeys[ownedMarketKey(row)] = true
        end
    end
    for key in pairs(self.marketResults or {}) do
        if not activeMarketKeys[key] then
            self.marketResults[key] = nil
        end
    end
    self:ApplyOwnedMarket(rows)
    self.ownedRows = rows
    if ns.Sell and type(ns.Sell.OnOwnedDataUpdated) == "function" then
        pcall(ns.Sell.OnOwnedDataUpdated, ns.Sell)
    end
end

function Manage:EnsureCancelInfo(row)
    if not row or row.view ~= "owned" or not row.auctionID then
        return false
    end
    if row.cancelInfoLoaded then
        return row.canCancel == true
    end
    row.cancelInfoLoaded = true
    local canCancel = false
    if row.status ~= "sold" and row.status ~= "expired" then
        local cancelOk, cancel = call("CanCancelAuction", row.auctionID)
        canCancel = cancelOk and cancel and true or false
        if canCancel then
            local costOk, cost = call("GetCancelCost", row.auctionID)
            row.cancelCost = costOk and tonumber(cost) or nil
        end
    end
    row.canCancel = canCancel
    return canCancel
end

local function quantityForAuction(auctionID)
    local ok, info = call("GetAuctionInfoByID", auctionID)
    if ok and type(info) == "table" then
        return tonumber(info.quantity)
    end
    return nil
end

function Manage:GetAllBids()
    local ok, bids = call("GetBids")
    if ok and type(bids) == "table" then
        return bids
    end
    local result = {}
    local countOk, count = call("GetNumBids")
    count = countOk and tonumber(count) or 0
    for index = 1, count do
        local infoOk, info = call("GetBidInfo", index)
        if infoOk and type(info) == "table" then
            result[#result + 1] = info
        end
    end
    return result
end

function Manage:GetBidAuctionIDs()
    local ids = {}
    for _, info in ipairs(self:GetAllBids()) do
        local auctionID = type(info) == "table" and tonumber(info.auctionID) or nil
        if auctionID then
            ids[#ids + 1] = auctionID
            if #ids >= 100 then
                break
            end
        end
    end
    return ids
end

function Manage:BuildBidRows()
    local rows = {}
    local guid = playerGUID()
    local currentPlayerName = playerName()
    for _, info in ipairs(self:GetAllBids()) do
        if type(info) == "table" and info.itemKey then
            local name, quality, link, icon = itemDetails(info.itemKey.itemID, info.itemLink)
            local qty = quantityForAuction(info.auctionID)
            local bidder = info.bidder
            local winning = bidder ~= nil
                and ((guid ~= nil and bidder == guid) or (currentPlayerName ~= nil and bidder == currentPlayerName))
            local status
            if winning then
                status = "winning"
            elseif bidder and bidder ~= "" then
                status = "outbid"
            else
                status = "bid"
            end
            rows[#rows + 1] = {
                view = "bids",
                auctionID = info.auctionID,
                itemKey = info.itemKey,
                itemID = info.itemKey.itemID,
                itemLink = link or info.itemLink,
                name = name,
                quality = quality or 1,
                icon = icon,
                qty = qty,
                kind = itemKind(info.itemKey),
                price = tonumber(info.bidAmount) or tonumber(info.minBid) or 0,
                bidAmount = tonumber(info.bidAmount) or 0,
                minBid = tonumber(info.minBid) or tonumber(info.bidAmount) or 0,
                buyout = tonumber(info.buyoutAmount) or 0,
                time = timeText(info),
                timeValue = tonumber(info.timeLeft) or 0,
                status = status,
                bidder = bidder,
                winning = winning,
            }
        end
    end
    self.bidRows = rows
end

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
    local rowID = row.auctionID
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

    local sent, err = call("PlaceBid", row.auctionID, amount)
    if not sent then
        self:Notify("Bid failed: " .. tostring(err), true)
        return false
    end

    self.bidPending = row.auctionID
    self.lastError = nil
    self:Notify("Bid sent; refreshing...")
    if ns.Throttle and ns.Throttle:IsQueued() then
        self.bidWaitingForSent = row
    else
        self.bidWaitingForSent = nil
        self:ArmBidFallback(row)
    end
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

function Manage:OwnedStatusForNotification(notification)
    local enum = rawget(_G, "Enum")
    local notifications = enum and enum.AuctionHouseNotification
    local sold = notifications and notifications.AuctionSold or 4
    local expired = notifications and notifications.AuctionExpired or 5
    if notification == sold then
        return "sold"
    elseif notification == expired then
        return "expired"
    end
    return nil
end

function Manage:ConsumeOwnedNotice(status, name, auctionID)
    local normalized = normalizeNoticeText(name)
    local nameKey = normalized and normalized:lower() or nil
    local key = idKey(auctionID)
    self.ownedNotices = self.ownedNotices or {}
    local now = currentClock()
    local index = 1
    while index <= #self.ownedNotices do
        local entry = self.ownedNotices[index]
        if now - (entry.at or 0) > 2 then
            table.remove(self.ownedNotices, index)
        else
            index = index + 1
        end
    end
    for _, entry in ipairs(self.ownedNotices) do
        if entry.status == status then
            local sameID = key ~= nil and entry.auctionID ~= nil and entry.auctionID == key
            local sameName = nameKey ~= nil and entry.name ~= nil and entry.name == nameKey
            local idConflict = key ~= nil and entry.auctionID ~= nil and entry.auctionID ~= key
            local nameConflict = nameKey ~= nil and entry.name ~= nil and entry.name ~= nameKey
            local duplicate = false
            if not idConflict and not nameConflict then
                if sameID or sameName then
                    duplicate = true
                elseif (key == nil or entry.auctionID == nil) and (nameKey == nil or entry.name == nil) then
                    duplicate = true
                end
            end
            if duplicate then
                if entry.auctionID == nil and key ~= nil then
                    entry.auctionID = key
                end
                if entry.name == nil and nameKey ~= nil then
                    entry.name = nameKey
                end
                return false
            end
        end
    end
    self.ownedNotices[#self.ownedNotices + 1] = {
        status = status,
        name = nameKey,
        auctionID = key,
        at = now,
    }
    return true
end

function Manage:ResolveOwnedStatusKey(auctionID, text)
    local key = idKey(auctionID)
    if ownedAuctionIDUsable(key) then
        for _, row in ipairs(self.ownedRows or {}) do
            if
                row.view == "owned"
                and not isTerminalOwnedStatus(row.status)
                and idKey(row.auctionID) == key
            then
                return ownedRowKey(row), false
            end
        end
        if self.ownedSnapshots then
            local matchKeys = {}
            for snapKey, snap in pairs(self.ownedSnapshots) do
                if not isTerminalOwnedStatus(snap.status) and idKey(snap.auctionID) == key then
                    matchKeys[#matchKeys + 1] = snapKey
                end
            end
            if #matchKeys == 1 then
                return matchKeys[1], false
            end
            if #matchKeys > 1 then
                return nil, true
            end
        end
        return activeOwnedKey(key), false
    end
    local normalized = normalizeNoticeText(text)
    if not normalized then
        return nil, false
    end
    local wanted = normalized:lower()
    local seen = {}
    local matchKeys = {}
    for _, row in ipairs(self.ownedRows or {}) do
        if row.view == "owned" and not isTerminalOwnedStatus(row.status) then
            local rowName = normalizeNoticeText(row.name)
            if rowName and rowName:lower() == wanted then
                local rowKey = ownedRowKey(row)
                if rowKey ~= nil and not seen[rowKey] then
                    seen[rowKey] = true
                    matchKeys[#matchKeys + 1] = rowKey
                end
            end
        end
    end
    if #matchKeys == 1 then
        return matchKeys[1], false
    end
    if #matchKeys > 1 then
        return nil, true
    end
    if self.ownedSnapshots then
        for snapKey, snap in pairs(self.ownedSnapshots) do
            if not seen[snapKey] and not isTerminalOwnedStatus(snap.status) then
                local rowName = normalizeNoticeText(snap.name)
                if rowName and rowName:lower() == wanted then
                    seen[snapKey] = true
                    matchKeys[#matchKeys + 1] = snapKey
                end
            end
        end
        table.sort(matchKeys, function(left, right)
            return tostring(left) < tostring(right)
        end)
    end
    if #matchKeys == 1 then
        return matchKeys[1], false
    end
    return nil, true
end

function Manage:MarkOwnedStatus(auctionID, status, text)
    if not status then
        return false
    end
    self.ownedTerminal = self.ownedTerminal or {}
    self.ownedSnapshots = self.ownedSnapshots or {}
    self.ownedPendingByName = self.ownedPendingByName or {}
    pruneOwnedPendingByName(self)
    local normalized = normalizeNoticeText(text)
    local key, pendingByName = self:ResolveOwnedStatusKey(auctionID, normalized)
    if key == nil then
        if pendingByName and normalized then
            self.ownedPendingByName[normalized:lower()] = {
                status = status,
                name = normalized,
                at = currentClock(),
            }
        end
        return false
    end
    local targetRow = nil
    for _, row in ipairs(self.ownedRows or {}) do
        if ownedRowKey(row) == key then
            targetRow = row
            break
        end
    end
    local snapshot = self.ownedSnapshots[key]
    local targetAuctionID = (targetRow and targetRow.auctionID)
        or (snapshot and snapshot.auctionID)
        or auctionID
    self.ownedTerminal[key] = {
        status = status,
        name = normalized,
        auctionID = idKey(targetAuctionID),
        synthetic = true,
    }
    local changed = false
    local keepRowActive = false
    if targetRow then
        if keepPartiallySoldCommodityActive(status, targetRow.status, targetRow.kind, targetRow.qty) then
            keepRowActive = true
        else
            if targetRow.status ~= status then
                targetRow.status = status
                changed = true
            end
        end
        self.ownedSnapshots[key] = snapshotOwnedRow(targetRow)
    end
    snapshot = self.ownedSnapshots[key]
    if snapshot then
        if not keepRowActive then
            snapshot.status = status
        end
        if normalized and not snapshot.name then
            snapshot.name = normalized
        end
    end
    if changed then
        local tab = ns.UI and ns.UI.state and ns.UI.state.tab
        if self.active and tab == "owned" then
            self:ApplyOwnedRows(false, tab)
        else
            self:Touch()
        end
    end
    return changed
end

function Manage:ScheduleOwnedStatusRefresh()
    if not self.active then
        return
    end
    local tab = ns.UI and ns.UI.state and ns.UI.state.tab
    if tab ~= "owned" and self.pendingKind ~= "owned" then
        return
    end
    self:RequestOwnedResync(0.5)
end

function Manage:ApplyOwnedRows(wasPending, tab)
    self.lastError = nil
    if wasPending then
        self:Notify(string.format("%d owned auctions.", #self.ownedRows))
    end
    if wasPending or tab == "owned" then
        local clearPin = false
        local pin = self.cancelPin
        if pin then
            local pinnedID = tonumber(pin.auctionID)
            local stillOwned = false
            if pinnedID then
                for _, ownedRow in ipairs(self.ownedRows) do
                    if tonumber(ownedRow.auctionID) == pinnedID then
                        stillOwned = true
                        break
                    end
                end
            end
            if not stillOwned then
                clearPin = true
            end
        end
        -- Owned updates happen autonomously (server pushes and cancel
        -- reconciliation); never jump the cursor back to the first row.
        self:Changed("owned", false)
        if clearPin then
            self.cancelPin = nil
        end
        if tab == "owned" then
            self:ScheduleMarketCheck(2)
        end
    end
    self:Touch()
end

function Manage:ScheduleOwnedRebuild()
    if not self.active then
        return
    end
    local tab = ns.UI and ns.UI.state and ns.UI.state.tab
    if self.pendingKind ~= "owned" and tab ~= "owned" then
        return
    end
    if self.ownedRebuildPending then
        return
    end
    self.ownedRebuildPending = true
    self.ownedRebuildToken = (self.ownedRebuildToken or 0) + 1
    local token = self.ownedRebuildToken
    C_Timer.After(0, function()
        if self.ownedRebuildToken ~= token then
            return
        end
        self.ownedRebuildPending = nil
        if not self.active then
            return
        end
        local currentTab = ns.UI and ns.UI.state and ns.UI.state.tab
        local wasPending = self.pendingKind == "owned"
        if wasPending then
            self:ClearPending()
        end
        if currentTab ~= "owned" then
            self:Touch()
            return
        end
        self:BuildOwnedRows()
        self:ApplyOwnedRows(wasPending, currentTab)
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
        if self.bidPending then
            self.bidPending = nil
            self:Notify("Bid action completed.")
        elseif wasPending then
            self:Notify(string.format("%d active bids.", #self.bidRows))
        end
        if wasPending or self.bidPending or (ns.UI and ns.UI.state and ns.UI.state.tab == "bids") then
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
