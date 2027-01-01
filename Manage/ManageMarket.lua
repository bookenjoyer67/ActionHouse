local ADDON_NAME, ns = ...
local Manage = ns.Manage or {}

ns.Manage = Manage

local call = ns.Compat.CallAuction
local nowSeconds = ns.Compat.Now

local internal = Manage.internal or {}
Manage.internal = internal

local MARKET_LABEL = {
    undercut = "undercut",
    competitive = "competitive",
    best = "best deals anywhere",
    pending = "checking",
    none = "no data",
}

local MARKET_TTL = 30
local MARKET_TIMEOUT = 10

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

internal.ownedMarketPrice = ownedMarketPrice
internal.ownedMarketKey = ownedMarketKey

function Manage:SetOwnedMarketRow(row, code, price, other, checkedAt)
    row.marketCode = code
    row.marketLabel = MARKET_LABEL[code] or code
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
        if not internal.isTerminalOwnedStatus(row.status) and ownedMarketPrice(row) then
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
        row.marketDetail = nil
        if not internal.isTerminalOwnedStatus(row.status) then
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
    return scan
end

function Manage:ResetOwnedMarket()
    self.marketScan = nil
    self.marketCheckScheduled = false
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
        if not internal.isTerminalOwnedStatus(ownedRow.status) then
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
    for ownPrice in pairs(ownByPrice) do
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
    local sent = call("SendSearchQuery", itemKey, sorts, not isCommodity)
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
    if self.marketCheckScheduled then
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
        if not ns.Compat:IsAuctionHouseOpen() then
            return
        end
        local nowValue = nowSeconds()
        self.marketResults = self.marketResults or {}
        local targets = {}
        local nextWait
        local seen = {}
        for _, row in ipairs(self.ownedRows or {}) do
            if not internal.isTerminalOwnedStatus(row.status) and ownedMarketPrice(row) then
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
        local ownedBusy = self.pendingKind ~= nil or self.cancelJob ~= nil
        local actionsBusy = ns.Actions ~= nil and (ns.Actions.job ~= nil or ns.Actions.observe ~= nil or ns.Actions.activeBuy ~= nil)
        local auctionBusy = not ownedBusy
            and ns.Auction ~= nil
            and type(ns.Auction.IsQueryPending) == "function"
            and ns.Auction:IsQueryPending()
        local busyReason
        if actionsBusy or auctionBusy then
            busyReason = "auction house busy"
        elseif ownedBusy then
            busyReason = "owned query running"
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
