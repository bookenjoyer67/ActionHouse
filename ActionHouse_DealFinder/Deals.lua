local _, ns = ...

local Deals = {}
ns.Deals = Deals

Deals.CUT_RATE = 0.05
Deals.MIN_RECENT_SAMPLES = 3
Deals.DEFAULT_FLIP_DISCOUNT = 30
Deals.MIN_FLIP_DISCOUNT = 5
Deals.MAX_FLIP_DISCOUNT = 90
Deals.FLIP_DISCOUNT_STEP = 5
Deals.DEFAULT_FLIP_MAX_AGE = 7
Deals.MIN_FLIP_MAX_AGE = 1
Deals.MAX_FLIP_MAX_AGE = 30
Deals.DEFAULT_FLIP_QTY = 20
Deals.MIN_FLIP_QTY = 1
Deals.MAX_FLIP_QTY = 1000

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

local function formatAge(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)
    if seconds < 60 then
        return "now"
    elseif seconds < 3600 then
        return string.format("%dm", math.floor(seconds / 60))
    elseif seconds < 86400 then
        return string.format("%dh", math.floor(seconds / 3600))
    end
    return string.format("%dd", math.floor(seconds / 86400))
end

local function sourceLabel(source, age)
    if source == "buy" then
        return "Buy"
    end
    local prefix = source == "auctionator" and "Auctionator" or "History"
    return prefix .. " " .. formatAge(age)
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
    target.time = source.time
    target.timeValue = source.timeValue
    return target
end

local function recentSummary(source)
    return type(source.history) == "table" and type(source.history.recent) == "table" and source.history.recent or nil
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
    db.flipmaxage = clampInt(db.flipmaxage, self.MIN_FLIP_MAX_AGE, self.MAX_FLIP_MAX_AGE, self.DEFAULT_FLIP_MAX_AGE)
    db.flipqty = clampInt(db.flipqty, self.MIN_FLIP_QTY, self.MAX_FLIP_QTY, self.DEFAULT_FLIP_QTY)
    db.flipfalling = db.flipfalling == true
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

function Deals:GetFlipMaxAge()
    return self:DB().flipmaxage
end

function Deals:SetFlipMaxAge(value)
    value = tonumber(value)
    if not value or value ~= math.floor(value) or value < self.MIN_FLIP_MAX_AGE or value > self.MAX_FLIP_MAX_AGE then
        return false, "flipmaxage must be 1-30"
    end
    self:DB().flipmaxage = value
    return true
end

function Deals:GetFlipQty()
    return self:DB().flipqty
end

function Deals:SetFlipQty(value)
    value = tonumber(value)
    if not value or value ~= math.floor(value) or value < self.MIN_FLIP_QTY or value > self.MAX_FLIP_QTY then
        return false, "flipqty must be 1-1000"
    end
    self:DB().flipqty = value
    return true
end

function Deals:GetFlipFalling()
    return self:DB().flipfalling == true
end

function Deals:SetFlipFalling(value)
    self:DB().flipfalling = value == true
    return true
end

function Deals:Options()
    return {
        discount = self:GetFlipDiscount(),
        maxAgeDays = self:GetFlipMaxAge(),
        qtyCap = self:GetFlipQty(),
        allowFalling = self:GetFlipFalling(),
    }
end

function Deals:FlipCandidates(universe, opts, formatMoney)
    opts = opts or {}
    local threshold = tonumber(opts.discount) or self.DEFAULT_FLIP_DISCOUNT
    local maxAge = (tonumber(opts.maxAgeDays) or self.DEFAULT_FLIP_MAX_AGE) * 86400
    local qtyCap = tonumber(opts.qtyCap) or self.DEFAULT_FLIP_QTY
    local allowFalling = opts.allowFalling == true
    local result = {}
    for _, source in ipairs(universe or {}) do
        local quote = type(source.quote) == "table" and source.quote or nil
        local price = quote and tonumber(quote.price) or nil
        local age = quote and tonumber(quote.age) or math.huge
        local recent = recentSummary(source)
        if price and price > 0 and age <= maxAge and recent then
            local count = tonumber(recent.count) or 0
            local trend = tostring(recent.trend or "stable")
            local median = tonumber(recent.median) or 0
            local current = tonumber(recent.current) or 0
            local resale = 0
            if quote.source == "history" then
                resale = median > 0 and median or current
            elseif median > 0 and current > 0 then
                resale = math.min(median, current)
            else
                resale = median > 0 and median or current
            end
            if count >= self.MIN_RECENT_SAMPLES and resale > 0 and (allowFalling or trend ~= "falling") then
                local discount = ((resale - price) / resale) * 100
                local net = resale * (1 - self.CUT_RATE) - price - 1
                if discount >= threshold and net > 0 then
                    local available = tonumber(quote.qty) or tonumber(recent.lastQty) or 1
                    available = math.max(1, math.floor(available))
                    local estimateQty = math.min(available, math.max(1, math.floor(qtyCap)))
                    local total = net * estimateQty
                    local label = sourceLabel(quote.source, age)
                    local slope = tonumber(recent.slopePct) or 0
                    local row = copyRowFields({
                        view = "plugin",
                        qty = available,
                        buy = price,
                        typical = resale,
                        pct = -discount,
                        valuePct = -discount,
                        net = net,
                        profit = total,
                        profitUnit = net,
                        estimateQty = estimateQty,
                        source = label,
                        marketDetail = string.format(
                            "%s  ·  buy %s  ·  resale %s (%d recent, %s %.1f%%/day)  ·  %.0f%% off  ·  net %s/unit after 1c undercut + 5%% cut  ·  available %d, est %d  ·  total %s",
                            label,
                            money(formatMoney, price),
                            money(formatMoney, resale),
                            count,
                            trend,
                            slope,
                            discount,
                            money(formatMoney, net),
                            available,
                            estimateQty,
                            money(formatMoney, total)
                        ),
                    }, source)
                    result[#result + 1] = row
                end
            end
        end
    end
    table.sort(result, function(left, right)
        if left.profit ~= right.profit then
            return left.profit > right.profit
        end
        if left.profitUnit ~= right.profitUnit then
            return left.profitUnit > right.profitUnit
        end
        return tostring(left.name):lower() < tostring(right.name):lower()
    end)
    return result
end

function Deals:VendorCandidates(universe, opts, formatMoney)
    opts = opts or {}
    local maxAge = (tonumber(opts.maxAgeDays) or self.DEFAULT_FLIP_MAX_AGE) * 86400
    local result = {}
    for _, source in ipairs(universe or {}) do
        local quote = type(source.quote) == "table" and source.quote or nil
        local price = quote and tonumber(quote.price) or nil
        local vendor = tonumber(source.vendorPrice)
        local age = quote and tonumber(quote.age) or math.huge
        if price and price > 0 and vendor and vendor > price and age <= maxAge then
            local live = quote.source == "buy"
            local qty = live and math.max(1, math.floor(tonumber(quote.qty) or 1)) or 1
            local unitProfit = vendor - price
            local total = unitProfit * qty
            local label = sourceLabel(quote.source, age)
            local row = copyRowFields({
                view = "plugin",
                qty = qty,
                buy = price,
                vendor = vendor,
                profit = total,
                profitUnit = unitProfit,
                source = label,
                marketDetail = string.format(
                    "%s  ·  buy %s  ·  vendor %s  ·  +%s/unit  ·  %s  ·  est vendor profit %s",
                    label,
                    money(formatMoney, price),
                    money(formatMoney, vendor),
                    money(formatMoney, unitProfit),
                    live and ("available " .. tostring(qty)) or "qty estimated at 1; verify live quantity",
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
