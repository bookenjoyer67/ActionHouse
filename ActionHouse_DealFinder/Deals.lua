local _, ns = ...

local Deals = {}
ns.Deals = Deals

Deals.CUT_RATE = 0.05
Deals.DEFAULT_FLIP_DISCOUNT = 30
Deals.MIN_FLIP_DISCOUNT = 5
Deals.MAX_FLIP_DISCOUNT = 90
Deals.FLIP_DISCOUNT_STEP = 5

local function clampInt(value, minimum, maximum, fallback)
    value = tonumber(value)
    if not value then
        return fallback
    end
    value = math.floor(value)
    if value < minimum then
        return minimum
    end
    if value > maximum then
        return maximum
    end
    return value
end

local function money(formatter, value)
    value = tonumber(value) or 0
    if type(formatter) == "function" then
        return formatter(value)
    end
    return tostring(value)
end

local function quantityOf(row)
    return math.max(1, math.floor(tonumber(row.qty or row.quantity) or 1))
end

local function copyRowFields(target, source)
    target.name = source.name or "?"
    target.itemID = source.itemID
    target.itemLink = source.itemLink
    target.quality = source.quality
    target.icon = source.icon
    target.level = source.level
    target.kind = source.kind
    target.itemKey = source.itemKey
    target.status = source.status
    target.seller = source.seller
    target.qty = quantityOf(source)
    target.time = source.time
    target.timeValue = source.timeValue
    return target
end

function Deals:Init()
    local db = rawget(_G, "ActionHouseDealFinderDB")
    if type(db) ~= "table" then
        db = {}
        rawset(_G, "ActionHouseDealFinderDB", db)
    end
    self.db = db
    return self:Normalize()
end

function Deals:Normalize()
    local db = self.db
    if type(db) ~= "table" then
        return self:Init()
    end
    db.version = 1
    db.flipdiscount =
        clampInt(db.flipdiscount, self.MIN_FLIP_DISCOUNT, self.MAX_FLIP_DISCOUNT, self.DEFAULT_FLIP_DISCOUNT)
    return db
end

function Deals:DB()
    if type(self.db) ~= "table" then
        return self:Init()
    end
    return self.db
end

function Deals:GetFlipDiscount()
    return self:DB().flipdiscount
end

function Deals:SetFlipDiscount(value)
    value = tonumber(value)
    if not value or value ~= math.floor(value) or value < self.MIN_FLIP_DISCOUNT or value > self.MAX_FLIP_DISCOUNT then
        return false, "flipdiscount must be 5-90"
    end
    self:DB().flipdiscount = value
    return true
end

function Deals:FlipCandidates(rows, threshold, formatMoney)
    threshold = tonumber(threshold) or self.DEFAULT_FLIP_DISCOUNT
    local result = {}
    for _, source in ipairs(rows or {}) do
        local summary = type(source.value) == "table" and source.value or nil
        local typical = summary and tonumber(summary.typical) or nil
        local price = tonumber(source.unitPrice)
        if typical and typical > 0 and price and price > 0 then
            local pct = ((price - typical) / typical) * 100
            local discount = -pct
            local net = typical * (1 - self.CUT_RATE) - price
            if discount >= threshold and net > 0 then
                local qty = quantityOf(source)
                local total = net * qty
                local row = copyRowFields({
                    view = "plugin",
                    buy = price,
                    typical = typical,
                    profit = total,
                    profitUnit = net,
                    pct = pct,
                    valuePct = pct,
                    marketDetail = string.format(
                        "buy %s  ·  typical %s  ·  %.0f%% off  ·  net %s/unit  ·  est profit %s after 5%% cut",
                        money(formatMoney, price),
                        money(formatMoney, typical),
                        discount,
                        money(formatMoney, net),
                        money(formatMoney, total)
                    ),
                }, source)
                result[#result + 1] = row
            end
        end
    end
    table.sort(result, function(left, right)
        if left.profit ~= right.profit then
            return left.profit > right.profit
        end
        if left.pct ~= right.pct then
            return left.pct < right.pct
        end
        return tostring(left.name):lower() < tostring(right.name):lower()
    end)
    return result
end

function Deals:VendorCandidates(rows, formatMoney)
    local result = {}
    for _, source in ipairs(rows or {}) do
        local price = tonumber(source.unitPrice)
        local vendor = tonumber(source.vendorPrice)
        if price and price > 0 and vendor and vendor > price then
            local qty = quantityOf(source)
            local unitProfit = vendor - price
            local total = unitProfit * qty
            local row = copyRowFields({
                view = "plugin",
                buy = price,
                vendor = vendor,
                profit = total,
                profitUnit = unitProfit,
                marketDetail = string.format(
                    "buy %s  ·  vendor %s  ·  +%s/unit  ·  est vendor profit %s",
                    money(formatMoney, price),
                    money(formatMoney, vendor),
                    money(formatMoney, unitProfit),
                    money(formatMoney, total)
                ),
            }, source)
            result[#result + 1] = row
        end
    end
    table.sort(result, function(left, right)
        if left.profit ~= right.profit then
            return left.profit > right.profit
        end
        return tostring(left.name):lower() < tostring(right.name):lower()
    end)
    return result
end
