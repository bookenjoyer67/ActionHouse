local ADDON_NAME, ns = ...
local Kits = {}

ns.Kits = Kits

local STORE_VERSION = 1
local MAX_KITS = 50
local MAX_COMPONENTS = 30
local RESERVED = {
    add = true,
    run = true,
    stop = true,
    resume = true,
    budget = true,
    bags = true,
    remove = true,
    delete = true,
    list = true,
}

local function trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function normalizeName(name)
    return trim(name):lower()
end

function Kits:Now()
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

function Kits:EnsureDB()
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    local store = db.kits
    if type(store) ~= "table" then
        store = { version = STORE_VERSION, list = {} }
        db.kits = store
    end
    if type(store.list) ~= "table" then
        store.list = {}
    end
    store.version = STORE_VERSION
    return store.list
end

function Kits:List()
    local list = self:EnsureDB()
    local result = {}
    if not list then
        return result
    end
    for _, kit in pairs(list) do
        result[#result + 1] = kit
    end
    table.sort(result, function(left, right)
        return tostring(left.name or ""):lower() < tostring(right.name or ""):lower()
    end)
    return result
end

function Kits:Get(name)
    local list = self:EnsureDB()
    local id = normalizeName(name)
    if not list or id == "" then
        return nil
    end
    return list[id]
end

function Kits:GetOrCreate(name)
    local display = trim(name)
    local id = normalizeName(display)
    if id == "" then
        return nil, "Enter a kit name."
    end
    if RESERVED[id] then
        return nil, "That kit name is reserved."
    end
    local list = self:EnsureDB()
    if not list then
        return nil, "Kit storage is unavailable."
    end
    local kit = list[id]
    if not kit then
        local count = 0
        for _ in pairs(list) do
            count = count + 1
        end
        if count >= MAX_KITS then
            return nil, "Kit list is full. Delete a kit first."
        end
        kit = {
            id = id,
            name = display,
            components = {},
            budget = 0,
            useBags = true,
            createdAt = self:Now(),
            updatedAt = self:Now(),
        }
        list[id] = kit
    end
    return kit
end

function Kits:AddComponent(name, itemID, itemName, quantity, maxPrice)
    itemID = tonumber(itemID)
    quantity = math.floor(tonumber(quantity) or 0)
    maxPrice = math.floor(tonumber(maxPrice) or 0)
    if not itemID or itemID <= 0 then
        return nil, "Enter a valid item."
    end
    if quantity < 1 then
        return nil, "Kit quantity must be at least 1."
    end
    if maxPrice < 1 then
        return nil, "Kit components need a price ceiling of at least 1c."
    end
    local kit, err = self:GetOrCreate(name)
    if not kit then
        return nil, err
    end
    local component
    for _, entry in ipairs(kit.components) do
        if tonumber(entry.itemID) == itemID then
            component = entry
            break
        end
    end
    if not component then
        if #kit.components >= MAX_COMPONENTS then
            return nil, "Kit is full. Remove a component first."
        end
        component = { itemID = itemID }
        kit.components[#kit.components + 1] = component
    end
    component.name = trim(itemName) ~= "" and trim(itemName) or component.name or ("Item " .. tostring(itemID))
    component.quantity = quantity
    component.maxPrice = maxPrice
    kit.updatedAt = self:Now()
    return kit, component
end

function Kits:RemoveComponent(name, itemText)
    local kit = self:Get(name)
    if not kit then
        return false
    end
    local itemID = tonumber(trim(itemText):match("^item:(%d+)$") or trim(itemText))
    local needle = trim(itemText):lower()
    for index, component in ipairs(kit.components) do
        if
            (itemID and tonumber(component.itemID) == itemID)
            or (
                not itemID
                and (tostring(component.name or ""):lower() == needle or tostring(component.itemID) == needle)
            )
        then
            table.remove(kit.components, index)
            kit.updatedAt = self:Now()
            return true
        end
    end
    return false
end

function Kits:UpdateComponent(name, itemID, quantity, maxPrice)
    local kit = self:Get(name)
    itemID = tonumber(itemID)
    quantity = math.floor(tonumber(quantity) or 0)
    maxPrice = math.floor(tonumber(maxPrice) or 0)
    if not kit or not itemID then
        return false
    end
    if quantity < 1 or maxPrice < 1 then
        return false
    end
    for _, component in ipairs(kit.components or {}) do
        if tonumber(component.itemID) == itemID then
            component.quantity = quantity
            component.maxPrice = maxPrice
            kit.updatedAt = self:Now()
            return true
        end
    end
    return false
end

function Kits:Delete(name)
    local list = self:EnsureDB()
    local id = normalizeName(name)
    if not list or not list[id] then
        return false
    end
    list[id] = nil
    return true
end

function Kits:SetBudget(name, amount)
    local kit = self:Get(name)
    if not kit then
        return false
    end
    amount = math.floor(tonumber(amount) or 0)
    if amount < 0 then
        return false
    end
    kit.budget = amount
    kit.updatedAt = self:Now()
    return true
end

function Kits:SetUseBags(name, enabled)
    local kit = self:Get(name)
    if not kit then
        return false
    end
    kit.useBags = enabled and true or false
    kit.updatedAt = self:Now()
    return true
end

function Kits:CountBags(itemID)
    itemID = tonumber(itemID)
    if not itemID then
        return 0
    end
    local cItem = rawget(_G, "C_Item")
    local getCount = cItem and cItem.GetItemCount or rawget(_G, "GetItemCount")
    if type(getCount) == "function" then
        local ok, count = pcall(getCount, itemID, false, false, false, false)
        if (not ok or not tonumber(count)) and cItem and type(cItem.GetItemCount) == "function" then
            ok, count = pcall(getCount, itemID)
        end
        if ok and tonumber(count) then
            return math.max(0, math.floor(tonumber(count)))
        end
    end
    local count = 0
    local rows = ns.Sell and type(ns.Sell.GetRows) == "function" and ns.Sell:GetRows() or {}
    for _, row in ipairs(rows) do
        if tonumber(row.itemID) == itemID and row.qty then
            count = count + (tonumber(row.qty) or 0)
        end
    end
    return count
end

function Kits:Status(needBuy, maxPrice, observation, priceInfo)
    if needBuy <= 0 then
        return "have", "in bags"
    end
    if not observation or not tonumber(observation.best) then
        if priceInfo and tonumber(priceInfo.price) then
            if tonumber(priceInfo.price) > (tonumber(maxPrice) or 0) then
                return "cached-above", "above cap (cached)"
            end
            return "cached-ready", "within cap (cached)"
        end
        return "unknown", "unknown"
    end
    local best = tonumber(observation.best)
    local available = tonumber(observation.available) or 0
    if available >= needBuy then
        return "ready", "ready"
    end
    if best > (tonumber(maxPrice) or 0) then
        return "above", "above cap"
    end
    return "short", string.format("short %d", needBuy - available)
end

function Kits:AuctionatorEstimate(itemID, name)
    if not itemID then
        return nil
    end
    if ns.db and ns.db.auctionatorPrices == false then
        return nil
    end
    local Auctionator = ns.Auctionator
    if not Auctionator or type(Auctionator.Price) ~= "function" then
        return nil
    end
    return Auctionator:Price(itemID, { name = name })
end

function Kits:Plan(kit, opts)
    opts = opts or {}
    local bagCount = opts.bagCount or function(itemID)
        return self:CountBags(itemID)
    end
    local observations = opts.observations or {}
    local rows = {}
    local totalCap = 0
    local knownEstimate = 0
    local allKnown = true
    for _, component in ipairs(kit.components or {}) do
        local quantity = math.floor(tonumber(component.quantity) or 0)
        local maxPrice = math.floor(tonumber(component.maxPrice) or 0)
        local have = kit.useBags and math.min(quantity, bagCount(component.itemID)) or 0
        local needBuy = math.max(0, quantity - have)
        local observation = observations[component.itemID]
        if not observation and ns.Targets then
            local target = ns.Targets:Get(ns.Targets:KeyFor(component.itemID))
            observation = target and target.obs or nil
        end
        if not observation and opts.liveObservations then
            observation = opts.liveObservations[component.itemID]
        end
        local priceInfo
        if needBuy > 0 and not observation and opts.auctionator ~= false then
            priceInfo = self:AuctionatorEstimate(component.itemID, component.name)
        end
        local status, label = self:Status(needBuy, maxPrice, observation, priceInfo)
        local estimate
        local estimateSource
        if needBuy == 0 then
            estimate = 0
        elseif
            observation
            and observation.canFill
            and observation.estimatedCost
            and observation.requestedQty == needBuy
        then
            estimate = observation.estimatedCost
            estimateSource = "live"
        elseif observation and tonumber(observation.best) and label == "ready" then
            estimate = needBuy * tonumber(observation.best)
            estimateSource = "live"
        elseif priceInfo and tonumber(priceInfo.price) then
            estimate = needBuy * tonumber(priceInfo.price)
            estimateSource = "Auctionator"
        end
        if estimate then
            knownEstimate = knownEstimate + estimate
        elseif needBuy > 0 then
            allKnown = false
        end
        totalCap = totalCap + needBuy * maxPrice
        rows[#rows + 1] = {
            component = component,
            itemID = component.itemID,
            name = component.name,
            need = quantity,
            have = have,
            buyQty = needBuy,
            maxPrice = maxPrice,
            observation = observation,
            auctionator = priceInfo,
            status = status,
            label = label,
            estimate = estimate,
            estimateSource = estimateSource,
        }
    end
    return {
        kit = kit,
        rows = rows,
        totalCap = totalCap,
        estimate = allKnown and knownEstimate or nil,
        budget = tonumber(kit.budget) or 0,
    }
end
