local ADDON_NAME, ns = ...
local Manage = {}

ns.Manage = Manage

local QUERY_TIMEOUT = 10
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
            local values = { pcall(getInfo, itemLink or itemID) }
            if values[1] and values[2] then
                return values[2], values[4] or 1, values[3] or itemLink, values[11]
            end
        end
    end

    return itemNameFromLink(itemLink) or ("Item " .. tostring(itemID or "?")), 1, itemLink, nil
end

local kindCache = {}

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

local function idKey(value)
    local number = tonumber(value)
    if number ~= nil then
        return number
    end
    return value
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
        "GET_ITEM_INFO_RECEIVED",
        "UI_ERROR_MESSAGE",
    }) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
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

function Manage:IsQueryPending()
    return self.pendingKind ~= nil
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
    self.active = true
    self.ownedRebuildToken = (self.ownedRebuildToken or 0) + 1
    self.ownedRebuildPending = nil
    self.ownedResyncToken = (self.ownedResyncToken or 0) + 1
    self.optimisticCancelled = self.optimisticCancelled or {}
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
    self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
    if self.cancelJob then
        self.cancelJob.token = (self.cancelJob.token or 0) + 1
        self.cancelJob.pending = {}
        self.cancelJob = nil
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

function Manage:PendingCancelCount(job)
    local count = 0
    for _ in pairs((job and job.pending) or {}) do
        count = count + 1
    end
    return count
end

function Manage:TakePendingCancel(job, key)
    if not job or not job.pending or next(job.pending) == nil then
        return nil
    end
    local chosen
    if key ~= nil and job.pending[key] ~= nil then
        chosen = key
    else
        for _, pendingKey in ipairs(job.pendingOrder or {}) do
            if job.pending[pendingKey] ~= nil then
                chosen = pendingKey
                break
            end
        end
    end
    if chosen == nil then
        return nil
    end
    local row = job.pending[chosen]
    job.pending[chosen] = nil
    return chosen, row
end

function Manage:IsCancelPromptReady(job)
    if self:PendingCancelCount(job) > 0 then
        return false
    end
    local api = rawget(_G, "C_AuctionHouse")
    if api and type(api.IsThrottledMessageSystemReady) == "function" then
        local ok, ready = pcall(api.IsThrottledMessageSystemReady)
        if ok and ready == false then
            return false
        end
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

function Manage:CanContinueCancelJob(job, token, auctionID)
    if not job or self.cancelJob ~= job or not job.awaitingConfirm then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    local row = job.rows and job.rows[job.index]
    if not row then
        return false
    end
    if auctionID ~= nil and idKey(row.auctionID) ~= idKey(auctionID) then
        return false
    end
    if not self:IsCancelPromptReady(job) then
        return false
    end
    return self.active and not scanLocked()
end

function Manage:RefreshCancelPromptIfWaiting(job)
    job = job or self.cancelJob
    if not job or self.cancelJob ~= job or not job.awaitingConfirm then
        return
    end
    local row = job.rows and job.rows[job.index]
    if not row then
        return
    end
    local ui = ns.UI
    if ui and ui.RefreshNextBulkCancelPrompt then
        ui:RefreshNextBulkCancelPrompt(job, row, job.promptToken, not self:IsCancelPromptReady(job))
    end
end

function Manage:NotifyBlockedCancelPrompt(job, token)
    if self.cancelJob ~= job or job.promptToken ~= token or not job.awaitingConfirm then
        return
    end
    if not self:IsCancelPromptReady(job) then
        self:Notify("Waiting for previous cancel; try again in a moment.")
        self:RefreshCancelPromptIfWaiting(job)
    end
end

function Manage:ArmCancelJobTimeout(job)
    if not job or self.cancelJob ~= job then
        return
    end
    if self:PendingCancelCount(job) <= 0 then
        return
    end
    self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
    local token = self.cancelTimerToken
    local delay = job.total > 1 and 10 or 4
    C_Timer.After(delay, function()
        if self.cancelTimerToken ~= token or self.cancelJob ~= job then
            return
        end
        local remaining = self:PendingCancelCount(job)
        if remaining <= 0 then
            return
        end
        job.failed = (job.failed or 0) + remaining
        job.pending = {}
        if job.awaitingConfirm then
            self.lastError = "Cancel status unknown; press y to continue."
            self:Notify(self.lastError, true)
            self:RefreshCancelPromptIfWaiting(job)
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
            self:RefreshCancelPromptIfWaiting(self.cancelJob)
        end
        if self.bidWaitingForSent then
            local row = self.bidWaitingForSent
            self.bidWaitingForSent = nil
            self:ArmBidFallback(row)
        end
        self:Touch()
    elseif kind == "dropped" then
        if self.pendingKind then
            self:ClearPending()
            self.lastError = "Auction house dropped the query; try again."
            self:Notify(self.lastError, true)
        end
        if self.cancelJob then
            local job = self.cancelJob
            local droppedKey = self:TakePendingCancel(job, nil)
            if droppedKey ~= nil then
                job.failed = (job.failed or 0) + 1
                self.lastError = "Auction house dropped a cancel."
                if self:PendingCancelCount(job) > 0 then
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
        if self.cancelJob then
            self:RefreshCancelPromptIfWaiting(self.cancelJob)
        end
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

function Manage:BuildOwnedRows()
    local rows = {}
    local seen = {}
    local optimistic = self.optimisticCancelled
    local ok, count = call("GetNumOwnedAuctions")
    count = ok and tonumber(count) or 0
    for index = 1, count do
        local infoOk, info = call("GetOwnedAuctionInfo", index)
        if infoOk and type(info) == "table" and info.itemKey then
            local auctionKey = idKey(info.auctionID)
            if auctionKey ~= nil then
                seen[auctionKey] = true
            end
            local suppressed = auctionKey ~= nil and optimistic and optimistic[auctionKey] == true
            if not suppressed then
                local name, quality, link, icon = itemDetails(info.itemKey.itemID, info.itemLink)
                local status
                if info.status == 1 then
                    status = "sold"
                elseif info.timeLeftSeconds ~= nil and (tonumber(info.timeLeftSeconds) or 0) <= 0 and not info.bidder then
                    status = "expired"
                elseif info.bidder and info.bidder ~= "" then
                    status = "bid"
                else
                    status = "active"
                end
                rows[#rows + 1] = {
                    view = "owned",
                    auctionID = info.auctionID,
                    index = index,
                    itemKey = info.itemKey,
                    itemID = info.itemKey.itemID,
                    itemLink = link or info.itemLink,
                    name = name,
                    quality = quality or 1,
                    icon = icon,
                    qty = tonumber(info.quantity) or 1,
                    kind = itemKind(info.itemKey),
                    price = tonumber(info.bidAmount) or 0,
                    bidAmount = tonumber(info.bidAmount) or 0,
                    buyout = tonumber(info.buyoutAmount) or 0,
                    time = timeText(info),
                    timeValue = tonumber(info.timeLeftSeconds) or tonumber(info.timeLeft) or 0,
                    status = status,
                    bidder = info.bidder,
                }
            end
        end
    end
    if optimistic then
        for auctionKey in pairs(optimistic) do
            if not seen[auctionKey] then
                optimistic[auctionKey] = nil
            end
        end
    end
    self.ownedRows = rows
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
    for _, info in ipairs(self:GetAllBids()) do
        if type(info) == "table" and info.itemKey then
            local name, quality, link, icon = itemDetails(info.itemKey.itemID, info.itemLink)
            local qty = quantityForAuction(info.auctionID)
            local bidder = info.bidder
            local playerName = UnitName and UnitName("player") or nil
            local winning = bidder ~= nil
                and ((guid ~= nil and bidder == guid) or (playerName ~= nil and bidder == playerName))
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
    local rows = self.ownedRows or {}
    local filtered = {}
    local changed = false
    for _, row in ipairs(rows) do
        if idKey(row.auctionID) == key then
            changed = true
        else
            filtered[#filtered + 1] = row
        end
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
    local job = self.cancelJob
    if job then
        job.token = (job.token or 0) + 1
        job.pending = {}
        job.awaitingConfirm = false
    end
    self.cancelJob = nil
    self.cancelPending = nil
    self.cancelWaitingForSent = nil
    self.cancelPin = nil
    self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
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
    local job = self.cancelJob
    if job then
        job.token = (job.token or 0) + 1
        job.pending = {}
        job.awaitingConfirm = false
    end
    self.cancelJob = nil
    self.cancelPending = nil
    self.cancelWaitingForSent = nil
    self.cancelPin = nil
    self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
    if message then
        self:Notify(message, isError)
    end
    if self.active then
        self:RequestOwnedResync(0)
    end
    self:Touch()
    return job ~= nil
end

function Manage:NextCancelJobRow(job)
    while (job.index or 1) <= job.total do
        local row = job.rows[job.index]
        if
            row
            and row.view == "owned"
            and row.auctionID ~= nil
            and row.status ~= "sold"
            and row.status ~= "expired"
            and self:EnsureCancelInfo(row)
        then
            return row
        end
        job.skipped = (job.skipped or 0) + 1
        job.index = (job.index or 1) + 1
    end
    return nil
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
        if self:PendingCancelCount(job) > 0 then
            self:ArmCancelJobTimeout(job)
            self:Touch()
        else
            self:FinishCancelJob()
        end
        return false
    end
    local ui = ns.UI
    if
        not ui
        or not ui.IsShown
        or not ui:IsShown()
        or not ui.state
        or ui.state.tab ~= "owned"
        or not ui.ShowNextBulkCancelPrompt
    then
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
    job.awaitingConfirm = true
    job.promptToken = (job.promptToken or 0) + 1
    local token = job.promptToken
    local rowID = row.auctionID
    C_Timer.After(0, function()
        if self.cancelJob ~= job or job.promptToken ~= token or not job.awaitingConfirm then
            return
        end
        if not self.active or scanLocked() then
            job.awaitingConfirm = false
            self:AbortCancelJob(
                string.format(
                    "Bulk cancel stopped after %d of %d; refreshing owned auctions.",
                    job.completed or 0,
                    job.total
                ),
                true
            )
            return
        end
        if not (ui:IsShown() and ui.state and ui.state.tab == "owned") then
            job.awaitingConfirm = false
            self:AbortCancelJob(
                string.format(
                    "Bulk cancel stopped after %d of %d; refreshing owned auctions.",
                    job.completed or 0,
                    job.total
                ),
                true
            )
            return
        end
        local currentRow = job.rows and job.rows[job.index]
        if not currentRow or idKey(currentRow.auctionID) ~= idKey(rowID) then
            return
        end
        local ready = self:IsCancelPromptReady(job)
        local shown = ui:ShowNextBulkCancelPrompt(job, currentRow, token, not ready)
        if not shown then
            job.awaitingConfirm = false
            self:AbortCancelJob(
                string.format(
                    "Bulk cancel stopped after %d of %d; refreshing owned auctions.",
                    job.completed or 0,
                    job.total
                ),
                true
            )
        end
    end)
    return true
end

function Manage:SendCurrentCancelJobRow(job)
    if not job or self.cancelJob ~= job then
        return false
    end
    local row = self:NextCancelJobRow(job)
    if not row then
        job.awaitingConfirm = false
        if self:PendingCancelCount(job) > 0 then
            self:ArmCancelJobTimeout(job)
            self:Touch()
        else
            self:FinishCancelJob()
        end
        return false
    end
    local sent, err = call("CancelAuction", row.auctionID)
    if not sent then
        job.failed = (job.failed or 0) + 1
        self.lastError = "Cancel failed: " .. tostring(err)
        job.index = (job.index or 1) + 1
        if job.total == 1 then
            self.cancelJob = nil
            self.cancelPending = nil
            self.cancelWaitingForSent = nil
            self.cancelPin = nil
            self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
            self:Notify(self.lastError, true)
            self:Touch()
            return false
        end
        self:Notify(self.lastError, true)
        if job.index <= job.total then
            self:PromptNextCancelJob(job)
        elseif self:PendingCancelCount(job) > 0 then
            self:ArmCancelJobTimeout(job)
            self:Touch()
        else
            self:FinishCancelJob()
        end
        return false
    end
    local key = idKey(row.auctionID)
    if job.pending[key] == nil then
        job.pending[key] = row
        job.pendingOrder[#job.pendingOrder + 1] = key
        job.sentCount = (job.sentCount or 0) + 1
    end
    job.index = (job.index or 1) + 1
    job.awaitingConfirm = false
    self.cancelPending = key
    self.lastError = nil
    if job.total > 1 then
        self:Notify(string.format("Cancelling %d of %d...", job.index - 1, job.total))
    else
        self:Notify("Cancelling auction...")
    end
    if job.index <= job.total then
        -- Prompt for the next listing immediately; do not wait for the server
        -- confirmation event to drive the UI forward.
        self:PromptNextCancelJob(job)
    end
    self:ArmCancelJobTimeout(job)
    self:Touch()
    return true
end

function Manage:ContinueCancelJob(job, token, auctionID)
    job = job or self.cancelJob
    if not job or self.cancelJob ~= job or not job.awaitingConfirm then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    local row = job.rows and job.rows[job.index]
    if not row then
        return false
    end
    if auctionID ~= nil and idKey(row.auctionID) ~= idKey(auctionID) then
        return false
    end
    if not self:IsCancelPromptReady(job) then
        self:Notify("Waiting for previous cancel; try again in a moment.")
        self:RefreshCancelPromptIfWaiting(job)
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
    local tab = ns.UI and ns.UI.state and ns.UI.state.tab
    if tab ~= "owned" then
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
    job.awaitingConfirm = false
    job.promptToken = (job.promptToken or 0) + 1
    return self:SendCurrentCancelJobRow(job)
end

function Manage:StopCancelJob(job, token)
    job = job or self.cancelJob
    if not job or self.cancelJob ~= job then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    job.promptToken = (job.promptToken or 0) + 1
    local unsent = 0
    for index = job.index or 1, job.total or 0 do
        if job.rows[index] then
            unsent = unsent + 1
        end
    end
    job.skipped = (job.skipped or 0) + unsent
    job.index = (job.total or 0) + 1
    job.awaitingConfirm = false
    if self:PendingCancelCount(job) > 0 then
        self:Notify(
            string.format("Stopped sending; waiting for %d in-flight cancel(s)...", self:PendingCancelCount(job))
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
    local job = {
        rows = queue,
        total = #queue,
        index = 1,
        completed = 0,
        failed = 0,
        skipped = skipped,
        pending = {},
        pendingOrder = {},
        sentCount = 0,
        awaitingConfirm = false,
        promptToken = 0,
        token = 0,
    }
    self.cancelJob = job
    self.lastError = nil
    return self:SendCurrentCancelJobRow(job)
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
    if not self.active or self.pendingKind then
        return
    end
    local tab = ns.UI and ns.UI.state and ns.UI.state.tab
    if tab ~= "owned" and tab ~= "bids" then
        return
    end
    self.refreshToken = (self.refreshToken or 0) + 1
    local token = self.refreshToken
    C_Timer.After(0.5, function()
        if self.refreshToken ~= token or not self.active or self.pendingKind then
            return
        end
        if tab == "owned" then
            self:RefreshOwned()
        elseif tab == "bids" then
            self:RefreshBids()
        end
    end)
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
            local confirmedKey, confirmedRow = self:TakePendingCancel(job, key)
            if confirmedKey ~= nil then
                self.cancelTimerToken = (self.cancelTimerToken or 0) + 1
                job.completed = (job.completed or 0) + 1
                local optimisticID = (confirmedRow and confirmedRow.auctionID) or confirmedKey
                if self.active then
                    self:MarkOptimisticallyCancelled(optimisticID)
                    self:RemoveOwnedRowLocally(optimisticID)
                end
                local pendingCount = self:PendingCancelCount(job)
                if pendingCount == 0 and not job.awaitingConfirm and job.index > job.total then
                    if job.total == 1 then
                        self:Notify("Auction cancelled.")
                    end
                    self:FinishCancelJob()
                else
                    if job.total > 1 then
                        self:Notify(string.format("Cancelled %d of %d...", job.completed, job.total))
                    end
                    if job.awaitingConfirm then
                        self:RefreshCancelPromptIfWaiting(job)
                    elseif job.index <= job.total then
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
            local failedKey = self:TakePendingCancel(job, nil)
            if failedKey ~= nil then
                job.failed = (job.failed or 0) + 1
            end
            self.lastError = message
            self:Notify(message, true)
            if job.awaitingConfirm then
                self:RefreshCancelPromptIfWaiting(job)
                self:Touch()
                return
            end
            if self:PendingCancelCount(job) > 0 then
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
            self:PendingCancelCount(self.cancelJob),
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
