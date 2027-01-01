local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

local call = ns.Compat.CallAuction
local scanLocked = ns.Compat.ScanLocked

function Auction:GetCommodityMaxQuantity()
    return self.maxQuantity
end

function Auction:GetCommodityPriceQuantity(row)
    if not row then
        return nil
    end
    local price = tonumber(row.price)
    local total = 0
    if price then
        for _, candidate in ipairs(self.rows or {}) do
            if candidate.view == "commodity" and tonumber(candidate.price) == price then
                total = total + (tonumber(candidate.qty) or 0)
            end
        end
    end
    if total <= 0 then
        total = tonumber(row.qty) or 0
    end
    if self.maxQuantity and total > self.maxQuantity then
        total = self.maxQuantity
    end
    return total > 0 and total or nil
end

function Auction:StartCommodityPurchase(quantity)
    if scanLocked() then
        return
    end
    if not self.active or not self.detail or not self.detail.isCommodity then
        self:Notify("Select a commodity lot first.", true)
        return
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return
    end
    if self.purchase or self.quote then
        self:Notify("A commodity purchase is already in progress.", true)
        return
    end
    quantity = math.floor(tonumber(quantity) or 0)
    if quantity < 1 then
        self:Notify("Quantity must be at least 1.", true)
        return
    end
    if self.maxQuantity and quantity > self.maxQuantity then
        self:Notify("Only " .. tostring(self.maxQuantity) .. " available.", true)
        return
    end
    local sent, err = call("StartCommoditiesPurchase", self.detail.itemID, quantity)
    if not sent then
        self:Notify("Purchase request failed: " .. tostring(err), true)
        return
    end
    self.purchase = {
        itemID = self.detail.itemID,
        quantity = quantity,
        name = self.detail.name,
    }
    self.quote = nil
    self.lastError = nil
    local purchase = self.purchase
    self:Notify("Requesting price quote...")
    self:Touch()
    C_Timer.After(12, function()
        if self.purchase == purchase and not self.quote then
            local context = self.quoteGuard
            self.quoteGuard = nil
            self:CancelCommodityPurchase(true)
            self:Notify("Commodity quote timed out.", true)
            if context and ns.Actions and ns.Actions.OnPurchaseFailed then
                ns.Actions:OnPurchaseFailed(context, "quote timed out")
            end
            self:Touch()
        end
    end)
end

function Auction:PlanCommoditySelection(rows)
    if not self.active or not self.detail or not self.detail.isCommodity then
        return nil, "Select commodity price lots in one item detail."
    end
    if self.purchase or self.quote then
        return nil, "A commodity purchase is already in progress."
    end
    if not rows or #rows == 0 then
        return nil, "No commodity lots selected."
    end
    local plan = {
        itemID = self.detail.itemID,
        name = self.detail.name,
        rows = rows,
        ownRows = {},
        otherRows = {},
        totalQuantity = 0,
        ownQuantity = 0,
        otherQuantity = 0,
        estimatedTotal = 0,
        otherEstimatedTotal = 0,
    }
    for _, row in ipairs(rows) do
        if row.view ~= "commodity" then
            return nil, "Visual buy supports commodity price lots only."
        end
        if tonumber(row.itemID) ~= tonumber(plan.itemID) then
            return nil, "Select lots of the same item."
        end
        local quantity = math.floor(tonumber(row.qty) or 0)
        local price = tonumber(row.price) or 0
        if quantity < 1 or price < 1 then
            return nil, "Selected lot has no available quantity."
        end
        plan.totalQuantity = plan.totalQuantity + quantity
        plan.estimatedTotal = plan.estimatedTotal + quantity * price
        if row.status == "yours" then
            if row.auctionID == nil then
                return nil, "Your listing has no auction ID."
            end
            plan.ownRows[#plan.ownRows + 1] = row
            plan.ownQuantity = plan.ownQuantity + quantity
        else
            plan.otherRows[#plan.otherRows + 1] = row
            plan.otherQuantity = plan.otherQuantity + quantity
            plan.otherEstimatedTotal = plan.otherEstimatedTotal + quantity * price
            if not plan.otherMinPrice or price < plan.otherMinPrice then
                plan.otherMinPrice = price
            end
            if not plan.otherMaxPrice or price > plan.otherMaxPrice then
                plan.otherMaxPrice = price
            end
        end
    end
    if plan.totalQuantity < 1 then
        return nil, "Quantity must be at least 1."
    end
    if self.maxQuantity and plan.totalQuantity > self.maxQuantity then
        return nil, "Only " .. tostring(self.maxQuantity) .. " available."
    end
    return plan
end

function Auction:StartPlannedCommodityPurchase(itemID, name, rows, quantity, estimatedTotal, minPrice, maxPrice)
    if scanLocked() then
        return false
    end
    if not self.active or not self.detail or tonumber(self.detail.itemID) ~= tonumber(itemID) then
        self:Notify("The selected commodity is no longer open.", true)
        return false
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return false
    end
    if self.purchase or self.quote then
        self:Notify("A commodity purchase is already in progress.", true)
        return false
    end
    local sent, err = call("StartCommoditiesPurchase", itemID, quantity)
    if not sent then
        self:Notify("Purchase request failed: " .. tostring(err), true)
        return false
    end
    self.purchase = {
        itemID = itemID,
        quantity = quantity,
        name = self.detail.name or name,
        source = "selection",
        lotCount = #rows,
        minPrice = minPrice,
        maxPrice = maxPrice,
        estimatedTotal = estimatedTotal,
    }
    self.quote = nil
    self.lastError = nil
    local purchase = self.purchase
    self:Notify(string.format("Requesting price quote for %d items across %d lots...", quantity, #rows))
    self:Touch()
    C_Timer.After(12, function()
        if self.purchase == purchase and not self.quote then
            self:CancelCommodityPurchase(true)
            self:Notify("Commodity quote timed out.", true)
            self:Touch()
        end
    end)
    return true
end

function Auction:StartCommoditySelectionPurchase(rows)
    if scanLocked() then
        return false
    end
    local plan, err = self:PlanCommoditySelection(rows)
    if not plan then
        self:Notify(err, true)
        return false
    end
    if #plan.ownRows > 0 then
        self:Notify("Selection includes your own listing.", true)
        return false
    end
    return self:StartPlannedCommodityPurchase(
        plan.itemID,
        plan.name,
        plan.otherRows,
        plan.otherQuantity,
        plan.otherEstimatedTotal,
        plan.otherMinPrice,
        plan.otherMaxPrice
    )
end

function Auction:ConfirmCommodityPurchase()
    if scanLocked() then
        return
    end
    if not self.purchase then
        return
    end
    local sent, err = call("ConfirmCommoditiesPurchase", self.purchase.itemID, self.purchase.quantity)
    if not sent then
        self:Notify("Purchase failed: " .. tostring(err), true)
        return
    end
    self:Notify("Purchasing...")
    self:Touch()
end

function Auction:CancelCommodityPurchase(silent)
    local context = self.purchase and (self.purchase.context or self.quoteGuard) or self.quoteGuard
    self.quoteGuard = nil
    if not self.purchase then
        self.quote = nil
        if context and ns.Actions and ns.Actions.OnPurchaseCancelled then
            ns.Actions:OnPurchaseCancelled(context)
        end
        return
    end
    call("CancelCommoditiesPurchase")
    self.purchase = nil
    self.quote = nil
    if context and ns.Actions and ns.Actions.OnPurchaseCancelled then
        ns.Actions:OnPurchaseCancelled(context)
    end
    if not silent then
        self:Notify("Purchase cancelled.")
        self:Touch()
    end
end
