local ADDON_NAME, ns = ...
local History = {}

ns.History = History

local HISTORY_VERSION = 2
local SAMPLE_STRIDE = 6
local MAX_SAMPLES = 30
local RETENTION_SECONDS = 45 * 86400
local COALESCE_SECONDS = 600
local MAX_ITEMS = 500
local MAX_SCAN_ITEMS = 250
local DEFAULT_WINDOW = 30 * 86400
local EMA_ALPHA = 0.35
local TREND_THRESHOLD_PCT = 0.5

local storeCounts = setmetatable({}, { __mode = "k" })
local storeRevisions = setmetatable({}, { __mode = "k" })
local itemIDIndexes = setmetatable({}, { __mode = "k" })

local function bumpRevision(store)
    storeRevisions[store] = (storeRevisions[store] or 0) + 1
end

local function itemCount(store)
    local count = storeCounts[store]
    if count == nil then
        count = 0
        for _ in pairs(store.items) do
            count = count + 1
        end
        storeCounts[store] = count
    end
    return count
end

local function adjustItemCount(store, delta)
    if storeCounts[store] == nil then
        return
    end
    storeCounts[store] = storeCounts[store] + delta
end

local function packSamples(samples)
    local packed = {}
    local offset = 1
    for _, sample in ipairs(samples or {}) do
        packed[offset] = tonumber(sample.t) or 0
        packed[offset + 1] = tonumber(sample.min) or 0
        packed[offset + 2] = tonumber(sample.market) or 0
        packed[offset + 3] = tonumber(sample.qty) or 0
        packed[offset + 4] = tonumber(sample.count) or 0
        packed[offset + 5] = tostring(sample.src or "view")
        offset = offset + SAMPLE_STRIDE
    end
    return packed
end

local function unpackSamples(packed)
    local samples = {}
    if type(packed) ~= "table" then
        return samples
    end
    local count = math.floor(#packed / SAMPLE_STRIDE)
    for index = 1, count do
        local offset = (index - 1) * SAMPLE_STRIDE + 1
        samples[index] = {
            t = packed[offset],
            min = packed[offset + 1],
            market = packed[offset + 2],
            qty = packed[offset + 3],
            count = packed[offset + 4],
            src = packed[offset + 5],
        }
    end
    return samples
end

local function normalizeRecord(record)
    if type(record) ~= "table" then
        return record
    end
    local rawSamples = rawget(record, "samples")
    if type(rawSamples) == "table" then
        record.packed = packSamples(rawSamples)
        rawset(record, "samples", nil)
    elseif type(record.packed) ~= "table" then
        record.packed = {}
    end
    return record
end

local function hydrateRecord(record)
    if type(record) ~= "table" then
        return nil
    end
    normalizeRecord(record)
    local copy = {}
    for key, value in pairs(record) do
        if key ~= "packed" and key ~= "samples" then
            copy[key] = value
        end
    end
    copy.samples = unpackSamples(record.packed)
    return copy
end

local function sampleCount(record)
    if type(record) ~= "table" or type(record.packed) ~= "table" then
        return 0
    end
    return math.floor(#record.packed / SAMPLE_STRIDE)
end

local function eachSample(record, callback)
    normalizeRecord(record)
    local packed = record.packed
    local count = sampleCount(record)
    for index = 1, count do
        local offset = (index - 1) * SAMPLE_STRIDE + 1
        callback({
            t = packed[offset],
            min = packed[offset + 1],
            market = packed[offset + 2],
            qty = packed[offset + 3],
            count = packed[offset + 4],
            src = packed[offset + 5],
        }, index)
    end
end

local cachedRealmName

local function realmName()
    if cachedRealmName then
        return cachedRealmName
    end
    local getRealm = rawget(_G, "GetNormalizedRealmName") or rawget(_G, "GetRealmName")
    if type(getRealm) == "function" then
        local ok, value = pcall(getRealm)
        if ok and value and tostring(value) ~= "" then
            cachedRealmName = tostring(value)
            return cachedRealmName
        end
    end
    return "?"
end

local function nameForItem(itemID, fallback)
    if fallback and tostring(fallback) ~= "" then
        return tostring(fallback)
    end
    local getInfo = rawget(_G, "GetItemInfo")
    local cItem = rawget(_G, "C_Item")
    if cItem and type(cItem.GetItemInfo) == "function" then
        getInfo = cItem.GetItemInfo
    end
    if type(getInfo) == "function" then
        local ok, name = pcall(getInfo, itemID)
        if ok and name and tostring(name) ~= "" then
            return tostring(name)
        end
    end
    return "Item " .. tostring(itemID or "?")
end

function History:Now()
    if type(self.clock) == "function" then
        local ok, value = pcall(self.clock, self)
        if ok and type(value) == "number" then
            return value
        end
    end
    local timeFn = rawget(_G, "time")
    if type(timeFn) == "function" then
        local ok, value = pcall(timeFn)
        if ok and type(value) == "number" then
            return value
        end
    end
    return 0
end

function History:EnsureDB()
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    local store = db.priceHistory
    if type(store) ~= "table" then
        store = {
            version = HISTORY_VERSION,
            items = {},
        }
        db.priceHistory = store
    end
    if type(store.items) ~= "table" then
        store.items = {}
        storeCounts[store] = 0
    elseif storeCounts[store] == nil and next(store.items) == nil then
        storeCounts[store] = 0
    end
    if (tonumber(store.version) or 0) < HISTORY_VERSION then
        store.version = HISTORY_VERSION
    end
    return store
end

function History:Init()
    local store = self:EnsureDB()
    if store then
        local now = self:Now()
        for _, record in pairs(store.items) do
            normalizeRecord(record)
            self:PruneRecord(record, now)
        end
        self:EnforceItemLimit(nil)
        bumpRevision(store)
    end
    return store
end

function History:Revision()
    local store = self:EnsureDB()
    return store and (storeRevisions[store] or 0) or 0
end

function History:KeyFor(itemID, itemKey)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then
        return nil
    end
    local level, suffix, pet = 0, 0, 0
    if type(itemKey) == "table" then
        level = tonumber(itemKey.itemLevel) or 0
        suffix = tonumber(itemKey.itemSuffix) or 0
        pet = tonumber(itemKey.battlePetSpeciesID) or 0
    end
    if level == 0 and suffix == 0 and pet == 0 then
        return string.format("%s|%d", realmName(), itemID)
    end
    return string.format("%s|%d:%d:%d:%d", realmName(), itemID, level, suffix, pet)
end

local function itemKeyFromKey(key)
    local text = tostring(key or "")
    local itemID, level, suffix, pet = text:match("|(%d+):(%d+):(%d+):(%d+)$")
    if itemID then
        return {
            itemID = tonumber(itemID),
            itemLevel = tonumber(level) or 0,
            itemSuffix = tonumber(suffix) or 0,
            battlePetSpeciesID = tonumber(pet) or 0,
        }
    end
    itemID = text:match("|(%d+)$")
    if itemID then
        return {
            itemID = tonumber(itemID),
            itemLevel = 0,
            itemSuffix = 0,
            battlePetSpeciesID = 0,
        }
    end
    return nil
end

function History:PruneRecord(record, now)
    if type(record) ~= "table" then
        return
    end
    normalizeRecord(record)
    local packed = record.packed
    local count = sampleCount(record)
    if count <= 0 then
        record.packed = {}
        return
    end
    local cutoff = (now or self:Now()) - RETENTION_SECONDS
    local first = math.max(1, count - MAX_SAMPLES + 1)
    while first <= count do
        local offset = (first - 1) * SAMPLE_STRIDE + 1
        if (tonumber(packed[offset]) or 0) >= cutoff then
            break
        end
        first = first + 1
    end
    if first > count then
        record.packed = {}
        return
    end
    if first > 1 then
        local trimmed = {}
        local target = 1
        for index = first, count do
            local source = (index - 1) * SAMPLE_STRIDE + 1
            for field = 0, SAMPLE_STRIDE - 1 do
                trimmed[target + field] = packed[source + field]
            end
            target = target + SAMPLE_STRIDE
        end
        record.packed = trimmed
    end
end

function History:SampleCount(record)
    return sampleCount(record)
end

function History:LastSampleTime(record)
    normalizeRecord(record)
    local count = sampleCount(record)
    if count <= 0 then
        return 0
    end
    return tonumber(record.packed[(count - 1) * SAMPLE_STRIDE + 1]) or 0
end

function History:EnforceItemLimit(keepKey)
    local store = self:EnsureDB()
    if not store then
        return
    end
    local count = itemCount(store)
    local excess = count - MAX_ITEMS
    if excess <= 0 then
        storeCounts[store] = count
        return
    end
    local candidates = {}
    for key, record in pairs(store.items) do
        if key ~= keepKey then
            candidates[#candidates + 1] = {
                key = key,
                updated = tonumber(record.updated) or 0,
            }
        end
    end
    table.sort(candidates, function(left, right)
        return left.updated < right.updated
    end)
    local removed = 0
    for index = 1, #candidates do
        if removed >= excess then
            break
        end
        store.items[candidates[index].key] = nil
        removed = removed + 1
    end
    storeCounts[store] = count - removed
end

function History:Record(itemID, sample, opts)
    local store = self:EnsureDB()
    if not store or type(sample) ~= "table" then
        return nil
    end
    opts = opts or {}
    local itemKey = opts.itemKey or sample.itemKey
    if type(itemKey) ~= "table" then
        itemKey = nil
    end
    local key = opts.key or self:KeyFor(itemID, itemKey)
    if not key then
        return nil
    end
    local minPrice = tonumber(sample.min)
    local marketPrice = tonumber(sample.market)
    if not minPrice or minPrice <= 0 then
        minPrice = marketPrice
    end
    if not minPrice or minPrice <= 0 then
        return nil
    end
    if not marketPrice or marketPrice <= 0 then
        marketPrice = minPrice
    end

    local now = self:Now()
    local t = tonumber(sample.t) or now
    local coalesceWindow = opts.coalesce
    if coalesceWindow == nil then
        coalesceWindow = COALESCE_SECONDS
    end
    local source = tostring(sample.src or opts.src or "view")
    local name = sample.name or opts.name

    local record = store.items[key]
    if not record then
        record = {
            itemID = tonumber(itemID) or 0,
            packed = {},
        }
        itemCount(store)
        store.items[key] = record
        adjustItemCount(store, 1)
    end
    record.itemID = tonumber(itemID) or record.itemID
    if itemKey then
        record.itemKey = itemKey
    end
    if name and tostring(name) ~= "" then
        record.name = tostring(name)
    elseif not record.name then
        record.name = nameForItem(record.itemID)
    end
    if ns.ItemIndex and record.itemID and record.name then
        ns.ItemIndex:Observe(record.itemID, record.name)
    end
    if not tonumber(record.updated) or t > (tonumber(record.updated) or 0) then
        record.updated = t
    end

    normalizeRecord(record)
    local packed = record.packed
    local count = sampleCount(record)
    local added = true
    local sampleQty = tonumber(sample.qty) or 0
    local sampleCountValue = tonumber(sample.count) or 0
    local lastOffset = count > 0 and ((count - 1) * SAMPLE_STRIDE + 1) or nil
    local lastT = lastOffset and (tonumber(packed[lastOffset]) or 0) or nil
    if lastOffset and coalesceWindow > 0 and t >= lastT and (t - lastT) < coalesceWindow then
        packed[lastOffset + 1] = minPrice
        packed[lastOffset + 2] = marketPrice
        packed[lastOffset + 3] = sampleQty
        packed[lastOffset + 4] = sampleCountValue
        packed[lastOffset + 5] = source
        added = false
    else
        if lastOffset and t < lastT and not opts.outOfOrder then
            t = lastT
        end
        if opts.outOfOrder and count > 0 and t < lastT then
            local insertIndex = count + 1
            for index = 1, count do
                local offset = (index - 1) * SAMPLE_STRIDE + 1
                if t < (tonumber(packed[offset]) or 0) then
                    insertIndex = index
                    break
                end
            end
            local combined = {}
            local target = 1
            for index = 1, count do
                if index == insertIndex then
                    combined[target] = t
                    combined[target + 1] = minPrice
                    combined[target + 2] = marketPrice
                    combined[target + 3] = sampleQty
                    combined[target + 4] = sampleCountValue
                    combined[target + 5] = source
                    target = target + SAMPLE_STRIDE
                end
                local offset = (index - 1) * SAMPLE_STRIDE + 1
                for field = 0, SAMPLE_STRIDE - 1 do
                    combined[target + field] = packed[offset + field]
                end
                target = target + SAMPLE_STRIDE
            end
            if insertIndex > count then
                combined[target] = t
                combined[target + 1] = minPrice
                combined[target + 2] = marketPrice
                combined[target + 3] = sampleQty
                combined[target + 4] = sampleCountValue
                combined[target + 5] = source
            end
            record.packed = combined
        else
            local offset = count * SAMPLE_STRIDE + 1
            packed[offset] = t
            packed[offset + 1] = minPrice
            packed[offset + 2] = marketPrice
            packed[offset + 3] = sampleQty
            packed[offset + 4] = sampleCountValue
            packed[offset + 5] = source
        end
    end

    self:PruneRecord(record, now)
    if not opts.deferLimit then
        self:EnforceItemLimit(key)
    end
    bumpRevision(store)
    return record, added
end

function History:GetRecordByKey(key)
    local store = self:EnsureDB()
    if not store or type(key) ~= "string" then
        return nil
    end
    return normalizeRecord(store.items[key])
end

function History:GetRecord(itemID, itemKey)
    return hydrateRecord(self:GetRecordByKey(self:KeyFor(itemID, itemKey)))
end

function History:FindRecord(itemID, itemKey)
    local key = self:KeyFor(itemID, itemKey)
    local record = key and self:GetRecordByKey(key) or nil
    if record then
        return key, record
    end
    itemID = tonumber(itemID)
    local store = self:EnsureDB()
    if not itemID or not store then
        return nil
    end
    local revision = storeRevisions[store] or 0
    local index = itemIDIndexes[store]
    if not index or index.revision ~= revision then
        local map = {}
        for candidateKey, candidate in pairs(store.items) do
            local candidateID = tonumber(candidate.itemID)
            if candidateID then
                local updated = tonumber(candidate.updated) or 0
                local previous = map[candidateID]
                if not previous or updated > previous.updated then
                    map[candidateID] = {
                        key = candidateKey,
                        record = candidate,
                        updated = updated,
                    }
                end
            end
        end
        index = { revision = revision, map = map }
        itemIDIndexes[store] = index
    end
    local entry = index.map[itemID]
    if entry then
        return entry.key, entry.record
    end
    return nil
end

function History:ClearKey(key)
    local store = self:EnsureDB()
    if not store or type(key) ~= "string" then
        return false
    end
    if store.items[key] == nil then
        return false
    end
    itemCount(store)
    store.items[key] = nil
    adjustItemCount(store, -1)
    bumpRevision(store)
    return true
end

function History:Clear(itemID, itemKey)
    return self:ClearKey(self:KeyFor(itemID, itemKey))
end

function History:ClearAll()
    local store = self:EnsureDB()
    if not store then
        return 0
    end
    local count = itemCount(store)
    store.items = {}
    storeCounts[store] = 0
    bumpRevision(store)
    return count
end

function History:Count()
    local store = self:EnsureDB()
    if not store then
        return 0
    end
    return itemCount(store)
end

function History:GetTracks()
    local store = self:EnsureDB()
    local result = {}
    if not store then
        return result
    end
    for key, record in pairs(store.items) do
        result[#result + 1] = {
            key = key,
            itemID = record.itemID,
            name = record.name,
            updated = record.updated,
            sampleCount = sampleCount(record),
        }
    end
    table.sort(result, function(left, right)
        if (left.updated or 0) == (right.updated or 0) then
            return tostring(left.name or "") < tostring(right.name or "")
        end
        return (left.updated or 0) > (right.updated or 0)
    end)
    return result
end

function History:FindByName(text)
    text = tostring(text or ""):lower()
    if text == "" then
        return nil
    end
    local store = self:EnsureDB()
    if not store then
        return nil
    end
    local exactKey, exactRecord, exactUpdated
    local partialKey, partialRecord, partialUpdated
    for key, record in pairs(store.items) do
        local name = tostring(record.name or "")
        local lower = name:lower()
        local updated = tonumber(record.updated) or 0
        if lower == text then
            if
                not exactKey
                or updated > (exactUpdated or 0)
                or (updated == (exactUpdated or 0) and name < tostring(exactRecord.name or ""))
            then
                exactKey, exactRecord, exactUpdated = key, record, updated
            end
        elseif lower:find(text, 1, true) then
            if
                not partialKey
                or updated > (partialUpdated or 0)
                or (updated == (partialUpdated or 0) and name < tostring(partialRecord.name or ""))
            then
                partialKey, partialRecord, partialUpdated = key, record, updated
            end
        end
    end
    local key, record, updated = exactKey, exactRecord, exactUpdated
    if not key then
        key, record, updated = partialKey, partialRecord, partialUpdated
    end
    if not key then
        return nil
    end
    return {
        key = key,
        itemID = record.itemID,
        name = record.name,
        updated = updated,
        sampleCount = sampleCount(record),
    }
end

local function samplePrice(sample, field)
    if field and sample[field] then
        return tonumber(sample[field])
    end
    return tonumber(sample.market) or tonumber(sample.min)
end

local FIELD_OFFSET = {
    t = 0,
    min = 1,
    market = 2,
    qty = 3,
    count = 4,
    src = 5,
}

local function seriesFromRecord(record, windowSeconds, field, now)
    normalizeRecord(record)
    local window = windowSeconds
    if window == nil then
        window = DEFAULT_WINDOW
    end
    local cutoff = window > 0 and ((now or History:Now()) - window) or nil
    local packed = record.packed
    local count = sampleCount(record)
    local fieldOffset = field and FIELD_OFFSET[field] or nil
    local result = {}
    for index = 1, count do
        local offset = (index - 1) * SAMPLE_STRIDE + 1
        local value
        if fieldOffset then
            value = tonumber(packed[offset + fieldOffset])
        else
            value = tonumber(packed[offset + 2]) or tonumber(packed[offset + 1])
        end
        local t = tonumber(packed[offset]) or 0
        if value and value > 0 and (not cutoff or t >= cutoff) then
            result[#result + 1] = {
                t = t,
                min = tonumber(packed[offset + 1]),
                market = tonumber(packed[offset + 2]),
                qty = tonumber(packed[offset + 3]),
                count = tonumber(packed[offset + 4]),
                src = packed[offset + 5],
            }
        end
    end
    return result
end

function History:SeriesForKey(key, windowSeconds, field)
    local record = self:GetRecordByKey(key)
    if not record then
        return {}
    end
    return seriesFromRecord(record, windowSeconds, field, self:Now())
end

function History:SummarizeSamples(samples, opts)
    opts = opts or {}
    local field = opts.field
    local window = opts.windowSeconds
    if window == nil then
        window = DEFAULT_WINDOW
    end
    local now = tonumber(opts.now) or self:Now()
    local cutoff = window > 0 and (now - window) or nil

    local points = {}
    local values = {}
    for _, sample in ipairs(samples or {}) do
        local price = samplePrice(sample, field)
        local t = tonumber(sample.t)
        if price and price > 0 and t and (not cutoff or t >= cutoff) then
            points[#points + 1] = sample
            values[#values + 1] = price
        end
    end
    local n = #points
    if n == 0 then
        return nil
    end

    local minValue, maxValue, sum = values[1], values[1], 0
    local sorted = {}
    for index = 1, n do
        local value = values[index]
        sorted[index] = value
        sum = sum + value
        if value < minValue then
            minValue = value
        end
        if value > maxValue then
            maxValue = value
        end
    end
    table.sort(sorted)
    local average = sum / n
    local median
    if n % 2 == 1 then
        median = sorted[(n + 1) / 2]
    else
        median = (sorted[n / 2] + sorted[n / 2 + 1]) / 2
    end

    local variance = 0
    for index = 1, n do
        local diff = values[index] - average
        variance = variance + diff * diff
    end
    variance = variance / n
    local stdev = math.sqrt(variance)
    local volatility = average > 0 and (stdev / average) * 100 or 0

    local first = values[1]
    local current = values[n]
    local change = current - first
    local changePct = first > 0 and (change / first) * 100 or 0
    local previous = n > 1 and values[n - 1] or nil
    local prevChange = previous and (current - previous) or 0
    local prevPct = previous and previous > 0 and (prevChange / previous) * 100 or 0

    local slope = 0
    if n >= 2 then
        local startTime = tonumber(points[1].t) or 0
        local sumX, sumY, sumXY, sumXX = 0, 0, 0, 0
        for index = 1, n do
            local x = ((tonumber(points[index].t) or startTime) - startTime) / 86400
            local y = values[index]
            sumX = sumX + x
            sumY = sumY + y
            sumXY = sumXY + x * y
            sumXX = sumXX + x * x
        end
        local denominator = n * sumXX - sumX * sumX
        if denominator ~= 0 then
            slope = (n * sumXY - sumX * sumY) / denominator
        end
    end
    local slopePct = average > 0 and (slope / average) * 100 or 0
    local trend = "stable"
    if slopePct > TREND_THRESHOLD_PCT then
        trend = "rising"
    elseif slopePct < -TREND_THRESHOLD_PCT then
        trend = "falling"
    end

    local emaSeries = {}
    local ema = values[1]
    for index = 1, n do
        if index == 1 then
            ema = values[1]
        else
            ema = values[index] * EMA_ALPHA + ema * (1 - EMA_ALPHA)
        end
        emaSeries[index] = ema
    end

    return {
        count = n,
        points = points,
        values = values,
        current = current,
        first = first,
        min = minValue,
        max = maxValue,
        average = average,
        median = median,
        change = change,
        changePct = changePct,
        previous = previous,
        prevChange = prevChange,
        prevPct = prevPct,
        volatility = volatility,
        slope = slope,
        slopePct = slopePct,
        trend = trend,
        ema = emaSeries[n],
        emaSeries = emaSeries,
    }
end

function History:SummarizeKey(key, windowSeconds, field)
    local record = self:GetRecordByKey(key)
    if not record then
        return nil, {}, nil
    end
    local now = self:Now()
    local series = seriesFromRecord(record, windowSeconds, field, now)
    local summary = self:SummarizeSamples(series, {
        windowSeconds = windowSeconds,
        field = field,
        now = now,
    })
    return summary, series, record
end

function History:Summarize(itemID, itemKey, windowSeconds, field)
    return self:SummarizeKey(self:KeyFor(itemID, itemKey), windowSeconds, field)
end

function History:FormatAge(t, now)
    t = tonumber(t)
    if not t then
        return "?"
    end
    now = tonumber(now) or self:Now()
    local seconds = now - t
    if seconds < 0 then
        seconds = 0
    end
    if seconds < 60 then
        return "now"
    elseif seconds < 3600 then
        return string.format("%dm ago", math.floor(seconds / 60))
    elseif seconds < 86400 then
        return string.format("%dh ago", math.floor(seconds / 3600))
    end
    return string.format("%dd ago", math.floor(seconds / 86400))
end

function History:PriceFromAuctionator(itemID, itemKey)
    local Auctionator = ns.Auctionator
    if not Auctionator or type(Auctionator.Price) ~= "function" then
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
    local Auctionator = ns.Auctionator
    if not Auctionator or type(Auctionator.History) ~= "function" then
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
    local Auctionator = ns.Auctionator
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
        for _, entry in ipairs(Auctionator:AllHistoryKeys()) do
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
