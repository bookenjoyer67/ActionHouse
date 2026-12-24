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

local CATEGORY_LABELS = {
    materials = "Materials",
    consumables = "Consumables",
    recipes = "Recipes",
    gems = "Gems",
    armor = "Armor",
    weapons = "Weapons",
    containers = "Containers",
    pets = "Pets",
    other = "Other",
}

local CATEGORY_ALIASES = {
    mat = "materials",
    mats = "materials",
    material = "materials",
    materials = "materials",
    reagent = "materials",
    reagents = "materials",
    tradegoods = "materials",
    consumable = "consumables",
    consumables = "consumables",
    recipe = "recipes",
    recipes = "recipes",
    gem = "gems",
    gems = "gems",
    armor = "armor",
    weapon = "weapons",
    weapons = "weapons",
    container = "containers",
    containers = "containers",
    pet = "pets",
    pets = "pets",
    other = "other",
}

local SOURCE_ALIASES = {
    buy = "buy",
    live = "buy",
    auctionator = "auctionator",
    ator = "auctionator",
    scan = "auctionator",
    history = "history",
    hist = "history",
}

local FILTER_ALIASES = {
    cat = "category",
    category = "category",
    type = "category",
    src = "sourceType",
    source = "sourceType",
    disc = "discount",
    discount = "discount",
    profit = "profit",
    total = "profit",
    net = "net",
    unitprofit = "net",
    price = "buy",
    buy = "buy",
    qty = "qty",
    quantity = "qty",
    age = "ageDays",
    maxage = "ageDays",
    trend = "trend",
    quality = "quality",
    level = "level",
    name = "name",
}

local NUMERIC_FILTER_FIELDS = {
    profit = true,
    net = true,
    buy = true,
    qty = true,
    ageDays = true,
    discount = true,
    quality = true,
    level = true,
}

local function parseMoneyNumber(text)
    text = tostring(text or ""):lower()
    local plain = tonumber(text)
    if plain then
        return plain
    end
    local total = 0
    local found = false
    local rest = text:gsub("(%d+%.?%d*)([gsc])", function(amount, unit)
        found = true
        local number = tonumber(amount) or 0
        if unit == "g" then
            total = total + number * 10000
        elseif unit == "s" then
            total = total + number * 100
        else
            total = total + number
        end
        return ""
    end)
    if found and rest == "" then
        return total
    end
    return nil
end

local function parseFilterExpression(expression)
    local tokens = {}
    local text = tostring(expression or ""):match("^%s*(.-)%s*$") or ""
    if text == "" then
        return tokens
    end
    for raw in text:gmatch("%S+") do
        local negated = raw:sub(1, 1) == "-"
        local body = negated and raw:sub(2) or raw
        local key, operator, value = body:match("^([%w_]+)([<>=~!]+)(.+)$")
        if key then
            key = FILTER_ALIASES[key:lower()] or key:lower()
            local lowerValue = value:lower()
            if key == "category" then
                lowerValue = CATEGORY_ALIASES[lowerValue] or lowerValue
            elseif key == "sourceType" then
                lowerValue = SOURCE_ALIASES[lowerValue] or lowerValue
            end
            tokens[#tokens + 1] = {
                negated = negated,
                key = key,
                operator = operator,
                lower = lowerValue,
                number = NUMERIC_FILTER_FIELDS[key] and parseMoneyNumber(value) or nil,
            }
        else
            tokens[#tokens + 1] = {
                negated = negated,
                lower = body:lower(),
            }
        end
    end
    return tokens
end

local function compareFilterToken(row, token)
    local value = row[token.key]
    if value == nil then
        return false
    end
    local operator = token.operator
    local leftNumber = tonumber(value)
    if leftNumber and token.number then
        if operator == "=" or operator == "==" then
            return leftNumber == token.number
        elseif operator == "~=" or operator == "!=" then
            return leftNumber ~= token.number
        elseif operator == ">" then
            return leftNumber > token.number
        elseif operator == ">=" then
            return leftNumber >= token.number
        elseif operator == "<" then
            return leftNumber < token.number
        elseif operator == "<=" then
            return leftNumber <= token.number
        end
        return false
    end
    local left = tostring(value):lower()
    local right = token.lower
    if operator == "=" or operator == "==" then
        return left == right
    elseif operator == "~=" or operator == "!=" then
        return left ~= right
    elseif operator == "~" then
        return left:find(right, 1, true) ~= nil
    end
    return false
end

function Deals:CategoryFor(source)
    local itemType = tostring(source.itemType or ""):lower()
    local subType = tostring(source.itemSubType or ""):lower()
    local classID = tonumber(source.classID)
    if subType:find("gem", 1, true) or classID == 3 then
        return "gems", CATEGORY_LABELS.gems
    elseif itemType == "armor" or classID == 4 then
        return "armor", CATEGORY_LABELS.armor
    elseif itemType == "weapon" or classID == 2 then
        return "weapons", CATEGORY_LABELS.weapons
    elseif itemType == "recipe" or classID == 9 then
        return "recipes", CATEGORY_LABELS.recipes
    elseif itemType == "container" or classID == 1 then
        return "containers", CATEGORY_LABELS.containers
    elseif subType:find("pet", 1, true) or itemType == "battle pets" or classID == 17 then
        return "pets", CATEGORY_LABELS.pets
    elseif itemType == "consumable" or classID == 0 then
        return "consumables", CATEGORY_LABELS.consumables
    elseif itemType == "trade goods" or itemType == "reagent" or classID == 7 then
        return "materials", CATEGORY_LABELS.materials
    end
    return "other", CATEGORY_LABELS.other
end

function Deals:CategoryLabel(category)
    return CATEGORY_LABELS[category] or CATEGORY_LABELS.other
end

function Deals:FilterRows(rows, expression)
    local tokens = parseFilterExpression(expression)
    if #tokens == 0 then
        return rows or {}
    end
    local result = {}
    for _, row in ipairs(rows or {}) do
        local matched = true
        for _, token in ipairs(tokens) do
            local itemMatch
            if token.key then
                itemMatch = compareFilterToken(row, token)
            else
                local haystack = table
                    .concat({
                        tostring(row.name or ""),
                        tostring(row.categoryLabel or ""),
                        tostring(row.source or ""),
                    }, " ")
                    :lower()
                itemMatch = haystack:find(token.lower, 1, true) ~= nil
            end
            if token.negated then
                itemMatch = not itemMatch
            end
            if not itemMatch then
                matched = false
                break
            end
        end
        if matched then
            result[#result + 1] = row
        end
    end
    return result
end

function Deals:FilterCompletions()
    return {
        "cat=materials ",
        "cat=consumables ",
        "cat=recipes ",
        "cat=gems ",
        "cat=armor ",
        "cat=weapons ",
        "src=buy ",
        "src=auctionator ",
        "src=history ",
        "disc>=25 ",
        "profit>=1g ",
        "net>=10s ",
        "qty>=20 ",
        "age<=2 ",
        "trend!=falling ",
        "quality>=2 ",
    }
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
    if type(db.filters) ~= "table" then
        db.filters = {}
    end
    for _, tabId in ipairs({ "flip", "vendor", "disenchant" }) do
        db.filters[tabId] = type(db.filters[tabId]) == "string" and db.filters[tabId] or ""
    end
    return db
end

function Deals:GetFilter(tabId)
    local filters = self:DB().filters
    return filters and filters[tabId] or ""
end

function Deals:SetFilter(tabId, expression)
    local db = self:DB()
    db.filters[tabId] = tostring(expression or ""):match("^%s*(.-)%s*$") or ""
    return true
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
                    local category, categoryLabel = self:CategoryFor(source)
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
                        sourceType = quote.source,
                        category = category,
                        categoryLabel = categoryLabel,
                        trend = trend,
                        ageDays = age / 86400,
                        discount = discount,
                        marketDetail = string.format(
                            "%s  ·  %s  ·  buy %s  ·  resale %s (%d recent, %s %.1f%%/day)  ·  %.0f%% off  ·  net %s/unit after 1c undercut + 5%% cut  ·  available %d, est %d  ·  total %s",
                            categoryLabel,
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
            local recent = recentSummary(source)
            local trend = tostring(recent and recent.trend or "stable")
            local category, categoryLabel = self:CategoryFor(source)
            local discount = ((vendor - price) / vendor) * 100
            local row = copyRowFields({
                view = "plugin",
                qty = qty,
                buy = price,
                typical = vendor,
                vendor = vendor,
                pct = -discount,
                valuePct = -discount,
                net = unitProfit,
                profit = total,
                profitUnit = unitProfit,
                source = label,
                sourceType = quote.source,
                category = category,
                categoryLabel = categoryLabel,
                trend = trend,
                ageDays = age / 86400,
                discount = discount,
                marketDetail = string.format(
                    "%s  ·  %s  ·  buy %s  ·  vendor %s  ·  +%s/unit  ·  %s  ·  est vendor profit %s",
                    categoryLabel,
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
