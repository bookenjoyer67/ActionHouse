local ADDON_NAME, ns = ...
local Sell = ns.Sell or {}

ns.Sell = Sell

local call = ns.Compat.CallAuction

local internal = Sell.internal or {}
Sell.internal = internal

local bucketHasOtherSeller = internal.bucketHasOtherSeller
local undercutPrice = internal.undercutPrice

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
