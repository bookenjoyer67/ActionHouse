local ADDON_NAME, ns = ...
local Sell = ns.Sell or {}

ns.Sell = Sell

local call = ns.Compat.CallAuction
local trim = ns.Compat.Trim
local apiFunction = ns.Compat.AuctionFunction

local internal = Sell.internal or {}
Sell.internal = internal

local formatMoney = internal.formatMoney
local getVendorPrice = internal.getVendorPrice
local commodityStatus = internal.commodityStatus
local priceCacheKey = internal.priceCacheKey
local DURATION_ORDER = internal.DURATION_ORDER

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

function Sell:GetFormQuantity(form, stacks)
    stacks = stacks or self:GetFormStacks(form)
    local total = 0
    for _, stack in ipairs(stacks) do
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

function Sell:GetDeposit(form, stacks)
    if not form then
        return nil
    end
    local durationField = self:GetField(form, "duration")
    if not durationField then
        return nil
    end
    stacks = stacks or self:GetFormStacks(form)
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

function Sell:GetTotal(form, stacks)
    if not form then
        return 0
    end
    local quantity = self:GetFormQuantity(form, stacks)
    if form.commodity then
        local unit = self:GetField(form, "unitPrice")
        return (unit and unit.value or 0) * quantity
    end
    local buyout = self:GetField(form, "buyout")
    local bid = self:GetField(form, "bid")
    local unit = (buyout and buyout.value) or (bid and bid.value) or 0
    return unit * quantity
end

function Sell:GetVendorWarning(form, stacks)
    if not form then
        return false
    end
    stacks = stacks or self:GetFormStacks(form)
    local totalQuantity = self:GetFormQuantity(form, stacks)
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
            proceeds = unit * #stacks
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

    local deposit = self:GetDeposit(form, stacks)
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

    local name, quality, link = ns.Auction:ItemDetails(info.itemID, info.hyperlink)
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

        local itemName, itemQuality, itemLink = ns.Auction:ItemDetails(info.itemID, info.hyperlink)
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
