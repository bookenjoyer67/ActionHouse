local ADDON_NAME, ns = ...
local Actions = ns.Actions or {}

ns.Actions = Actions

local internal = Actions.internal or {}
Actions.internal = internal

local DURATION_BY_TEXT = { ["2h"] = 1, ["8h"] = 2, ["24h"] = 3 }
local RULES_VERSION = 1
local MAX_RULES = 500

local trim = ns.Compat.Trim

local function message(text, isError)
    if ns.UI and ns.UI.SetMessage then
        ns.UI:SetMessage(text, isError)
    elseif isError then
        ns:Print(text)
    end
end

local function stripQuotes(text)
    text = trim(text)
    if #text >= 2 then
        local first = text:sub(1, 1)
        local last = text:sub(-1)
        if (first == '"' or first == "'") and last == first then
            local inner = trim(text:sub(2, -2))
            if inner == "" then
                return nil, "Enter an item name."
            end
            return inner
        end
    end
    if text:find('"', 1, true) or text:find("'", 1, true) then
        return nil, "Close the item name with a matching quote."
    end
    return text
end

local function parseMoney(text)
    local value, err = ns.Money.Parse(text)
    if not value then
        return nil, err or "Invalid money amount."
    end
    value = math.floor(value)
    if value < 1 then
        return nil, "Price must be at least 1c."
    end
    return value
end

local function copyItemKey(itemKey)
    if type(itemKey) ~= "table" then
        return nil
    end
    local copy = {}
    for key, value in pairs(itemKey) do
        if type(value) ~= "table" and type(value) ~= "function" then
            copy[key] = value
        end
    end
    return copy
end

local function itemKeyMatches(expected, actual)
    if type(expected) ~= "table" or type(actual) ~= "table" then
        return true
    end
    return tostring(expected.itemID or "") == tostring(actual.itemID or "")
        and tostring(expected.itemLevel or 0) == tostring(actual.itemLevel or 0)
        and tostring(expected.itemSuffix or 0) == tostring(actual.itemSuffix or 0)
        and tostring(expected.battlePetSpeciesID or 0) == tostring(actual.battlePetSpeciesID or 0)
end

local function durationErrorText()
    if ns.Sell and ns.Sell.DurationErrorText then
        return ns.Sell:DurationErrorText()
    end
    return "Duration must be 2, 8, or 24 hours."
end

local function parseDuration(text)
    if not text then
        return nil
    end
    local lower = tostring(text):lower()
    if ns.Sell and ns.Sell.DurationIndexFromHours then
        local hours = tonumber(lower:match("^(%d+)h$"))
        local duration = hours and ns.Sell:DurationIndexFromHours(hours)
        if not duration then
            return nil, durationErrorText()
        end
        return duration
    end
    local duration = DURATION_BY_TEXT[lower]
    if not duration then
        return nil, durationErrorText()
    end
    return duration
end

local function parsePositiveInteger(text, label)
    local value = tonumber(text)
    if not value or value < 1 or value ~= math.floor(value) or value > 999999 then
        return nil, (label or "Quantity") .. " must be a positive whole number."
    end
    return value
end

function Actions:ParseBuy(text)
    text = trim(text)
    local quantityText, rest, moneyText = tostring(text or ""):match("^(%d+)%s+(.-)%s*<=%s*(.-)%s*$")
    if not quantityText or trim(moneyText) == "" then
        return nil, "Usage: :buy <qty> <item> <= <unit-price>"
    end
    local quantity, err = parsePositiveInteger(quantityText, "Quantity")
    if not quantity then
        return nil, err
    end
    local maxPrice, moneyErr = parseMoney(moneyText)
    if not maxPrice then
        return nil, moneyErr
    end
    local itemName
    itemName, err = stripQuotes(rest)
    if not itemName then
        return nil, err
    end
    return {
        kind = "buy",
        quantity = quantity,
        maxPrice = maxPrice,
        itemName = itemName,
    }
end

function Actions:ParsePost(text)
    text = trim(text)
    local quantityText, rest = tostring(text or ""):match("^(%d+)%s+(.+)$")
    if not quantityText then
        return nil, "Usage: :post <qty> <item> [under <amount>|match|at <price>] [2h|8h|24h]"
    end
    local quantity, err = parsePositiveInteger(quantityText, "Quantity")
    if not quantity then
        return nil, err
    end
    rest = trim(rest)
    local duration
    local beforeDuration, durationText = rest:match("^(.-)%s+(%d+[hH])$")
    if durationText then
        duration, err = parseDuration(durationText)
        if not duration then
            return nil, err
        end
        rest = trim(beforeDuration)
    end
    local pricing
    local itemText, underText = rest:match("^(.-)%s+[Uu][Nn][Dd][Ee][Rr]%s+(%S+)$")
    if underText then
        local amount
        amount, err = parseMoney(underText)
        if not amount then
            return nil, "Undercut amount: " .. tostring(err)
        end
        pricing = { mode = "under", amount = amount }
        rest = trim(itemText)
    else
        local prefix, atText = rest:match("^(.-)%s+[Aa][Tt]%s+(%S+)$")
        if atText then
            local amount
            amount, err = parseMoney(atText)
            if not amount then
                return nil, "Fixed price: " .. tostring(err)
            end
            pricing = { mode = "fixed", amount = amount }
            rest = trim(prefix)
        else
            local matchItem = rest:match("^(.-)%s+[Mm][Aa][Tt][Cc][Hh]$")
            if matchItem then
                pricing = { mode = "match" }
                rest = trim(matchItem)
            end
        end
    end
    local itemName
    itemName, err = stripQuotes(rest)
    if not itemName then
        return nil, err
    end
    return {
        kind = "post",
        quantity = quantity,
        itemName = itemName,
        pricing = pricing,
        duration = duration,
    }
end

function Actions:ParseWant(text)
    text = trim(text)
    local itemText, moneyText = tostring(text or ""):match("^(.-)%s*<=%s*(.-)%s*$")
    if not itemText or trim(moneyText) == "" then
        return nil, "Usage: :want <item> <= <unit-price>"
    end
    local maxPrice, err = parseMoney(moneyText)
    if not maxPrice then
        return nil, err
    end
    local itemName
    itemName, err = stripQuotes(itemText)
    if not itemName then
        return nil, err
    end
    return {
        kind = "want",
        itemName = itemName,
        maxPrice = maxPrice,
    }
end

function Actions:ParseKitAdd(text)
    text = trim(text)
    local name, quantityText, rest, moneyText = tostring(text or ""):match("^(%S+)%s+(%d+)%s+(.-)%s*<=%s*(%S+)%s*$")
    if not name then
        return nil, "Usage: :kit add <name> <qty> <item> <= <unit-price>"
    end
    local quantity, err = parsePositiveInteger(quantityText, "Quantity")
    if not quantity then
        return nil, err
    end
    local maxPrice
    maxPrice, err = parseMoney(moneyText)
    if not maxPrice then
        return nil, err
    end
    local itemName
    itemName, err = stripQuotes(rest)
    if not itemName then
        return nil, err
    end
    return { name = name, quantity = quantity, maxPrice = maxPrice, itemName = itemName }
end

function Actions:ParseQuantityAndPrice(text)
    local quantityText, moneyText = tostring(text or ""):match("^(%d+)%s+(%S+)%s*$")
    if not quantityText then
        return nil, "Enter: <qty> <unit-price>"
    end
    local quantity, err = parsePositiveInteger(quantityText, "Quantity")
    if not quantity then
        return nil, err
    end
    local maxPrice
    maxPrice, err = parseMoney(moneyText)
    if not maxPrice then
        return nil, err
    end
    return quantity, maxPrice
end

function Actions:ParsePrice(text)
    local value, err = parseMoney(trim(text))
    if not value then
        return nil, err or "Enter a price."
    end
    return value
end

function Actions:FormatPricing(pricing)
    if type(pricing) ~= "table" then
        return "no rule"
    end
    if pricing.mode == "match" then
        return "match lowest"
    elseif pricing.mode == "under" then
        return "lowest -" .. ns.Money.FormatShort(tonumber(pricing.amount) or 0)
    elseif pricing.mode == "fixed" then
        return "at " .. ns.Money.FormatShort(tonumber(pricing.amount) or 0)
    end
    return "no rule"
end

-- Posting rules -------------------------------------------------------------

function Actions:EnsureRulesDB()
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    local store = db.postRules
    if type(store) ~= "table" then
        store = { version = RULES_VERSION, items = {} }
        db.postRules = store
    end
    if type(store.items) ~= "table" then
        store.items = {}
    end
    store.version = RULES_VERSION
    return store
end

function Actions:GetRule(itemID)
    local store = self:EnsureRulesDB()
    itemID = tonumber(itemID)
    if not store or not itemID then
        return nil
    end
    return store.items[itemID]
end

function Actions:SetRule(itemID, pricing, duration, name)
    if ns.db and ns.db.postRulesEnabled == false then
        return false
    end
    itemID = tonumber(itemID)
    if not itemID or type(pricing) ~= "table" then
        return false
    end
    if pricing.mode ~= "under" and pricing.mode ~= "match" then
        return false
    end
    local store = self:EnsureRulesDB()
    if not store then
        return false
    end
    if not store.items[itemID] then
        local count = 0
        for _ in pairs(store.items) do
            count = count + 1
        end
        if count >= MAX_RULES then
            return false
        end
    end
    local normalizedDuration
    if ns.Sell and ns.Sell.NormalizeDuration then
        normalizedDuration = ns.Sell:NormalizeDuration(duration)
    else
        normalizedDuration = tonumber(duration) or 3
    end
    store.items[itemID] = {
        name = name and trim(name) ~= "" and trim(name) or nil,
        duration = normalizedDuration,
        pricing = {
            mode = pricing.mode,
            amount = pricing.mode == "under" and math.max(1, math.floor(tonumber(pricing.amount) or 1)) or nil,
        },
    }
    return true
end

function Actions:ForgetRule(itemID)
    local store = self:EnsureRulesDB()
    itemID = tonumber(itemID)
    if not store or not itemID or not store.items[itemID] then
        return false
    end
    store.items[itemID] = nil
    return true
end

function Actions:ListRules()
    local store = self:EnsureRulesDB()
    local result = {}
    if not store then
        return result
    end
    for itemID, rule in pairs(store.items) do
        local name = rule.name
        if not name and ns.History and ns.History.FindRecord then
            local _, record = ns.History:FindRecord(itemID)
            name = record and record.name
        end
        result[#result + 1] = {
            itemID = tonumber(itemID),
            name = name or ("Item " .. tostring(itemID)),
            rule = rule,
        }
    end
    table.sort(result, function(left, right)
        return tostring(left.name):lower() < tostring(right.name):lower()
    end)
    return result
end

function Actions:ClearRules()
    local store = self:EnsureRulesDB()
    local count = 0
    if not store then
        return 0
    end
    for itemID in pairs(store.items) do
        store.items[itemID] = nil
        count = count + 1
    end
    return count
end

-- Repeat --------------------------------------------------------------------

function Actions:RememberLast(spec, quantity)
    if not spec then
        return
    end
    local copy = {
        kind = spec.kind,
        itemID = tonumber(spec.itemID),
        itemName = spec.itemName,
        quantity = tonumber(quantity) or tonumber(spec.quantity),
    }
    if spec.kind == "buy" then
        copy.maxPrice = tonumber(spec.maxPrice)
    elseif spec.kind == "post" then
        copy.duration = tonumber(spec.duration)
        if type(spec.pricing) == "table" and spec.pricing.mode ~= "fixed" then
            copy.pricing = {
                mode = spec.pricing.mode,
                amount = spec.pricing.amount and math.max(1, math.floor(tonumber(spec.pricing.amount) or 1)) or nil,
            }
        end
    end
    self.last = copy
end

function Actions:Repeat(count)
    local last = self.last
    if not last then
        message("No action to repeat. Use :buy or :post first.")
        return false
    end
    local UI = ns.UI
    local row = UI and UI.state and UI.state:GetSelected()
    if not row then
        message("No row selected.", true)
        return false
    end
    local quantity = tonumber(count) or tonumber(last.quantity) or 1
    if quantity < 1 then
        quantity = tonumber(last.quantity) or 1
    end
    if last.kind == "buy" then
        if UI.state.tab ~= "buy" then
            message("Repeat buy on a Buy row.", true)
            return false
        end
        local spec = {
            kind = "buy",
            itemID = row.itemID,
            itemName = row.name,
            quantity = quantity,
            maxPrice = last.maxPrice,
        }
        if row.kind ~= "commodity" then
            message("Repeat buy supports commodity rows only.", true)
            return false
        end
        return self:Start(spec, { source = "repeat" })
    elseif last.kind == "post" then
        if UI.state.tab ~= "sell" then
            message("Repeat post on a Sell row.", true)
            return false
        end
        if row.kind ~= "commodity" then
            message("Repeat post supports commodity stacks only.", true)
            return false
        end
        if not last.pricing then
            message("The last post used a fixed price, which is not repeated. Use :post with a rule.", true)
            return false
        end
        local spec = {
            kind = "post",
            itemID = row.itemID,
            itemName = row.name,
            quantity = quantity,
            pricing = last.pricing,
            duration = last.duration,
        }
        return self:Start(spec, { source = "repeat" })
    end
    message("Nothing repeatable.", true)
    return false
end

internal.message = message
internal.copyItemKey = copyItemKey
internal.itemKeyMatches = itemKeyMatches
