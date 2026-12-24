local ADDON_NAME, ns = ...

local Auctionator = {}
ns.Auctionator = Auctionator

local CALLER_ID = "ActionHouse"
local CACHE_LIMIT = 4000

local function getAuctionator()
    return rawget(_G, "Auctionator")
end

local function getAPI()
    local auctionator = getAuctionator()
    local api = type(auctionator) == "table" and auctionator.API
    local v1 = type(api) == "table" and api.v1
    if type(v1) == "table" then
        return v1
    end
    return nil
end

local function now()
    if ns.History and type(ns.History.Now) == "function" then
        local ok, value = pcall(ns.History.Now, ns.History)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    return ns.Compat.Now()
end

local trim = ns.Compat.Trim

local function positiveNumber(value)
    local number = tonumber(value)
    if number and number > 0 then
        return number
    end
    return nil
end

local function copyArray(source)
    local result = {}
    for index, value in ipairs(source or {}) do
        result[index] = value
    end
    return result
end

local function stripQuotes(text)
    text = trim(text)
    local inner = text:match('^"(.*)"$')
    if inner then
        return trim(inner)
    end
    inner = text:match("^'(.*)'$")
    if inner then
        return trim(inner)
    end
    return text
end

local itemKeySuffixCache = setmetatable({}, { __mode = "k" })

local function itemKeySuffix(itemKey)
    if type(itemKey) ~= "table" then
        return ""
    end
    local level = tonumber(itemKey.itemLevel) or 0
    local suffix = tonumber(itemKey.itemSuffix) or 0
    local pet = tonumber(itemKey.battlePetSpeciesID) or 0
    local cached = itemKeySuffixCache[itemKey]
    if cached and cached.level == level and cached.suffix == suffix and cached.pet == pet then
        return cached.text
    end
    local text = ":" .. tostring(level) .. ":" .. tostring(suffix) .. ":" .. tostring(pet)
    itemKeySuffixCache[itemKey] = { level = level, suffix = suffix, pet = pet, text = text }
    return text
end

local function callV1(name, ...)
    local api = getAPI()
    local fn = api and api[name]
    if type(fn) ~= "function" then
        return false, nil
    end
    local ok, result = pcall(fn, CALLER_ID, ...)
    if not ok then
        return false, nil
    end
    return true, result
end

local function callLegacy(auctionator, name, ...)
    local fn = type(auctionator) == "table" and auctionator[name]
    if type(fn) ~= "function" then
        return nil
    end
    local ok, result = pcall(fn, ...)
    if ok then
        return result
    end
    local methodOk, methodResult = pcall(fn, auctionator, ...)
    if methodOk then
        return methodResult
    end
    return nil
end

function Auctionator:Available()
    return type(getAuctionator()) == "table"
end

function Auctionator:HasAPI()
    return getAPI() ~= nil
end

function Auctionator:Init()
    self:EnsureListener()
end

function Auctionator:EnsureListener()
    if self.listenerRegistered then
        return true
    end
    if not self:Available() then
        return false
    end
    local api = getAPI()
    if not api or type(api.RegisterForDBUpdate) ~= "function" then
        return false
    end
    local ok = pcall(api.RegisterForDBUpdate, CALLER_ID, function()
        self:OnDatabaseUpdate()
    end)
    if ok then
        self.listenerRegistered = true
        return true
    end
    return false
end

function Auctionator:Invalidate(refresh)
    self.revision = (tonumber(self.revision) or 0) + 1
    self.priceCache = {}
    self.cacheCount = 0
    self.priceKeyCache = {}
    self.priceKeyCount = 0
    if ns.Value and type(ns.Value.ClearCache) == "function" then
        pcall(ns.Value.ClearCache, ns.Value)
    end
    if refresh then
        self:RefreshUI()
    end
end

function Auctionator:ScheduleItemIndexRefresh()
    if self.itemIndexRefreshPending then
        return
    end
    self.itemIndexRefreshPending = true
    local function run()
        self.itemIndexRefreshPending = false
        if ns.ItemIndex and type(ns.ItemIndex.RefreshFromAuctionator) == "function" then
            ns.ItemIndex:RefreshFromAuctionator()
        end
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, 0.5, run)
        if ok then
            return
        end
    end
    run()
end

function Auctionator:OnDatabaseUpdate()
    self:Invalidate(false)
    if ns.Manage and type(ns.Manage.InvalidateMarketResults) == "function" then
        pcall(ns.Manage.InvalidateMarketResults, ns.Manage)
    end
    self:ScheduleItemIndexRefresh()
    if self.refreshPending then
        return
    end
    self.refreshPending = true
    local function run()
        self.refreshPending = false
        self:RefreshUI()
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, 0, run)
        if ok then
            return
        end
    end
    run()
end

function Auctionator:RefreshUI()
    local UI = ns.UI
    if not UI or not UI.state or type(UI.IsShown) ~= "function" or not UI:IsShown() then
        return
    end
    if UI.state.mode == "SELLFORM" and ns.Sell and type(ns.Sell.OnAuctionatorUpdate) == "function" then
        pcall(ns.Sell.OnAuctionatorUpdate, ns.Sell)
    end
    if UI.board and UI.board:IsShown() and UI.board.Render then
        pcall(UI.board.Render, UI.board)
    end
    if UI.state.tab == "buy" and UI.state.mode ~= "SELLFORM" and type(UI.IsLive) == "function" and UI:IsLive() then
        if type(UI.LoadRows) == "function" then
            pcall(UI.LoadRows, UI, false)
        end
        if type(UI.Refresh) == "function" then
            pcall(UI.Refresh, UI)
        end
    elseif type(UI.RefreshDetails) == "function" then
        if
            UI.state.tab == "owned"
            and ns.Manage
            and type(ns.Manage.ApplyOwnedMarketRows) == "function"
        then
            pcall(ns.Manage.ApplyOwnedMarketRows, ns.Manage)
            if type(UI.Refresh) == "function" then
                pcall(UI.Refresh, UI)
            end
        end
        pcall(UI.RefreshDetails, UI)
    end
end

function Auctionator:ShouldUsePrices()
    local db = ns.db
    return type(db) ~= "table" or db.auctionatorPrices ~= false
end

local function putPriceCache(auctionator, cacheKey, value)
    local count = tonumber(auctionator.cacheCount) or 0
    if count >= CACHE_LIMIT then
        auctionator.priceCache = {}
        count = 0
    end
    if auctionator.priceCache[cacheKey] == nil then
        count = count + 1
    end
    auctionator.priceCache[cacheKey] = value
    auctionator.cacheCount = count
end

function Auctionator:PriceKey(itemID, itemLink, itemKey)
    return tostring(tonumber(itemID) or 0) .. "|" .. tostring(itemLink or "") .. "|" .. itemKeySuffix(itemKey)
end

function Auctionator:Price(itemID, opts)
    opts = opts or {}
    if not self:ShouldUsePrices() or not self:Available() then
        return nil
    end
    itemID = tonumber(itemID)
    local itemLink = type(opts.itemLink) == "string" and opts.itemLink ~= "" and opts.itemLink or nil
    local itemKey = type(opts.itemKey) == "table" and opts.itemKey or nil
    if not itemID and not itemKey and not itemLink then
        return nil
    end

    local cacheKey = opts.cacheKey
    if type(cacheKey) ~= "string" then
        if not itemLink and not itemKey and itemID then
            local keyCache = self.priceKeyCache
            if not keyCache then
                keyCache = {}
                self.priceKeyCache = keyCache
                self.priceKeyCount = 0
            end
            cacheKey = keyCache[itemID]
            if not cacheKey then
                local keyCount = tonumber(self.priceKeyCount) or 0
                if keyCount >= CACHE_LIMIT then
                    keyCache = {}
                    self.priceKeyCache = keyCache
                    keyCount = 0
                end
                cacheKey = self:PriceKey(itemID, nil, nil)
                keyCache[itemID] = cacheKey
                self.priceKeyCount = keyCount + 1
            end
        else
            cacheKey = self:PriceKey(itemID, itemLink, itemKey)
        end
    end
    self.priceCache = self.priceCache or {}
    local cached = self.priceCache[cacheKey]
    if cached ~= nil then
        if cached == false then
            return nil
        end
        return cached
    end

    self:EnsureListener()

    local auctionator = getAuctionator()
    local price
    local usedLink = false

    if itemLink then
        local ok, value = callV1("GetAuctionPriceByItemLink", itemLink)
        if ok then
            price = positiveNumber(value)
        end
        if not price then
            price = positiveNumber(callLegacy(auctionator, "GetAuctionPriceByItemLink", itemLink))
        end
        if price then
            usedLink = true
        end
    end
    if not price and itemID then
        local ok, value = callV1("GetAuctionPriceByItemID", itemID)
        if ok then
            price = positiveNumber(value)
        end
        if not price then
            price = positiveNumber(callLegacy(auctionator, "GetAuctionPriceByItemID", itemID))
        end
        if not price then
            price = positiveNumber(callLegacy(auctionator, "GetAuctionPrice", itemID))
        end
    end

    local info
    if price then
        local age
        local ageName = usedLink and "GetAuctionAgeByItemLink" or "GetAuctionAgeByItemID"
        local ageArg = usedLink and itemLink or itemID
        if ageArg then
            local ok, value = callV1(ageName, ageArg)
            if ok then
                age = tonumber(value)
            end
        end
        if age == nil and itemID then
            local ok, value = callV1("GetAuctionAgeByItemID", itemID)
            if ok then
                age = tonumber(value)
            end
        end
        info = {
            price = price,
            age = age,
            source = "Auctionator",
            linkUsed = usedLink,
        }
    end

    if not info then
        putPriceCache(self, cacheKey, false)
        return nil
    end
    putPriceCache(self, cacheKey, info)
    return info
end

function Auctionator:FormatAge(age)
    age = tonumber(age)
    if not age then
        return "age unknown"
    end
    age = math.max(0, math.floor(age))
    if age == 0 then
        return "today"
    end
    return string.format("%dd ago", age)
end

function Auctionator:Label(info)
    if not info or not tonumber(info.price) then
        return "no Auctionator data"
    end
    local label = "Auctionator low " .. ns.Money.FormatShort(info.price)
    if tonumber(info.age) ~= nil then
        label = label .. " (" .. self:FormatAge(info.age) .. ")"
    end
    return label
end

function Auctionator:HistoryKeys(itemID, opts)
    opts = opts or {}
    local keys = {}
    local seen = {}
    local function add(key)
        if type(key) == "string" and key ~= "" and not seen[key] then
            seen[key] = true
            keys[#keys + 1] = key
        end
    end

    if type(opts.dbKey) == "string" and opts.dbKey ~= "" then
        add(opts.dbKey)
    end

    local auctionator = getAuctionator()
    local utilities = type(auctionator) == "table" and auctionator.Utilities
    local itemLink = opts.itemLink
    if type(itemLink) == "string" and itemLink ~= "" and type(utilities) == "table" then
        if type(utilities.DBKeyFromLink) == "function" then
            local captured
            local ok = pcall(utilities.DBKeyFromLink, itemLink, function(value)
                if type(value) == "table" then
                    captured = value
                end
            end)
            if ok and type(captured) == "table" then
                for _, key in ipairs(captured) do
                    add(key)
                end
            end
        end
        if type(utilities.BasicDBKeyFromLink) == "function" then
            local ok, key = pcall(utilities.BasicDBKeyFromLink, itemLink)
            if ok then
                add(key)
            end
        end
    end

    local itemKey = opts.itemKey
    if type(itemKey) == "table" then
        local pet = tonumber(itemKey.battlePetSpeciesID) or 0
        if pet > 0 then
            add("p:" .. tostring(pet))
        end
        local level = tonumber(itemKey.itemLevel) or 0
        local id = tonumber(itemKey.itemID) or tonumber(itemID)
        if id and level > 0 then
            add("g:" .. tostring(id) .. ":" .. tostring(level))
        end
    end

    itemID = tonumber(itemID)
    if itemID then
        add(tostring(itemID))
    end
    return keys
end

local function normalizeHistoryEntries(entries)
    local result = {}
    for _, entry in ipairs(entries or {}) do
        if type(entry) == "table" then
            local rawDay = tonumber(entry.rawDay or entry.day)
            local low = positiveNumber(entry.minSeen or entry.min or entry.low)
            local high = positiveNumber(entry.maxSeen or entry.high or entry.max)
            local available = tonumber(entry.available or entry.qty)
            if rawDay and (low or high) then
                result[#result + 1] = {
                    rawDay = rawDay,
                    min = low or high,
                    high = high or low,
                    qty = available and math.max(0, available) or nil,
                }
            end
        end
    end
    table.sort(result, function(left, right)
        return left.rawDay < right.rawDay
    end)
    return result
end

local function historyFromRawEntry(entry)
    if type(entry) ~= "table" then
        return {}
    end
    local days = {}
    local seen = {}
    for day in pairs(entry.h or {}) do
        if not seen[day] then
            seen[day] = true
            days[#days + 1] = day
        end
    end
    for day in pairs(entry.l or {}) do
        if not seen[day] then
            seen[day] = true
            days[#days + 1] = day
        end
    end
    local result = {}
    for _, day in ipairs(days) do
        local high = positiveNumber((entry.h or {})[day])
        local low = positiveNumber((entry.l or {})[day]) or high
        local available = (entry.a or {})[day]
        if tonumber(day) and (low or high) then
            result[#result + 1] = {
                rawDay = tonumber(day),
                minSeen = low or high,
                maxSeen = high or low,
                available = tonumber(available),
            }
        end
    end
    return result
end

function Auctionator:RawHistory(itemID, opts)
    if not self:ShouldUsePrices() or not self:Available() then
        return nil
    end
    local keys = self:HistoryKeys(itemID, opts)
    if #keys == 0 then
        return nil
    end
    local auctionator = getAuctionator()
    local database = auctionator.Database
    if type(database) == "table" and type(database.GetPriceHistory) == "function" then
        for _, key in ipairs(keys) do
            local ok, entries = pcall(database.GetPriceHistory, database, key)
            if ok then
                local normalized = normalizeHistoryEntries(entries)
                if #normalized > 0 then
                    return normalized
                end
            end
        end
    end
    local raw = type(database) == "table" and database.db
    if type(raw) == "table" then
        for _, key in ipairs(keys) do
            local entries
            local ok, value = pcall(function()
                return raw[key]
            end)
            if ok and type(value) == "table" then
                entries = normalizeHistoryEntries(historyFromRawEntry(value))
            end
            if entries and #entries > 0 then
                return entries
            end
        end
    end
    return nil
end

function Auctionator:History(itemID, opts)
    opts = opts or {}
    local entries = self:RawHistory(itemID, opts)
    if not entries or #entries == 0 then
        return nil
    end
    local auctionator = getAuctionator()
    local constants = type(auctionator) == "table" and auctionator.Constants
    local scanDayZero = type(constants) == "table" and tonumber(constants.SCAN_DAY_0) or nil
    local clock = now()
    local maxDay = entries[#entries].rawDay
    for _, entry in ipairs(entries) do
        if scanDayZero then
            entry.dayStart = entry.rawDay * 86400 + scanDayZero
        else
            entry.dayStart = clock - (maxDay - entry.rawDay) * 86400
        end
    end
    return entries
end

function Auctionator:AllHistoryKeys(skipSort)
    if not self:ShouldUsePrices() or not self:Available() then
        return {}
    end
    local auctionator = getAuctionator()
    local database = type(auctionator) == "table" and auctionator.Database
    local raw = type(database) == "table" and database.db
    if type(raw) ~= "table" then
        return {}
    end
    local result = {}
    local seen = {}
    local ok = pcall(function()
        for key, value in pairs(raw) do
            if type(key) == "string" and type(value) == "table" then
                local itemID = tonumber(key:match("^(%d+)$"))
                    or tonumber(key:match("^g:(%d+):"))
                    or tonumber(key:match("^gr:(%d+):"))
                if itemID and not seen[itemID] then
                    seen[itemID] = true
                    result[#result + 1] = { itemID = itemID, dbKey = key }
                end
            end
        end
    end)
    if not ok then
        return {}
    end
    if not skipSort then
        table.sort(result, function(left, right)
            return left.itemID < right.itemID
        end)
    end
    return result
end

function Auctionator:ListNames()
    local names = {}
    local seen = {}
    local function add(name, temporary)
        name = tostring(name or "")
        if name ~= "" and not temporary and not seen[name] then
            seen[name] = true
            names[#names + 1] = name
        end
    end

    local auctionator = getAuctionator()
    local manager = type(auctionator) == "table" and auctionator.Shopping
    manager = type(manager) == "table" and manager.ListManager or nil
    if type(manager) == "table" and type(manager.GetCount) == "function" and type(manager.GetByIndex) == "function" then
        local countOk, count = pcall(manager.GetCount, manager)
        if countOk and tonumber(count) then
            for index = 1, tonumber(count) do
                local listOk, list = pcall(manager.GetByIndex, manager, index)
                if listOk and type(list) == "table" then
                    local name = list.name
                    if type(list.GetName) == "function" then
                        local nameOk, value = pcall(list.GetName, list)
                        if nameOk then
                            name = value
                        end
                    end
                    local temporary = list.isTemporary == true
                    if type(list.IsTemporary) == "function" then
                        local tempOk, value = pcall(list.IsTemporary, list)
                        if tempOk then
                            temporary = value and true or false
                        end
                    end
                    add(name, temporary)
                end
            end
        end
    end
    if #names > 0 then
        table.sort(names, function(left, right)
            return left:lower() < right:lower()
        end)
        return names
    end

    local raw = rawget(_G, "AUCTIONATOR_SHOPPING_LISTS")
    if type(raw) == "table" then
        for _, list in ipairs(raw) do
            if type(list) == "table" then
                add(list.name, list.isTemporary == true)
            end
        end
    end
    table.sort(names, function(left, right)
        return left:lower() < right:lower()
    end)
    return names
end

function Auctionator:GetListItems(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    local ok, items = callV1("GetShoppingListItems", name)
    if ok and type(items) == "table" then
        return copyArray(items)
    end
    local auctionator = getAuctionator()
    local shopping = type(auctionator) == "table" and auctionator.Shopping
    local manager = type(shopping) == "table" and shopping.ListManager
    if type(manager) == "table" and type(manager.GetByName) == "function" then
        local listOk, list = pcall(manager.GetByName, manager, name)
        if listOk and type(list) == "table" and type(list.GetAllItems) == "function" then
            local itemsOk, values = pcall(list.GetAllItems, list)
            if itemsOk and type(values) == "table" then
                return copyArray(values)
            end
        end
    end
    local raw = rawget(_G, "AUCTIONATOR_SHOPPING_LISTS")
    if type(raw) == "table" then
        for _, list in ipairs(raw) do
            if type(list) == "table" and list.name == name and type(list.items) == "table" then
                return copyArray(list.items)
            end
        end
    end
    return nil
end

function Auctionator:CreateList(name, items)
    if type(name) ~= "string" or name == "" or type(items) ~= "table" then
        return false, "Invalid shopping list."
    end
    local api = getAPI()
    local create = api and api.CreateShoppingList
    if type(create) == "function" then
        local ok, err = pcall(create, CALLER_ID, name, items)
        if ok then
            return true
        end
        return false, tostring(err)
    end
    local auctionator = getAuctionator()
    local shopping = type(auctionator) == "table" and auctionator.Shopping
    local manager = type(shopping) == "table" and shopping.ListManager
    if
        type(manager) == "table"
        and type(manager.Create) == "function"
        and type(manager.Delete) == "function"
        and type(manager.GetByName) == "function"
    then
        if type(manager.GetIndexForName) == "function" then
            local hasOk, index = pcall(manager.GetIndexForName, manager, name)
            if hasOk and index ~= nil then
                pcall(manager.Delete, manager, name)
            end
        end
        local createOk, err = pcall(manager.Create, manager, name, false)
        if not createOk then
            return false, tostring(err)
        end
        local getOk, list = pcall(manager.GetByName, manager, name)
        if not getOk or type(list) ~= "table" or type(list.AppendItems) ~= "function" then
            return false, "Could not create Auctionator shopping list."
        end
        local appendOk, appendErr = pcall(list.AppendItems, list, items)
        if not appendOk then
            return false, tostring(appendErr)
        end
        return true
    end
    return false, "Auctionator shopping list API is unavailable."
end

function Auctionator:ParseListEntry(text)
    if type(text) ~= "string" or trim(text) == "" then
        return nil
    end
    local term
    local api = getAPI()
    if api and type(api.ConvertFromSearchString) == "function" then
        local ok, value = pcall(api.ConvertFromSearchString, CALLER_ID, text)
        if ok and type(value) == "table" then
            term = value
        end
    end
    if term then
        local name = stripQuotes(term.searchString or "")
        if name == "" then
            return nil
        end
        return {
            name = name,
            quantity = math.max(1, math.floor(tonumber(term.quantity) or 1)),
            maxPrice = positiveNumber(term.maxPrice),
            raw = text,
        }
    end

    local name = text
    local quantity = 1
    if text:find(";", 1, true) then
        local first = text:match("^([^;]*)")
        name = stripQuotes(first or "")
        local last = text:match(";([^;]+)$")
        if last then
            quantity = tonumber(last) or 1
        end
    end
    name = stripQuotes(name)
    if name == "" then
        return nil
    end
    return {
        name = name,
        quantity = math.max(1, math.floor(quantity)),
        raw = text,
    }
end

function Auctionator:FormatListEntry(name, quantity, maxPrice)
    name = stripQuotes(name)
    if name == "" then
        return nil
    end
    quantity = math.max(1, math.floor(tonumber(quantity) or 1))
    maxPrice = positiveNumber(maxPrice)
    local term = {
        searchString = name,
        isExact = true,
        quantity = quantity,
    }
    if maxPrice then
        term.maxPrice = math.floor(maxPrice)
    end
    local api = getAPI()
    if api and type(api.ConvertToSearchString) == "function" then
        local ok, text = pcall(api.ConvertToSearchString, CALLER_ID, term)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
        if maxPrice then
            term.maxPrice = nil
            ok, text = pcall(api.ConvertToSearchString, CALLER_ID, term)
            if ok and type(text) == "string" and text ~= "" then
                return text
            end
        end
    end
    if name:find('"', 1, true) or name:find(";", 1, true) or name:find("^", 1, true) then
        return name
    end
    return '"' .. name .. '"'
end

function Auctionator:MultiSearch(terms, exact)
    if not self:Available() then
        return false, "Auctionator is not installed or not loaded."
    end
    if type(terms) == "string" then
        terms = { terms }
    end
    if type(terms) ~= "table" then
        return false, "No search terms."
    end
    local cleaned = {}
    for _, term in ipairs(terms) do
        term = trim(term)
        if term ~= "" then
            cleaned[#cleaned + 1] = term
        end
    end
    if #cleaned == 0 then
        return false, "No search terms."
    end
    if not ns.Compat:IsAuctionHouseOpen() then
        return false, "Open the auction house first."
    end
    local api = getAPI()
    local name = exact and "MultiSearchExact" or "MultiSearch"
    local fn = api and api[name]
    if type(fn) ~= "function" then
        fn = api and api.MultiSearch
    end
    if type(fn) ~= "function" then
        return false, "Auctionator multi-search is unavailable in this version."
    end
    local ok, err = pcall(fn, CALLER_ID, cleaned)
    if not ok then
        return false, tostring(err)
    end
    return true
end

function Auctionator:StatusLines()
    local lines = {}
    if not self:Available() then
        lines[#lines + 1] = "Auctionator: not installed or not loaded."
        return lines
    end
    lines[#lines + 1] = "Auctionator: loaded" .. (self:HasAPI() and " (API v1)" or " (no API v1)")
    lines[#lines + 1] = "Price fallback: " .. (self:ShouldUsePrices() and "on" or "off")
    local names = self:ListNames()
    lines[#lines + 1] = "Shopping lists: " .. tostring(#names)
    if ns.Scan and type(ns.Scan.Status) == "function" then
        local ok, status = pcall(ns.Scan.Status, ns.Scan)
        if ok then
            lines[#lines + 1] = tostring(status)
        end
    end
    local keys = self:AllHistoryKeys()
    if #keys > 0 then
        lines[#lines + 1] = "Price database: " .. tostring(#keys) .. " item keys"
    end
    return lines
end
