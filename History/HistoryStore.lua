local ADDON_NAME, ns = ...
local History = ns.History or {}
ns.History = History

local internal = History.internal or {}
History.internal = internal

local HISTORY_VERSION = 2
local SAMPLE_STRIDE = 6
local MAX_SAMPLES = 30
local RETENTION_SECONDS = 45 * 86400
local COALESCE_SECONDS = 600
local MAX_ITEMS = 500

internal.SAMPLE_STRIDE = SAMPLE_STRIDE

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

local realmName = ns.Compat.RealmName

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

internal.normalizeRecord = normalizeRecord
internal.sampleCount = sampleCount
internal.itemKeyFromKey = itemKeyFromKey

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
    if removed > 0 then
        bumpRevision(store)
    end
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
