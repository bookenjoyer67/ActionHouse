local ADDON_NAME, ns = ...
local ItemIndex = {}

ns.ItemIndex = ItemIndex

local STORE_VERSION = 1
local MAX_SUGGESTIONS = 20
local SUGGESTION_LIMIT = 20
local MAX_ITEMS = 5000

local entriesCache = nil
local bucketCache = nil
local dirty = true

local trim = ns.Compat.Trim

local function ensureStore()
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    local store = db.itemIndex
    if type(store) ~= "table" then
        store = { version = STORE_VERSION, items = {} }
        db.itemIndex = store
    end
    if type(store.items) ~= "table" then
        store.items = {}
    end
    if type(store.count) ~= "number" then
        local count = 0
        for _ in pairs(store.items) do
            count = count + 1
        end
        store.count = count
    end
    store.version = STORE_VERSION
    return store
end

local function storeKey(itemID, lower)
    local id = tonumber(itemID)
    if id and id > 0 then
        return tostring(math.floor(id))
    end
    return "n:" .. lower
end

function ItemIndex:Observe(itemID, name, lower, key)
    if not lower or not key then
        name = trim(name)
    end
    if name == "" then
        return false
    end
    if name:match("^Item %d+$") then
        return false
    end
    local store = ensureStore()
    if not store then
        return false
    end
    lower = lower or name:lower()
    key = key or storeKey(itemID, lower)
    if store.items[key] ~= name then
        if store.items[key] == nil then
            store.count = (tonumber(store.count) or 0) + 1
        end
        store.items[key] = name
        dirty = true
        if (tonumber(store.count) or 0) > MAX_ITEMS then
            self:Prune()
        end
        return true
    end
    return false
end

function ItemIndex:ObserveRows(rows)
    if type(rows) ~= "table" then
        return 0
    end
    local store = ensureStore()
    if not store then
        return 0
    end
    local changed = 0
    for _, row in ipairs(rows) do
        if type(row) == "table" then
            local itemID = row.itemID
            if not itemID and type(row.itemKey) == "table" then
                itemID = row.itemKey.itemID
            end
            local name = row.name or row.itemName
            if not name and type(row.itemLink) == "string" then
                name = row.itemLink:match("h%[(.-)%]")
            end
            if name then
                local trimmed = trim(name)
                if trimmed ~= "" and not trimmed:match("^Item %d+$") then
                    local lower = trimmed:lower()
                    local key = storeKey(itemID, lower)
                    if store.items[key] ~= trimmed and self:Observe(itemID, trimmed, lower, key) then
                        changed = changed + 1
                    end
                end
            end
        end
    end
    return changed
end

function ItemIndex:HasItemID(itemID)
    local store = ensureStore()
    if not store then
        return false
    end
    local key = storeKey(itemID, "")
    if store.items[key] ~= nil then
        return true
    end
    return false
end

function ItemIndex:RefreshFromDB()
    local db = ns.db
    if type(db) ~= "table" then
        return 0
    end
    local changed = 0
    local function observe(itemID, name)
        if self:Observe(itemID, name) then
            changed = changed + 1
        end
    end

    local priceHistory = db.priceHistory and db.priceHistory.items
    if type(priceHistory) == "table" then
        for _, record in pairs(priceHistory) do
            if type(record) == "table" then
                observe(record.itemID, record.name)
            end
        end
    end

    local targets = db.targets and db.targets.byRealm
    if type(targets) == "table" then
        for _, realm in pairs(targets) do
            if type(realm) == "table" then
                for _, target in pairs(realm) do
                    if type(target) == "table" then
                        observe(target.itemID, target.name)
                    end
                end
            end
        end
    end

    local kits = db.kits and db.kits.list
    if type(kits) == "table" then
        for _, kit in pairs(kits) do
            if type(kit) == "table" and type(kit.components) == "table" then
                for _, component in ipairs(kit.components) do
                    if type(component) == "table" then
                        observe(component.itemID, component.name)
                    end
                end
            end
        end
    end

    local rules = db.postRules and db.postRules.items
    if type(rules) == "table" then
        for itemID, rule in pairs(rules) do
            if type(rule) == "table" then
                observe(tonumber(itemID), rule.name)
            end
        end
    end
    return changed
end

function ItemIndex:RefreshFromProvider()
    local Auctionator = ns.Market
    if not Auctionator or not Auctionator:Available() or type(Auctionator.AllHistoryKeys) ~= "function" then
        return 0
    end
    local store = ensureStore()
    if not store or (tonumber(store.count) or 0) >= MAX_ITEMS then
        return 0
    end
    local ok, keys = pcall(Auctionator.AllHistoryKeys, Auctionator, true)
    if not ok or type(keys) ~= "table" or #keys == 0 then
        return 0
    end
    local item = rawget(_G, "C_Item")
    local getInfo = (item and item.GetItemInfo) or rawget(_G, "GetItemInfo")
    if type(getInfo) ~= "function" then
        return 0
    end
    local changed = 0
    for _, entry in ipairs(keys) do
        local itemID = tonumber(entry.itemID)
        if itemID and not self:HasItemID(itemID) then
            local infoOk, name = pcall(getInfo, itemID)
            if infoOk and type(name) == "string" and name ~= "" and self:Observe(itemID, name) then
                changed = changed + 1
            end
        end
    end
    return changed
end

function ItemIndex:Prune()
    local store = ensureStore()
    if not store then
        return 0
    end
    local total = tonumber(store.count)
    if not total then
        total = 0
        for _ in pairs(store.items) do
            total = total + 1
        end
    end
    local removed = 0
    for key in pairs(store.items) do
        if total <= MAX_ITEMS then
            break
        end
        store.items[key] = nil
        total = total - 1
        removed = removed + 1
    end
    store.count = total
    if removed > 0 then
        dirty = true
    end
    return removed
end

function ItemIndex:ClearSessionCache()
    entriesCache = nil
    bucketCache = nil
    dirty = true
end

function ItemIndex:Init()
    local changed = self:RefreshFromDB()
    changed = changed + self:RefreshFromProvider()
    self:Prune()
    return changed
end

function ItemIndex:Rebuild()
    local entries = {}
    local byLower = {}
    local store = ensureStore()
    if store then
        for key, name in pairs(store.items) do
            if type(name) == "string" and name ~= "" then
                local lower = name:lower()
                local itemID = tonumber(key)
                local existingIndex = byLower[lower]
                if existingIndex then
                    if itemID and not entries[existingIndex].itemID then
                        entries[existingIndex].itemID = itemID
                    end
                else
                    local entry = { name = name, lower = lower, itemID = itemID }
                    entries[#entries + 1] = entry
                    byLower[lower] = #entries
                end
            end
        end
    end
    table.sort(entries, function(left, right)
        if left.lower == right.lower then
            return (left.itemID or 0) < (right.itemID or 0)
        end
        return left.lower < right.lower
    end)
    local buckets = {}
    for _, entry in ipairs(entries) do
        local first = entry.lower:sub(1, 1)
        local bucket = buckets[first]
        if not bucket then
            bucket = {}
            buckets[first] = bucket
        end
        bucket[#bucket + 1] = entry
    end
    entriesCache = entries
    bucketCache = buckets
    dirty = false
end

function ItemIndex:Count()
    if dirty or not entriesCache then
        self:Rebuild()
    end
    return #entriesCache
end

function ItemIndex:Complete(text, limit)
    local raw = trim(text)
    if raw == "" or raw:sub(1, 1) == "@" then
        return {}
    end
    local quote
    if raw:sub(1, 1) == '"' then
        if #raw > 1 and raw:sub(-1) == '"' then
            return {}
        end
        quote = '"'
        raw = raw:sub(2)
    elseif raw:sub(1, 1) == "'" then
        if #raw > 1 and raw:sub(-1) == "'" then
            return {}
        end
        quote = "'"
        raw = raw:sub(2)
    end
    local needle = trim(raw):lower()
    if needle == "" then
        return {}
    end
    if dirty or not bucketCache then
        self:Rebuild()
    end
    local bucket = bucketCache[needle:sub(1, 1)]
    if not bucket then
        return {}
    end
    limit = tonumber(limit) or SUGGESTION_LIMIT
    if limit < 1 then
        return {}
    end
    if limit > MAX_SUGGESTIONS then
        limit = MAX_SUGGESTIONS
    end
    local low, high = 1, #bucket
    while low <= high do
        local mid = math.floor((low + high) / 2)
        if bucket[mid].lower < needle then
            low = mid + 1
        else
            high = mid - 1
        end
    end
    local results = {}
    for index = low, #bucket do
        local entry = bucket[index]
        if entry.lower:sub(1, #needle) ~= needle then
            break
        end
        local candidate = entry.name
        if quote then
            candidate = quote .. candidate .. quote
        end
        results[#results + 1] = candidate
        if #results >= limit then
            break
        end
    end
    return results
end

return ItemIndex
