local ADDON_NAME, ns = ...
local Sell = {}

ns.Sell = Sell

local BAG_IDS = { 0, 1, 2, 3, 4, 5 }
local DURATION_ORDER = { 1, 2, 3 }
local FOREVER_DURATION_LABELS = { [1] = "2h", [2] = "8h", [3] = "24h" }
local FOREVER_DURATION_HOURS = { [1] = 2, [2] = 8, [3] = 24 }
local RETAIL_DURATION_LABELS = { [1] = "12h", [2] = "24h", [3] = "48h" }
local RETAIL_DURATION_HOURS = { [1] = 12, [2] = 24, [3] = 48 }

local function isForeverClient()
    return ns.Compat and type(ns.Compat.IsForever) == "function" and ns.Compat:IsForever() or false
end

function Sell:DurationLabels()
    return isForeverClient() and FOREVER_DURATION_LABELS or RETAIL_DURATION_LABELS
end

function Sell:DurationHours()
    return isForeverClient() and FOREVER_DURATION_HOURS or RETAIL_DURATION_HOURS
end

function Sell:DefaultDuration()
    -- The addon has always defaulted to a 24 hour listing, which is index 3
    -- on Forever (2/8/24h) and index 2 on modern retail (12/24/48h).
    return isForeverClient() and 3 or 2
end

function Sell:DurationChoicesText()
    return isForeverClient() and "2, 8, or 24 hours" or "12, 24, or 48 hours"
end

function Sell:DurationErrorText()
    return "Duration must be " .. self:DurationChoicesText() .. "."
end

function Sell:DurationIndexFromHours(hours)
    hours = tonumber(hours)
    if not hours then
        return nil
    end
    hours = math.floor(hours)
    local map = self:DurationHours()
    for index = 1, 3 do
        if map[index] == hours then
            return index
        end
    end
    return nil
end

function Sell:NormalizeDuration(value, fallback)
    local default = fallback or self:DefaultDuration()
    local number = tonumber(value)
    if number == nil then
        return default
    end
    number = math.floor(number)
    if number >= 1 and number <= 3 then
        return number
    end
    if isForeverClient() then
        if number == 8 then
            return 2
        elseif number == 24 then
            return 3
        end
    else
        if number == 12 then
            return 1
        elseif number == 24 then
            return 2
        elseif number == 48 then
            return 3
        end
    end
    return default
end

function Sell:DurationLabel(value)
    local index = self:NormalizeDuration(value)
    return self:DurationLabels()[index]
end
local COPPER_PER_SILVER = 100
local PRICE_QUERY_TIMEOUT = 5
local PRICE_QUERY_RETRY = 5
local PRICE_QUERY_RETRY_DELAY = 1
local PREFETCH_DELAY = 0.25
local PREFETCH_CACHE_TTL = 15
local PREFETCH_CACHE_LIMIT = 200

local function priceCacheKey(form)
    local key = type(form.itemKey) == "table" and form.itemKey or {}
    return table.concat({
        form.commodity and "commodity" or "item",
        tostring(form.itemID or key.itemID or 0),
        tostring(key.itemLevel or 0),
        tostring(key.itemSuffix or 0),
        tostring(key.battlePetSpeciesID or 0),
    }, "|")
end

local function nowSeconds()
    local fn = rawget(_G, "GetTime")
    if type(fn) == "function" then
        local ok, value = pcall(fn)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    return time and time() or 0
end

local function getAPI()
    return rawget(_G, "C_AuctionHouse")
end

local function apiFunction(name)
    local api = getAPI()
    if api and type(api[name]) == "function" then
        return api[name]
    end
    return nil
end

local function call(name, ...)
    local fn = apiFunction(name)
    if not fn then
        return false, "missing " .. name
    end
    local ok, first, second, third = pcall(fn, ...)
    if not ok then
        return false, tostring(first)
    end
    return true, first, second, third
end

local function scanLocked()
    return ns.UI and type(ns.UI.IsScanLocked) == "function" and ns.UI:IsScanLocked() or false
end

local function safeText(value)
    local isSecret = rawget(_G, "issecretvalue")
    if type(isSecret) == "function" then
        local ok, secret = pcall(isSecret, value)
        if ok and secret then
            return nil
        end
    end
    local ok, text = pcall(tostring, value)
    return ok and text or nil
end

local function trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function itemNameFromLink(link)
    if type(link) ~= "string" then
        return nil
    end
    return link:match("%[(.-)%]")
end

local function itemDetails(itemID, itemLink)
    local meta = ns.Auction and ns.Auction:GetItemMeta(itemID)
    if meta then
        return meta.name, meta.quality, meta.link or itemLink
    end

    local getInfo = _G.C_Item and _G.C_Item.GetItemInfo or _G.GetItemInfo
    if type(getInfo) == "function" then
        local ok, name, link, quality = pcall(getInfo, itemLink or itemID)
        if ok and name then
            return name, quality or 1, link or itemLink
        end
    end

    return itemNameFromLink(itemLink) or ("Item " .. tostring(itemID or "?")), 1, itemLink
end

local function commodityStatus(location)
    local ok, status = call("GetItemCommodityStatus", location)
    if not ok then
        return nil
    end
    local enum = rawget(_G, "Enum")
    local commodity = enum and enum.ItemCommodityStatus and enum.ItemCommodityStatus.Commodity or 2
    local item = enum and enum.ItemCommodityStatus and enum.ItemCommodityStatus.Item or 1
    if status == commodity then
        return "commodity"
    elseif status == item then
        return "item"
    end
    return nil
end

local function formatMoney(value)
    if not value or value <= 0 then
        return "—"
    end
    return ns.Money.Format(value)
end

local function enumSort(name, fallback)
    local enum = rawget(_G, "Enum")
    local orders = enum and enum.AuctionHouseSortOrder
    if orders and orders[name] ~= nil then
        return orders[name]
    end
    return fallback
end

local function getVendorPrice(itemLink)
    local cItem = rawget(_G, "C_Item")
    local getInfo = cItem and cItem.GetItemInfo or rawget(_G, "GetItemInfo")
    if type(getInfo) ~= "function" or itemLink == nil then
        return nil
    end
    local ok, _name, _link, _quality, _minLevel, _itemType, _itemSubType, _maxStack, _equipLoc, _texture, _price,
        sellPrice = pcall(getInfo, itemLink)
    if not ok then
        return nil
    end
    return tonumber(sellPrice)
end

local function getDefaultPriceMultiplier()
    local constants = rawget(_G, "Constants")
    local auction = constants and constants.AuctionConstants
    local multiplier = auction and tonumber(auction.DEFAULT_AUCTION_PRICE_MULTIPLIER)
    return multiplier or 1.5
end

local function roundDefaultPrice(value)
    value = math.max(tonumber(value) or 0, 0)
    value = value + (COPPER_PER_SILVER - (value % COPPER_PER_SILVER))
    return math.max(value, COPPER_PER_SILVER)
end

local function undercutPrice(value, ownListing)
    value = math.floor(tonumber(value) or 0)
    if value <= 0 or ownListing then
        return value
    end
    return math.max(1, value - 1)
end

local function sameSellItemKey(left, right)
    if type(left) ~= "table" or type(right) ~= "table" then
        return false
    end
    return tonumber(left.itemID) == tonumber(right.itemID)
        and (tonumber(left.itemLevel) or 0) == (tonumber(right.itemLevel) or 0)
        and (tonumber(left.itemSuffix) or 0) == (tonumber(right.itemSuffix) or 0)
        and (tonumber(left.battlePetSpeciesID) or 0) == (tonumber(right.battlePetSpeciesID) or 0)
end

local function bucketHasOtherSeller(form, bucket, price)
    local quantity = tonumber(bucket and bucket.quantity) or 0
    if quantity <= 0 or not ns.Manage or type(ns.Manage.GetOwnedRows) ~= "function" then
        return false
    end
    if type(ns.Manage.OwnedDataIsFresh) == "function" and not ns.Manage:OwnedDataIsFresh(15) then
        return false
    end
    local own = 0
    for _, row in ipairs(ns.Manage:GetOwnedRows() or {}) do
        if
            row
            and row.status ~= "sold"
            and row.status ~= "expired"
            and sameSellItemKey(row.itemKey, form.itemKey)
            and tonumber(row.buyout) == price
        then
            if form.commodity then
                own = own + (tonumber(row.qty) or 1)
            else
                own = own + 1
            end
        end
    end
    if (bucket.containsOwnerItem or bucket.containsAccountItem) and own == 0 then
        return false
    end
    return quantity > own
end

function Sell:Init()
    if self.frame then
        return
    end

    self.active = false
    self.rows = {}
    self.form = nil
    self.posting = false
    self.postForm = nil
    self.postJob = nil
    self.lastError = nil
    self.bagRefreshToken = 0
    self.priceCacheCount = 0

    if ns.Throttle then
        ns.Throttle:Init()
        ns.Throttle:Register("sell", function(kind)
            self:OnThrottleEvent(kind)
        end)
    end

    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event, ...)
        self:OnEvent(event, ...)
    end)
    for _, event in ipairs({
        "BAG_UPDATE_DELAYED",
        "ITEM_LOCK_CHANGED",
        "AUCTION_HOUSE_AUCTION_CREATED",
        "AUCTION_MULTISELL_START",
        "AUCTION_MULTISELL_FAILURE",
        "AUCTION_MULTISELL_UPDATE",
        "COMMODITY_SEARCH_RESULTS_UPDATED",
        "ITEM_SEARCH_RESULTS_UPDATED",
        "UI_ERROR_MESSAGE",
    }) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
end

function Sell:Notify(text, isError)
    text = tostring(text or "")
    if text == "" then
        return
    end
    if ns.UI and ns.UI.SetMessage and ns.UI:IsShown() then
        ns.UI:SetMessage(text, isError)
    else
        ns:Print(text)
    end
end

function Sell:Changed(reset)
    if ns.UI and ns.UI.OnSellDataChanged then
        ns.UI:OnSellDataChanged(reset)
    end
end

function Sell:IsActive()
    return self.active and true or false
end

function Sell:GetRows()
    return self.rows or {}
end

function Sell:GetForm()
    return self.form
end

function Sell:IsPosting()
    return self.posting
end

function Sell:ShouldAutoPopulatePrice()
    local fn = apiFunction("ShouldAutoPopulatePrice")
    if not fn then
        return false
    end
    local ok, value = pcall(fn)
    return ok and value == true
end

function Sell:GetDefaultPrice(form)
    if not form or not self:ShouldAutoPopulatePrice() then
        return 0
    end

    local vendorPrice = getVendorPrice(form.itemLink)
    if vendorPrice == nil then
        vendorPrice = getVendorPrice(form.itemID)
    end
    local defaultPrice = vendorPrice and (vendorPrice * getDefaultPriceMultiplier()) or COPPER_PER_SILVER
    return roundDefaultPrice(defaultPrice)
end

function Sell:GetItemKey(location, itemID)
    local ok, key = call("GetItemKeyFromItem", location)
    if not ok or type(key) ~= "table" then
        local madeOk, made = call("MakeItemKey", itemID)
        if madeOk and type(made) == "table" then
            key = made
        end
    end
    if type(key) ~= "table" then
        return nil, nil
    end

    local copy = {
        itemID = tonumber(key.itemID) or tonumber(itemID) or 0,
        itemLevel = tonumber(key.itemLevel) or 0,
        itemSuffix = tonumber(key.itemSuffix) or 0,
        battlePetSpeciesID = tonumber(key.battlePetSpeciesID) or 0,
    }
    local infoOk, info = call("GetItemKeyInfo", copy)
    if infoOk and type(info) == "table" then
        if info.isEquipment then
            copy.itemLevel = 0
            copy.itemSuffix = 0
        end
        return copy, info
    end
    return copy, nil
end

function Sell:GetAuctionatorPrice(form)
    if not form or (ns.db and ns.db.auctionatorPrices == false) then
        return nil
    end
    local Auctionator = ns.Auctionator
    if not Auctionator or type(Auctionator.Price) ~= "function" then
        return nil
    end
    return Auctionator:Price(form.itemID, {
        itemLink = form.itemLink,
        itemKey = form.itemKey,
        name = form.name,
    })
end

function Sell:ApplyAuctionatorFallback(form)
    if not form or self.form ~= form or self.posting or form.priceTouched or not form.autoPrice then
        return false
    end
    local info = self:GetAuctionatorPrice(form)
    if not info or not tonumber(info.price) or tonumber(info.price) <= 0 then
        return false
    end
    local base = math.max(1, math.floor(tonumber(info.price)))
    local rule = form.pricingRule
    local price = base
    if rule and rule.mode == "under" then
        price = math.max(1, base - (tonumber(rule.amount) or 1))
    elseif not rule then
        price = undercutPrice(base, false)
    end
    if price < 1 then
        price = 1
    end
    form.priceFallback = info
    local applied
    if form.commodity then
        applied = self:ApplyMarketPrice(form, price, nil, nil, false)
    else
        applied = self:ApplyMarketPrice(form, nil, nil, price, false)
    end
    if not applied then
        return false
    end
    if form.pricingRule then
        form.priceSource = "rule"
    else
        form.priceSource = "auctionator"
    end
    self:RenderForm()
    return true
end

function Sell:OnAuctionatorUpdate()
    local form = self.form
    if not form or form.priceTouched or self.posting or not form.autoPrice then
        return
    end
    if form.priceSource == "auctionator" or (form.priceSource == "rule" and form.priceFallback) then
        if not self:ApplyAuctionatorFallback(form) and form.priceSource == "auctionator" then
            self:ApplyDefaultPrice(form)
            self:RenderForm()
        end
    end
end

function Sell:GetPriceLabel(form)
    if not form then
        return "none"
    end
    if form.priceTouched then
        return "manual"
    end
    local fallback = form.priceFallback
    local fallbackAge
    if fallback and ns.Auctionator and type(ns.Auctionator.FormatAge) == "function" then
        fallbackAge = ns.Auctionator:FormatAge(fallback.age)
    end
    if form.priceSource == "rule" and form.pricingRule then
        local label = ns.Actions and ns.Actions.FormatPricing and ns.Actions:FormatPricing(form.pricingRule) or "rule"
        if fallback then
            label = label .. " (Auctionator " .. tostring(fallbackAge or "cached") .. ")"
        end
        return label
    end
    if form.priceFetching then
        if form.priceEstimate then
            return "estimate - fetching live..."
        end
        return "fetching live price..."
    end
    if form.priceQueryToken then
        return "searching AH"
    end
    if form.priceSource == "auctionator" then
        if fallback then
            return "Auctionator " .. tostring(fallbackAge or "cached") .. " - 1c"
        end
        return "Auctionator - 1c"
    end
    if form.priceSource == "market" then
        if form.priceOwn then
            return form.priceCompetitive and "competitive own listing - 1c" or "own listing"
        end
        return "lowest -1c"
    elseif form.priceSource == "vendor" then
        if form.priceLookup == "none" then
            return "vendor (no listings)"
        elseif form.priceLookup == "timeout" then
            return "vendor (timeout)"
        end
        return "vendor default"
    elseif form.priceSource == "off" then
        return "auto off"
    end
    return "none"
end

function Sell:ApplyDefaultPrice(form)
    if not form then
        return
    end

    form.autoPrice = self:ShouldAutoPopulatePrice()
    local defaultPrice = self:GetDefaultPrice(form)
    form.priceTouched = false
    form.priceOwn = false
    form.priceLookup = nil
    form.priceFallback = nil
    form.priceSource = defaultPrice > 0 and "vendor" or "off"

    if form.commodity then
        local unitPrice = self:GetField(form, "unitPrice")
        if unitPrice then
            unitPrice.value = defaultPrice
        end
    else
        local bid = self:GetField(form, "bid")
        local buyout = self:GetField(form, "buyout")
        if bid then
            bid.value = 0
        end
        if buyout then
            buyout.value = defaultPrice
        end
    end
end

function Sell:ApplyMarketPrice(form, unitPrice, bid, buyout, ownListing, competitive)
    if form.prefetch then
        self.priceCache = self.priceCache or {}
        local cacheKey = priceCacheKey(form)
        local count = tonumber(self.priceCacheCount) or 0
        if self.priceCache[cacheKey] == nil then
            if count >= PREFETCH_CACHE_LIMIT then
                self.priceCache = {}
                count = 0
            end
            count = count + 1
        end
        self.priceCacheCount = count
        self.priceCache[cacheKey] = {
            unitPrice = unitPrice,
            bid = bid,
            buyout = buyout,
            ownListing = ownListing and true or false,
            competitive = competitive and true or false,
            at = nowSeconds(),
        }
        if self.prefetch == form then
            self.prefetch = nil
        end
        return true
    end
    if self.form ~= form or form.priceTouched then
        return false
    end

    if form.commodity then
        local unit = self:GetField(form, "unitPrice")
        if not unit then
            return false
        end
        unit.value = math.max(1, math.floor(tonumber(unitPrice) or 0))
    else
        bid = math.max(0, math.floor(tonumber(bid) or 0))
        buyout = math.max(0, math.floor(tonumber(buyout) or 0))
        if bid <= 0 and buyout <= 0 then
            return false
        end
        local bidField = self:GetField(form, "bid")
        local buyoutField = self:GetField(form, "buyout")
        if bidField then
            bidField.value = bid
        end
        if buyoutField then
            buyoutField.value = buyout
        end
    end

    form.priceSource = "market"
    form.priceOwn = ownListing and true or false
    form.priceCompetitive = competitive and true or false
    form.priceFetching = nil
    form.priceWaitingForMarket = nil
    form.priceLookup = "done"
    self:RenderForm()
    return true
end

function Sell:ApplyPostingRule(form, pricing)
    if not form or self.form ~= form or type(pricing) ~= "table" then
        return false, "No sell form is open."
    end
    if not form.commodity then
        return false, "Command posting currently supports commodity stacks only."
    end
    if pricing.mode == "fixed" then
        local amount = math.floor(tonumber(pricing.amount) or 0)
        if amount < 1 then
            return false, "Fixed price must be at least 1c."
        end
        local unit = self:GetField(form, "unitPrice")
        if not unit then
            return false, "The sell form has no unit price."
        end
        unit.value = amount
        form.priceTouched = true
        form.priceSource = "manual"
        form.priceLookup = "done"
        form.pricingRule = nil
        form.priceOwn = false
        self:RenderForm()
        return true
    end
    if pricing.mode ~= "match" and pricing.mode ~= "under" then
        return false, "Unknown posting rule."
    end
    form.pricingRule = {
        mode = pricing.mode,
        amount = pricing.mode == "under" and math.max(1, math.floor(tonumber(pricing.amount) or 1)) or nil,
    }
    form.priceFallback = nil
    form.priceTouched = false
    form.priceOwn = false
    form.priceSource = "rule"
    form.priceLookup = form.priceLookup or "searching"
    form.autoPrice = true
    if not form.priceQueryToken then
        self:RequestPrice(form, false)
    end
    self:RenderForm()
    return true
end

function Sell:RenderForm()
    if ns.UI and ns.UI.sellForm and ns.UI.sellForm:IsShown() then
        ns.UI.sellForm:Render()
    end
end

function Sell:SchedulePriceRetry(form)
    if not form or form ~= self.form or form.priceRetryScheduled then
        return
    end
    if (form.priceRetryCount or 0) >= PRICE_QUERY_RETRY or form.priceTouched then
        return
    end

    form.priceRetryCount = (form.priceRetryCount or 0) + 1
    form.priceRetryScheduled = true
    C_Timer.After(PRICE_QUERY_RETRY_DELAY, function()
        if self.form ~= form then
            return
        end
        form.priceRetryScheduled = nil
        if form.priceQueryToken or form.priceTouched then
            return
        end
        self:RequestPrice(form, true)
    end)
end

function Sell:ResumePriceAfterMarket()
    local form = self.form
    if not form or not form.priceWaitingForMarket or form.priceTouched then
        return false
    end
    form.priceWaitingForMarket = nil
    return self:RequestPrice(form, true)
end

function Sell:RecordPriceResponse()
    local diag = self.priceDiag
    if not diag then
        return
    end
    diag.responseAt = nowSeconds()
    if diag.startedAt then
        diag.latencyMs = math.floor((diag.responseAt - diag.startedAt) * 1000 + 0.5)
    end
end

function Sell:GetPriceDiagnostics()
    return self.priceDiag or {}
end

function Sell:GetCachedPrice(form)
    local cached = self.priceCache and self.priceCache[priceCacheKey(form)]
    if cached and nowSeconds() - (cached.at or 0) <= PREFETCH_CACHE_TTL then
        return cached
    end
    return nil
end

function Sell:OnSelectionChanged(row)
    if not self.active or self.form or self.posting or not row or not row.bag or not row.slot then
        return
    end
    local key = tostring(row.bag) .. ":" .. tostring(row.slot) .. ":" .. tostring(row.itemID)
    if self.prefetchRowKey == key then
        return
    end
    self.prefetchRowKey = key
    self.prefetch = nil
    self.prefetchToken = (self.prefetchToken or 0) + 1
    local token = self.prefetchToken
    C_Timer.After(PREFETCH_DELAY, function()
        if self.prefetchToken ~= token or self.form or self.posting or not self.active then
            return
        end
        self:StartPrefetch(row)
    end)
end

function Sell:StartPrefetch(row)
    if self.prefetch or self.form or self.posting or scanLocked() then
        return false
    end
    local location = self:GetBagLocation(row.bag, row.slot)
    if not location then
        return false
    end
    local itemKey, itemKeyInfo = self:GetItemKey(location, row.itemID)
    if type(itemKey) ~= "table" then
        return false
    end
    local prefetch = {
        prefetch = true,
        itemID = row.itemID,
        itemLink = row.itemLink,
        commodity = row.kind == "commodity",
        itemKey = itemKey,
        itemKeyInfo = itemKeyInfo,
        autoPrice = true,
        priceRetryCount = 0,
    }
    if not prefetch.itemKeyInfo then
        local infoOk, info = call("GetItemKeyInfo", prefetch.itemKey)
        if infoOk and type(info) == "table" then
            prefetch.itemKeyInfo = info
        else
            return false
        end
    end
    local sorts
    if prefetch.commodity then
        sorts = { { sortOrder = enumSort("Price", 0), reverseSort = false } }
    else
        sorts = { { sortOrder = enumSort("Buyout", 4), reverseSort = false } }
    end
    local sendName = "SendSearchQuery"
    local splitOwned = false
    if not prefetch.commodity and prefetch.itemKeyInfo.isEquipment then
        sendName = "SendSellSearchQuery"
        splitOwned = true
    end
    local sent = call(sendName, prefetch.itemKey, sorts, splitOwned)
    if not sent then
        return false
    end
    self.priceDiag = { startedAt = nowSeconds() }
    self.prefetch = prefetch
    local token = (prefetch.priceQuerySeq or 0) + 1
    prefetch.priceQuerySeq = token
    prefetch.priceQueryToken = token
    prefetch.priceLookup = "searching"
    if ns.Throttle and ns.Throttle:IsQueued() then
        prefetch.priceQueryWaitingForSent = token
    else
        prefetch.priceQueryWaitingForSent = nil
        self:ArmPriceTimeout(prefetch, token)
    end
    return true
end

function Sell:RequestPrice(form, isRetry)
    if self.form ~= form or self.posting then
        return false
    end
    if not form.autoPrice or form.priceTouched or type(form.itemKey) ~= "table" then
        form.priceFetching = nil
        form.priceWaitingForMarket = nil
        return false
    end
    form.priceFetching = true
    if scanLocked() then
        form.priceWaitingForMarket = true
        form.priceLookup = "searching"
        self:RenderForm()
        return false
    end
    if form.priceQueryToken then
        return false
    end
    if not form.itemKeyInfo then
        local infoOk, info = call("GetItemKeyInfo", form.itemKey)
        if infoOk and type(info) == "table" then
            form.itemKeyInfo = info
        else
            if not self:ApplyAuctionatorFallback(form) and not isRetry then
                self:SchedulePriceRetry(form)
            end
            return false
        end
    end

    form.priceWaitingForMarket = nil
    self.priceDiag = { startedAt = nowSeconds() }
    local sorts
    if form.commodity then
        sorts = { { sortOrder = enumSort("Price", 0), reverseSort = false } }
    else
        sorts = { { sortOrder = enumSort("Buyout", 4), reverseSort = false } }
    end

    local sendName = "SendSearchQuery"
    local splitOwned = false
    if not form.commodity and form.itemKeyInfo and form.itemKeyInfo.isEquipment then
        sendName = "SendSellSearchQuery"
        splitOwned = true
    end

    local sent = call(sendName, form.itemKey, sorts, splitOwned)
    if not sent then
        form.priceLookup = "failed"
        self:ApplyAuctionatorFallback(form)
        if not isRetry then
            self:SchedulePriceRetry(form)
        end
        return false
    end
    local token = (form.priceQuerySeq or 0) + 1
    form.priceQuerySeq = token
    form.priceQueryToken = token
    form.priceLookup = "searching"
    if ns.Throttle and ns.Throttle:IsQueued() then
        form.priceQueryWaitingForSent = token
    else
        form.priceQueryWaitingForSent = nil
        self:ArmPriceTimeout(form, token)
    end
    return true
end

function Sell:ArmPriceTimeout(form, token)
    C_Timer.After(PRICE_QUERY_TIMEOUT, function()
        if (self.form ~= form and self.prefetch ~= form) or form.priceQueryToken ~= token then
            return
        end
        form.priceQueryToken = nil
        form.priceQueryWaitingForSent = nil
        form.priceLookup = "timeout"
        if form.prefetch then
            if self.prefetch == form then
                self.prefetch = nil
            end
            return
        end
        if self:ApplyAuctionatorFallback(form) then
            return
        end
        self:RenderForm()
    end)
end

function Sell:OnThrottleEvent(kind)
    if kind == "sent" then
        local job = self.postJob
        if self.posting and job and job.waitingForSend then
            job.waitingForSend = nil
            if job.phase == "queued" then
                job.phase = job.confirmationRequired and "confirming" or "sending"
            end
            self:ArmPostTimeout(job, job.confirmationRequired and 30 or 10)
            self:RenderForm()
        end
        local form = self.form or self.prefetch
        if form and form.priceQueryWaitingForSent and form.priceQueryToken == form.priceQueryWaitingForSent then
            form.priceQueryWaitingForSent = nil
            if self.priceDiag then
                self.priceDiag.sentAt = nowSeconds()
            end
            self:ArmPriceTimeout(form, form.priceQueryToken)
        end
    elseif kind == "queued" then
        local job = self.postJob
        if self.posting and job then
            job.phase = "queued"
            job.waitingForSend = true
            self:RenderForm()
        end
    elseif kind == "dropped" then
        local job = self.postJob
        if self.posting and job then
            self:FailPostJob(job, "Auction house dropped the post; try again.")
        end
        local form = self.form
        if form and form.priceQueryWaitingForSent then
            form.priceQueryWaitingForSent = nil
            form.priceQueryToken = nil
            form.priceLookup = "failed"
            if not self:ApplyAuctionatorFallback(form) then
                self:RenderForm()
            end
        end
    end
end

function Sell:IsPriceQueryPending()
    local form = self.form
    return form ~= nil and form.priceQueryToken ~= nil
end

function Sell:RefreshPrice()
    if scanLocked() then
        return
    end
    local form = self.form
    if not form then
        self:Notify("Open a sell form first.", true)
        return false
    end
    if self.posting then
        self:Notify("A post is still pending; wait for it to finish.", true)
        return false
    end
    if not form.autoPrice then
        self:Notify("Blizzard auto price is off.", true)
        return false
    end

    form.priceQueryToken = nil
    form.priceRetryScheduled = nil
    form.priceRetryCount = 0
    self:ApplyDefaultPrice(form)
    self:RenderForm()
    return self:RequestPrice(form, false)
end

function Sell:OnOwnedDataUpdated()
    local form = self.form
    local pending = form and form.pendingOwnedQuote
    if not pending or form.priceTouched then
        return false
    end
    if type(ns.Manage.OwnedDataIsFresh) == "function" and not ns.Manage:OwnedDataIsFresh(15) then
        return false
    end
    form.pendingOwnedQuote = nil
    if pending.kind == "commodity" then
        if bucketHasOtherSeller(form, pending.bucket, pending.price) then
            local unitPrice = undercutPrice(pending.price, false)
            self:ApplyMarketPrice(form, math.max(1, unitPrice), nil, nil, true, true)
        end
    else
        local best = pending.bucket
        local bid = tonumber(best.bidAmount) or 0
        local buyout = tonumber(best.buyoutAmount) or 0
        if buyout > 0 and bucketHasOtherSeller(form, best, buyout) then
            buyout = undercutPrice(buyout, false)
            if bid > 0 and bid >= buyout then
                bid = math.max(0, buyout - 1)
            end
            self:ApplyMarketPrice(form, nil, bid, buyout, true, true)
        elseif buyout <= 0 and bid > 0 and bucketHasOtherSeller(form, best, bid) then
            self:ApplyMarketPrice(form, nil, undercutPrice(bid, false), 0, true, true)
        end
    end
    return true
end

function Sell:OwnedFreshForPricing(form)
    if form and form.prefetch then
        return true
    end
    if not ns.Manage or type(ns.Manage.OwnedDataIsFresh) ~= "function" then
        return true
    end
    if ns.Manage:OwnedDataIsFresh(15) then
        return true
    end
    if (form.priceRetryCount or 0) >= PRICE_QUERY_RETRY then
        return true
    end
    if ns.Manage.pendingKind ~= "owned" and type(ns.Manage.RefreshOwned) == "function" then
        ns.Manage:RefreshOwned(true)
    end
    self:SchedulePriceRetry(form)
    return false
end

function Sell:HandleCommodityPrice(itemID)
    local form = self.form or self.prefetch
    if not form or not form.commodity or not form.priceQueryToken then
        return
    end
    if type(itemID) == "table" then
        itemID = itemID.itemID
    end
    if itemID ~= nil and tonumber(itemID) ~= form.itemID then
        return
    end

    form.priceQueryToken = nil
    form.priceQueryWaitingForSent = nil
    form.priceFallback = nil
    form.priceFetching = nil
    form.priceWaitingForMarket = nil
    self:RecordPriceResponse()
    if form.priceTouched then
        form.priceLookup = "done"
        return
    end

    local countOk, count = call("GetNumCommoditySearchResults", form.itemID)
    count = countOk and tonumber(count) or 0
    local best
    local bestOther
    local bestOtherPrice
    for index = 1, count do
        local got, result = call("GetCommoditySearchResultInfo", form.itemID, index)
        if got and type(result) == "table" then
            local unitPrice = tonumber(result.unitPrice) or 0
            if unitPrice > 0 and (not best or unitPrice < (tonumber(best.unitPrice) or math.huge)) then
                best = result
            end
            if
                unitPrice > 0
                and not result.containsOwnerItem
                and not result.containsAccountItem
                and (not bestOtherPrice or unitPrice < bestOtherPrice)
            then
                bestOther = result
                bestOtherPrice = unitPrice
            end
        end
    end

    if form.pricingRule then
        if not bestOther then
            if self:ApplyAuctionatorFallback(form) then
                self:Notify("No live listing; priced from " .. ns.Auctionator:Label(form.priceFallback) .. ".")
                return
            end
            form.priceLookup = "none"
            form.priceSource = "off"
            self:Notify("No competing listing to price against; enter a price.", true)
            self:RenderForm()
            return
        end
        local rulePrice = bestOtherPrice
        if form.pricingRule.mode == "under" then
            rulePrice = math.max(1, bestOtherPrice - (tonumber(form.pricingRule.amount) or 1))
        end
        form.priceLookup = "done"
        self:ApplyMarketPrice(form, rulePrice, nil, nil, false)
        form.priceSource = "rule"
        self:RenderForm()
        return
    end

    if not best then
        form.priceLookup = "none"
        if form.prefetch then
            if self.prefetch == form then
                self.prefetch = nil
            end
            return
        end
        if self:ApplyAuctionatorFallback(form) then
            self:Notify("No live listing; priced from " .. ns.Auctionator:Label(form.priceFallback) .. ".")
            return
        end
        self:RenderForm()
        return
    end

    local ownListing = best.containsOwnerItem or best.containsAccountItem
    local ownedFresh = not ns.Manage
        or type(ns.Manage.OwnedDataIsFresh) ~= "function"
        or ns.Manage:OwnedDataIsFresh(15)
    if ownListing and not ownedFresh and not form.prefetch then
        if ns.Manage.pendingKind ~= "owned" and type(ns.Manage.RefreshOwned) == "function" then
            ns.Manage:RefreshOwned(true)
        end
        if not form.prefetch then
            form.pendingOwnedQuote = {
                kind = "commodity",
                bucket = best,
                price = tonumber(best.unitPrice) or 0,
            }
        end
    end
    local competitive = ownListing and ownedFresh and bucketHasOtherSeller(form, best, tonumber(best.unitPrice) or 0)
    local unitPrice = undercutPrice(best.unitPrice, ownListing and not competitive)
    if unitPrice < 1 then
        unitPrice = 1
    end
    form.priceLookup = "done"
    self:ApplyMarketPrice(form, unitPrice, nil, nil, ownListing, competitive)
end

local function isBetterItemResult(candidate, current)
    if not current then
        return true
    end
    if candidate.buyoutAmount ~= nil and current.buyoutAmount ~= nil then
        return candidate.buyoutAmount < current.buyoutAmount
    end
    if (candidate.buyoutAmount ~= nil) ~= (current.buyoutAmount ~= nil) then
        return candidate.buyoutAmount ~= nil
    end
    if candidate.bidAmount ~= nil and current.bidAmount ~= nil then
        return candidate.bidAmount < current.bidAmount
    end
    if (candidate.bidAmount ~= nil) ~= (current.bidAmount ~= nil) then
        return candidate.bidAmount ~= nil
    end
    return false
end

function Sell:HandleItemPrice(itemKey)
    local form = self.form or self.prefetch
    if not form or form.commodity or not form.priceQueryToken then
        return
    end
    if type(itemKey) == "table" and tonumber(itemKey.itemID) ~= form.itemID then
        return
    end

    form.priceQueryToken = nil
    form.priceQueryWaitingForSent = nil
    form.priceFallback = nil
    form.priceFetching = nil
    form.priceWaitingForMarket = nil
    self:RecordPriceResponse()
    if form.priceTouched then
        form.priceLookup = "done"
        return
    end

    local itemLevel = tonumber(form.itemKey and form.itemKey.itemLevel) or 0
    local quality = tonumber(form.quality) or 0
    local cItem = rawget(_G, "C_Item")
    if cItem and type(cItem.GetCurrentItemLevel) == "function" then
        local ok, value = pcall(cItem.GetCurrentItemLevel, form.location)
        if ok and tonumber(value) then
            itemLevel = tonumber(value)
        end
    end
    if cItem and type(cItem.GetItemQuality) == "function" then
        local ok, value = pcall(cItem.GetItemQuality, form.location)
        if ok and tonumber(value) then
            quality = tonumber(value)
        end
    end

    local keyInfo = form.itemKeyInfo
    local ignoreItemLevel = quality == 2 or (keyInfo and keyInfo.isPet)
    local countOk, count = call("GetNumItemSearchResults", form.itemKey)
    count = countOk and tonumber(count) or 0
    local best
    for index = 1, count do
        local got, result = call("GetItemSearchResultInfo", form.itemKey, index)
        if got and type(result) == "table" then
            local resultLevel = tonumber(result.itemKey and result.itemKey.itemLevel) or 0
            if (ignoreItemLevel or resultLevel == itemLevel) and isBetterItemResult(result, best) then
                best = result
            end
        end
    end

    if not best then
        form.priceLookup = "none"
        if form.prefetch then
            if self.prefetch == form then
                self.prefetch = nil
            end
            return
        end
        if self:ApplyAuctionatorFallback(form) then
            self:Notify("No live listing; priced from " .. ns.Auctionator:Label(form.priceFallback) .. ".")
            return
        end
        self:RenderForm()
        return
    end

    local ownListing = best.containsOwnerItem or best.containsAccountItem
    local ownedFresh = not ns.Manage
        or type(ns.Manage.OwnedDataIsFresh) ~= "function"
        or ns.Manage:OwnedDataIsFresh(15)
    if ownListing and not ownedFresh and not form.prefetch then
        if ns.Manage.pendingKind ~= "owned" and type(ns.Manage.RefreshOwned) == "function" then
            ns.Manage:RefreshOwned(true)
        end
        form.pendingOwnedQuote = {
            kind = "item",
            bucket = best,
            price = tonumber(best.buyoutAmount) or 0,
        }
    end
    local bid = tonumber(best.bidAmount) or 0
    local buyout = tonumber(best.buyoutAmount) or 0
    local competitive = ownListing and ownedFresh and buyout > 0 and bucketHasOtherSeller(form, best, buyout)
    if not ownListing or competitive then
        if buyout > 0 then
            buyout = undercutPrice(buyout, false)
            if bid > 0 and bid >= buyout then
                bid = math.max(0, buyout - 1)
            end
        elseif bid > 0 then
            bid = undercutPrice(bid, false)
        end
    end

    form.priceLookup = "done"
    self:ApplyMarketPrice(form, nil, bid, buyout, ownListing, competitive)
end

function Sell:OnShow()
    self:Init()
    self.active = true
end

function Sell:OnClose()
    self.active = false
    self.prefetch = nil
    self.prefetchRowKey = nil
    self.prefetchToken = (self.prefetchToken or 0) + 1
    self.priceCache = {}
    self.priceCacheCount = 0
    self:CloseForm()
    self.rows = {}
    self.lastError = nil
    self.posting = false
    self.postForm = nil
    self.postJob = nil
    self:Changed(true)
end

function Sell:GetBagLocation(bag, slot)
    local itemLocation = rawget(_G, "ItemLocation")
    if not itemLocation or type(itemLocation.CreateFromBagAndSlot) ~= "function" then
        return nil
    end
    local location = itemLocation:CreateFromBagAndSlot(bag, slot)
    if not location or (location.IsValid and not location:IsValid()) then
        return nil
    end
    return location
end

function Sell:RefreshBags(reset)
    local shouldReset = reset == true
    if not self.active then
        return
    end

    local container = rawget(_G, "C_Container")
    if not container then
        self.rows = {}
        self:Changed(shouldReset)
        return
    end

    local rows = {}
    for _, bag in ipairs(BAG_IDS) do
        local slots = 0
        local ok, count = pcall(container.GetContainerNumSlots, bag)
        if ok then
            slots = tonumber(count) or 0
        end
        for slot = 1, slots do
            local infoOk, info = pcall(container.GetContainerItemInfo, bag, slot)
            if infoOk and type(info) == "table" and info.hyperlink and info.itemID then
                local location = self:GetBagLocation(bag, slot)
                if
                    location
                    and C_Item
                    and type(C_Item.DoesItemExist) == "function"
                    and C_Item.DoesItemExist(location)
                then
                    local validOk, valid = call("IsSellItemValid", location, false)
                    local kind = commodityStatus(location)
                    if validOk and valid and kind then
                        local postOk, available = call("GetAvailablePostCount", location)
                        available = postOk and tonumber(available) or 0
                        local stackCount = tonumber(info.stackCount) or 0
                        if available > 0 and stackCount > 0 then
                            local name, quality, link = itemDetails(info.itemID, info.hyperlink)
                            rows[#rows + 1] = {
                                view = "sell",
                                bag = bag,
                                slot = slot,
                                itemID = info.itemID,
                                itemLink = link or info.hyperlink,
                                name = name or info.hyperlink,
                                quality = info.quality or quality or 1,
                                qty = stackCount,
                                available = math.min(available, stackCount),
                                kind = kind,
                                status = "ready",
                                icon = info.iconFileID,
                            }
                        end
                    end
                end
            end
        end
    end

    table.sort(rows, function(left, right)
        if left.bag ~= right.bag then
            return left.bag < right.bag
        end
        return left.slot < right.slot
    end)

    self.rows = rows
    if ns.ItemIndex then
        ns.ItemIndex:ObserveRows(rows)
    end
    self:Changed(shouldReset)
end

local function sellTabVisible()
    local UI = ns.UI
    if not UI or type(UI.IsShown) ~= "function" or not UI:IsShown() then
        return false
    end
    local state = UI.state
    return state ~= nil and state.tab == "sell" and not state.demo
end

function Sell:ScheduleBagRefresh()
    if not self.active or self.posting or not sellTabVisible() then
        return
    end
    self.bagRefreshToken = (self.bagRefreshToken or 0) + 1
    local token = self.bagRefreshToken
    C_Timer.After(0.15, function()
        if self.bagRefreshToken == token and self.active and not self.posting and sellTabVisible() then
            self:RefreshBags(false)
        end
    end)
end

function Sell:GetField(form, key)
    if not form then
        return nil
    end
    for _, field in ipairs(form.fields) do
        if field.key == key then
            return field
        end
    end
    return nil
end

function Sell:GetFormStacks(form)
    if not form then
        return {}
    end
    if form.stacks then
        local quantityField = self:GetField(form, "quantity")
        local remaining = quantityField and tonumber(quantityField.value) or 0
        if remaining < 1 then
            return {}
        end
        local allocated = {}
        for _, stack in ipairs(form.stacks) do
            if remaining <= 0 then
                break
            end
            local capacity = tonumber(stack.available) or tonumber(stack.quantity) or 0
            local quantity = math.min(capacity, remaining)
            if quantity > 0 then
                allocated[#allocated + 1] = {
                    row = stack.row,
                    location = stack.location,
                    bag = stack.bag,
                    slot = stack.slot,
                    itemID = stack.itemID,
                    quantity = quantity,
                    available = capacity,
                }
                remaining = remaining - quantity
            end
        end
        return allocated
    end
    local quantity = self:GetField(form, "quantity")
    if not form.location or not quantity then
        return {}
    end
    return {
        {
            row = form.row,
            location = form.location,
            bag = form.bag,
            slot = form.slot,
            quantity = quantity.value,
            available = form.available,
        },
    }
end

function Sell:GetFormQuantity(form)
    local total = 0
    for _, stack in ipairs(self:GetFormStacks(form)) do
        total = total + (tonumber(stack.quantity) or 0)
    end
    return total
end

function Sell:FieldDisplay(field)
    if not field then
        return ""
    end
    if field.kind == "duration" then
        return self:DurationLabel(field.value)
    elseif field.kind == "money" then
        return formatMoney(field.value)
    end
    return tostring(field.value)
end

function Sell:FieldLabel(field)
    return field and field.label or "?"
end

function Sell:SetField(form, key, value)
    local field = self:GetField(form, key)
    if not field then
        return false, "Unknown field."
    end

    if field.kind == "quantity" then
        value = math.floor(tonumber(value) or 0)
        if value < 1 then
            return false, "Quantity must be at least 1."
        end
        if field.max and value > field.max then
            return false, "Quantity exceeds the available amount."
        end
    elseif field.kind == "duration" then
        value = tonumber(value)
        if not value or value < 1 or value > 3 then
            return false, self:DurationErrorText()
        end
        value = math.floor(value)
    elseif field.kind == "money" then
        value = math.floor(tonumber(value) or -1)
        if value < 0 then
            return false, "Price cannot be negative."
        end
    end

    field.value = value
    if field.kind == "money" then
        form.priceTouched = true
        form.priceSource = "manual"
    end
    return true
end

function Sell:SetFieldFromText(form, key, text)
    local field = self:GetField(form, key)
    if not field then
        return false, "Unknown field."
    end
    text = trim(text)
    if field.kind == "quantity" then
        local value, err = ns.Money.ParseQuantity(text, field.max)
        if not value then
            return false, err or "Invalid quantity."
        end
        return self:SetField(form, key, value)
    elseif field.kind == "duration" then
        local number = tonumber(text:match("^(%d+)%s*[hH]?$"))
        local value = number and self:DurationIndexFromHours(number)
        if not value and number then
            number = math.floor(number)
            if number >= 1 and number <= 3 then
                value = number
            end
        end
        if not value then
            return false, self:DurationErrorText()
        end
        return self:SetField(form, key, value)
    elseif field.kind == "money" then
        local value, err = ns.Money.Parse(text)
        if not value then
            return false, err or "Invalid price."
        end
        return self:SetField(form, key, value)
    end
    return false, "Unsupported field."
end

function Sell:AdjustField(form, key, delta)
    local field = self:GetField(form, key)
    if not field then
        return false
    end
    delta = tonumber(delta) or 0
    if field.kind == "quantity" then
        return self:SetField(form, key, field.value + delta)
    elseif field.kind == "duration" then
        local index = 1
        for position, value in ipairs(DURATION_ORDER) do
            if value == field.value then
                index = position
                break
            end
        end
        index = index + delta
        while index < 1 do
            index = index + #DURATION_ORDER
        end
        while index > #DURATION_ORDER do
            index = index - #DURATION_ORDER
        end
        return self:SetField(form, key, DURATION_ORDER[index])
    elseif field.kind == "money" then
        return self:SetField(form, key, math.max(0, field.value + (delta * 100)))
    end
    return false
end

function Sell:GetDeposit(form)
    if not form then
        return nil
    end
    local durationField = self:GetField(form, "duration")
    if not durationField then
        return nil
    end
    local stacks = self:GetFormStacks(form)
    if #stacks == 0 then
        return nil
    end
    if form.stacks then
        local total = 0
        for _, stack in ipairs(stacks) do
            local ok, value
            if form.commodity then
                ok, value = call("CalculateCommodityDeposit", form.itemID, durationField.value, stack.quantity)
            else
                ok, value = call("CalculateItemDeposit", stack.location, durationField.value, stack.quantity)
            end
            local deposit = ok and tonumber(value) or nil
            if not deposit then
                return nil
            end
            total = total + deposit
        end
        return total
    end
    local quantityField = self:GetField(form, "quantity")
    if not quantityField then
        return nil
    end
    if form.commodity then
        local ok, value = call("CalculateCommodityDeposit", form.itemID, durationField.value, quantityField.value)
        return ok and tonumber(value) or nil
    end
    local ok, value = call("CalculateItemDeposit", form.location, durationField.value, quantityField.value)
    return ok and tonumber(value) or nil
end

function Sell:GetTotal(form)
    if not form then
        return 0
    end
    local quantity = self:GetFormQuantity(form)
    if form.commodity then
        local unit = self:GetField(form, "unitPrice")
        return (unit and unit.value or 0) * quantity
    end
    local buyout = self:GetField(form, "buyout")
    local bid = self:GetField(form, "bid")
    local unit = (buyout and buyout.value) or (bid and bid.value) or 0
    return unit * quantity
end

function Sell:GetVendorWarning(form)
    if not form then
        return false
    end
    local totalQuantity = self:GetFormQuantity(form)
    if totalQuantity <= 0 then
        return false
    end
    local vendor = getVendorPrice(form.itemLink)
    local vendorTotal = vendor and vendor * totalQuantity or nil
    if not vendorTotal or vendorTotal <= 0 then
        return false
    end

    local proceeds = 0
    if form.commodity then
        local unit = self:GetField(form, "unitPrice")
        proceeds = (unit and unit.value or 0) * totalQuantity
    else
        local buyout = self:GetField(form, "buyout")
        local bid = self:GetField(form, "bid")
        local unit = 0
        if buyout and buyout.value > 0 then
            unit = buyout.value
        elseif bid then
            unit = bid.value
        end
        if form.stacks then
            proceeds = unit * #self:GetFormStacks(form)
        else
            proceeds = unit
        end
    end
    if proceeds <= 0 then
        return false
    end

    local net = math.floor(proceeds * 0.95) -- auction house 5% cut
    if vendorTotal <= net then
        return false
    end

    return true,
        string.format(
            "Vendor pays %s for %dx %s; the auction nets %s after the 5%% cut. List anyway?",
            ns.Money.Format(vendorTotal),
            totalQuantity,
            tostring(form.name),
            ns.Money.Format(net)
        )
end

function Sell:SupportsCopper()
    local fn = apiFunction("SupportsCopperValues")
    if not fn then
        return true
    end
    local ok, value = pcall(fn)
    if ok and type(value) == "boolean" then
        return value
    end
    return true
end

function Sell:NormalizePrice(value)
    value = math.floor(tonumber(value) or 0)
    if value <= 0 or self:SupportsCopper() then
        return value, false
    end
    return math.ceil(value / 100) * 100, true
end

function Sell:Validate(form)
    if not form then
        return "No item selected."
    end
    local stacks = self:GetFormStacks(form)
    if #stacks == 0 then
        return "No item selected."
    end
    for _, stack in ipairs(stacks) do
        local location = stack.location
        local quantity = tonumber(stack.quantity) or 0
        if not location or (location.IsValid and not location:IsValid()) then
            return "That item is no longer in your bags."
        end
        if C_Item and type(C_Item.DoesItemExist) == "function" and not C_Item.DoesItemExist(location) then
            return "That item is no longer in your bags."
        end
        if quantity < 1 then
            return "Quantity must be at least 1."
        end
        local availableOk, available = call("GetAvailablePostCount", location)
        available = availableOk and tonumber(available) or stack.available
        if available and quantity > available then
            return "Quantity exceeds the available amount."
        end
    end
    if form.stacks then
        for _, stack in ipairs(stacks) do
            local kind = commodityStatus(stack.location)
            if not kind or (form.commodity and kind ~= "commodity") or (not form.commodity and kind ~= "item") then
                return "One of the selected stacks can no longer be auctioned that way."
            end
        end
    end
    local duration = self:GetField(form, "duration")
    if not duration or duration.value < 1 or duration.value > 3 then
        return "Invalid duration."
    end

    local deposit = self:GetDeposit(form)
    if deposit ~= nil and type(GetMoney) == "function" then
        local moneyOk, money = pcall(GetMoney)
        if moneyOk and type(money) == "number" and deposit > money then
            return string.format(
                "Not enough gold for the deposit: %s needed, you have %s.",
                ns.Money.Format(deposit),
                ns.Money.Format(money)
            )
        end
    end

    if form.commodity then
        local unit = self:GetField(form, "unitPrice")
        if not unit or unit.value < 1 then
            return "Enter a unit price."
        end
    else
        local bid = self:GetField(form, "bid")
        local buyout = self:GetField(form, "buyout")
        if (not bid or bid.value < 1) and (not buyout or buyout.value < 1) then
            return "Enter a starting bid or buyout."
        end
        if bid and buyout and bid.value > 0 and buyout.value > 0 and bid.value >= buyout.value then
            return "Starting bid must be lower than the buyout."
        end
    end
    return nil
end

function Sell:OpenForm(row)
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false
    end
    if self.form then
        self:Notify("A sell form is already open.", true)
        return false
    end
    if self.posting then
        self:Notify("A post is still pending; wait for it to finish.", true)
        return false
    end
    if not row or not row.bag or not row.slot then
        self:Notify("No bag item selected.", true)
        return false
    end

    local location = self:GetBagLocation(row.bag, row.slot)
    local validOk, valid = call("IsSellItemValid", location, false)
    if not location or not validOk or not valid then
        self:Notify("That item cannot be auctioned.", true)
        self:RefreshBags()
        return false
    end

    local container = rawget(_G, "C_Container")
    local infoOk, info = pcall(container.GetContainerItemInfo, row.bag, row.slot)
    if not infoOk or type(info) ~= "table" then
        self:Notify("That item is no longer in your bags.", true)
        self:RefreshBags()
        return false
    end

    local kind = commodityStatus(location)
    if not kind then
        self:Notify("That item has an unknown auction type.", true)
        return false
    end

    local postOk, available = call("GetAvailablePostCount", location)
    available = postOk and tonumber(available) or 0
    local stackCount = tonumber(info.stackCount) or 0
    available = math.min(available, stackCount)
    if available < 1 then
        self:Notify("That item cannot be posted right now.", true)
        return false
    end

    if C_Item and type(C_Item.LockItem) == "function" then
        pcall(C_Item.LockItem, location)
    end

    local name, quality, link = itemDetails(info.itemID, info.hyperlink)
    local duration = self:NormalizeDuration(ns.charDB and ns.charDB.sellDuration)

    local fields
    if kind == "commodity" then
        fields = {
            { key = "quantity", label = "Quantity", kind = "quantity", value = available, max = available },
            { key = "duration", label = "Duration", kind = "duration", value = duration },
            { key = "unitPrice", label = "Unit price", kind = "money", value = 0 },
        }
    else
        fields = {
            { key = "quantity", label = "Stack size", kind = "quantity", value = available, max = available },
            { key = "duration", label = "Duration", kind = "duration", value = duration },
            { key = "bid", label = "Starting bid", kind = "money", value = 0 },
            { key = "buyout", label = "Buyout", kind = "money", value = 0 },
        }
    end

    self.form = {
        row = row,
        location = location,
        itemID = info.itemID,
        itemLink = link or info.hyperlink,
        name = name or info.hyperlink,
        quality = info.quality or quality or 1,
        commodity = kind == "commodity",
        available = available,
        fields = fields,
        selected = 1,
        bag = row.bag,
        slot = row.slot,
        autoPrice = self:ShouldAutoPopulatePrice(),
        priceRetryCount = 0,
    }
    self.form.itemKey, self.form.itemKeyInfo = self:GetItemKey(location, info.itemID)
    self:ApplyDefaultPrice(self.form)
    if self.form.autoPrice then
        self.form.priceFetching = true
    end

    if ns.UI and ns.UI.ShowSellForm then
        ns.UI:ShowSellForm(self.form)
    end
    local cached = self.form.autoPrice and self:GetCachedPrice(self.form) or nil
    if cached then
        self:ApplyMarketPrice(
            self.form,
            cached.unitPrice,
            cached.bid,
            cached.buyout,
            cached.ownListing,
            cached.competitive
        )
        return true
    end
    local prefetch = self.prefetch
    if
        prefetch
        and prefetch.priceQueryToken
        and priceCacheKey(prefetch) == priceCacheKey(self.form)
    then
        self.form.itemKey = prefetch.itemKey
        self.form.itemKeyInfo = prefetch.itemKeyInfo
        self.form.priceQuerySeq = prefetch.priceQuerySeq
        self.form.priceQueryToken = prefetch.priceQueryToken
        self.form.priceQueryWaitingForSent = prefetch.priceQueryWaitingForSent
        self.form.priceLookup = "searching"
        self.form.priceFetching = true
        self.prefetch = nil
        return true
    end
    if self.form.autoPrice and self:ApplyAuctionatorFallback(self.form) then
        self.form.priceEstimate = true
        self.form.priceFetching = true
        self:RenderForm()
    end
    self:RequestPrice(self.form, false)
    return true
end

function Sell:OpenBatchForm(rows)
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false
    end
    if self.form then
        self:Notify("A sell form is already open.", true)
        return false
    end
    if self.posting then
        self:Notify("A post is still pending; wait for it to finish.", true)
        return false
    end
    if not rows or #rows == 0 then
        self:Notify("No bag item selected.", true)
        return false
    end
    if #rows == 1 then
        return self:OpenForm(rows[1])
    end

    local firstRow = rows[1]
    for _, row in ipairs(rows) do
        if not row or not row.bag or not row.slot then
            self:Notify("No bag item selected.", true)
            return false
        end
        if row.itemID ~= firstRow.itemID or row.kind ~= firstRow.kind then
            self:Notify("Select stacks of the same item to post together.", true)
            return false
        end
        if firstRow.kind ~= "commodity" and row.itemLink ~= firstRow.itemLink then
            self:Notify("Select stacks of the same item to post together.", true)
            return false
        end
    end

    local container = rawget(_G, "C_Container")
    local stacks = {}
    local totalQuantity = 0
    local itemID = firstRow.itemID
    local kind = firstRow.kind
    local name, quality, link
    for _, row in ipairs(rows) do
        local location = self:GetBagLocation(row.bag, row.slot)
        local validOk, valid = call("IsSellItemValid", location, false)
        if not location or not validOk or not valid then
            self:Notify("That item cannot be auctioned.", true)
            self:RefreshBags()
            return false
        end

        local infoOk, info = pcall(container.GetContainerItemInfo, row.bag, row.slot)
        if not infoOk or type(info) ~= "table" then
            self:Notify("That item is no longer in your bags.", true)
            self:RefreshBags()
            return false
        end

        local stackKind = commodityStatus(location)
        if not stackKind or stackKind ~= kind then
            self:Notify("One of the selected stacks can no longer be auctioned that way.", true)
            return false
        end

        local postOk, available = call("GetAvailablePostCount", location)
        available = postOk and tonumber(available) or 0
        local stackCount = tonumber(info.stackCount) or 0
        available = math.min(available, stackCount)
        if available < 1 then
            self:Notify("That item cannot be posted right now.", true)
            return false
        end

        local itemName, itemQuality, itemLink = itemDetails(info.itemID, info.hyperlink)
        name = name or itemName
        quality = quality or itemQuality
        link = link or itemLink
        stacks[#stacks + 1] = {
            row = row,
            location = location,
            bag = row.bag,
            slot = row.slot,
            itemID = info.itemID,
            quantity = available,
            available = available,
        }
        totalQuantity = totalQuantity + available
    end

    for _, stack in ipairs(stacks) do
        if C_Item and type(C_Item.LockItem) == "function" then
            pcall(C_Item.LockItem, stack.location)
        end
    end

    local duration = self:NormalizeDuration(ns.charDB and ns.charDB.sellDuration)

    local fields
    if kind == "commodity" then
        fields = {
            { key = "quantity", label = "Quantity", kind = "quantity", value = totalQuantity, max = totalQuantity },
            { key = "duration", label = "Duration", kind = "duration", value = duration },
            { key = "unitPrice", label = "Unit price", kind = "money", value = 0 },
        }
    else
        fields = {
            { key = "quantity", label = "Quantity", kind = "quantity", value = totalQuantity, max = totalQuantity },
            { key = "duration", label = "Duration", kind = "duration", value = duration },
            { key = "bid", label = "Starting bid", kind = "money", value = 0 },
            { key = "buyout", label = "Buyout", kind = "money", value = 0 },
        }
    end

    local firstStack = stacks[1]
    self.form = {
        row = firstRow,
        location = firstStack.location,
        itemID = itemID,
        itemLink = link or firstRow.itemLink,
        name = name or firstRow.name,
        quality = quality or firstRow.quality or 1,
        commodity = kind == "commodity",
        available = totalQuantity,
        stacks = stacks,
        fields = fields,
        selected = 1,
        bag = firstStack.bag,
        slot = firstStack.slot,
        autoPrice = self:ShouldAutoPopulatePrice(),
        priceRetryCount = 0,
    }
    self.form.itemKey, self.form.itemKeyInfo = self:GetItemKey(firstStack.location, itemID)
    self:ApplyDefaultPrice(self.form)
    if self.form.autoPrice then
        self.form.priceFetching = true
    end

    if ns.UI and ns.UI.ShowSellForm then
        ns.UI:ShowSellForm(self.form)
    end
    self:RequestPrice(self.form, false)
    return true
end

function Sell:CloseForm()
    local form = self.form
    if not form then
        return
    end
    form.priceQueryToken = nil
    if C_Item and type(C_Item.UnlockItem) == "function" then
        if form.stacks then
            for _, stack in ipairs(form.stacks) do
                if stack.location then
                    pcall(C_Item.UnlockItem, stack.location)
                end
            end
        elseif form.location then
            pcall(C_Item.UnlockItem, form.location)
        end
    end
    if self.postForm == form then
        self.posting = false
        self.postForm = nil
    end
    if self.postJob and self.postJob.form == form then
        self.postJob = nil
    end
    self.form = nil
end

function Sell:SaveDefaults(form)
    if not form or not ns.charDB then
        return
    end
    local duration = self:GetField(form, "duration")
    if duration then
        ns.charDB.sellDuration = self:NormalizeDuration(duration.value)
    end
end

local function cachePendingPost(commodity, ...)
    local frame = rawget(_G, "AuctionHouseFrame")
    local sellFrame
    if frame then
        sellFrame = commodity and frame.CommoditiesSellFrame or frame.ItemSellFrame
    end
    if not sellFrame or type(sellFrame.CachePendingPost) ~= "function" then
        return false
    end
    local ok = pcall(sellFrame.CachePendingPost, sellFrame, ...)
    return ok
end

function Sell:GetPostJob()
    return self.postJob
end

function Sell:BuildPostJob(form)
    local duration = self:GetField(form, "duration")
    local stacks = self:GetFormStacks(form)
    for index, stack in ipairs(stacks) do
        stack.index = index
        stack.status = "pending"
        stack.confirmationRequired = false
    end
    local job = {
        form = form,
        stacks = stacks,
        duration = duration.value,
        quantity = self:GetFormQuantity(form),
        index = 1,
        total = #stacks,
        completed = 0,
        waitToken = 0,
        confirmationRequired = false,
        cancelRequested = false,
        phase = "waiting",
        waitingForSend = false,
        reportedPosted = 0,
        reportedTotal = nil,
    }
    local normalized = false
    if form.commodity then
        local unit = self:GetField(form, "unitPrice")
        local value, changed = self:NormalizePrice(unit.value)
        unit.value = value
        job.unitPrice = value
        normalized = changed
    else
        local bidField = self:GetField(form, "bid")
        local buyoutField = self:GetField(form, "buyout")
        local bid, bidChanged = 0, false
        if bidField.value > 0 then
            bid, bidChanged = self:NormalizePrice(bidField.value)
        end
        local buyout, buyoutChanged = 0, false
        if buyoutField.value > 0 then
            buyout, buyoutChanged = self:NormalizePrice(buyoutField.value)
        end
        bidField.value = bid
        buyoutField.value = buyout
        job.bidParam = bid > 0 and bid or nil
        job.buyoutParam = buyout > 0 and buyout or nil
        normalized = bidChanged or buyoutChanged
    end
    job.normalized = normalized
    return job
end

function Sell:FailPostJob(job, message, closeAlways)
    local completed = job.completed or 0
    local total = job.total or 1
    for index, stack in ipairs(job.stacks or {}) do
        if index == job.index then
            stack.status = "failed"
            stack.confirmationRequired = false
        elseif index > job.index then
            stack.status = "skipped"
            stack.confirmationRequired = false
        end
    end
    job.confirmationRequired = false
    job.phase = "failed"
    local text = message or "Auction post failed."
    if total > 1 and completed > 0 then
        text = string.format("%s (%d of %d stacks posted.)", text, completed, total)
    end
    local closeForm = closeAlways or (total > 1 and completed > 0)
    self.posting = false
    self.postJob = nil
    self.postForm = nil
    self.lastError = text
    self:RenderForm()
    self:Notify(text, true)
    if closeForm then
        self:CloseForm()
        if ns.UI and ns.UI.HideSellForm then
            ns.UI:HideSellForm()
        end
    end
    self:RefreshBags()
    return false
end

function Sell:CompletePostJob(job, cancelled)
    local total = job.total or 1
    local completed = job.completed or 0
    job.confirmationRequired = false
    self.posting = false
    self.postJob = nil
    self.postForm = nil
    self.lastError = nil
    if job.form and ns.Actions and ns.Actions.OnPostSucceeded and (not cancelled or (job.completed or 0) > 0) then
        ns.Actions:OnPostSucceeded(job.form)
    end
    self:CloseForm()
    if ns.UI and ns.UI.HideSellForm then
        ns.UI:HideSellForm()
    end
    if cancelled then
        self:Notify(string.format("Posted %d of %d stacks; remaining cancelled.", completed, total))
    elseif total > 1 then
        self:Notify(string.format("%d stacks posted.", total))
    else
        self:Notify("Auction posted.")
    end
    C_Timer.After(0.2, function()
        if self.active then
            self:RefreshBags()
        end
    end)
end

function Sell:ArmPostTimeout(job, timeout)
    job.waitToken = (job.waitToken or 0) + 1
    local token = job.waitToken
    C_Timer.After(timeout, function()
        if self.posting and self.postJob == job and job.waitToken == token then
            self:FailPostJob(job, "Post status unknown; returning to bags.", true)
        end
    end)
end

function Sell:SetPostProgress(job, completedUnits, confirming)
    local cumulative = 0
    local posted = 0
    local active = false
    for index, stack in ipairs(job.stacks or {}) do
        local quantity = tonumber(stack.quantity) or 0
        cumulative = cumulative + quantity
        stack.confirmationRequired = false
        if quantity > 0 and completedUnits >= cumulative then
            stack.status = "posted"
            posted = index
        elseif not active then
            stack.status = "posting"
            stack.confirmationRequired = confirming and true or false
            job.index = index
            active = true
        else
            stack.status = "pending"
        end
    end
    job.completed = posted
    if not active and #(job.stacks or {}) > 0 then
        job.index = #job.stacks
    end
    job.confirmationRequired = confirming and true or false
end

function Sell:CancelPendingPost()
    local job = self.postJob
    if not self.posting or not job then
        return false
    end
    if job.cancelRequested or (job.total or 1) <= 1 then
        return false
    end
    job.cancelRequested = true
    job.phase = "cancelled"
    call("CancelSell")
    for _, stack in ipairs(job.stacks or {}) do
        if stack.status ~= "posted" then
            stack.status = "skipped"
            stack.confirmationRequired = false
        end
    end
    job.confirmationRequired = false
    self:Notify("Cancelling remaining stacks...")
    self:RenderForm()
    self:CompletePostJob(job, true)
    return true
end

function Sell:SendPostRequest(job)
    if scanLocked() then
        return false
    end
    local anchor = job.stacks[1]
    if not anchor then
        self:CompletePostJob(job)
        return false
    end

    job.phase = "waiting"
    job.waitingForSend = false
    job.reportedPosted = 0
    job.reportedTotal = nil
    self:SetPostProgress(job, 0, false)
    local confirmationRequired = false
    local quantity = job.quantity or 0
    if job.form.commodity then
        local sent, result = call("PostCommodity", anchor.location, job.duration, quantity, job.unitPrice)
        if not sent then
            return self:FailPostJob(job, "Post failed: " .. tostring(result))
        end
        if result == true then
            if not cachePendingPost(true, anchor.location, job.duration, quantity, job.unitPrice) then
                return self:FailPostJob(
                    job,
                    "Post needs Blizzard's confirmation, but the AH confirmation frame is unavailable."
                )
            end
            confirmationRequired = true
        end
    else
        local sent, result = call("PostItem", anchor.location, job.duration, quantity, job.bidParam, job.buyoutParam)
        if not sent then
            return self:FailPostJob(job, "Post failed: " .. tostring(result))
        end
        if result == true then
            if not cachePendingPost(false, anchor.location, job.duration, quantity, job.bidParam, job.buyoutParam) then
                return self:FailPostJob(
                    job,
                    "Post needs Blizzard's confirmation, but the AH confirmation frame is unavailable."
                )
            end
            confirmationRequired = true
        end
    end

    if confirmationRequired then
        self:SetPostProgress(job, 0, true)
    end
    job.confirmationRequired = confirmationRequired

    if ns.Throttle and ns.Throttle:IsQueued() then
        job.phase = "queued"
        job.waitingForSend = true
        self:Notify("Queued for auction house...")
    else
        job.phase = confirmationRequired and "confirming" or "sending"
        job.waitingForSend = false
        self:ArmPostTimeout(job, confirmationRequired and 30 or 10)
        if job.total > 1 then
            if confirmationRequired then
                self:Notify(
                    string.format("Confirm stack %d of %d in Blizzard's confirmation dialog.", job.index, job.total)
                )
            else
                self:Notify(string.format("Posting stack %d of %d...", job.index, job.total))
            end
        elseif confirmationRequired then
            self:Notify("Confirm the post in Blizzard's confirmation dialog.")
        else
            self:Notify("Posting auction...")
        end
    end
    self:RenderForm()
    return true
end

function Sell:HandleMultisellStart()
    if not self.posting or not self.postJob then
        return
    end
    local job = self.postJob
    job.phase = "multisell"
    job.waitingForSend = false
    job.confirmationRequired = false
    self:RenderForm()
end

function Sell:HandleMultisellUpdate(numPosted, total)
    if not self.posting or not self.postJob then
        return
    end
    local job = self.postJob
    numPosted = tonumber(numPosted) or 0
    total = tonumber(total) or 0
    if total <= 0 then
        return
    end
    job.phase = "multisell"
    job.waitingForSend = false
    job.reportedPosted = numPosted
    job.reportedTotal = total
    local fraction = math.max(0, math.min(1, numPosted / total))
    local completedUnits = math.floor((job.quantity or 0) * fraction + 0.5)
    self:SetPostProgress(job, completedUnits, false)
    job.confirmationRequired = false
    if numPosted >= total then
        job.phase = "posted"
        self:SetPostProgress(job, job.quantity or 0, false)
        self:RenderForm()
        self:CompletePostJob(job)
        return
    end
    self:ArmPostTimeout(job, 10)
    if job.total > 1 then
        self:Notify(string.format("Posting stack %d of %d...", job.index, job.total))
    else
        self:Notify("Posting auction...")
    end
    self:RenderForm()
end

function Sell:PostForm(form, confirmed)
    if scanLocked() then
        return false
    end
    if not form or form ~= self.form then
        return false
    end
    if self.posting then
        return false
    end

    local err = self:Validate(form)
    if err then
        self:Notify(err, true)
        return false
    end

    if not confirmed and ns.UI and type(ns.UI.OpenConfirm) == "function" and not (ns.UI.state and ns.UI.state.demo) then
        local warn, text = self:GetVendorWarning(form)
        if warn then
            ns.UI:OpenConfirm(text, function()
                self:PostForm(form, true)
            end, function()
                self:Notify("Listing cancelled.")
            end, "SELLFORM")
            return false
        end
    end

    local job = self:BuildPostJob(form)
    if job.normalized then
        self:Notify("Prices were rounded up to silver for this post.")
    end

    self:SaveDefaults(form)
    self.posting = true
    self.postForm = form
    self.postJob = job
    self.lastError = nil
    return self:SendPostRequest(job)
end

function Sell:HandlePostSuccess()
    if not self.posting then
        return
    end
    local job = self.postJob
    if not job then
        self.posting = false
        self.postForm = nil
        self.lastError = nil
        if ns.Actions and ns.Actions.OnPostSucceeded and self.form then
            ns.Actions:OnPostSucceeded(self.form)
        end
        self:CloseForm()
        if ns.UI and ns.UI.HideSellForm then
            ns.UI:HideSellForm()
        end
        self:Notify("Auction posted.")
        C_Timer.After(0.2, function()
            if self.active then
                self:RefreshBags()
            end
        end)
        return
    end

    job.phase = "posted"
    job.reportedPosted = job.quantity or 0
    job.reportedTotal = job.quantity or 0
    self:SetPostProgress(job, job.quantity or 0, false)
    job.confirmationRequired = false
    self:RenderForm()
    self:CompletePostJob(job)
end

function Sell:HandlePostFailure(message)
    if not self.posting then
        return
    end
    if self.postJob then
        self:FailPostJob(self.postJob, message or "Auction post failed.")
        return
    end
    self.posting = false
    self.postForm = nil
    self.lastError = message or "Auction post failed."
    self:Notify(self.lastError, true)
    self:RefreshBags()
end

function Sell:OnEvent(event, ...)
    if event == "BAG_UPDATE_DELAYED" then
        if self.active and sellTabVisible() then
            self:ScheduleBagRefresh()
        end
        return
    end

    if event == "ITEM_LOCK_CHANGED" then
        if self.active and not self.form and sellTabVisible() then
            self:ScheduleBagRefresh()
        end
        return
    end

    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        self:HandleCommodityPrice(...)
        return
    end

    if event == "ITEM_SEARCH_RESULTS_UPDATED" then
        self:HandleItemPrice(...)
        return
    end

    if event == "AUCTION_HOUSE_AUCTION_CREATED" then
        self:HandlePostSuccess()
        return
    end

    if event == "AUCTION_MULTISELL_FAILURE" then
        self:HandlePostFailure("Auction post failed.")
        return
    end

    if event == "AUCTION_MULTISELL_START" then
        if self.posting and self.postJob then
            self:ArmPostTimeout(self.postJob, 10)
            self:HandleMultisellStart()
        end
        return
    end

    if event == "AUCTION_MULTISELL_UPDATE" then
        self:HandleMultisellUpdate(...)
        return
    end

    if event == "UI_ERROR_MESSAGE" then
        local message = safeText(...)
        if self.posting and message and message ~= "" then
            self:HandlePostFailure(message)
        end
        return
    end
end

function Sell:GetStatusLines()
    local form = self.form
    local formText = "none"
    if form then
        formText = string.format("%s %s", form.name, form.commodity and "commodity" or "item")
        if form.stacks then
            formText = formText .. string.format(" x%d stacks", #form.stacks)
        end
    end
    local autoPrice = self:ShouldAutoPopulatePrice()
    if form then
        autoPrice = form.autoPrice
    end
    return {
        "active=" .. tostring(self.active),
        "rows=" .. tostring(#self.rows),
        "form=" .. formText,
        "autoprice=" .. tostring(autoPrice),
        "price=" .. (form and self:GetPriceLabel(form) or "none"),
        "posting=" .. tostring(self.posting),
        "lastError=" .. tostring(self.lastError or "none"),
    }
end
