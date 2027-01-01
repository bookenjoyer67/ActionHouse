local ADDON_NAME, ns = ...
local History = ns.History or {}
ns.History = History

local internal = History.internal or {}
History.internal = internal

local SAMPLE_STRIDE = internal.SAMPLE_STRIDE
local MAX_SCAN_ITEMS = 250
local normalizeRecord = internal.normalizeRecord
local sampleCount = internal.sampleCount
local itemKeyFromKey = internal.itemKeyFromKey

function History:PriceFromAuctionator(itemID, itemKey)
    local Auctionator = ns.Market
    if not Auctionator or not Auctionator:Available() or type(Auctionator.Price) ~= "function" then
        return nil
    end
    local info = Auctionator:Price(itemID, { itemKey = itemKey })
    if info and tonumber(info.price) and tonumber(info.price) > 0 then
        local price = tonumber(info.price)
        return price, price
    end
    return nil
end

function History:ImportAuctionatorHistory(itemID, itemKey, name, opts)
    local Auctionator = ns.Market
    if not Auctionator or not Auctionator:Available() or type(Auctionator.History) ~= "function" then
        return 0, 0
    end
    opts = opts or {}
    local entries = Auctionator:History(itemID, {
        itemKey = itemKey,
        itemLink = opts.itemLink,
        dbKey = opts.dbKey,
    })
    if type(entries) ~= "table" or #entries == 0 then
        return 0, 0
    end
    local store = self:EnsureDB()
    if not store then
        return 0, 0
    end
    local key = self:KeyFor(itemID, itemKey)
    if not key then
        return 0, 0
    end
    local now = self:Now()
    local recorded = 0
    local considered = 0
    for _, entry in ipairs(entries) do
        local low = tonumber(entry.min or entry.minSeen)
        local dayStart = tonumber(entry.dayStart)
        if low and low > 0 and dayStart then
            considered = considered + 1
            local record = self:GetRecordByKey(key)
            local duplicate = false
            if record then
                normalizeRecord(record)
                local packed = record.packed
                local count = sampleCount(record)
                for index = 1, count do
                    local stamp = tonumber(packed[(index - 1) * SAMPLE_STRIDE + 1]) or 0
                    if stamp >= dayStart and stamp < dayStart + 86400 then
                        duplicate = true
                        break
                    end
                end
            end
            if not duplicate then
                local stamp = math.min(now, dayStart + 43200)
                if stamp < dayStart then
                    stamp = dayStart
                end
                if stamp < 1 then
                    stamp = dayStart + 43200
                end
                local _, added = self:Record(itemID, {
                    t = stamp,
                    min = low,
                    market = low,
                    qty = tonumber(entry.qty) or 0,
                    count = 0,
                    src = "auctionator",
                    name = name,
                }, {
                    key = key,
                    itemKey = itemKey,
                    name = name,
                    coalesce = 0,
                    outOfOrder = true,
                    deferLimit = true,
                })
                if added then
                    recorded = recorded + 1
                end
            end
        end
    end
    if not opts.deferLimit then
        self:EnforceItemLimit(nil)
    end
    return recorded, considered
end

function History:SyncAuctionator(scope)
    scope = tostring(scope or "tracked"):lower()
    local Auctionator = ns.Market
    local result = { checked = 0, updated = 0, samples = 0, scope = scope }
    if not Auctionator or not Auctionator:Available() then
        return result
    end
    local candidates = {}
    local seen = {}
    local function add(itemID, itemKey, name, opts)
        itemID = tonumber(itemID)
        if not itemID or itemID <= 0 then
            return
        end
        opts = opts or {}
        local key = self:KeyFor(itemID, itemKey)
        if not key or seen[key] then
            return
        end
        seen[key] = true
        candidates[#candidates + 1] = {
            key = key,
            itemID = itemID,
            itemKey = itemKey,
            name = name,
            itemLink = opts.itemLink,
            dbKey = opts.dbKey,
        }
    end

    if scope == "all" and type(Auctionator.AllHistoryKeys) == "function" then
        for _, entry in ipairs(Auctionator:AllHistoryKeys(true)) do
            add(entry.itemID, nil, nil, { dbKey = entry.dbKey })
        end
    end

    local store = self:EnsureDB()
    if store then
        for key, record in pairs(store.items) do
            add(record.itemID, record.itemKey, record.name, { key = key })
        end
    end
    if ns.Targets and type(ns.Targets.List) == "function" then
        for _, target in ipairs(ns.Targets:List()) do
            add(target.itemID, nil, target.name)
        end
    end
    if ns.Kits and type(ns.Kits.List) == "function" then
        for _, kit in ipairs(ns.Kits:List()) do
            for _, component in ipairs(kit.components or {}) do
                add(component.itemID, nil, component.name)
            end
        end
    end
    if ns.Actions and type(ns.Actions.ListRules) == "function" then
        local ok, rules = pcall(ns.Actions.ListRules, ns.Actions)
        if ok and type(rules) == "table" then
            for _, rule in ipairs(rules) do
                add(rule.itemID, nil, rule.name)
            end
        end
    end
    if ns.Auction and type(ns.Auction.GetRows) == "function" then
        for _, row in ipairs(ns.Auction:GetRows() or {}) do
            if tonumber(row.itemID) then
                add(row.itemID, row.itemKey, row.name, { itemLink = row.itemLink })
            end
        end
    end

    table.sort(candidates, function(left, right)
        return (left.itemID or 0) < (right.itemID or 0)
    end)
    for _, candidate in ipairs(candidates) do
        result.checked = result.checked + 1
        local added = self:ImportAuctionatorHistory(candidate.itemID, candidate.itemKey, candidate.name, {
            itemLink = candidate.itemLink,
            dbKey = candidate.dbKey,
            deferLimit = true,
        })
        if added > 0 then
            result.updated = result.updated + 1
            result.samples = result.samples + added
        end
    end
    self:EnforceItemLimit(nil)
    return result
end

function History:RecordScan()
    local store = self:EnsureDB()
    if not store then
        return 0
    end
    local candidates = {}
    local seen = {}
    local function addCandidate(key, itemID, itemKey, name, itemLink)
        itemID = tonumber(itemID)
        if not itemID then
            return
        end
        local candidateKey = key or self:KeyFor(itemID, itemKey)
        if not candidateKey or seen[candidateKey] then
            return
        end
        seen[candidateKey] = true
        candidates[#candidates + 1] = {
            key = candidateKey,
            itemID = itemID,
            itemKey = itemKey or itemKeyFromKey(candidateKey),
            name = name,
            itemLink = itemLink,
        }
    end
    for key, record in pairs(store.items) do
        addCandidate(key, record.itemID, record.itemKey, record.name)
    end
    if ns.Auction and type(ns.Auction.GetRows) == "function" then
        for _, row in ipairs(ns.Auction:GetRows() or {}) do
            if type(row.itemKey) == "table" then
                addCandidate(nil, row.itemID, row.itemKey, row.name, row.itemLink)
            elseif tonumber(row.itemID) then
                addCandidate(nil, row.itemID, nil, row.name, row.itemLink)
            end
        end
    end
    table.sort(candidates, function(left, right)
        return (left.itemID or 0) < (right.itemID or 0)
    end)

    local now = self:Now()
    local recorded = 0
    for index, candidate in ipairs(candidates) do
        if index > MAX_SCAN_ITEMS then
            break
        end
        local minPrice, marketPrice = self:PriceFromAuctionator(candidate.itemID, candidate.itemKey)
        if minPrice then
            local _, added = self:Record(candidate.itemID, {
                t = now,
                min = minPrice,
                market = marketPrice or minPrice,
                src = "scan",
                name = candidate.name,
            }, {
                key = candidate.key,
                itemKey = candidate.itemKey,
                name = candidate.name,
                deferLimit = true,
            })
            if added then
                recorded = recorded + 1
            end
        end
        local imported = self:ImportAuctionatorHistory(candidate.itemID, candidate.itemKey, candidate.name, {
            itemLink = candidate.itemLink,
            deferLimit = true,
        })
        recorded = recorded + (tonumber(imported) or 0)
    end
    self:EnforceItemLimit(nil)
    return recorded
end

local function weightedMedian(prices)
    local totalQty = 0
    for _, entry in ipairs(prices) do
        totalQty = totalQty + (entry.qty or 0)
    end
    if totalQty <= 0 then
        return nil
    end
    table.sort(prices, function(left, right)
        return left.price < right.price
    end)
    local half = totalQty / 2
    local running = 0
    for _, entry in ipairs(prices) do
        running = running + (entry.qty or 0)
        if running >= half then
            return entry.price
        end
    end
    return prices[#prices].price
end

local function medianOfSorted(sorted)
    local n = #sorted
    if n == 0 then
        return nil
    end
    if n % 2 == 1 then
        return sorted[(n + 1) / 2]
    end
    return (sorted[n / 2] + sorted[n / 2 + 1]) / 2
end

function History:RecordView(itemID, itemKey, rows, isCommodity, name)
    if type(rows) ~= "table" or #rows == 0 then
        return nil
    end
    local entries = {}
    local totalQty = 0
    local itemPrices = {}
    if isCommodity then
        for _, row in ipairs(rows) do
            local price = tonumber(row.price or row.unitPrice)
            local qty = tonumber(row.qty or row.quantity) or 0
            if price and price > 0 then
                entries[#entries + 1] = { price = price, qty = math.max(1, qty) }
                totalQty = totalQty + qty
            end
        end
    else
        for _, row in ipairs(rows) do
            local buyout = tonumber(row.buyout)
            local price = tonumber(row.price or row.bid)
            local chosen = buyout and buyout > 0 and buyout or price
            local qty = tonumber(row.qty or row.quantity) or 1
            if chosen and chosen > 0 then
                entries[#entries + 1] = { price = chosen, qty = math.max(1, qty) }
                itemPrices[#itemPrices + 1] = chosen
                totalQty = totalQty + qty
            end
        end
    end
    local count = #entries
    if count == 0 then
        return nil
    end
    local minPrice, marketPrice
    if isCommodity then
        minPrice = entries[1].price
        for _, entry in ipairs(entries) do
            if entry.price < minPrice then
                minPrice = entry.price
            end
        end
        marketPrice = weightedMedian(entries)
    else
        table.sort(itemPrices)
        minPrice = itemPrices[1]
        marketPrice = medianOfSorted(itemPrices)
    end
    return self:Record(itemID, {
        min = minPrice,
        market = marketPrice or minPrice,
        qty = totalQty,
        count = count,
        src = "view",
        name = name,
    }, {
        itemKey = itemKey,
        name = name,
    })
end
