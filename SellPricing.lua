local ADDON_NAME, ns = ...
local Sell = ns.Sell or {}

ns.Sell = Sell

local DURATION_ORDER = { 1, 2, 3 }
local DURATION_LABELS = { [1] = "2h", [2] = "8h", [3] = "24h" }
local DURATION_HOURS = { [1] = 2, [2] = 8, [3] = 24 }

function Sell:DurationLabels()
    return DURATION_LABELS
end

function Sell:DurationHours()
    return DURATION_HOURS
end

function Sell:DefaultDuration()
    return 3
end

function Sell:DurationChoicesText()
    return "2, 8, or 24 hours"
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
    if number == 8 then
        return 2
    elseif number == 24 then
        return 3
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

local nowSeconds = ns.Compat.Now
local apiFunction = ns.Compat.AuctionFunction
local call = ns.Compat.CallAuction
local scanLocked = ns.Compat.ScanLocked

local commodityStatusValues

local function commodityStatus(location)
    local ok, status = call("GetItemCommodityStatus", location)
    if not ok then
        return nil
    end
    if not commodityStatusValues then
        local commodity = ns.Compat.EnumValue("ItemCommodityStatus", "Commodity")
        local item = ns.Compat.EnumValue("ItemCommodityStatus", "Item")
        commodityStatusValues = {
            commodity = commodity == nil and 2 or commodity,
            item = item == nil and 1 or item,
        }
    end
    if status == commodityStatusValues.commodity then
        return "commodity"
    elseif status == commodityStatusValues.item then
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

local enumSort = ns.Compat.AuctionSort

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

local internal = Sell.internal or {}
Sell.internal = internal

internal.DURATION_ORDER = DURATION_ORDER
internal.priceCacheKey = priceCacheKey
internal.commodityStatus = commodityStatus
internal.formatMoney = formatMoney
internal.getVendorPrice = getVendorPrice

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
    if not form then
        return nil
    end
    local Auctionator = ns.Market
    if not Auctionator or not Auctionator:Available() or type(Auctionator.Price) ~= "function" then
        return nil
    end
    local cacheKey = form.__atorPriceKey
    if not cacheKey then
        cacheKey = Auctionator:PriceKey(form.itemID, form.itemLink, form.itemKey)
        form.__atorPriceKey = cacheKey
    end
    return Auctionator:Price(form.itemID, {
        itemLink = form.itemLink,
        itemKey = form.itemKey,
        name = form.name,
        cacheKey = cacheKey,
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
    if fallback and ns.Market and type(ns.Market.FormatAge) == "function" then
        fallbackAge = ns.Market:FormatAge(fallback.age)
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
                self:Notify("No live listing; priced from " .. ns.Market:Label(form.priceFallback) .. ".")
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
            self:Notify("No live listing; priced from " .. ns.Market:Label(form.priceFallback) .. ".")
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
            self:Notify("No live listing; priced from " .. ns.Market:Label(form.priceFallback) .. ".")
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
