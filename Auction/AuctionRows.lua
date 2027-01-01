local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

local call = ns.Compat.CallAuction
local scanLocked = ns.Compat.ScanLocked
local trim = ns.Compat.Trim

local internal = Auction.internal or {}
local itemKeyString = internal.itemKeyString

local formatSeconds = ns.Compat.FormatSeconds
local formatTime = ns.Compat.FormatAuctionTime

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
