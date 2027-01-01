local ADDON_NAME, ns = ...
local Auction = {}

ns.Auction = Auction

local QUERY_TIMEOUT = 10
local DETAIL_REFRESH_DELAY = 0.5
local ITEM_BUYOUT_FALLBACK = 1.5
local ITEM_BUYOUT_REFRESH_RETRIES = 4
local SAME_QUERY_REFRESH_WINDOW = 2
local CACHE_LIMIT = 500

local call = ns.Compat.CallAuction
local scanLocked = ns.Compat.ScanLocked
local safeText = ns.Compat.SafeText
local nowSeconds = ns.Compat.Now
local trim = ns.Compat.Trim

local function sameValue(left, right)
    if type(left) ~= type(right) then
        return false
    end
    if type(left) ~= "table" then
        return left == right
    end
    for key, value in pairs(left) do
        if not sameValue(value, right[key]) then
            return false
        end
    end
    for key in pairs(right) do
        if left[key] == nil then
            return false
        end
    end
    return true
end

local function itemKeyString(itemKey)
    if type(itemKey) ~= "table" then
        return ""
    end
    return tostring(itemKey.itemID or 0)
        .. ":"
        .. tostring(itemKey.itemLevel or 0)
        .. ":"
        .. tostring(itemKey.itemSuffix or 0)
        .. ":"
        .. tostring(itemKey.battlePetSpeciesID or 0)
end

local enumSort = ns.Compat.AuctionSort

local formatSeconds = ns.Compat.FormatSeconds
local formatTime = ns.Compat.FormatAuctionTime

function Auction:Init()
    if self.frame then
        return
    end

    self.active = false
    self.mode = "browse"
    self.queryText = ""
    self.hasQueried = false
    self.rowsRevision = self.rowsRevision or 0
    self.itemMetaRevision = self.itemMetaRevision or 0
    self.rows = {}
    self:MarkRowsChanged()
    self.browseSnapshot = {}
    self.detail = nil
    self.pending = nil
    self.pendingToken = nil
    self.pendingDetailReason = nil
    self.detailRefreshSeq = 0
    self.lastError = nil
    self.quote = nil
    self.purchase = nil
    self.quoteGuard = nil
    self.itemBuyout = nil
    self.lastItemBuyoutPlan = nil
    self.suppressHistory = false
    self.actionPending = false
    self.actionAuctionID = nil
    self.actionKind = nil
    self.actionAwaitingConfirm = false
    self.actionWaitingForSent = nil
    self.maxQuantity = nil
    self.itemMeta = {}
    self.keyInfo = {}
    self.keyWaiters = {}
    self.sortField = "price"
    self.sortAsc = true
    self.throttleDownFor = 0
    self.throttleStuck = false
    self.browseRequests = {}
    self.pendingBrowseToken = nil
    self.timeoutWaitingForSent = nil
    self.favoritesQuery = false
    self.exactSearch = false
    self.queryRaw = ""
    self.category = nil
    self.filters = ns.Filters and ns.Filters.Default() or nil
    self.favoriteCache = {}
    self.rowKeyCache = {}
    self.cacheSizes = {
        itemMeta = 0,
        keyInfo = 0,
        rowKeyCache = 0,
        favoriteCache = 0,
    }
    self.browseResultCount = 0
    self.browseNeedsInfoRebuild = false
    self.diagnostics = {
        buildRowsCalls = 0,
        browseUpdates = 0,
        browseBuildsDuringScan = 0,
        ignoredBrowseEvents = 0,
        maxBrowseRows = 0,
    }

    if ns.Throttle then
        ns.Throttle:Init()
        ns.Throttle:Register("auction", function(kind)
            self:OnThrottleEvent(kind)
        end)
    end

    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event, ...)
        self:OnEvent(event, ...)
    end)

    local events = {
        "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
        "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
        "AUCTION_HOUSE_BROWSE_FAILURE",
        "COMMODITY_SEARCH_RESULTS_UPDATED",
        "COMMODITY_SEARCH_RESULTS_ADDED",
        "ITEM_SEARCH_RESULTS_UPDATED",
        "ITEM_SEARCH_RESULTS_ADDED",
        "COMMODITY_PRICE_UPDATED",
        "COMMODITY_PRICE_UNAVAILABLE",
        "COMMODITY_PURCHASE_SUCCEEDED",
        "COMMODITY_PURCHASE_FAILED",
        "ITEM_KEY_ITEM_INFO_RECEIVED",
        "GET_ITEM_INFO_RECEIVED",
        "ITEM_DATA_LOAD_RESULT",
        "BIDS_UPDATED",
        "AUCTION_HOUSE_PURCHASE_COMPLETED",
        "AUCTION_HOUSE_SHOW_ERROR",
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        "AUCTION_CANCELED",
        "UI_ERROR_MESSAGE",
        "CHAT_MSG_SYSTEM",
        "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT",
        "AUCTION_HOUSE_NEW_BID_RECEIVED",
        "ADDON_ACTION_BLOCKED",
        "ADDON_ACTION_FORBIDDEN",
    }

    for _, event in ipairs(events) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
end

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

function Auction:PutCache(name, key, value)
    local cache = self[name]
    if type(cache) ~= "table" then
        cache = {}
        self[name] = cache
    end
    self.cacheSizes = self.cacheSizes or {}
    local size = self.cacheSizes[name] or 0
    if cache[key] == nil then
        if size >= CACHE_LIMIT then
            cache = {}
            self[name] = cache
            size = 0
        end
        size = size + 1
        self.cacheSizes[name] = size
    end
    cache[key] = value
    if name == "itemMeta" then
        self.itemMetaRevision = (tonumber(self.itemMetaRevision) or 0) + 1
    end
end

function Auction:RemoveCache(name, key)
    local cache = self[name]
    if type(cache) ~= "table" or cache[key] == nil then
        return
    end
    cache[key] = nil
    self.cacheSizes = self.cacheSizes or {}
    self.cacheSizes[name] = math.max(0, (self.cacheSizes[name] or 1) - 1)
    if name == "favoriteCache" then
        self.favoriteRevision = (self.favoriteRevision or 0) + 1
    elseif name == "itemMeta" then
        self.itemMetaRevision = (tonumber(self.itemMetaRevision) or 0) + 1
    end
end

function Auction:ClearCache(name)
    self[name] = {}
    self.cacheSizes = self.cacheSizes or {}
    self.cacheSizes[name] = 0
    if name == "favoriteCache" then
        self.favoriteRevision = (self.favoriteRevision or 0) + 1
    elseif name == "itemMeta" then
        self.itemMetaRevision = (tonumber(self.itemMetaRevision) or 0) + 1
        self.failedItemMeta = {}
        self.pendingItemMetaLoads = {}
    end
end

function Auction:ResetBrowseRequests()
    self.browseRequests = {}
    self.pendingBrowseToken = nil
    self.lastBrowseQuery = nil
    self.lastBrowseQueryAt = nil
end

function Auction:NoteIgnoredBrowseEvent()
    self.diagnostics = self.diagnostics or {}
    self.diagnostics.ignoredBrowseEvents = (self.diagnostics.ignoredBrowseEvents or 0) + 1
end

function Auction:ScheduleItemMetaLoadRetry()
    if self.itemMetaLoadRetryScheduled then
        return
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) ~= "table" or type(timer.After) ~= "function" then
        return
    end
    self.itemMetaLoadRetryScheduled = true
    timer.After(0.5, function()
        self:FlushItemMetaLoadRetries()
    end)
end

function Auction:RequestItemMetaLoad(itemID)
    itemID = tonumber(itemID)
    if not itemID then
        return
    end
    if self.failedItemMeta and self.failedItemMeta[itemID] then
        return
    end
    local cItem = rawget(_G, "C_Item")
    if not cItem or type(cItem.RequestLoadItemDataByID) ~= "function" then
        return
    end
    local pending = self.pendingItemMetaLoads
    if not pending then
        pending = {}
        self.pendingItemMetaLoads = pending
    end
    if pending[itemID] == nil then
        pending[itemID] = 0
    end
    local ok = pcall(cItem.RequestLoadItemDataByID, itemID)
    if ok then
        pending[itemID] = (tonumber(pending[itemID]) or 0) + 1
        self:ScheduleItemMetaLoadRetry()
    else
        pending[itemID] = nil
    end
end

function Auction:FlushItemMetaLoadRetries()
    self.itemMetaLoadRetryScheduled = false
    local pending = self.pendingItemMetaLoads
    if not pending or next(pending) == nil then
        self.pendingItemMetaLoads = {}
        return
    end
    local UI = ns.UI
    if
        not self.active
        or not UI
        or type(UI.IsShown) ~= "function"
        or not UI:IsShown()
        or (UI.state and UI.state.demo)
    then
        self.pendingItemMetaLoads = {}
        return
    end
    local cItem = rawget(_G, "C_Item")
    if not cItem or type(cItem.RequestLoadItemDataByID) ~= "function" then
        self.pendingItemMetaLoads = {}
        return
    end
    local MAX_ATTEMPTS = 15
    local failed = {}
    for itemID, attempts in pairs(pending) do
        attempts = tonumber(attempts) or 0
        if attempts >= MAX_ATTEMPTS then
            failed[#failed + 1] = itemID
            self.failedItemMeta = self.failedItemMeta or {}
            self.failedItemMeta[itemID] = true
        else
            pcall(cItem.RequestLoadItemDataByID, itemID)
            pending[itemID] = attempts + 1
        end
    end
    for _, itemID in ipairs(failed) do
        pending[itemID] = nil
    end
    if next(pending) ~= nil then
        self:ScheduleItemMetaLoadRetry()
    end
end

function Auction:GetItemMeta(itemID)
    if type(itemID) ~= "number" then
        return nil
    end
    local cached = self.itemMeta[itemID]
    if cached ~= nil then
        if cached == false then
            return nil
        end
        return cached
    end

    local cItem = rawget(_G, "C_Item")
    local getInfo = cItem and cItem.GetItemInfo or rawget(_G, "GetItemInfo")
    if type(getInfo) ~= "function" then
        return nil
    end

    local ok, name, link, quality, itemLevel, _minLevel, itemType, itemSubType, _maxStack, equipLoc, icon,
        sellPrice, classID, subclassID = pcall(getInfo, itemID)
    if not ok or not name then
        self:RequestItemMetaLoad(itemID)
        self:PutCache("itemMeta", itemID, false)
        return nil
    end

    local meta = {
        name = name,
        link = link,
        quality = quality or 1,
        itemLevel = itemLevel or 0,
        itemType = itemType,
        itemSubType = itemSubType,
        equipLoc = equipLoc,
        classID = tonumber(classID),
        subclassID = tonumber(subclassID),
        icon = icon,
        vendorPrice = tonumber(sellPrice) or 0,
    }
    self:PutCache("itemMeta", itemID, meta)
    return meta
end

function Auction:ItemDetails(itemID, itemLink)
    local meta = self:GetItemMeta(itemID)
    if meta then
        return meta.name, meta.quality, meta.link or itemLink, meta.icon
    end
    local getInfo = _G.C_Item and _G.C_Item.GetItemInfo or _G.GetItemInfo
    if type(getInfo) == "function" then
        local ok, name, link, quality, _itemLevel, _minLevel, _itemType, _itemSubType, _maxStack, _equipLoc,
            icon = pcall(getInfo, itemLink or itemID)
        if ok and name then
            return name, quality or 1, link or itemLink, icon
        end
    end
    local name = type(itemLink) == "string" and itemLink:match("%[(.-)%]") or nil
    return name or ("Item " .. tostring(itemID or "?")), 1, itemLink, nil
end

function Auction:ResolveKeyInfo(key, info)
    local waiter = self.keyWaiters[key]
    if not waiter then
        return
    end
    self.keyWaiters[key] = nil
    if info then
        self:PutCache("keyInfo", key, info)
    end
    for _, callback in ipairs(waiter.callbacks) do
        pcall(callback, info)
    end
end

function Auction:TryKeyInfo(key)
    local waiter = self.keyWaiters[key]
    if not waiter then
        return
    end
    local ok, info = call("GetItemKeyInfo", waiter.itemKey)
    if ok and info then
        self:ResolveKeyInfo(key, info)
    end
end

function Auction:GetKeyInfo(itemKey, callback)
    if type(itemKey) ~= "table" then
        callback(nil)
        return
    end
    local key = itemKeyString(itemKey)
    local cached = self.keyInfo[key]
    if cached then
        callback(cached)
        return
    end
    if self.keyWaiters[key] then
        self.keyWaiters[key].callbacks[#self.keyWaiters[key].callbacks + 1] = callback
        return
    end
    self.keyWaiters[key] = {
        itemKey = itemKey,
        callbacks = { callback },
    }
    self:TryKeyInfo(key)
    if self.keyWaiters[key] then
        C_Timer.After(3, function()
            if self.keyWaiters[key] then
                self:ResolveKeyInfo(key, nil)
            end
        end)
    end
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

function Auction:GetBrowseSorts()
    local price = enumSort("Price", 0)
    local name = enumSort("Name", 1)
    if self.sortField == "price" then
        return { { sortOrder = price, reverseSort = not self.sortAsc } }
    elseif self.sortField == "name" then
        return { { sortOrder = name, reverseSort = not self.sortAsc } }
    end
    return {
        { sortOrder = name, reverseSort = false },
        { sortOrder = price, reverseSort = true },
    }
end

function Auction:GetDetailQuery()
    local price = enumSort("Price", 0)
    local name = enumSort("Name", 1)
    if self.detail and self.detail.isCommodity then
        local sortOrder = self.sortField == "name" and name or price
        return { sortOrder = sortOrder, reverseSort = not self.sortAsc }, false
    end
    local sortOrder = self.sortField == "name" and name or enumSort("Buyout", 4)
    return { { sortOrder = sortOrder, reverseSort = not self.sortAsc } }, true
end

function Auction:SetSort(field, asc)
    self.sortField = field or "name"
    self.sortAsc = asc ~= false
    if self.mode == "detail" and self.detail then
        self:SendDetailSearch()
    elseif self.favoritesQuery then
        self:SendFavoritesSearch()
    elseif self.hasQueried then
        self:SendBrowseSearch()
    else
        self:Notify("Sort: " .. self.sortField .. " " .. (self.sortAsc and "asc" or "desc"))
    end
end

function Auction:GetSortLabel()
    if
        self.sortLabelField == self.sortField
        and self.sortLabelAsc == self.sortAsc
        and self.sortLabelText
    then
        return self.sortLabelText
    end
    self.sortLabelField = self.sortField
    self.sortLabelAsc = self.sortAsc
    self.sortLabelText = self.sortField .. " " .. (self.sortAsc and "asc" or "desc")
    return self.sortLabelText
end

function Auction:GetQueryText()
    if self.queryRaw and self.queryRaw ~= "" then
        return self.queryRaw
    end
    return self.queryText or ""
end

function Auction:GetQueryLabel()
    local category = self.category
    local detail = self.mode == "detail" and self.detail or nil
    local detailName = detail and (detail.name or "item") or nil
    local cached = self.queryLabelCache
    if
        cached
        and cached.favorites == self.favoritesQuery
        and cached.category == category
        and cached.exact == self.exactSearch
        and cached.queryText == self.queryText
        and cached.queryRaw == self.queryRaw
        and cached.detail == detail
        and cached.detailName == detailName
    then
        return cached.value
    end
    local label
    if self.favoritesQuery then
        label = "favorites"
    else
        local categoryLabel = category and category.label or nil
        local textLabel
        if self.exactSearch then
            textLabel = '"' .. tostring(self.queryText or "") .. '"'
        elseif self.queryText and self.queryText ~= "" then
            textLabel = "/" .. self.queryText
        elseif self.queryRaw and self.queryRaw ~= "" then
            textLabel = self.queryRaw
        end
        if categoryLabel and textLabel then
            label = categoryLabel .. " " .. textLabel
        elseif categoryLabel then
            label = categoryLabel
        else
            label = textLabel
        end
    end
    local value
    if detail then
        if label then
            value = label .. " > " .. detailName
        else
            value = detailName
        end
    else
        value = label or "no search"
    end
    self.queryLabelCache = {
        favorites = self.favoritesQuery,
        category = category,
        exact = self.exactSearch,
        queryText = self.queryText,
        queryRaw = self.queryRaw,
        detail = detail,
        detailName = detailName,
        value = value,
    }
    return value
end

function Auction:GetFilterSummary()
    if self.filterSummaryFilters == self.filters and self.filterSummaryReady then
        return self.filterSummaryValue
    end
    local summary = ns.Filters and ns.Filters.Summary(self.filters) or nil
    self.filterSummaryFilters = self.filters
    self.filterSummaryValue = summary
    self.filterSummaryReady = true
    return summary
end

function Auction:GetFilters()
    if not ns.Filters then
        return nil
    end
    return ns.Filters.Copy(self.filters)
end

function Auction:SetFilters(filters)
    if scanLocked() then
        return false, "locked"
    end
    self:Init()
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false, "inactive"
    end
    if not ns.Filters then
        self:Notify("Auction filters are unavailable.", true)
        return false, "unavailable"
    end
    if type(filters) ~= "table" then
        self:Notify("Invalid filters.", true)
        return false, "invalid"
    end
    local ok, err = ns.Filters.Validate(filters)
    if not ok then
        self:Notify(err or "Invalid filters.", true)
        return false, err
    end
    self.filters = ns.Filters.Copy(filters)
    self.favoritesQuery = false
    self.hasQueried = true
    self.mode = "browse"
    self.detail = nil
    self.rows = {}
    self:MarkRowsChanged()
    self.browseSnapshot = {}
    self.browseResultCount = 0
    self.browseNeedsInfoRebuild = false
    self.lastError = nil
    self.maxQuantity = nil
    self:ResetBrowseRequests()
    self:ClearPending()
    self:Changed(true)
    self:SendBrowseSearch()
    return true
end

function Auction:ClearFilters()
    if not ns.Filters then
        return false, "unavailable"
    end
    return self:SetFilters(ns.Filters.Default())
end

function Auction:GetResultLabel()
    local rowCount = #self.rows
    local cached = self.resultLabelCache
    if
        cached
        and cached.rows == rowCount
        and cached.pending == self.pending
        and cached.mode == self.mode
        and cached.detail == self.detail
        and cached.maxQuantity == self.maxQuantity
    then
        return cached.value
    end
    local text = string.format("%d rows", rowCount)
    if self.pending then
        text = text .. "  loading"
    end
    if self.mode == "detail" and self.detail and self.detail.isCommodity and self.maxQuantity then
        text = text .. "  avail " .. tostring(self.maxQuantity)
    end
    self.resultLabelCache = {
        rows = rowCount,
        pending = self.pending,
        mode = self.mode,
        detail = self.detail,
        maxQuantity = self.maxQuantity,
        value = text,
    }
    return text
end

function Auction:GetStatusLines()
    local detail = "none"
    if self.detail then
        detail = tostring(self.detail.name or "?") .. " " .. (self.detail.isCommodity and "commodity" or "item")
    end
    local quote = "none"
    if self.quote then
        quote = string.format(
            "%s x %s = %s",
            tostring(self.quote.quantity),
            tostring(self.quote.unitPrice),
            tostring(self.quote.totalPrice)
        )
    end
    local lines = {
        "active=" .. tostring(self.active),
        "mode=" .. tostring(self.mode),
        "query=" .. tostring(self.queryText or ""),
        "category=" .. tostring(self.category and self.category.label or "none"),
        "filters=" .. tostring(self:GetFilterSummary() or "default"),
        "rows=" .. tostring(#self.rows),
        "pending=" .. tostring(self.pending or "none"),
        "throttle=" .. tostring(self:GetThrottleState()),
        "throttleState=" .. (ns.Throttle and ns.Throttle:GetState().state or "?"),
        "throttleQueued=" .. tostring(ns.Throttle and ns.Throttle:GetState().queueDepth or 0),
        "throttleDownFor=" .. string.format("%.0f", self.throttleDownFor or 0),
        "throttleStuck=" .. tostring(self.throttleStuck and true or false),
        "sort=" .. self:GetSortLabel(),
        "detail=" .. detail,
        "quote=" .. quote,
        "purchase=" .. (self.purchase and "pending" or "none"),
        "lastError=" .. tostring(self.lastError or "none"),
    }
    if self.lastItemBuyoutPlan then
        lines[#lines + 1] = "bulkPlan=" .. tostring(self.lastItemBuyoutPlan)
    end
    return lines
end

function Auction:OnShow()
    self:Init()
    self:AbortOwnCancel(nil)
    self.active = true
    self:ClearPending()
    self:CancelDetailRefresh()
    self:ResetBrowseRequests()
    self:ResetThrottleTracking()
    self:GetThrottleState()
    self:CancelCommodityPurchase(true)
    self:CancelItemBuyout(true)
    self.lastItemBuyoutPlan = nil
    self.mode = "browse"
    self.queryText = ""
    self.hasQueried = false
    self.rows = {}
    self:MarkRowsChanged()
    self.browseSnapshot = {}
    self.detail = nil
    self.lastError = nil
    self.maxQuantity = nil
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
    self.favoritesQuery = false
    self.exactSearch = false
    self.queryRaw = ""
    self.category = nil
    self.filters = ns.Filters and ns.Filters.Default() or nil
    self:ClearCache("favoriteCache")
    self.browseRowsByItemID = nil
    self.browseResultCount = 0
    self.browseNeedsInfoRebuild = false
    self:Changed(true)
end

function Auction:OnClose()
    self:AbortOwnCancel(nil)
    self:CancelCommodityPurchase(true)
    self:CancelItemBuyout(true)
    self:ClearPending()
    self:CancelDetailRefresh()
    self:ResetThrottleTracking()
    self.active = false
    self.rows = {}
    self:MarkRowsChanged()
    self.browseSnapshot = {}
    self.detail = nil
    self.mode = "browse"
    self.quote = nil
    self.purchase = nil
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
    self.keyWaiters = {}
    self.favoritesQuery = false
    self.exactSearch = false
    self.browseQueued = nil
    self.browseQueuedForce = nil
    self.queryRaw = ""
    self.category = nil
    self.filters = ns.Filters and ns.Filters.Default() or nil
    self.browseRowsByItemID = nil
    self.browseResultCount = 0
    self.browseNeedsInfoRebuild = false
    self:ResetBrowseRequests()
    self:ClearCache("itemMeta")
    self:ClearCache("keyInfo")
    self:ClearCache("rowKeyCache")
    self:ClearCache("favoriteCache")
end

function Auction:ParseSearchInput(text)
    local raw = trim(text):gsub("^/", "")
    if raw == "" then
        return { raw = "", text = "", exact = false }
    end
    local first = raw:sub(1, 1)
    if first == '"' or first == "'" then
        if #raw < 2 or raw:sub(-1) ~= first then
            return nil, "Close the exact search with a matching quote."
        end
        local inner = trim(raw:sub(2, -2))
        if inner == "" then
            return nil, "Enter an item name, ID, or link inside quotes."
        end
        local lower = inner:lower()
        local itemID = tonumber(inner:match("^%d+$"))
            or tonumber(lower:match("^item:(%d+)$"))
            or tonumber(inner:match("[Hh]item:(%d+)"))
        return {
            raw = raw,
            text = inner,
            exact = true,
            itemID = itemID,
        }
    end
    return { raw = raw, text = raw, exact = false }
end

function Auction:Search(text, force)
    if scanLocked() then
        return
    end
    self:Init()
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return
    end
    self:CancelDetailRefresh()
    self:AbortItemBuyout("the search changed", true)
    local qualifier, qualifierErr
    if ns.Categories then
        qualifier, qualifierErr = ns.Categories.ParseInput(text)
        if qualifierErr then
            self:Notify(qualifierErr, true)
            return
        end
    end

    local preserveText = qualifier ~= nil and qualifier.remainder == ""
    local parsed, parseErr
    if not preserveText then
        local searchText = qualifier and qualifier.remainder or text
        parsed, parseErr = self:ParseSearchInput(searchText)
        if not parsed then
            self:Notify(parseErr or "Invalid search.", true)
            return
        end
    end

    local nextCategory = self.category
    if qualifier then
        if qualifier.action == "clear" then
            nextCategory = nil
        else
            nextCategory = qualifier.category
        end
    end

    local madeKey
    if parsed and parsed.exact and parsed.itemID then
        local madeOk, key = call("MakeItemKey", parsed.itemID, 0, 0, 0)
        if not madeOk or type(key) ~= "table" then
            self:Notify("Enter a valid item ID or item link.", true)
            return
        end
        madeKey = key
    end

    local previousRows
    if self.mode == "browse" then
        previousRows = self.rows
    else
        previousRows = self.browseSnapshot or {}
    end

    local prospectiveText = parsed and parsed.text or self.queryText
    local prospectiveExact = parsed and parsed.exact
    if prospectiveExact == nil then
        prospectiveExact = self.exactSearch
    end
    local exactItemSearch = parsed and parsed.exact and parsed.itemID ~= nil
    if
        not force
        and not exactItemSearch
        and self.mode == "browse"
        and self.hasQueried
        and not self.favoritesQuery
        and self.lastBrowseQuery
        and (self.pending == nil or self.pending == "browse")
    then
        local query = self:BuildBrowseQuery(prospectiveText, prospectiveExact, nextCategory)
        if sameValue(query, self.lastBrowseQuery) then
            local pendingBrowse = self.pending == "browse"
            local age = nowSeconds() - (self.lastBrowseQueryAt or 0)
            if pendingBrowse or (self.lastError == nil and age >= 0 and age <= SAME_QUERY_REFRESH_WINDOW) then
                self.browseQueued = nil
                self.browseQueuedForce = nil
                return
            end
        end
    end

    if self.pending == "browse" then
        if parsed then
            self.queryText = parsed.text
            self.queryRaw = parsed.raw
            self.exactSearch = parsed.exact
        end
        self.category = nextCategory
        self.hasQueried = true
        self.favoritesQuery = false
        self.mode = "browse"
        self.detail = nil
        self.browseQueued = text
        self.browseQueuedForce = force and true or nil
        self.diagnostics = self.diagnostics or {}
        self.diagnostics.queuedSearches = (self.diagnostics.queuedSearches or 0) + 1
        self:Notify("Search queued...")
        return
    end
    self.browseQueued = nil
    self.browseQueuedForce = nil

    if parsed then
        self.queryText = parsed.text
        self.queryRaw = parsed.raw
        self.exactSearch = parsed.exact
    end
    self.category = nextCategory
    self.hasQueried = true
    self.favoritesQuery = false
    self.mode = "browse"
    self.detail = nil
    self.rows = {}
    self:MarkRowsChanged()
    self.browseSnapshot = {}
    self.browseResultCount = 0
    self.browseNeedsInfoRebuild = false
    self.lastError = nil
    self.maxQuantity = nil

    if parsed and parsed.exact and parsed.itemID then
        self.rows = previousRows or {}
        self:MarkRowsChanged()
        local meta = self:GetItemMeta(parsed.itemID)
        self:OpenItem({
            view = "browse",
            itemKey = madeKey,
            itemID = parsed.itemID,
            name = (meta and meta.name) or ("Item " .. tostring(parsed.itemID)),
            itemLink = meta and meta.link,
            kind = meta and meta.kind,
        })
        return
    end

    self:ResetBrowseRequests()
    self:ClearPending()
    self:Changed(true)
    self:SendBrowseSearch()
end

function Auction:BuildBrowseQuery(searchText, exactSearch, category)
    local filters = {}
    local minLevel, maxLevel
    if ns.Filters then
        filters = ns.Filters.BuildFilterList(self.filters, exactSearch)
        minLevel, maxLevel = ns.Filters.LevelFields(self.filters)
    end
    local itemClassFilters = {}
    if category and ns.Categories then
        if ns.Categories.ToFilters then
            itemClassFilters = ns.Categories.ToFilters(category)
        else
            local classFilter = ns.Categories.ToFilter(category)
            if classFilter then
                itemClassFilters[1] = classFilter
            end
        end
    end
    return {
        searchString = searchText or "",
        minLevel = minLevel,
        maxLevel = maxLevel,
        sorts = self:GetBrowseSorts(),
        filters = filters,
        itemClassFilters = itemClassFilters,
    }
end

function Auction:SendBrowseSearch()
    if scanLocked() then
        return false
    end
    local ok, err = self:CanQuery()
    if not ok then
        self:Notify(err, true)
        return
    end

    local query = self:BuildBrowseQuery(self.queryText, self.exactSearch, self.category)
    local sent, sendErr = call("SendBrowseQuery", query)
    if not sent then
        self.lastBrowseQuery = nil
        self.lastBrowseQueryAt = nil
        self.lastError = "Browse query failed: " .. tostring(sendErr)
        self:Notify(self.lastError, true)
        return
    end

    self.lastBrowseQuery = query
    self.lastBrowseQueryAt = nowSeconds()
    self.requestSeq = (self.requestSeq or 0) + 1
    local token = self.requestSeq
    self.pending = "browse"
    self.pendingToken = token
    self.pendingBrowseToken = token
    self.browseRequests[#self.browseRequests + 1] = token
    self:ArmPendingTimeout(token)
    self:Notify("Searching auction house...")
    self:Touch()
end

function Auction:GetRowItemKey(row)
    if type(row) ~= "table" then
        return nil
    end
    if type(row.itemKey) == "table" then
        return row.itemKey
    end
    local itemID = tonumber(row.itemID)
    if not itemID then
        return nil
    end
    local cached = self.rowKeyCache[itemID]
    if cached then
        return cached
    end
    local ok, key = call("MakeItemKey", itemID, tonumber(row.level) or 0, 0, 0)
    if not ok or type(key) ~= "table" then
        return nil
    end
    self:PutCache("rowKeyCache", itemID, key)
    return key
end

function Auction:IsFavoriteKey(itemKey, keyString)
    if type(itemKey) ~= "table" then
        return false
    end
    local key = keyString or itemKeyString(itemKey)
    if self.favoriteCache[key] ~= nil then
        return self.favoriteCache[key]
    end
    local ok, favorite = call("IsFavoriteItem", itemKey)
    local value = ok and favorite == true or false
    self:PutCache("favoriteCache", key, value)
    return value
end

function Auction:IsRowFavorite(row)
    local itemKey = self:GetRowItemKey(row)
    if not itemKey then
        return false
    end
    local keyString = type(row) == "table" and rawget(row, "favoriteKeyString") or nil
    if not keyString then
        keyString = itemKeyString(itemKey)
        if type(row) == "table" then
            row.favoriteKeyString = keyString
        end
    end
    return self:IsFavoriteKey(itemKey, keyString)
end

function Auction:ToggleFavorite(row)
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false
    end
    local availableOk, available = call("FavoritesAreAvailable")
    if not availableOk or not available then
        self:Notify("Auction house favorites are not available.", true)
        return false
    end
    local itemKey = self:GetRowItemKey(row)
    if not itemKey then
        self:Notify("Select an item in Buy or Upgrades to favorite it.", true)
        return false
    end
    local key = itemKeyString(itemKey)
    local favorite = self:IsFavoriteKey(itemKey)
    if not favorite then
        local maxOk, maxed = call("HasMaxFavorites")
        if maxOk and maxed then
            self:Notify("Favorites list is full.", true)
            return false
        end
    end
    local setOk, err = call("SetFavoriteItem", itemKey, not favorite)
    if not setOk then
        self:Notify("Favorite failed: " .. tostring(err), true)
        return false
    end
    self:PutCache("favoriteCache", key, not favorite)
    self.favoriteRevision = (self.favoriteRevision or 0) + 1
    local name = tostring(row and row.name or "item")
    if favorite then
        self:Notify("Removed favorite: " .. name .. ".")
    else
        self:Notify("Favorited " .. name .. ".")
    end
    return true
end

function Auction:SendFavoritesSearch()
    if scanLocked() then
        return false
    end
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false, "inactive"
    end
    self:ResetBrowseRequests()
    self:ClearPending()
    local availableOk, available = call("FavoritesAreAvailable")
    if not availableOk or not available then
        self:Notify("Auction house favorites are not available.", true)
        return false, "unavailable"
    end
    local hasOk, hasFavorites = call("HasFavorites")
    if hasOk and not hasFavorites then
        self:Notify("No favorite items yet. Press f on an item to favorite it.")
        return false, "empty"
    end
    local sent, err = call("SearchForFavorites", self:GetBrowseSorts())
    if not sent then
        self:Notify("Favorites search failed: " .. tostring(err), true)
        return false, "error"
    end
    self.requestSeq = (self.requestSeq or 0) + 1
    local token = self.requestSeq
    self.pending = "browse"
    self.pendingToken = token
    self.pendingBrowseToken = token
    self.browseRequests[#self.browseRequests + 1] = token
    self:ArmPendingTimeout(token)
    self:Notify("Searching favorites...")
    self:Touch()
    return true
end

function Auction:SearchFavorites()
    if scanLocked() then
        return
    end
    self:Init()
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false, "inactive"
    end
    self:ResetBrowseRequests()
    self:ClearPending()
    self:CancelDetailRefresh()
    self:AbortItemBuyout("the search changed", true)
    self.queryText = ""
    self.queryRaw = ""
    self.exactSearch = false
    self.category = nil
    self.filters = ns.Filters and ns.Filters.Default() or nil
    self.hasQueried = true
    self.favoritesQuery = true
    self.mode = "browse"
    self.detail = nil
    self.rows = {}
    self:MarkRowsChanged()
    self.browseSnapshot = {}
    self.browseResultCount = 0
    self.browseNeedsInfoRebuild = false
    self.lastError = nil
    self.maxQuantity = nil
    self:Changed(true)
    local ok, reason = self:SendFavoritesSearch()
    if not ok and reason == "unavailable" then
        self.hasQueried = false
        self.favoritesQuery = false
        self:Changed(true)
    end
    return ok, reason
end

function Auction:OpenItem(row)
    if scanLocked() then
        return
    end
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return
    end
    if not row or not row.itemKey then
        self:Notify("No item selected.", true)
        return
    end

    self:CancelDetailRefresh()
    self:AbortItemBuyout("another item was opened", true)
    self.browseSnapshot = self.rows
    self.mode = "detail"
    self.detail = {
        itemKey = row.itemKey,
        keyString = itemKeyString(row.itemKey),
        itemID = row.itemKey.itemID,
        name = row.name,
        itemLink = row.itemLink,
        isCommodity = row.kind == "commodity",
    }
    self.rows = {}
    self:MarkRowsChanged()
    self.maxQuantity = nil
    self.lastError = nil
    self:Changed(true)
    self:Notify("Loading " .. tostring(row.name or "item") .. "...")

    self:GetKeyInfo(row.itemKey, function(info)
        if not self.active or not self.detail or self.detail.keyString ~= itemKeyString(row.itemKey) then
            return
        end
        if not info then
            self:Notify("Item information is not available.", true)
            if ns.Actions and ns.Actions.OnAuctionFailed then
                ns.Actions:OnAuctionFailed("detail", "Item information is not available.")
            end
            self.mode = "browse"
            self.detail = nil
            self.rows = self.browseSnapshot or {}
            self:MarkRowsChanged()
            self:Changed(true)
            return
        end
        self.detail.name = info.itemName or self.detail.name
        self.detail.isCommodity = info.isCommodity and true or false
        self:SendDetailSearch()
    end)
end

function Auction:SendDetailSearch(reason)
    if scanLocked() then
        return
    end
    if not self.active or not self.detail then
        return
    end
    self:CancelDetailRefresh()
    local ok, err = self:CanQuery()
    if not ok then
        if reason == "buyout-refresh" then
            self:AbortItemBuyout("could not refresh listings for the next purchase", true)
        else
            self:Notify(err, true)
        end
        return
    end
    local sorts, splitOwned = self:GetDetailQuery()
    local sent, sendErr = call("SendSearchQuery", self.detail.itemKey, sorts, splitOwned)
    if not sent then
        self.lastError = "Item search failed: " .. tostring(sendErr)
        if reason == "buyout-refresh" then
            self:AbortItemBuyout("could not refresh listings for the next purchase", true)
        elseif reason == "action" or reason == "verify" then
            self:Notify(self.lastError, true)
        else
            self:RestoreBrowseFromDetail(self.lastError, true, false)
        end
        if ns.Actions and ns.Actions.OnAuctionFailed then
            ns.Actions:OnAuctionFailed("detail", self.lastError)
        end
        return
    end
    self.requestSeq = (self.requestSeq or 0) + 1
    self.pending = "detail"
    self.pendingDetailReason = reason
    self.pendingToken = self.requestSeq
    self:ArmPendingTimeout(self.pendingToken)
    self:Notify("Loading lots for " .. tostring(self.detail.name or "item") .. "...")
    self:Touch()
end

function Auction:Back()
    if self.mode ~= "detail" then
        self:Notify("Already showing search results.")
        return
    end
    self:ClearPending()
    self:CancelDetailRefresh()
    self:AbortItemBuyout("the item detail was closed", true)
    self.mode = "browse"
    self.detail = nil
    self.rows = self.browseSnapshot or {}
    self:MarkRowsChanged()
    self.maxQuantity = nil
    self:Changed(true)
    self:Notify("Back to search results.")
end

function Auction:RestoreBrowseFromDetail(message, isError, refreshResults)
    self:ClearPending()
    self:CancelDetailRefresh()
    self.mode = "browse"
    self.detail = nil
    self.rows = self.browseSnapshot or {}
    self:MarkRowsChanged()
    self.maxQuantity = nil
    if isError then
        self.lastError = message
    end
    self:Changed(true)
    if refreshResults then
        if self.favoritesQuery then
            self:SendFavoritesSearch()
        elseif self.hasQueried then
            self:SendBrowseSearch()
        end
    end
    if message and message ~= "" then
        self:Notify(message, isError)
    end
    self:Touch()
end

function Auction:Refresh(reason)
    if scanLocked() then
        return
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return
    end
    if self.mode == "detail" and self.detail then
        self:SendDetailSearch(reason)
    elseif self.favoritesQuery then
        self:SendFavoritesSearch()
    elseif self.hasQueried then
        self:SendBrowseSearch()
    else
        self:Notify("Press / to search first.")
    end
end

function Auction:RequestMore()
    if scanLocked() then
        return
    end
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return
    end

    if self.mode == "browse" then
        if not self.hasQueried then
            self:Notify("Press / to search first.")
            return
        end
        local ok, full = call("HasFullBrowseResults")
        if ok and full then
            self:Notify("All browse results are loaded.")
            return
        end
        local sent, err = call("RequestMoreBrowseResults")
        if not sent then
            self:Notify("Load more failed: " .. tostring(err), true)
            return
        end
    elseif self.mode == "detail" and self.detail then
        if self.detail.isCommodity then
            local ok, full = call("HasFullCommoditySearchResults", self.detail.itemID)
            if ok and full then
                self:Notify("All commodity results are loaded.")
                return
            end
            local sent, err = call("RequestMoreCommoditySearchResults", self.detail.itemID)
            if not sent then
                self:Notify("Load more failed: " .. tostring(err), true)
                return
            end
        else
            local ok, full = call("HasFullItemSearchResults", self.detail.itemKey)
            if ok and full then
                self:Notify("All item results are loaded.")
                return
            end
            local sent, err = call("RequestMoreItemSearchResults", self.detail.itemKey)
            if not sent then
                self:Notify("Load more failed: " .. tostring(err), true)
                return
            end
        end
    end

    self.requestSeq = (self.requestSeq or 0) + 1
    self.pending = "more"
    self.pendingToken = self.requestSeq
    self:ArmPendingTimeout(self.pendingToken)
    self:Notify("Loading more results...")
    self:Touch()
end

function Auction:NormalizeBrowseResult(result, exactWanted)
    local itemKey = result and result.itemKey
    if type(itemKey) ~= "table" then
        return nil, false
    end
    local itemID = itemKey.itemID
    local keyString = itemKeyString(itemKey)
    local meta = self:GetItemMeta(itemID)
    local info = self.keyInfo[keyString]
    if not info then
        local infoOk, value = call("GetItemKeyInfo", itemKey)
        if infoOk and value then
            info = value
            self:PutCache("keyInfo", keyString, value)
        end
    end
    local resolvedName = (info and info.itemName) or (meta and meta.name)
    if exactWanted then
        if not resolvedName then
            self:GetKeyInfo(itemKey, function()
                self.browseNeedsInfoRebuild = true
            end)
            return nil, true
        elseif trim(resolvedName):lower() ~= exactWanted then
            return nil, false
        end
    end
    local name = resolvedName or ("Item " .. tostring(itemID or "?"))
    local quality = (meta and meta.quality) or (info and info.quality) or 1
    local minPrice = result.minPrice or result.buyout or result.minBid or 0
    return {
        view = "browse",
        itemKey = itemKey,
        itemID = itemID,
        itemLink = (meta and meta.link) or result.itemLink,
        name = name,
        quality = quality,
        icon = meta and meta.icon,
        level = itemKey.itemLevel or (meta and meta.itemLevel) or 0,
        qty = result.totalQuantity or result.quantity or 0,
        price = minPrice,
        buyout = nil,
        time = "",
        timeValue = 0,
        kind = (info and info.isCommodity) and "commodity" or "item",
        status = result.containsOwnerItem and "yours" or "active",
        seller = result.containsOwnerItem and "You" or "",
    },
        false
end

function Auction:SetBrowseResults(results, append)
    results = type(results) == "table" and results or {}
    local startIndex = 1
    local canAppend = append and (self.browseResultCount or 0) > 0 and #results >= (self.browseResultCount or 0)
    if canAppend then
        startIndex = self.browseResultCount + 1
    end
    local newRows = {}
    local needsInfo = false
    local exactWanted
    if self.exactSearch and trim(self.queryText or "") ~= "" then
        exactWanted = trim(self.queryText):lower()
    end
    for index = startIndex, #results do
        local row, unresolved = self:NormalizeBrowseResult(results[index], exactWanted)
        if unresolved then
            needsInfo = true
        end
        if row then
            newRows[#newRows + 1] = row
        end
    end
    local rows
    if canAppend then
        rows = self.rows or {}
        for _, row in ipairs(newRows) do
            rows[#rows + 1] = row
        end
    else
        rows = newRows
    end
    self.rows = rows
    self:MarkRowsChanged()
    self.browseRowsByItemID = nil
    self.browseResultCount = #results
    if canAppend then
        self.browseNeedsInfoRebuild = self.browseNeedsInfoRebuild or needsInfo
    else
        self.browseNeedsInfoRebuild = needsInfo
    end
    self.diagnostics = self.diagnostics or {}
    self.diagnostics.browseUpdates = (self.diagnostics.browseUpdates or 0) + 1
    if #rows > (self.diagnostics.maxBrowseRows or 0) then
        self.diagnostics.maxBrowseRows = #rows
    end
    if ns.Scan and type(ns.Scan.IsRunning) == "function" and ns.Scan:IsRunning() then
        self.diagnostics.browseBuildsDuringScan = (self.diagnostics.browseBuildsDuringScan or 0) + 1
    end
end

function Auction:GetBrowseRowsForItem(itemID)
    local id = tonumber(itemID)
    if not id then
        return nil
    end
    local index = self.browseRowsByItemID
    if not index then
        index = {}
        for _, row in ipairs(self.rows or {}) do
            local rowItemID = row.view == "browse" and tonumber(row.itemID) or nil
            if rowItemID then
                local bucket = index[rowItemID]
                if not bucket then
                    bucket = {}
                    index[rowItemID] = bucket
                end
                bucket[#bucket + 1] = row
            end
        end
        self.browseRowsByItemID = index
    end
    return index[id]
end

function Auction:UpdateBrowseRowsMeta(itemID, meta)
    if not meta then
        return false
    end
    local changed = false
    for _, row in ipairs(self:GetBrowseRowsForItem(itemID) or {}) do
        if meta.name and row.name ~= meta.name then
            row.name = meta.name
            row.__detailAuctionatorRevision = nil
            changed = true
        end
        if meta.link and not row.itemLink then
            row.itemLink = meta.link
            row.__detailAuctionatorRevision = nil
            changed = true
        end
        if meta.quality and row.quality ~= meta.quality then
            row.quality = meta.quality
            row.__detailAuctionatorRevision = nil
            changed = true
        end
        if meta.icon and row.icon ~= meta.icon then
            row.icon = meta.icon
            row.__detailAuctionatorRevision = nil
            changed = true
        end
        if meta.itemLevel and (tonumber(row.level) or 0) == 0 and meta.itemLevel > 0 then
            row.level = meta.itemLevel
            row.__detailAuctionatorRevision = nil
            changed = true
        end
    end
    if changed then
        self:MarkRowsChanged()
    end
    return changed
end

function Auction:QueueItemInfoRefresh(itemID)
    itemID = tonumber(itemID)
    if not itemID then
        return
    end
    if not self.pendingItemInfo then
        self.pendingItemInfo = {}
    end
    self.pendingItemInfo[itemID] = true
    if self.pendingItemInfoScheduled then
        return
    end
    self.pendingItemInfoScheduled = true
    C_Timer.After(0, function()
        self:FlushItemInfoRefresh()
    end)
end

function Auction:FlushItemInfoRefresh()
    self.pendingItemInfoScheduled = false
    local pending = self.pendingItemInfo
    self.pendingItemInfo = nil
    if not pending or not self.active then
        return
    end
    if self.mode == "browse" then
        local changed = false
        for itemID in pairs(pending) do
            local meta = self:GetItemMeta(itemID)
            if self:UpdateBrowseRowsMeta(itemID, meta) then
                changed = true
            end
        end
        if self.browseNeedsInfoRebuild then
            self:BuildRows()
            changed = true
        end
        if changed then
            self:Changed(false)
            if not self.browseNeedsInfoRebuild and ns.Actions and ns.Actions.OnAuctionResults then
                ns.Actions:OnAuctionResults("browse")
            end
        end
    elseif self.mode == "detail" then
        local relevant = false
        local detailID = self.detail and tonumber(self.detail.itemID)
        if detailID and pending[detailID] then
            relevant = true
        end
        if not relevant then
            for _, row in ipairs(self.rows or {}) do
                local rowID = tonumber(row.itemID)
                if rowID and pending[rowID] then
                    relevant = true
                    break
                end
            end
        end
        if relevant then
            self:BuildRows()
            self:Changed(false)
        end
    end
end

function Auction:BuildRows()
    self.diagnostics = self.diagnostics or {}
    self.diagnostics.buildRowsCalls = (self.diagnostics.buildRowsCalls or 0) + 1
    local rows = {}

    if self.mode == "browse" then
        local ok, results = call("GetBrowseResults")
        self:SetBrowseResults((ok and type(results) == "table") and results or {}, false)
        return
    elseif self.mode == "detail" and self.detail and self.detail.isCommodity then
        local itemID = self.detail.itemID
        local ok, count = call("GetNumCommoditySearchResults", itemID)
        count = ok and tonumber(count) or 0
        local meta = self:GetItemMeta(itemID)
        local info = self.keyInfo[self.detail.keyString]
        local name = (meta and meta.name)
            or (info and info.itemName)
            or self.detail.name
            or ("Item " .. tostring(itemID))
        local quality = (meta and meta.quality) or (info and info.quality) or 1
        local total = 0
        for index = 1, count do
            local got, result = call("GetCommoditySearchResultInfo", itemID, index)
            if got and type(result) == "table" then
                local quantity = tonumber(result.quantity) or 0
                total = total + quantity
                rows[#rows + 1] = {
                    view = "commodity",
                    auctionID = result.auctionID,
                    itemID = itemID,
                    itemKey = self.detail.itemKey,
                    itemLink = (meta and meta.link) or self.detail.itemLink,
                    name = name,
                    quality = quality,
                    icon = meta and meta.icon,
                    level = 0,
                    qty = quantity,
                    price = tonumber(result.unitPrice) or 0,
                    buyout = nil,
                    time = formatSeconds(result.timeLeftSeconds),
                    timeValue = tonumber(result.timeLeftSeconds) or 0,
                    kind = "commodity",
                    status = (result.containsOwnerItem or result.containsAccountItem) and "yours" or "active",
                    seller = (result.owners and result.owners[1]) or "",
                }
            end
        end
        local qok, quantity = call("GetCommoditySearchResultsQuantity", itemID)
        self.maxQuantity = qok and tonumber(quantity) or total
    elseif self.mode == "detail" and self.detail then
        local itemKey = self.detail.itemKey
        local ok, count = call("GetNumItemSearchResults", itemKey)
        count = ok and tonumber(count) or 0
        local meta = self:GetItemMeta(self.detail.itemID)
        local info = self.keyInfo[self.detail.keyString]
        local baseName = (meta and meta.name)
            or (info and info.itemName)
            or self.detail.name
            or ("Item " .. tostring(self.detail.itemID))
        local baseQuality = (meta and meta.quality) or (info and info.quality) or 1
        for index = 1, count do
            local got, result = call("GetItemSearchResultInfo", itemKey, index)
            if got and type(result) == "table" then
                local resultKey = result.itemKey or itemKey
                local resultMeta = self:GetItemMeta(resultKey.itemID) or meta
                local timeSeconds = tonumber(result.timeLeftSeconds)
                local timeLabel
                if timeSeconds and timeSeconds > 0 then
                    timeLabel = formatSeconds(timeSeconds)
                else
                    timeLabel = formatTime(result.timeLeft)
                end
                rows[#rows + 1] = {
                    view = "item",
                    auctionID = result.auctionID,
                    itemKey = resultKey,
                    itemID = resultKey.itemID,
                    itemLink = result.itemLink or (resultMeta and resultMeta.link) or self.detail.itemLink,
                    name = (resultMeta and resultMeta.name) or baseName,
                    quality = (resultMeta and resultMeta.quality) or baseQuality,
                    icon = resultMeta and resultMeta.icon,
                    level = resultKey.itemLevel or (resultMeta and resultMeta.itemLevel) or 0,
                    qty = tonumber(result.quantity) or 1,
                    price = tonumber(result.bidAmount) or 0,
                    buyout = tonumber(result.buyoutAmount) or 0,
                    currentBid = tonumber(result.bidAmount) or 0,
                    bidAmount = tonumber(result.minBid) or tonumber(result.bidAmount) or 0,
                    time = timeLabel,
                    timeValue = timeSeconds or 0,
                    kind = "item",
                    status = (result.containsOwnerItem or result.containsAccountItem) and "yours" or "active",
                    seller = (result.owners and result.owners[1]) or "",
                    bidder = result.bidder,
                }
            end
        end
        self.maxQuantity = nil
    end

    self.rows = rows
    self:MarkRowsChanged()
end

function Auction:GetRows()
    return self.rows or {}
end

function Auction:GetCommodityMaxQuantity()
    return self.maxQuantity
end

function Auction:GetCommodityPriceQuantity(row)
    if not row then
        return nil
    end
    local price = tonumber(row.price)
    local total = 0
    if price then
        for _, candidate in ipairs(self.rows or {}) do
            if candidate.view == "commodity" and tonumber(candidate.price) == price then
                total = total + (tonumber(candidate.qty) or 0)
            end
        end
    end
    if total <= 0 then
        total = tonumber(row.qty) or 0
    end
    if self.maxQuantity and total > self.maxQuantity then
        total = self.maxQuantity
    end
    return total > 0 and total or nil
end

function Auction:StartCommodityPurchase(quantity)
    if scanLocked() then
        return
    end
    if not self.active or not self.detail or not self.detail.isCommodity then
        self:Notify("Select a commodity lot first.", true)
        return
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return
    end
    if self.purchase or self.quote then
        self:Notify("A commodity purchase is already in progress.", true)
        return
    end
    quantity = math.floor(tonumber(quantity) or 0)
    if quantity < 1 then
        self:Notify("Quantity must be at least 1.", true)
        return
    end
    if self.maxQuantity and quantity > self.maxQuantity then
        self:Notify("Only " .. tostring(self.maxQuantity) .. " available.", true)
        return
    end
    local sent, err = call("StartCommoditiesPurchase", self.detail.itemID, quantity)
    if not sent then
        self:Notify("Purchase request failed: " .. tostring(err), true)
        return
    end
    self.purchase = {
        itemID = self.detail.itemID,
        quantity = quantity,
        name = self.detail.name,
    }
    self.quote = nil
    self.lastError = nil
    local purchase = self.purchase
    self:Notify("Requesting price quote...")
    self:Touch()
    C_Timer.After(12, function()
        if self.purchase == purchase and not self.quote then
            local context = self.quoteGuard
            self.quoteGuard = nil
            self:CancelCommodityPurchase(true)
            self:Notify("Commodity quote timed out.", true)
            if context and ns.Actions and ns.Actions.OnPurchaseFailed then
                ns.Actions:OnPurchaseFailed(context, "quote timed out")
            end
            self:Touch()
        end
    end)
end

function Auction:PlanCommoditySelection(rows)
    if not self.active or not self.detail or not self.detail.isCommodity then
        return nil, "Select commodity price lots in one item detail."
    end
    if self.purchase or self.quote then
        return nil, "A commodity purchase is already in progress."
    end
    if not rows or #rows == 0 then
        return nil, "No commodity lots selected."
    end
    local plan = {
        itemID = self.detail.itemID,
        name = self.detail.name,
        rows = rows,
        ownRows = {},
        otherRows = {},
        totalQuantity = 0,
        ownQuantity = 0,
        otherQuantity = 0,
        estimatedTotal = 0,
        otherEstimatedTotal = 0,
    }
    for _, row in ipairs(rows) do
        if row.view ~= "commodity" then
            return nil, "Visual buy supports commodity price lots only."
        end
        if tonumber(row.itemID) ~= tonumber(plan.itemID) then
            return nil, "Select lots of the same item."
        end
        local quantity = math.floor(tonumber(row.qty) or 0)
        local price = tonumber(row.price) or 0
        if quantity < 1 or price < 1 then
            return nil, "Selected lot has no available quantity."
        end
        plan.totalQuantity = plan.totalQuantity + quantity
        plan.estimatedTotal = plan.estimatedTotal + quantity * price
        if row.status == "yours" then
            if row.auctionID == nil then
                return nil, "Your listing has no auction ID."
            end
            plan.ownRows[#plan.ownRows + 1] = row
            plan.ownQuantity = plan.ownQuantity + quantity
        else
            plan.otherRows[#plan.otherRows + 1] = row
            plan.otherQuantity = plan.otherQuantity + quantity
            plan.otherEstimatedTotal = plan.otherEstimatedTotal + quantity * price
            if not plan.otherMinPrice or price < plan.otherMinPrice then
                plan.otherMinPrice = price
            end
            if not plan.otherMaxPrice or price > plan.otherMaxPrice then
                plan.otherMaxPrice = price
            end
        end
    end
    if plan.totalQuantity < 1 then
        return nil, "Quantity must be at least 1."
    end
    if self.maxQuantity and plan.totalQuantity > self.maxQuantity then
        return nil, "Only " .. tostring(self.maxQuantity) .. " available."
    end
    return plan
end

function Auction:StartPlannedCommodityPurchase(itemID, name, rows, quantity, estimatedTotal, minPrice, maxPrice)
    if scanLocked() then
        return false
    end
    if not self.active or not self.detail or tonumber(self.detail.itemID) ~= tonumber(itemID) then
        self:Notify("The selected commodity is no longer open.", true)
        return false
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return false
    end
    if self.purchase or self.quote then
        self:Notify("A commodity purchase is already in progress.", true)
        return false
    end
    local sent, err = call("StartCommoditiesPurchase", itemID, quantity)
    if not sent then
        self:Notify("Purchase request failed: " .. tostring(err), true)
        return false
    end
    self.purchase = {
        itemID = itemID,
        quantity = quantity,
        name = self.detail.name or name,
        source = "selection",
        lotCount = #rows,
        minPrice = minPrice,
        maxPrice = maxPrice,
        estimatedTotal = estimatedTotal,
    }
    self.quote = nil
    self.lastError = nil
    local purchase = self.purchase
    self:Notify(string.format("Requesting price quote for %d items across %d lots...", quantity, #rows))
    self:Touch()
    C_Timer.After(12, function()
        if self.purchase == purchase and not self.quote then
            self:CancelCommodityPurchase(true)
            self:Notify("Commodity quote timed out.", true)
            self:Touch()
        end
    end)
    return true
end

function Auction:StartCommoditySelectionPurchase(rows)
    if scanLocked() then
        return false
    end
    local plan, err = self:PlanCommoditySelection(rows)
    if not plan then
        self:Notify(err, true)
        return false
    end
    if #plan.ownRows > 0 then
        self:Notify("Selection includes your own listing.", true)
        return false
    end
    return self:StartPlannedCommodityPurchase(
        plan.itemID,
        plan.name,
        plan.otherRows,
        plan.otherQuantity,
        plan.otherEstimatedTotal,
        plan.otherMinPrice,
        plan.otherMaxPrice
    )
end

local function itemBuyoutPrice(row)
    return math.floor(tonumber(row and row.buyout) or 0)
end

local function itemRowQuantity(row)
    return math.floor(tonumber(row and row.qty) or 0)
end

function Auction:IsItemBuyoutActive()
    return self.itemBuyout ~= nil
end

function Auction:GetItemBuyoutPool(anchorRow, visualRows)
    if visualRows then
        if #visualRows == 0 then
            return nil, "No auctions selected."
        end
        local pool = {}
        local total = 0
        for _, row in ipairs(visualRows) do
            if not row or row.view ~= "item" then
                return nil, "Bulk buyout supports item auctions only."
            end
            if row.status == "yours" then
                return nil, "Selection includes your own listing."
            end
            local price = itemBuyoutPrice(row)
            local quantity = itemRowQuantity(row)
            if not row.auctionID or price < 1 then
                return nil, "Selected auction has no buyout."
            end
            if quantity < 1 then
                return nil, "Selected auction has no quantity."
            end
            pool[#pool + 1] = row
            total = total + quantity
        end
        return pool, total
    end

    if not anchorRow or anchorRow.view ~= "item" then
        return nil, "Select an item auction first."
    end
    if anchorRow.status == "yours" then
        return nil, "You cannot buy your own listing."
    end
    if not anchorRow.auctionID then
        return nil, "That auction has no auction ID."
    end
    local price = itemBuyoutPrice(anchorRow)
    if price < 1 then
        return nil, "That auction has no buyout."
    end
    local pool = {}
    local total = 0
    for _, row in ipairs(self.rows or {}) do
        if
            row.view == "item"
            and row.status ~= "yours"
            and row.auctionID ~= nil
            and itemBuyoutPrice(row) == price
        then
            local quantity = itemRowQuantity(row)
            if quantity > 0 then
                pool[#pool + 1] = row
                total = total + quantity
            end
        end
    end
    if #pool == 0 then
        return nil, "No buyout auctions are available at that price."
    end
    return pool, total
end

function Auction:PlanItemQuantityPurchase(anchorRow, quantity, visualRows)
    if scanLocked() then
        return nil, "Auction actions are blocked during a scan."
    end
    if not self.active or not self.detail then
        return nil, "Open an item first."
    end
    if self.detail.isCommodity then
        return nil, "Use the commodity purchase flow for commodity items."
    end
    if self.itemBuyout then
        return nil, "A bulk buyout is already in progress."
    end
    if self.actionPending or self.purchase or self.quote or self.ownCancel then
        return nil, "Finish the current auction action first."
    end
    quantity = math.floor(tonumber(quantity) or 0)
    if quantity < 1 then
        return nil, "Quantity must be at least 1."
    end
    local pool, maxQuantity = self:GetItemBuyoutPool(anchorRow, visualRows)
    if not pool then
        return nil, maxQuantity
    end
    if quantity > maxQuantity then
        if visualRows then
            return nil, string.format("Only %d items are available in the selection.", maxQuantity)
        end
        return nil, string.format("Only %d items are available at that price.", maxQuantity)
    end

    local steps = {}
    local remaining = quantity
    local totalCost = 0
    local firstAuctionID
    local firstPrice
    for _, row in ipairs(pool) do
        if remaining > 0 then
            local rowQuantity = itemRowQuantity(row)
            local rowPrice = itemBuyoutPrice(row)
            local take = math.min(remaining, rowQuantity)
            if take > 0 then
                if not firstAuctionID then
                    firstAuctionID = row.auctionID
                    firstPrice = rowPrice
                end
                for _ = 1, take do
                    steps[#steps + 1] = { price = rowPrice }
                end
                totalCost = totalCost + take * rowPrice
                remaining = remaining - take
            end
        end
    end
    if remaining > 0 or #steps ~= quantity then
        return nil, "Not enough items are available in the selection."
    end
    local singlePrice = true
    for _, step in ipairs(steps) do
        if step.price ~= firstPrice then
            singlePrice = false
            break
        end
    end
    local plan = {
        itemID = self.detail.itemID,
        itemKey = self.detail.itemKey,
        keyString = self.detail.keyString,
        name = self.detail.name or "item",
        steps = steps,
        requested = quantity,
        quantity = quantity,
        totalCost = totalCost,
        price = firstPrice,
        restrictPrice = visualRows == nil,
        singlePrice = singlePrice,
        firstAuctionID = firstAuctionID,
        firstPrice = firstPrice,
    }
    self.lastItemBuyoutPlan = string.format(
        "requested=%d items=%d total=%d firstPrice=%d auctions=%s",
        quantity,
        plan.quantity,
        plan.totalCost,
        firstPrice or 0,
        tostring(firstAuctionID)
    )
    return plan
end

function Auction:FinishItemBuyout(job)
    if self.itemBuyout ~= job then
        return
    end
    self.itemBuyout = nil
    job.token = (job.token or 0) + 1
    job.promptToken = (job.promptToken or 0) + 1
    job.pending = {}
    job.pendingOrder = {}
    job.awaitingConfirm = false
    job.awaitingRefresh = false
    job.promptShown = false
    if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
        ns.ProtectedActions:ClearBuyout()
    end
    self.lastError = nil
    self:Notify(
        string.format(
            "Bulk buyout complete: %d item%s for %s.",
            job.quantity,
            job.quantity == 1 and "" or "s",
            ns.Money.Format(job.totalCost or 0)
        )
    )
    if ns.Scan and ns.Scan.NotifyAuctionAction then
        ns.Scan:NotifyAuctionAction()
    end
    self:ScheduleDetailRefresh("action")
    self:Touch()
    if type(job.onComplete) == "function" then
        local ok, err = pcall(job.onComplete, job)
        if not ok then
            self:Notify("Bulk buy queue failed: " .. tostring(err), true)
        end
    end
end

function Auction:AbortItemBuyout(reason, isError, silent)
    local job = self.itemBuyout
    if not job then
        return false
    end
    self.itemBuyout = nil
    job.token = (job.token or 0) + 1
    job.promptToken = (job.promptToken or 0) + 1
    job.pending = {}
    job.pendingOrder = {}
    job.awaitingConfirm = false
    job.awaitingRefresh = false
    job.promptShown = false
    if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
        ns.ProtectedActions:ClearBuyout()
    end
    local confirm = ns.UI and ns.UI.confirm
    if confirm and confirm:IsShown() and confirm.meta and confirm.meta.itemBuyout then
        confirm:Close()
    end
    if not silent then
        local message = reason
        if reason and reason ~= "" then
            if job.succeeded and job.succeeded > 0 then
                message = string.format(
                    "Bulk buyout stopped after %d of %d item%s: %s.",
                    job.succeeded,
                    job.total,
                    job.total == 1 and "" or "s",
                    tostring(reason)
                )
                self:ScheduleDetailRefresh("action")
            else
                message = "Bulk buyout stopped: " .. tostring(reason) .. "."
            end
        end
        if message and message ~= "" then
            self:Notify(message, isError)
        end
    end
    self:Touch()
    if type(job.onAbort) == "function" then
        local ok, err = pcall(job.onAbort, job, reason, silent)
        if not ok then
            self:Notify("Bulk buy queue failed: " .. tostring(err), true)
        end
    end
    return true
end

function Auction:CancelItemBuyout(silent)
    if not self.itemBuyout then
        return false
    end
    return self:AbortItemBuyout(nil, false, silent)
end

function Auction:TakeItemBuyoutPending(job, key)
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

function Auction:ItemBuyoutPromptRow(job)
    local step = job and job.steps and job.steps[job.index]
    if not step then
        return nil
    end
    return {
        name = job.name or "item",
        qty = 1,
        buyout = tonumber(step.price) or 0,
        auctionID = job.currentAuctionID,
    }
end

function Auction:IsItemBuyoutPromptReady(job)
    if not job or self.itemBuyout ~= job then
        return false
    end
    if not job.currentAuctionID or ns.CancelService.PendingCount(job) > 0 then
        return false
    end
    if not self:IsOwnCancelPromptReady(job) then
        return false
    end
    return self.active ~= false
end

function Auction:ShowItemBuyoutPopup(job, token, row)
    if
        not job
        or self.itemBuyout ~= job
        or job.promptToken ~= token
        or not job.awaitingConfirm
        or job.promptShown
    then
        return false
    end
    if not row or not row.auctionID then
        return false
    end
    if not self:IsItemBuyoutPromptReady(job) then
        return false
    end
    local auctionID = job.currentAuctionID
    local price = tonumber(row.buyout) or 0
    if auctionID == nil or price < 1 then
        job.awaitingConfirm = false
        self:AbortItemBuyout("the next purchase is unavailable", true)
        return false
    end
    local key = tonumber(auctionID) or auctionID
    local pendingRow = job.pending[key]
    if pendingRow == nil then
        pendingRow = { auctionID = auctionID, price = price, step = job.index }
        job.pending[key] = pendingRow
        job.pendingOrder[#job.pendingOrder + 1] = key
        job.sentCount = (job.sentCount or 0) + 1
    end
    local function fail(message)
        if self.itemBuyout ~= job or job.promptToken ~= token then
            return
        end
        job.promptShown = false
        job.awaitingConfirm = false
        self.lastError = message
        self:AbortItemBuyout(message, true)
        if self.active and self.mode == "detail" and self.detail then
            self:ScheduleDetailRefresh("action")
        end
    end
    local callbacks = {
        onAccepted = function(confirmedID)
            if self.itemBuyout ~= job or job.promptToken ~= token then
                return
            end
            job.promptShown = false
            if not job.awaitingConfirm then
                return
            end
            if confirmedID ~= nil and tostring(confirmedID) ~= tostring(job.currentAuctionID) then
                return
            end
            job.awaitingConfirm = false
            job.promptToken = (job.promptToken or 0) + 1
            local rowPending = job.pending[key] or pendingRow
            rowPending.accepted = true
            job.token = (job.token or 0) + 1
            local sentToken = job.token
            C_Timer.After(ITEM_BUYOUT_FALLBACK, function()
                if self.itemBuyout == job and ns.CancelService.PendingCount(job) > 0 and job.token == sentToken then
                    self.lastError = "buyout was not confirmed; check the listings and try again"
                    self:AbortItemBuyout(self.lastError, true)
                    if self.active and self.mode == "detail" and self.detail then
                        self:ScheduleDetailRefresh("action")
                    end
                end
            end)
            local sentIndex = rowPending.step or job.index
            self:Notify(string.format("Buying item %d of %d...", sentIndex, job.total))
            self:Touch()
        end,
        onCancelled = function()
            if self.itemBuyout ~= job or job.promptToken ~= token then
                return
            end
            job.promptShown = false
            job.awaitingConfirm = false
            self:StopItemBuyout(job, token)
        end,
        onFailed = fail,
        onCleaned = function()
            if self.itemBuyout == job and job.promptToken == token then
                job.promptShown = false
                job.awaitingConfirm = false
            end
        end,
    }
    job.promptShown = true
    local actions = ns.ProtectedActions
    local shown = actions and actions.ShowBuyoutPrompt and actions:ShowBuyoutPrompt(auctionID, price, callbacks)
    if not shown then
        job.promptShown = false
        if self.itemBuyout == job and job.awaitingConfirm then
            fail("Blizzard buyout confirmation is unavailable.")
        end
        return false
    end
    return true
end

function Auction:SendNextItemBuyout()
    return self:PromptNextItemBuyout()
end

function Auction:CanContinueItemBuyout(job, token, auctionID)
    if not job or self.itemBuyout ~= job or not job.awaitingConfirm then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    if auctionID ~= nil and tonumber(job.currentAuctionID) ~= tonumber(auctionID) then
        return false
    end
    if not self:IsItemBuyoutPromptReady(job) then
        return false
    end
    return self.active ~= false
end

function Auction:RefreshNextItemBuyoutPromptIfWaiting(job)
    job = job or self.itemBuyout
    if not job or self.itemBuyout ~= job then
        return false
    end
    if not job.awaitingConfirm or job.promptShown then
        return false
    end
    if not job.currentAuctionID then
        return false
    end
    if not self:IsItemBuyoutPromptReady(job) then
        return false
    end
    local row = self:ItemBuyoutPromptRow(job)
    if not row then
        return false
    end
    return self:ShowItemBuyoutPopup(job, job.promptToken, row)
end

function Auction:NotifyBlockedItemBuyoutPrompt(job, token)
    if self.itemBuyout ~= job or job.promptToken ~= token or not job.awaitingConfirm then
        return
    end
    if not self:IsItemBuyoutPromptReady(job) then
        self:Notify("Waiting for previous buyout; try again in a moment.")
        self:RefreshNextItemBuyoutPromptIfWaiting(job)
    end
end

function Auction:PromptNextItemBuyout()
    local job = self.itemBuyout
    if not job then
        return false
    end
    if job.awaitingConfirm then
        return self:RefreshNextItemBuyoutPromptIfWaiting(job)
    end
    if not self.active or self.mode ~= "detail" or not self.detail or self.detail.keyString ~= job.keyString then
        self:AbortItemBuyout("the item is no longer open", true)
        return false
    end
    if job.index > job.total then
        if ns.CancelService.PendingCount(job) == 0 then
            self:FinishItemBuyout(job)
        end
        return false
    end
    local row = self:ItemBuyoutPromptRow(job)
    if not row or not job.currentAuctionID then
        if job.index <= job.total then
            self:AbortItemBuyout("the next purchase is unavailable", true)
        end
        return false
    end
    if ns.CancelService.PendingCount(job) > 0 then
        return false
    end
    local ui = ns.UI
    if not ui or not ui.IsShown or not ui:IsShown() then
        self:AbortItemBuyout("the window is not available", true)
        return false
    end
    if not ns.ProtectedActions or not ns.ProtectedActions.ShowBuyoutPrompt then
        self:AbortItemBuyout("Blizzard buyout confirmation is unavailable.", true)
        return false
    end
    job.awaitingConfirm = true
    job.promptShown = false
    job.promptToken = (job.promptToken or 0) + 1
    local token = job.promptToken
    return self:ShowItemBuyoutPopup(job, token, row)
end

function Auction:ContinueItemBuyoutPurchase(job, token, auctionID)
    job = job or self.itemBuyout
    if not job or self.itemBuyout ~= job then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    if auctionID ~= nil and tonumber(job.currentAuctionID) ~= tonumber(auctionID) then
        return false
    end
    return self:RefreshNextItemBuyoutPromptIfWaiting(job)
end

function Auction:StopItemBuyout(job, token)
    job = job or self.itemBuyout
    if not job or self.itemBuyout ~= job then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    job.promptToken = (job.promptToken or 0) + 1
    return self:AbortItemBuyout("you cancelled the remaining purchases", true)
end

function Auction:RequestItemBuyoutRefresh()
    local job = self.itemBuyout
    if not job or ns.CancelService.PendingCount(job) > 0 then
        return false
    end
    if self.pending == "detail" and self.pendingDetailReason == "buyout-refresh" then
        job.awaitingRefresh = true
        return true
    end
    job.awaitingRefresh = true
    return self:SendDetailSearch("buyout-refresh")
end

function Auction:ApplyItemBuyoutRefresh()
    local job = self.itemBuyout
    if not job then
        return false
    end
    local step = job.steps and job.steps[job.index]
    if not step then
        return false
    end
    local price = tonumber(step.price) or 0
    local found
    for _, row in ipairs(self.rows or {}) do
        if
            row.view == "item"
            and row.status ~= "yours"
            and row.auctionID ~= nil
            and row.auctionID ~= job.lastAuctionID
            and itemBuyoutPrice(row) == price
        then
            found = row
            break
        end
    end
    if not found then
        local remainingAtPrice = 0
        for index = job.index or 1, job.total or 0 do
            local queued = job.steps and job.steps[index]
            if queued and (tonumber(queued.price) or 0) == price then
                remainingAtPrice = remainingAtPrice + 1
            end
        end
        for _, row in ipairs(self.rows or {}) do
            local quantity = itemRowQuantity(row)
            if
                row.view == "item"
                and row.status ~= "yours"
                and row.auctionID == job.lastAuctionID
                and itemBuyoutPrice(row) == price
                and quantity > 0
                and quantity <= remainingAtPrice
            then
                found = row
                break
            end
        end
    end
    if not found then
        local retries = (job.refreshRetries or 0) + 1
        if retries <= ITEM_BUYOUT_REFRESH_RETRIES then
            job.refreshRetries = retries
            self:RequestItemBuyoutRefresh()
            return false
        end
        self:AbortItemBuyout("no more listings were available at the selected price", true)
        return false
    end
    job.refreshRetries = 0
    job.currentAuctionID = found.auctionID
    job.awaitingRefresh = false
    job.awaitingConfirm = false
    self:Notify(string.format("Ready to buy item %d of %d.", job.index, job.total))
    self:Touch()
    self:PromptNextItemBuyout()
    return true
end

function Auction:OnItemBuyoutSettled(auctionID)
    local job = self.itemBuyout
    if not job or not job.pending or next(job.pending) == nil then
        return false
    end
    if auctionID == nil then
        return false
    end
    local key = tonumber(auctionID) or auctionID
    if job.pending[key] == nil then
        return false
    end
    local confirmedKey, pendingRow = self:TakeItemBuyoutPending(job, key)
    if confirmedKey == nil or not pendingRow then
        return false
    end
    job.token = (job.token or 0) + 1
    job.promptToken = (job.promptToken or 0) + 1
    job.awaitingConfirm = false
    job.promptShown = false
    if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
        ns.ProtectedActions:ClearBuyout()
    end
    job.succeeded = (job.succeeded or 0) + 1
    job.quantity = (job.quantity or 0) + 1
    job.totalCost = (job.totalCost or 0) + (tonumber(pendingRow.price) or 0)
    job.lastAuctionID = pendingRow.auctionID or auctionID
    job.currentAuctionID = nil
    job.refreshRetries = 0
    job.index = (job.index or 1) + 1
    local pendingCount = ns.CancelService.PendingCount(job)
    if pendingCount == 0 and job.index > job.total then
        self:FinishItemBuyout(job)
        return true
    end
    if job.index <= job.total then
        job.awaitingRefresh = false
        self:RequestItemBuyoutRefresh()
    end
    self:Touch()
    return true
end

function Auction:StartItemBuyoutPlan(plan)
    if scanLocked() then
        self:Notify("Auction actions are blocked during a scan.", true)
        return false
    end
    if not self.active or not self.detail then
        self:Notify("Open an item first.", true)
        return false
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is already in progress.", true)
        return false
    end
    if self.actionPending or self.purchase or self.quote or self.ownCancel then
        self:Notify("Finish the current auction action first.", true)
        return false
    end
    if not plan or not plan.steps or #plan.steps == 0 or not plan.firstAuctionID then
        self:Notify("No auctions selected for bulk buyout.", true)
        return false
    end
    if self.detail.keyString ~= plan.keyString then
        self:Notify("The selected item is no longer open.", true)
        return false
    end
    local currentByID = {}
    for _, row in ipairs(self.rows or {}) do
        if row.view == "item" and row.auctionID ~= nil then
            currentByID[row.auctionID] = row
        end
    end
    local first = currentByID[plan.firstAuctionID]
    if not first or first.status == "yours" or itemBuyoutPrice(first) ~= tonumber(plan.firstPrice) then
        self:Notify("The selected listing is no longer available.", true)
        return false
    end
    self.itemBuyout = {
        steps = plan.steps,
        index = 1,
        total = #plan.steps,
        succeeded = 0,
        quantity = 0,
        totalCost = 0,
        plannedCost = plan.totalCost,
        name = plan.name,
        itemID = plan.itemID,
        keyString = plan.keyString,
        pending = {},
        pendingOrder = {},
        sentCount = 0,
        currentAuctionID = plan.firstAuctionID,
        lastAuctionID = nil,
        refreshRetries = 0,
        awaitingConfirm = false,
        awaitingRefresh = false,
        promptShown = false,
        promptToken = 0,
        token = 0,
        onComplete = plan.onComplete,
        onAbort = plan.onAbort,
        pluginBuyQueue = plan.pluginBuyQueue,
    }
    self.lastError = nil
    self:PromptNextItemBuyout()
    return true
end

function Auction:ContinueItemBuyout()
    return self:OnItemBuyoutSettled(nil)
end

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

function Auction:ConfirmCommodityPurchase()
    if scanLocked() then
        return
    end
    if not self.purchase then
        return
    end
    local sent, err = call("ConfirmCommoditiesPurchase", self.purchase.itemID, self.purchase.quantity)
    if not sent then
        self:Notify("Purchase failed: " .. tostring(err), true)
        return
    end
    self:Notify("Purchasing...")
    self:Touch()
end

function Auction:CancelCommodityPurchase(silent)
    local context = self.purchase and (self.purchase.context or self.quoteGuard) or self.quoteGuard
    self.quoteGuard = nil
    if not self.purchase then
        self.quote = nil
        if context and ns.Actions and ns.Actions.OnPurchaseCancelled then
            ns.Actions:OnPurchaseCancelled(context)
        end
        return
    end
    call("CancelCommoditiesPurchase")
    self.purchase = nil
    self.quote = nil
    if context and ns.Actions and ns.Actions.OnPurchaseCancelled then
        ns.Actions:OnPurchaseCancelled(context)
    end
    if not silent then
        self:Notify("Purchase cancelled.")
        self:Touch()
    end
end

function Auction:PromptBuyout(auctionID, amount)
    if scanLocked() then
        return false
    end
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false
    end
    amount = math.floor(tonumber(amount) or 0)
    if not auctionID or amount < 1 then
        self:Notify("That auction has no valid price.", true)
        return false
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return false
    end
    if self.actionPending then
        self:Notify("An auction action is already pending.", true)
        return false
    end
    if not ns.ProtectedActions or not ns.ProtectedActions.ShowBuyoutPrompt then
        self:Notify("Blizzard buyout confirmation is unavailable.", true)
        return false
    end
    self:CancelDetailRefresh()
    self.actionPending = true
    self.actionAuctionID = auctionID
    self.actionKind = "buyout"
    self.actionAwaitingConfirm = true
    self.actionWaitingForSent = nil
    self.lastError = nil
    local function clearAction()
        self.actionPending = false
        self.actionAuctionID = nil
        self.actionKind = nil
        self.actionAwaitingConfirm = false
        self.actionWaitingForSent = nil
        self.actionTimerToken = (self.actionTimerToken or 0) + 1
    end
    local callbacks = {
        onAccepted = function(confirmedID)
            if
                self.actionAuctionID == nil
                or tostring(self.actionAuctionID) ~= tostring(confirmedID)
                or not self.actionAwaitingConfirm
            then
                return
            end
            self.actionAwaitingConfirm = false
            self.lastError = nil
            self:Notify("Buyout sent; refreshing...")
            if ns.Throttle and ns.Throttle:IsQueued() then
                self.actionWaitingForSent = true
            else
                self.actionWaitingForSent = nil
                self:ArmActionFallback()
            end
            self:Touch()
        end,
        onCancelled = function()
            if not self.actionAwaitingConfirm then
                return
            end
            clearAction()
            self:Notify("Buyout cancelled.")
            self:Touch()
        end,
        onFailed = function(message)
            if not self.actionAwaitingConfirm then
                return
            end
            clearAction()
            self.lastError = "Buyout failed: " .. tostring(message or "confirmation unavailable")
            self:Notify(self.lastError, true)
            self:Touch()
        end,
        onCleaned = function()
            if self.actionAwaitingConfirm then
                clearAction()
            end
        end,
    }
    local shown = ns.ProtectedActions:ShowBuyoutPrompt(auctionID, amount, callbacks)
    if not shown and self.actionAwaitingConfirm then
        self:Notify("Blizzard buyout confirmation is unavailable.", true)
    end
    return shown == true
end

function Auction:PromptBid(auctionID, amount)
    if scanLocked() then
        return false
    end
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false
    end
    amount = math.floor(tonumber(amount) or 0)
    if not auctionID or amount < 1 then
        self:Notify("That auction has no valid price.", true)
        return false
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return false
    end
    if self.actionPending then
        self:Notify("An auction action is already pending.", true)
        return false
    end
    if not ns.ProtectedActions or not ns.ProtectedActions.ShowBidPrompt then
        self:Notify("Blizzard bid confirmation is unavailable.", true)
        return false
    end
    self:CancelDetailRefresh()
    self.actionPending = true
    self.actionAuctionID = auctionID
    self.actionKind = "bid"
    self.actionAwaitingConfirm = true
    self.actionWaitingForSent = nil
    self.lastError = nil
    local function clearAction()
        self.actionPending = false
        self.actionAuctionID = nil
        self.actionKind = nil
        self.actionAwaitingConfirm = false
        self.actionWaitingForSent = nil
        self.actionTimerToken = (self.actionTimerToken or 0) + 1
    end
    local callbacks = {
        onAccepted = function(confirmedID)
            if
                self.actionAuctionID == nil
                or tostring(self.actionAuctionID) ~= tostring(confirmedID)
                or not self.actionAwaitingConfirm
            then
                return
            end
            self.actionAwaitingConfirm = false
            self.lastError = nil
            self:Notify("Bid sent; refreshing...")
            if ns.Throttle and ns.Throttle:IsQueued() then
                self.actionWaitingForSent = true
            else
                self.actionWaitingForSent = nil
                self:ArmActionFallback()
            end
            self:Touch()
        end,
        onCancelled = function()
            if not self.actionAwaitingConfirm then
                return
            end
            clearAction()
            self:Notify("Bid cancelled.")
            self:Touch()
        end,
        onFailed = function(message)
            if not self.actionAwaitingConfirm then
                return
            end
            clearAction()
            self.lastError = "Bid failed: " .. tostring(message or "confirmation unavailable")
            self:Notify(self.lastError, true)
            self:Touch()
        end,
        onCleaned = function()
            if self.actionAwaitingConfirm then
                clearAction()
            end
        end,
    }
    local shown = ns.ProtectedActions:ShowBidPrompt(auctionID, amount, callbacks)
    if not shown and self.actionAwaitingConfirm then
        self:Notify("Blizzard bid confirmation is unavailable.", true)
    end
    return shown == true
end

function Auction:PlaceBid(auctionID, amount, kind)
    if kind == "buyout" then
        return self:PromptBuyout(auctionID, amount)
    end
    return self:PromptBid(auctionID, amount)
end

function Auction:OnEvent(event, ...)
    if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        if not self.active or self.mode ~= "browse" then
            return
        end
        if self.pending ~= "browse" then
            self:NoteIgnoredBrowseEvent()
            return
        end
        local token
        if #self.browseRequests > 0 then
            token = table.remove(self.browseRequests, 1)
        end
        if token and self.pendingBrowseToken and token ~= self.pendingBrowseToken then
            self:NoteIgnoredBrowseEvent()
            return
        end
        if token and token == self.pendingBrowseToken then
            self.pendingBrowseToken = nil
        end
        self:ClearPending()
        self.lastError = nil
        if self.lastBrowseQuery then
            self.lastBrowseQueryAt = nowSeconds()
        end
        if self.browseQueued then
            local queued = self.browseQueued
            local queuedForce = self.browseQueuedForce
            self.browseQueued = nil
            self.browseQueuedForce = nil
            self.diagnostics = self.diagnostics or {}
            self.diagnostics.supersededSearches = (self.diagnostics.supersededSearches or 0) + 1
            self:Search(queued, queuedForce)
            return
        end
        self.rows = {}
        self:MarkRowsChanged()
        self.browseRowsByItemID = nil
        local ok, results = call("GetBrowseResults")
        self:SetBrowseResults((ok and type(results) == "table") and results or {}, false)
        self:Changed(true)
        if ns.Actions and ns.Actions.OnAuctionResults then
            ns.Actions:OnAuctionResults("browse")
        end
        if #self.rows == 0 then
            self:Notify("No results.")
        else
            self:Notify(string.format("%d results.", #self.rows))
        end
        if ns.Memory and type(ns.Memory.ScheduleSearchGC) == "function" then
            pcall(ns.Memory.ScheduleSearchGC, ns.Memory)
        end
        return
    end

    if event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        if not self.active or self.mode ~= "browse" then
            return
        end
        if self.pending ~= "more" then
            self:NoteIgnoredBrowseEvent()
            return
        end
        self:ClearPending()
        self.lastError = nil
        local ok, results = call("GetBrowseResults")
        self:SetBrowseResults((ok and type(results) == "table") and results or {}, true)
        self:Changed(false)
        return
    end

    if event == "AUCTION_HOUSE_BROWSE_FAILURE" then
        if not self.active or self.mode ~= "browse" or not self.pending then
            return
        end
        self:ResetBrowseRequests()
        self:ClearPending()
        if self.browseQueued then
            local queued = self.browseQueued
            local queuedForce = self.browseQueuedForce
            self.browseQueued = nil
            self.browseQueuedForce = nil
            self:Search(queued, queuedForce)
            return
        end
        self.lastError = "Auction house browse failed."
        self:Notify(self.lastError, true)
        if ns.Actions and ns.Actions.OnAuctionFailed then
            ns.Actions:OnAuctionFailed("browse", self.lastError)
        end
        self:Touch()
        return
    end

    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "COMMODITY_SEARCH_RESULTS_ADDED" then
        local itemID = ...
        if not self.active or self.mode ~= "detail" or not self.detail then
            return
        end
        if type(itemID) == "number" and tonumber(itemID) ~= self.detail.itemID then
            return
        end
        if self.itemBuyout and self.pending == "detail" and self.pendingDetailReason == "buyout-refresh" then
            self:ClearPending()
            self.lastError = nil
            self.detail.isCommodity = true
            self:BuildRows()
            self:Changed(true)
            self:ApplyItemBuyoutRefresh()
            return
        end
        if not self.pending then
            return
        end
        self.detail.isCommodity = true
        local detailReason = self.pendingDetailReason
        self:ClearPending()
        self.lastError = nil
        self:BuildRows()
        if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
            self:RecordHistoryView()
        end
        if
            event == "COMMODITY_SEARCH_RESULTS_UPDATED"
            and #self.rows == 0
            and detailReason == "action"
        then
            local name = self.detail and self.detail.name or "that item"
            self:Changed(true)
            self:Notify("Refreshing listings for " .. tostring(name) .. "...")
            self:ScheduleDetailRefresh("verify")
            return
        end
        if ns.Actions and ns.Actions.OnDetailRows then
            ns.Actions:OnDetailRows(self.detail, self.rows)
        end
        self:Changed(event == "COMMODITY_SEARCH_RESULTS_UPDATED")
        if ns.Actions and ns.Actions.OnAuctionResults then
            ns.Actions:OnAuctionResults("detail")
        end
        if #self.rows == 0 then
            if detailReason == "verify" then
                local name = self.detail and self.detail.name or "that item"
                self:Notify(
                    "No lots found for " .. tostring(name) .. ". Backspace returns to results.",
                    false
                )
            else
                self:Notify("No commodity lots found.")
            end
        else
            self:Notify(string.format("%d commodity lots.", #self.rows))
        end
        return
    end

    if event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED" then
        local itemKey = ...
        if not self.active or self.mode ~= "detail" or not self.detail then
            return
        end
        if type(itemKey) == "table" and itemKeyString(itemKey) ~= self.detail.keyString then
            return
        end
        if self.itemBuyout and self.pending == "detail" and self.pendingDetailReason == "buyout-refresh" then
            self:ClearPending()
            self.lastError = nil
            self.detail.isCommodity = false
            self:BuildRows()
            self:Changed(true)
            self:ApplyItemBuyoutRefresh()
            return
        end
        if not self.pending then
            return
        end
        self.detail.isCommodity = false
        local detailReason = self.pendingDetailReason
        self:ClearPending()
        self.lastError = nil
        self:BuildRows()
        if event == "ITEM_SEARCH_RESULTS_UPDATED" then
            self:RecordHistoryView()
        end
        if
            event == "ITEM_SEARCH_RESULTS_UPDATED"
            and #self.rows == 0
            and detailReason == "action"
        then
            local name = self.detail and self.detail.name or "that item"
            self:Changed(true)
            self:Notify("Refreshing listings for " .. tostring(name) .. "...")
            self:ScheduleDetailRefresh("verify")
            return
        end
        self:Changed(event == "ITEM_SEARCH_RESULTS_UPDATED")
        if ns.Actions and ns.Actions.OnAuctionResults then
            ns.Actions:OnAuctionResults("detail")
        end
        if #self.rows == 0 then
            if detailReason == "verify" then
                local name = self.detail and self.detail.name or "that item"
                self:Notify(
                    "No lots found for " .. tostring(name) .. ". Backspace returns to results.",
                    false
                )
            else
                self:Notify("No item lots found.")
            end
        else
            self:Notify(string.format("%d item lots.", #self.rows))
        end
        return
    end

    if event == "COMMODITY_PRICE_UPDATED" then
        local unitPrice, totalPrice = ...
        if not self.purchase then
            return
        end
        local quote = {
            itemID = self.purchase.itemID,
            quantity = self.purchase.quantity,
            unitPrice = tonumber(unitPrice) or 0,
            totalPrice = tonumber(totalPrice) or 0,
            name = self.purchase.name,
            source = self.purchase.source,
            lotCount = self.purchase.lotCount,
            minPrice = self.purchase.minPrice,
            maxPrice = self.purchase.maxPrice,
            estimatedTotal = self.purchase.estimatedTotal,
        }
        local guard = self.quoteGuard
        self.quote = quote
        if ns.Actions and ns.Actions.CheckQuote then
            if not ns.Actions:CheckQuote(guard, quote) then
                return
            end
            if guard then
                self.purchase.context = guard
            end
        end
        self:Notify("Price quote received.")
        if ns.UI and ns.UI.ShowCommodityQuote then
            ns.UI:ShowCommodityQuote(quote)
        end
        self:Touch()
        return
    end

    if event == "COMMODITY_PRICE_UNAVAILABLE" then
        if self.purchase then
            local context = self.purchase.context or self.quoteGuard
            call("CancelCommoditiesPurchase")
            self.purchase = nil
            self.quote = nil
            self.quoteGuard = nil
            self:Notify("That commodity is no longer available.", true)
            if context and ns.Actions and ns.Actions.OnPurchaseFailed then
                ns.Actions:OnPurchaseFailed(context, "commodity no longer available")
            end
            self:Touch()
        end
        return
    end

    if event == "COMMODITY_PURCHASE_SUCCEEDED" then
        local purchase = self.purchase
        local context = (purchase and purchase.context) or self.quoteGuard
        local quote = self.quote
        self.purchase = nil
        self.quote = nil
        self:Notify("Commodity purchase complete.")
        if ns.Scan and ns.Scan.NotifyAuctionAction then
            ns.Scan:NotifyAuctionAction()
        end
        if context and ns.Actions and ns.Actions.OnPurchaseSucceeded then
            ns.Actions:OnPurchaseSucceeded(context, quote)
        end
        self:Touch()
        self:ScheduleDetailRefresh("action", 0.6)
        return
    end

    if event == "COMMODITY_PURCHASE_FAILED" then
        local context = (self.purchase and self.purchase.context) or self.quoteGuard
        self.purchase = nil
        self.quote = nil
        self.quoteGuard = nil
        self:Notify("Commodity purchase failed.", true)
        if context and ns.Actions and ns.Actions.OnPurchaseFailed then
            ns.Actions:OnPurchaseFailed(context, "purchase failed")
        end
        self:Touch()
        return
    end

    if event == "ITEM_KEY_ITEM_INFO_RECEIVED" then
        local itemID = ...
        local keys = {}
        for key, waiter in pairs(self.keyWaiters) do
            if waiter.itemKey.itemID == itemID then
                keys[#keys + 1] = key
            end
        end
        for _, key in ipairs(keys) do
            self:TryKeyInfo(key)
        end
        if self.active then
            local detailRelevant = self.mode == "detail"
                and self.detail ~= nil
                and tonumber(self.detail.itemID) == tonumber(itemID)
            if detailRelevant or (self.mode == "browse" and self.browseNeedsInfoRebuild) then
                self:BuildRows()
                self:Changed(false)
                if
                    self.mode == "browse"
                    and not self.browseNeedsInfoRebuild
                    and ns.Actions
                    and ns.Actions.OnAuctionResults
                then
                    ns.Actions:OnAuctionResults("browse")
                end
            end
        end
        return
    end

    if event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        local itemID, success = ...
        if type(itemID) == "number" then
            if self.pendingItemMetaLoads then
                self.pendingItemMetaLoads[itemID] = nil
            end
            if success == false then
                self.failedItemMeta = self.failedItemMeta or {}
                self.failedItemMeta[itemID] = true
            else
                if self.failedItemMeta then
                    self.failedItemMeta[itemID] = nil
                end
                self:RemoveCache("itemMeta", itemID)
                if ns.UI and type(ns.UI.NoteItemInfoReceived) == "function" then
                    pcall(ns.UI.NoteItemInfoReceived, ns.UI, itemID)
                end
                if self.active and (self.mode == "browse" or self.mode == "detail") then
                    self:QueueItemInfoRefresh(itemID)
                end
            end
        end
        return
    end

    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local addonName, functionName = ...
        if ns.ProtectedActions and ns.ProtectedActions:IsBlockedAuctionAction(addonName, functionName) then
            local detail = functionName ~= nil and safeText(functionName) or ""
            if self.ownCancel then
                self:AbortOwnCancel("Protected auction action was blocked by the client.", true)
                return
            end
            if self.itemBuyout then
                local reason = "Protected auction action was blocked by the client"
                if detail ~= "" and detail ~= "nil" then
                    reason = reason .. " (" .. detail .. ")"
                end
                self.lastError = "Protected auction action was blocked by the client."
                self:AbortItemBuyout(reason, true)
                if self.active and self.mode == "detail" and self.detail then
                    self:ScheduleDetailRefresh("action")
                end
                return
            end
            if self.actionPending then
                local reason = "Protected auction action was blocked by the client."
                if detail ~= "" and detail ~= "nil" then
                    reason = "Protected auction action was blocked by the client (" .. detail .. ")."
                end
                self.actionPending = false
                self.actionAuctionID = nil
                self.actionKind = nil
                self.actionAwaitingConfirm = false
                self.actionWaitingForSent = nil
                self.actionTimerToken = (self.actionTimerToken or 0) + 1
                if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
                    ns.ProtectedActions:ClearBuyout()
                end
                if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                    ns.ProtectedActions:ClearBid()
                end
                self.lastError = reason
                self:Notify(reason, true)
                self:ScheduleDetailRefresh("action")
                self:Touch()
                return
            end
        end
        return
    end

    if event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        local auctionID = ...
        if self.itemBuyout then
            self:OnItemBuyoutSettled(auctionID)
            return
        end
        if self.actionPending and self.actionKind ~= "bid" and not self.actionAwaitingConfirm then
            local key = auctionID ~= nil and (tonumber(auctionID) or auctionID) or nil
            local expected = self.actionAuctionID ~= nil
                    and (tonumber(self.actionAuctionID) or self.actionAuctionID)
                or nil
            if key ~= nil and expected ~= nil and key == expected then
                self.actionPending = false
                self.actionAuctionID = nil
                self.actionKind = nil
                self.actionAwaitingConfirm = false
                self.actionWaitingForSent = nil
                self.actionTimerToken = (self.actionTimerToken or 0) + 1
                self.lastError = nil
                self:Notify("Auction action completed.")
                if ns.Scan and ns.Scan.NotifyAuctionAction then
                    ns.Scan:NotifyAuctionAction()
                end
                self:ScheduleDetailRefresh("action")
                self:Touch()
            end
        end
        return
    end

    if event == "AUCTION_HOUSE_SHOW_ERROR" then
        local errorValue = ...
        local message
        if type(errorValue) == "number" then
            local enum = rawget(_G, "Enum")
            local errors = enum and enum.AuctionHouseError
            if type(errors) == "table" then
                for name, value in pairs(errors) do
                    if value == errorValue then
                        message = tostring(name)
                        break
                    end
                end
            end
            if not message then
                message = "error " .. tostring(errorValue)
            end
        elseif errorValue ~= nil then
            message = safeText(errorValue)
        end
        if not message or message == "" then
            message = "unknown error"
        end
        self.lastError = message
        if self.itemBuyout then
            self:AbortItemBuyout("the auction house reported: " .. message, true)
            if self.active and self.mode == "detail" and self.detail then
                self:ScheduleDetailRefresh("action")
            end
            return
        end
        if self.actionPending then
            self.actionPending = false
            self.actionAuctionID = nil
            self.actionKind = nil
            self.actionAwaitingConfirm = false
            self.actionWaitingForSent = nil
            self.actionTimerToken = (self.actionTimerToken or 0) + 1
            if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
                ns.ProtectedActions:ClearBuyout()
            end
            if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                ns.ProtectedActions:ClearBid()
            end
            self:Notify("Auction action failed: " .. message, true)
            self:ScheduleDetailRefresh("action")
            self:Touch()
            return
        end
        return
    end

    if event == "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION" then
        local _, text, auctionID = ...
        local message = text ~= nil and safeText(text) or nil
        local key = auctionID ~= nil and (tonumber(auctionID) or auctionID) or nil
        if message and message ~= "" then
            if self.itemBuyout then
                local job = self.itemBuyout
                local applies = key == nil or (job.pending and job.pending[key] ~= nil)
                if applies then
                    self.lastError = message
                    self:AbortItemBuyout("the auction house reported: " .. message, true)
                    if self.active and self.mode == "detail" and self.detail then
                        self:ScheduleDetailRefresh("action")
                    end
                    return
                end
            end
            if self.actionPending then
                local expected = self.actionAuctionID ~= nil
                        and (tonumber(self.actionAuctionID) or self.actionAuctionID)
                    or nil
                local applies = key == nil or (expected ~= nil and key == expected)
                if applies then
                    self.actionPending = false
                    self.actionAuctionID = nil
                    self.actionKind = nil
                    self.actionAwaitingConfirm = false
                    self.actionWaitingForSent = nil
                    self.actionTimerToken = (self.actionTimerToken or 0) + 1
                    if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
                        ns.ProtectedActions:ClearBuyout()
                    end
                    if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                        ns.ProtectedActions:ClearBid()
                    end
                    self.lastError = message
                    self:Notify("Auction action failed: " .. message, true)
                    self:ScheduleDetailRefresh("action")
                    self:Touch()
                    return
                end
            end
        end
        return
    end

    if event == "AUCTION_CANCELED" then
        local auctionID = ...
        if self:OnOwnAuctionCanceled(auctionID) then
            return
        end
    end

    if event == "BIDS_UPDATED" or event == "AUCTION_CANCELED" then
        -- BIDS_UPDATED never settles a buyout; it only completes a single bid.
        if event == "BIDS_UPDATED" and self.actionPending and self.actionKind == "bid" and not self.actionAwaitingConfirm then
            self.actionPending = false
            self.actionAuctionID = nil
            self.actionKind = nil
            self.actionAwaitingConfirm = false
            self.actionWaitingForSent = nil
            self.actionTimerToken = (self.actionTimerToken or 0) + 1
            self.lastError = nil
            self:Notify("Auction action completed.")
            if ns.Scan and ns.Scan.NotifyAuctionAction then
                ns.Scan:NotifyAuctionAction()
            end
            self:ScheduleDetailRefresh("action")
        end
        self:Touch()
        return
    end

    if event == "UI_ERROR_MESSAGE" then
        local message = safeText(...)
        if not message or message == "" then
            return
        end
        if self.ownCancel then
            self.lastError = message
            self:AbortOwnCancel(message, true)
            return
        end
        if self.itemBuyout then
            self.lastError = message
            self:AbortItemBuyout("the auction house reported: " .. message, true)
            return
        end
        local hadAction = self.actionPending
        if hadAction then
            self.actionPending = false
            self.actionAuctionID = nil
            self.actionKind = nil
            self.actionAwaitingConfirm = false
            self.actionWaitingForSent = nil
            self.actionTimerToken = (self.actionTimerToken or 0) + 1
            if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
                ns.ProtectedActions:ClearBuyout()
            end
            if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                ns.ProtectedActions:ClearBid()
            end
        end
        if self.pending or self.purchase or hadAction then
            self.lastError = message
            self:Notify(message, true)
            if self.pending and message:lower():find("database", 1, true) then
                self:ClearPending()
            end
            self:Touch()
        end
        return
    end

    if event == "CHAT_MSG_SYSTEM" then
        local message = safeText(...)
        if not message then
            return
        end
        if self.actionPending and message ~= "" then
            self.lastError = nil
        end
        return
    end

    if event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        self:ResetThrottleTracking()
        self:Touch()
        return
    end

    if
        event == "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED"
        or event == "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED"
        or event == "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT"
        or event == "AUCTION_HOUSE_NEW_BID_RECEIVED"
    then
        self:Touch()
    end
end

