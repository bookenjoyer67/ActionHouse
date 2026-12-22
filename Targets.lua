local ADDON_NAME, ns = ...
local Targets = {}

ns.Targets = Targets

local STORE_VERSION = 1
local MAX_TARGETS_PER_REALM = 200

local function trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Targets:RealmName()
    local getRealm = rawget(_G, "GetNormalizedRealmName") or rawget(_G, "GetRealmName")
    if type(getRealm) == "function" then
        local ok, value = pcall(getRealm)
        if ok and value and tostring(value) ~= "" then
            return tostring(value)
        end
    end
    return "?"
end

function Targets:Now()
    if ns.History and type(ns.History.Now) == "function" then
        return ns.History:Now()
    end
    local timeFn = rawget(_G, "time")
    if type(timeFn) == "function" then
        local ok, value = pcall(timeFn)
        if ok and tonumber(value) then
            return value
        end
    end
    return 0
end

function Targets:EnsureDB()
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    local store = db.targets
    if type(store) ~= "table" then
        store = { version = STORE_VERSION, byRealm = {} }
        db.targets = store
    end
    if type(store.byRealm) ~= "table" then
        store.byRealm = {}
    end
    store.version = STORE_VERSION
    local realm = self:RealmName()
    if type(store.byRealm[realm]) ~= "table" then
        store.byRealm[realm] = {}
    end
    return store.byRealm[realm]
end

function Targets:KeyFor(itemID)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then
        return nil
    end
    return string.format("%s|%d", self:RealmName(), itemID)
end

function Targets:Count()
    local items = self:EnsureDB()
    if not items then
        return 0
    end
    local count = 0
    for _ in pairs(items) do
        count = count + 1
    end
    return count
end

function Targets:Get(key)
    local items = self:EnsureDB()
    if not items or not key then
        return nil
    end
    return items[key]
end

function Targets:List()
    local items = self:EnsureDB()
    local result = {}
    if not items then
        return result
    end
    for _, target in pairs(items) do
        result[#result + 1] = target
    end
    table.sort(result, function(left, right)
        local a = tostring(left.name or ""):lower()
        local b = tostring(right.name or ""):lower()
        if a == b then
            return (tonumber(left.itemID) or 0) < (tonumber(right.itemID) or 0)
        end
        return a < b
    end)
    return result
end

function Targets:Add(itemID, name, maxPrice)
    itemID = tonumber(itemID)
    maxPrice = math.floor(tonumber(maxPrice) or 0)
    if not itemID or itemID <= 0 then
        return nil, "Enter a valid item."
    end
    if maxPrice < 1 then
        return nil, "Target needs a price ceiling of at least 1c."
    end
    local items = self:EnsureDB()
    if not items then
        return nil, "Target storage is unavailable."
    end
    local key = self:KeyFor(itemID)
    local target = items[key]
    if not target then
        if self:Count() >= MAX_TARGETS_PER_REALM then
            return nil, "Target board is full. Remove a target first."
        end
        target = { itemID = itemID, key = key, createdAt = self:Now() }
        items[key] = target
    end
    target.name = trim(name) ~= "" and trim(name) or target.name or ("Item " .. tostring(itemID))
    target.maxPrice = maxPrice
    target.updatedAt = self:Now()
    return target
end

function Targets:Remove(key)
    local items = self:EnsureDB()
    if not items or not key or not items[key] then
        return false
    end
    items[key] = nil
    return true
end

function Targets:Find(text)
    text = trim(text)
    if text == "" then
        return nil
    end
    local itemID = tonumber(text:match("^item:(%d+)$") or text:match("^%d+$"))
    if itemID then
        return self:Get(self:KeyFor(itemID))
    end
    local needle = text:lower()
    for _, target in ipairs(self:List()) do
        if tostring(target.name or ""):lower() == needle then
            return target
        end
    end
    for _, target in ipairs(self:List()) do
        if tostring(target.name or ""):lower():find(needle, 1, true) then
            return target
        end
    end
    return nil
end

function Targets:Observe(key, observation)
    local target = self:Get(key)
    if not target or type(observation) ~= "table" then
        return nil
    end
    target.obs = {
        best = tonumber(observation.best),
        available = math.max(0, math.floor(tonumber(observation.available) or 0)),
        totalQty = math.max(0, math.floor(tonumber(observation.totalQty) or 0)),
        observedAt = tonumber(observation.observedAt) or self:Now(),
        source = tostring(observation.source or "check"),
    }
    return target
end

local function collectLots(rows)
    local lots = {}
    local totalQuantity = 0
    for _, row in ipairs(rows or {}) do
        if row.view == "commodity" and row.status ~= "yours" then
            local price = tonumber(row.price or row.unitPrice)
            local qty = math.floor(tonumber(row.qty or row.quantity) or 0)
            if price and price > 0 and qty > 0 then
                lots[#lots + 1] = { price = price, qty = qty }
                totalQuantity = totalQuantity + qty
            end
        end
    end
    table.sort(lots, function(left, right)
        return left.price < right.price
    end)
    return lots, totalQuantity
end

function Targets:AnalyzeRows(rows, maxPrice)
    local lots, totalQuantity = collectLots(rows)
    local result = {
        best = lots[1] and lots[1].price or nil,
        available = 0,
        totalQty = totalQuantity,
        lotCount = #lots,
        observedAt = self:Now(),
        source = "check",
    }
    maxPrice = tonumber(maxPrice)
    if maxPrice and maxPrice > 0 then
        for _, lot in ipairs(lots) do
            if lot.price <= maxPrice then
                result.available = result.available + lot.qty
            end
        end
    end
    return result
end

function Targets:AnalyzePurchase(rows, quantity, maxPrice)
    local lots, totalQuantity = collectLots(rows)
    quantity = math.floor(tonumber(quantity) or 0)
    maxPrice = tonumber(maxPrice)
    local result = {
        best = lots[1] and lots[1].price or nil,
        available = 0,
        totalQty = totalQuantity,
        lotCount = #lots,
        observedAt = self:Now(),
        source = "check",
        canFill = false,
        estimatedCost = nil,
        requestedQty = quantity,
    }
    if maxPrice and maxPrice > 0 then
        for _, lot in ipairs(lots) do
            if lot.price <= maxPrice then
                result.available = result.available + lot.qty
            end
        end
    end
    if quantity > 0 and maxPrice and maxPrice > 0 then
        local need = quantity
        local cost = 0
        for _, lot in ipairs(lots) do
            if lot.price > maxPrice or need <= 0 then
                break
            end
            local take = math.min(need, lot.qty)
            cost = cost + take * lot.price
            need = need - take
        end
        if need <= 0 then
            result.canFill = true
            result.estimatedCost = cost
        end
    end
    return result
end

function Targets:AuctionatorEstimate(target)
    if not target or not target.itemID then
        return nil
    end
    if ns.db and ns.db.auctionatorPrices == false then
        return nil
    end
    local Auctionator = ns.Auctionator
    if not Auctionator or type(Auctionator.Price) ~= "function" then
        return nil
    end
    return Auctionator:Price(target.itemID, { name = target.name })
end

function Targets:Status(target)
    if not target then
        return "unknown", "unknown"
    end
    local ceiling = tonumber(target.maxPrice) or 0
    local observation = target.obs
    if not observation then
        local estimate = self:AuctionatorEstimate(target)
        if estimate and tonumber(estimate.price) then
            local price = tonumber(estimate.price)
            if price <= ceiling then
                return "cached-ready", "cached at target"
            end
            return "cached-above", string.format("cached +%s", ns.Money.FormatShort(price - ceiling))
        end
        return "unknown", "unknown"
    end
    local best = tonumber(observation.best)
    if not best then
        return "unavailable", "no lots"
    end
    if best <= ceiling then
        return "ready", "at target"
    end
    return "above", string.format("+%s above", ns.Money.FormatShort(best - ceiling))
end

function Targets:ClearAll()
    local items = self:EnsureDB()
    local count = 0
    if not items then
        return 0
    end
    for key in pairs(items) do
        items[key] = nil
        count = count + 1
    end
    return count
end
