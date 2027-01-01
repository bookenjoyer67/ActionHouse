local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local dealUniverseBaseCache = nil
local dealUniverseSnapshotCache = nil
local buyRowsSnapshotCache = nil
local itemMetaSnapshotCache = nil

local function copySimpleTable(source)
    if type(source) ~= "table" then
        return nil
    end
    local copy = {}
    for key, value in pairs(source) do
        if type(value) ~= "table" and type(value) ~= "function" then
            copy[key] = value
        end
    end
    return copy
end

local function currentHistoryRevision()
    local History = ns.History
    return History and type(History.Revision) == "function" and History:Revision() or 0
end

local function currentHistoryBucket()
    local History = ns.History
    return History and type(History.Now) == "function" and math.floor((tonumber(History:Now()) or 0) / 60) or 0
end

local function currentMarketRevision()
    local Market = ns.Market
    return Market and type(Market.Revision) == "function" and Market:Revision() or 0
end

local function currentItemMetaRevision()
    local Auction = ns.Auction
    return Auction and type(Auction.ItemMetaRevision) == "function" and Auction:ItemMetaRevision() or 0
end

local function currentBuyRowsRevision()
    local Auction = ns.Auction
    return Auction and type(Auction.RowsRevision) == "function" and Auction:RowsRevision() or 0
end

local function cachedItemMeta(itemID)
    itemID = tonumber(itemID)
    if not itemID then
        return nil
    end
    local Auction = ns.Auction
    if not Auction or type(Auction.GetItemMeta) ~= "function" then
        return nil
    end
    local revision = currentItemMetaRevision()
    local cache = itemMetaSnapshotCache
    if not cache or cache.key ~= revision then
        cache = { key = revision, byID = {} }
        itemMetaSnapshotCache = cache
    end
    local value = cache.byID[itemID]
    if value ~= nil then
        return value == false and nil or value
    end
    local meta = Auction:GetItemMeta(itemID)
    cache.byID[itemID] = meta or false
    cache.key = currentItemMetaRevision()
    return meta
end

local BROWSE_SNAPSHOT_FIELDS = {
    "name",
    "itemID",
    "itemLink",
    "quality",
    "icon",
    "level",
    "qty",
    "quantity",
    "price",
    "buyout",
    "bid",
    "minBid",
    "time",
    "timeValue",
    "kind",
    "view",
    "status",
    "seller",
}

local function buyRowsSnapshotKey(source)
    return table.concat({
        tostring(source),
        tostring(currentBuyRowsRevision()),
        tostring(currentHistoryRevision()),
        tostring(currentMarketRevision()),
        tostring(currentItemMetaRevision()),
        tostring(currentHistoryBucket()),
    }, "|")
end

local function buildBuyRowsTemplate(source)
    local result = {}
    for _, row in ipairs(source) do
        if type(row) == "table" then
            local copy = {}
            for _, field in ipairs(BROWSE_SNAPSHOT_FIELDS) do
                copy[field] = row[field]
            end
            if type(row.itemKey) == "table" then
                copy.itemKey = copySimpleTable(row.itemKey)
            end
            copy.unitPrice = ns.Value and type(ns.Value.PriceForRow) == "function"
                    and ns.Value:PriceForRow(row)
                or tonumber(row.price)
                or tonumber(row.buyout)
                or 0
            if row.view == "item" and tonumber(row.buyout) and tonumber(row.buyout) > 0 then
                copy.unitPrice = tonumber(row.buyout)
            end
            local meta = cachedItemMeta(row.itemID)
            copy.vendorPrice = tonumber(meta and meta.vendorPrice) or 0
            local compare = ns.Value and type(ns.Value.Compare) == "function" and ns.Value:Compare(row) or nil
            if compare then
                copy.value = {
                    key = compare.key,
                    typical = compare.typical,
                    pct = compare.pct,
                    rounded = compare.rounded,
                    count = compare.count,
                    span = compare.span,
                    auctionatorCount = compare.auctionatorCount,
                }
                copy.valuePct = compare.pct
                copy.valueText = compare.label
            end
            result[#result + 1] = copy
        end
    end
    return result
end

local function getBuyRowsTemplate()
    local source = ns.Auction and type(ns.Auction.GetRows) == "function" and ns.Auction:GetRows() or {}
    local key = buyRowsSnapshotKey(source)
    local cached = buyRowsSnapshotCache
    if cached and cached.source == source and cached.key == key then
        return cached.rows, cached.key
    end
    local rows = buildBuyRowsTemplate(source)
    local finalKey = buyRowsSnapshotKey(source)
    buyRowsSnapshotCache = { source = source, key = finalKey, rows = rows }
    return rows, finalKey
end

local function copyBuyRowsSnapshotRow(source)
    local copy = {}
    for key, value in pairs(source) do
        if key == "itemKey" or key == "value" then
            copy[key] = copySimpleTable(value)
        else
            copy[key] = value
        end
    end
    return copy
end

function UI:GetBuyRowsSnapshot()
    local template = getBuyRowsTemplate()
    local result = {}
    for index, row in ipairs(template) do
        result[index] = copyBuyRowsSnapshotRow(row)
    end
    return result
end

local function summarySnapshot(summary)
    if not summary then
        return nil
    end
    local points = summary.points or {}
    local first = points[1]
    local last = points[#points]
    return {
        current = summary.current,
        median = summary.median,
        min = summary.min,
        max = summary.max,
        average = summary.average,
        count = summary.count,
        trend = summary.trend,
        slopePct = summary.slopePct,
        changePct = summary.changePct,
        volatility = summary.volatility,
        firstTime = first and first.t or nil,
        lastTime = last and last.t or nil,
        lastQty = last and last.qty or nil,
        firstPrice = first and first.min or nil,
        lastPrice = last and last.min or nil,
    }
end

local function summarizeSamples(samples, windowSeconds, now)
    if type(samples) ~= "table" or #samples == 0 then
        return nil
    end
    local summary = ns.History:SummarizeSamples(samples, {
        windowSeconds = windowSeconds,
        field = "min",
        now = now,
    })
    return summarySnapshot(summary)
end

local function auctionatorSamples(entries, now)
    local samples = {}
    for _, entry in ipairs(entries or {}) do
        local dayStart = tonumber(entry.dayStart)
        local price = tonumber(entry.min or entry.minSeen)
        if dayStart and price and price > 0 then
            local stamp = dayStart + 43200
            if stamp > now then
                stamp = now
            end
            samples[#samples + 1] = {
                t = stamp,
                min = price,
                market = price,
                qty = tonumber(entry.qty) or 0,
                count = 1,
                src = "auctionator",
            }
        end
    end
    table.sort(samples, function(left, right)
        return left.t < right.t
    end)
    return samples
end

local function auctionatorQuote(itemID, itemKey, dbKey)
    if not ns.Market or type(ns.Market.Price) ~= "function" or not ns.Market:Available() then
        return nil
    end
    local info = ns.Market:Price(itemID, {
        itemKey = itemKey,
        dbKey = dbKey,
    })
    if type(info) ~= "table" or not tonumber(info.price) then
        return nil
    end
    local ageDays = tonumber(info.age)
    return {
        price = tonumber(info.price),
        age = ageDays and ageDays * 86400 or 0,
        source = "auctionator",
        timestamp = nil,
    }
end

local function historyEntryFor(key, record, now)
    if not record then
        return nil
    end
    local itemID = tonumber(record.itemID)
    if not itemID then
        return nil
    end
    local recentSummary = ns.History:SummarizeKey(key, 7 * 86400, "min")
    local thirtySummary = ns.History:SummarizeKey(key, 30 * 86400, "min")
    local recent = summarySnapshot(recentSummary)
    local thirty = summarySnapshot(thirtySummary)
    if not recent and not thirty then
        return nil
    end
    local series = ns.History:SeriesForKey(key, 0, "min")
    local last = series[#series]
    local quote = auctionatorQuote(itemID, record.itemKey or nil, nil)
    if not quote and last then
        quote = {
            price = tonumber(last.min) or tonumber(last.market),
            qty = tonumber(last.qty) or 0,
            age = math.max(0, now - (tonumber(last.t) or now)),
            source = "history",
            timestamp = tonumber(last.t) or now,
        }
    end
    return {
        name = record.name or ("Item " .. tostring(itemID)),
        itemID = itemID,
        itemKey = copySimpleTable(record.itemKey),
        itemLink = nil,
        quality = nil,
        icon = nil,
        level = 0,
        kind = "item",
        status = "active",
        seller = "",
        vendorPrice = 0,
        quote = quote,
        history = {
            recent = recent,
            thirty = thirty,
            thirtyTypical = thirty and thirty.median or nil,
        },
    }
end

local function resetDealEntryMeta(entry, baseName)
    entry.name = baseName or entry.name
    entry.itemLink = nil
    entry.quality = nil
    entry.icon = nil
    entry.level = 0
    entry.itemType = nil
    entry.itemSubType = nil
    entry.equipLoc = nil
    entry.classID = nil
    entry.subclassID = nil
    entry.vendorPrice = 0
end

local function applyDealEntryMeta(entry, meta, baseName)
    if not meta then
        resetDealEntryMeta(entry, baseName)
        return
    end
    entry.name = meta.name or baseName or entry.name
    entry.itemLink = meta.link
    entry.quality = meta.quality or 1
    entry.icon = meta.icon
    entry.level = tonumber(meta.itemLevel) or 0
    entry.itemType = meta.itemType
    entry.itemSubType = meta.itemSubType
    entry.equipLoc = meta.equipLoc
    entry.classID = meta.classID
    entry.subclassID = meta.subclassID
    entry.vendorPrice = tonumber(meta.vendorPrice) or 0
end

local function syncDealUniverseBaseMeta(base)
    local revision = currentItemMetaRevision()
    if base.metaRevision == revision then
        return
    end
    local missingMeta = {}
    for index, entry in ipairs(base.list) do
        local itemID = tonumber(entry.itemID)
        local meta = cachedItemMeta(itemID)
        applyDealEntryMeta(entry, meta, base.names[index])
        if itemID and not meta then
            missingMeta[itemID] = true
        end
    end
    base.missingMeta = missingMeta
    base.metaRevision = currentItemMetaRevision()
end

local function getDealUniverseBase()
    local History = ns.History
    local Market = ns.Market
    if not History then
        return {
            key = "no-history",
            list = {},
            keys = {},
            names = {},
            missingMeta = {},
            metaRevision = currentItemMetaRevision(),
        }
    end
    local store = History:EnsureDB()
    local provider = Market and type(Market.Provider) == "function" and Market:Provider() or nil
    local marketRevision = Market and type(Market.Revision) == "function" and Market:Revision() or 0
    local cacheKey = string.format(
        "%s|%s|%s|%s",
        tostring(store),
        tostring(History:Revision()),
        tostring(provider),
        tostring(marketRevision)
    )
    local cached = dealUniverseBaseCache
    if cached and cached.key == cacheKey then
        syncDealUniverseBaseMeta(cached)
        return cached
    end
    local now = History:Now()
    local map = {}
    if store and type(store.items) == "table" then
        for key in pairs(store.items) do
            local record = History:GetRecordByKey(key)
            local entry = historyEntryFor(key, record, now)
            if entry then
                map[key] = entry
            end
        end
    end
    if Market and type(Market.AllHistoryKeys) == "function" and Market:Available() then
        for _, info in ipairs(Market:AllHistoryKeys(true) or {}) do
            local itemID = tonumber(info and info.itemID)
            if itemID then
                local dbKey = type(info.dbKey) == "string" and info.dbKey or nil
                local itemKey
                local levelID, level = tostring(dbKey or ""):match("^g:(%d+):(%d+)")
                if levelID then
                    itemKey = {
                        itemID = tonumber(levelID) or itemID,
                        itemLevel = tonumber(level) or 0,
                        itemSuffix = 0,
                        battlePetSpeciesID = 0,
                    }
                end
                local key = History:KeyFor(itemID, itemKey) or tostring(itemID)
                if not map[key] then
                    local entries = Market:History(itemID, { dbKey = dbKey, itemKey = itemKey })
                    local samples = auctionatorSamples(entries, now)
                    local recent = summarizeSamples(samples, 7 * 86400, now)
                    local thirty = summarizeSamples(samples, 30 * 86400, now)
                    if recent or thirty then
                        local last = samples[#samples]
                        local quote = auctionatorQuote(itemID, itemKey, dbKey)
                        if not quote and last then
                            quote = {
                                price = tonumber(last.min) or tonumber(last.market),
                                qty = tonumber(last.qty) or 0,
                                age = math.max(0, now - (tonumber(last.t) or now)),
                                source = "history",
                                timestamp = tonumber(last.t) or now,
                            }
                        end
                        map[key] = {
                            name = "Item " .. tostring(itemID),
                            itemID = itemID,
                            itemKey = itemKey,
                            itemLink = nil,
                            quality = nil,
                            icon = nil,
                            level = 0,
                            kind = "item",
                            status = "active",
                            seller = "",
                            vendorPrice = 0,
                            quote = quote,
                            history = {
                                recent = recent,
                                thirty = thirty,
                                thirtyTypical = thirty and thirty.median or nil,
                            },
                        }
                    end
                end
            end
        end
    end
    local list = {}
    local keys = {}
    local names = {}
    local index = 0
    for key, entry in pairs(map) do
        index = index + 1
        list[index] = entry
        keys[index] = key
        names[index] = entry.name
    end
    cached = {
        key = cacheKey,
        list = list,
        keys = keys,
        names = names,
        missingMeta = {},
        metaRevision = nil,
    }
    dealUniverseBaseCache = cached
    syncDealUniverseBaseMeta(cached)
    return cached
end

local function copyDealUniverseEntry(source)
    local entry = {}
    for key, value in pairs(source) do
        if key == "itemKey" then
            entry.itemKey = copySimpleTable(value)
        elseif key ~= "quote" and key ~= "history" then
            entry[key] = value
        end
    end
    entry.quote = copySimpleTable(source.quote)
    if source.history then
        entry.history = {
            recent = copySimpleTable(source.history.recent),
            thirty = copySimpleTable(source.history.thirty),
            thirtyTypical = source.history.thirtyTypical,
        }
    end
    return entry
end

local function shallowCopyDealEntry(source)
    local copy = {}
    for key, value in pairs(source) do
        copy[key] = value
    end
    return copy
end

local function setDealEntryBuyQuote(entry, row, now)
    entry.quote = {
        price = tonumber(row.unitPrice) or 0,
        qty = tonumber(row.qty or row.quantity) or 0,
        source = "buy",
        age = 0,
        timestamp = now,
    }
end

local function createLiveDealEntry(row, rowMeta, now)
    local entry = {
        name = (rowMeta and rowMeta.name) or row.name,
        itemID = row.itemID,
        itemKey = copySimpleTable(row.itemKey),
        itemLink = row.itemLink,
        quality = row.quality,
        icon = row.icon,
        level = rowMeta and tonumber(rowMeta.itemLevel) and tonumber(rowMeta.itemLevel) > 0
                and tonumber(rowMeta.itemLevel)
            or row.level,
        itemType = rowMeta and rowMeta.itemType or nil,
        itemSubType = rowMeta and rowMeta.itemSubType or nil,
        equipLoc = rowMeta and rowMeta.equipLoc or nil,
        classID = rowMeta and rowMeta.classID or nil,
        subclassID = rowMeta and rowMeta.subclassID or nil,
        kind = row.kind,
        status = row.status,
        seller = row.seller,
        vendorPrice = tonumber(row.vendorPrice) or 0,
        history = nil,
    }
    setDealEntryBuyQuote(entry, row, now)
    return entry
end

local function updateLiveDealEntry(entry, row, rowMeta, now)
    entry.name = (rowMeta and rowMeta.name) or row.name or entry.name
    entry.itemKey = copySimpleTable(row.itemKey) or entry.itemKey
    entry.itemLink = row.itemLink or entry.itemLink
    entry.quality = row.quality or entry.quality
    entry.icon = row.icon or entry.icon
    if rowMeta and tonumber(rowMeta.itemLevel) and tonumber(rowMeta.itemLevel) > 0 then
        entry.level = tonumber(rowMeta.itemLevel)
    else
        entry.level = row.level or entry.level
    end
    entry.kind = row.kind or entry.kind
    entry.status = row.status or entry.status
    entry.seller = row.seller or entry.seller
    if tonumber(row.vendorPrice) and tonumber(row.vendorPrice) > 0 then
        entry.vendorPrice = tonumber(row.vendorPrice)
    end
    setDealEntryBuyQuote(entry, row, now)
    return entry
end

local function buildDealUniverseSnapshotTemplate()
    local History = ns.History
    local now = History and type(History.Now) == "function" and History:Now() or 0
    local base = getDealUniverseBase()
    local live, liveKey = getBuyRowsTemplate()
    local cacheKey = tostring(base.key) .. "|" .. tostring(base.metaRevision) .. "|" .. tostring(liveKey)
    local cached = dealUniverseSnapshotCache
    if cached and cached.key == cacheKey then
        return cached.list
    end
    local liveByKey = {}
    local liveOrder = {}
    if History then
        for _, row in ipairs(live) do
            if row.itemID then
                local key = type(History.KeyFor) == "function" and History:KeyFor(row.itemID, row.itemKey)
                    or tostring(row.itemID)
                local group = liveByKey[key]
                if not group then
                    group = {}
                    liveByKey[key] = group
                    liveOrder[#liveOrder + 1] = key
                end
                group[#group + 1] = row
            end
        end
    end
    local result = {}
    local matched = {}
    for index, entry in ipairs(base.list) do
        local key = base.keys[index]
        local group = liveByKey[key]
        if group then
            local derived = shallowCopyDealEntry(entry)
            for _, row in ipairs(group) do
                updateLiveDealEntry(derived, row, cachedItemMeta(tonumber(row.itemID)), now)
            end
            result[index] = derived
            matched[key] = true
        else
            result[index] = entry
        end
    end
    for _, key in ipairs(liveOrder) do
        if not matched[key] then
            local group = liveByKey[key]
            local first = group[1]
            local entry = createLiveDealEntry(first, cachedItemMeta(tonumber(first.itemID)), now)
            for groupIndex = 2, #group do
                local row = group[groupIndex]
                updateLiveDealEntry(entry, row, cachedItemMeta(tonumber(row.itemID)), now)
            end
            result[#result + 1] = entry
        end
    end
    dealUniverseSnapshotCache = { key = cacheKey, list = result }
    return result
end

function UI:GetDealUniverseView()
    return buildDealUniverseSnapshotTemplate()
end

function UI:GetDealUniverseSnapshot()
    local template = buildDealUniverseSnapshotTemplate()
    local result = {}
    for index, entry in ipairs(template) do
        result[index] = copyDealUniverseEntry(entry)
    end
    return result
end

local snapshots = {}
UI.snapshots = snapshots

snapshots.currentHistoryRevision = currentHistoryRevision
snapshots.currentHistoryBucket = currentHistoryBucket
snapshots.currentMarketRevision = currentMarketRevision
snapshots.currentItemMetaRevision = currentItemMetaRevision
snapshots.currentBuyRowsRevision = currentBuyRowsRevision

function snapshots.getDealUniverseBaseCache()
    return dealUniverseBaseCache
end

function snapshots.resetCaches()
    dealUniverseBaseCache = nil
    dealUniverseSnapshotCache = nil
    buyRowsSnapshotCache = nil
    itemMetaSnapshotCache = nil
end
