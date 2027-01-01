local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

local SAME_QUERY_REFRESH_WINDOW = 2

local call = ns.Compat.CallAuction
local scanLocked = ns.Compat.ScanLocked
local nowSeconds = ns.Compat.Now
local trim = ns.Compat.Trim

local internal = Auction.internal or {}
local sameValue = internal.sameValue

local enumSort = ns.Compat.AuctionSort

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
