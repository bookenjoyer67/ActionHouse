local _, ns = ...

local Disenchant = {}
ns.Disenchant = Disenchant

Disenchant.CUT_RATE = 0.05

local MATERIALS = {
    [10940] = "Strange Dust",
    [11083] = "Soul Dust",
    [11137] = "Vision Dust",
    [11176] = "Dream Dust",
    [16204] = "Illusion Dust",
    [10938] = "Lesser Magic Essence",
    [10939] = "Greater Magic Essence",
    [10998] = "Lesser Astral Essence",
    [11082] = "Greater Astral Essence",
    [11134] = "Lesser Mystic Essence",
    [11135] = "Greater Mystic Essence",
    [11174] = "Lesser Nether Essence",
    [11175] = "Greater Nether Essence",
    [10978] = "Small Glimmering Shard",
    [11084] = "Large Glimmering Shard",
    [11138] = "Small Glowing Shard",
    [11139] = "Large Glowing Shard",
    [11177] = "Small Radiant Shard",
    [11178] = "Large Radiant Shard",
    [14343] = "Small Brilliant Shard",
    [14344] = "Large Brilliant Shard",
}

local function band(itemLevel)
    if itemLevel <= 20 then
        return 1
    elseif itemLevel <= 30 then
        return 2
    elseif itemLevel <= 40 then
        return 3
    elseif itemLevel <= 50 then
        return 4
    end
    return 5
end

local YIELDS = {
    [2] = {
        [1] = { { 10940, 1, 3 } },
        [2] = { { 10940, 2, 4 }, { 11083, 0, 1 } },
        [3] = { { 11083, 1, 3 }, { 11137, 0, 1 } },
        [4] = { { 11137, 2, 4 }, { 11176, 0, 1 } },
        [5] = { { 11176, 2, 4 }, { 16204, 0, 1 } },
    },
    [3] = {
        [1] = { { 10940, 1, 2 }, { 10938, 1, 1 }, { 10978, 0, 1 } },
        [2] = { { 11083, 1, 2 }, { 10998, 1, 1 }, { 11084, 0, 1 } },
        [3] = { { 11137, 2, 3 }, { 11134, 1, 1 }, { 11138, 0, 1 } },
        [4] = { { 11176, 2, 3 }, { 11174, 1, 1 }, { 11139, 0, 1 } },
        [5] = { { 16204, 2, 3 }, { 11175, 1, 1 }, { 11177, 0, 1 } },
    },
    [4] = {
        [1] = { { 10938, 1, 2 }, { 10978, 1, 1 } },
        [2] = { { 10998, 1, 2 }, { 11084, 1, 1 } },
        [3] = { { 11134, 1, 2 }, { 11138, 1, 1 } },
        [4] = { { 11174, 1, 2 }, { 11139, 1, 1 } },
        [5] = { { 11175, 1, 2 }, { 11177, 1, 1 } },
    },
}

local SKILL_BY_BAND = { 1, 50, 125, 200, 275 }

local function money(formatter, value)
    value = tonumber(value) or 0
    if type(formatter) == "function" then
        return formatter(value)
    end
    return tostring(value)
end

local function sourceLabel(source, age)
    if source == "buy" then
        return "Buy"
    end
    age = math.max(0, tonumber(age) or 0)
    local ageText
    if age < 60 then
        ageText = "now"
    elseif age < 3600 then
        ageText = string.format("%dm", math.floor(age / 60))
    elseif age < 86400 then
        ageText = string.format("%dh", math.floor(age / 3600))
    else
        ageText = string.format("%dd", math.floor(age / 86400))
    end
    local prefix = source == "auctionator" and "Auctionator" or "History"
    return prefix .. " " .. ageText
end

function Disenchant:MaterialName(itemID)
    return MATERIALS[tonumber(itemID)] or ("Item " .. tostring(itemID))
end

function Disenchant:Yields(quality, itemLevel)
    local qualityTable = YIELDS[tonumber(quality) or 0]
    if not qualityTable then
        return nil
    end
    local yields = qualityTable[band(tonumber(itemLevel) or 0)]
    return yields
end

function Disenchant:SkillRequirement(itemLevel)
    return SKILL_BY_BAND[band(tonumber(itemLevel) or 0)]
end

local function eligible(source)
    local itemType = tostring(source.itemType or "")
    local classID = tonumber(source.classID)
    local quality = tonumber(source.quality) or 0
    local itemLevel = tonumber(source.level or source.itemLevel) or 0
    if quality < 2 or quality > 4 or itemLevel <= 0 then
        return false
    end
    return itemType == "Armor" or itemType == "Weapon" or classID == 2 or classID == 4
end

function Disenchant:Candidates(universe, opts, formatMoney, enchantingSkill)
    opts = opts or {}
    local maxAge = (tonumber(opts.maxAgeDays) or 7) * 86400
    local qtyCap = tonumber(opts.qtyCap) or 20
    local materialQuotes = {}
    for _, source in ipairs(universe or {}) do
        local itemID = tonumber(source.itemID)
        local quote = type(source.quote) == "table" and source.quote or nil
        local price = quote and tonumber(quote.price) or nil
        local age = quote and tonumber(quote.age) or math.huge
        if itemID and price and price > 0 and age <= maxAge then
            local previous = materialQuotes[itemID]
            if not previous or price < previous.price then
                materialQuotes[itemID] = { price = price, age = age, source = quote.source }
            end
        end
    end
    local result = {}
    for _, source in ipairs(universe or {}) do
        local quote = type(source.quote) == "table" and source.quote or nil
        local price = quote and tonumber(quote.price) or nil
        local age = quote and tonumber(quote.age) or math.huge
        if price and price > 0 and age <= maxAge and eligible(source) then
            local itemLevel = tonumber(source.level or source.itemLevel) or 0
            local yields = self:Yields(source.quality, itemLevel)
            if yields then
                local minValue = 0
                local parts = {}
                local complete = true
                for _, entry in ipairs(yields) do
                    local materialID, low, high = entry[1], entry[2], entry[3]
                    if low > 0 then
                        local materialQuote = materialQuotes[materialID]
                        if not materialQuote then
                            complete = false
                            break
                        end
                        minValue = minValue + low * materialQuote.price
                        parts[#parts + 1] = string.format(
                            "%dx-%dx %s (%s)",
                            low,
                            high,
                            self:MaterialName(materialID),
                            money(formatMoney, materialQuote.price)
                        )
                    end
                end
                if complete and minValue > 0 then
                    local materialValue = minValue * (1 - self.CUT_RATE)
                    local profitUnit = materialValue - price
                    if profitUnit > 0 then
                        local live = quote.source == "buy"
                        local available = live and math.max(1, math.floor(tonumber(quote.qty) or 1)) or 1
                        local estimateQty = live and math.min(available, math.max(1, math.floor(qtyCap))) or 1
                        local total = profitUnit * estimateQty
                        local discount = ((materialValue - price) / materialValue) * 100
                        local label = sourceLabel(quote.source, age)
                        local skill = self:SkillRequirement(itemLevel)
                        local warning = ""
                        if enchantingSkill ~= nil then
                            if enchantingSkill <= 0 then
                                warning = " · WARNING: Enchanting required"
                            elseif enchantingSkill < skill then
                                warning = string.format(
                                    " · WARNING: requires Enchanting %d (you have %d)",
                                    skill,
                                    enchantingSkill
                                )
                            else
                                warning = string.format(" · Enchanting %d", skill)
                            end
                        end
                        local row = {
                            view = "plugin",
                            name = source.name or "?",
                            itemID = source.itemID,
                            itemLink = source.itemLink,
                            quality = source.quality,
                            icon = source.icon,
                            level = itemLevel,
                            kind = source.kind or "item",
                            itemKey = source.itemKey,
                            status = source.status or "active",
                            seller = source.seller or "",
                            qty = live and available or 1,
                            buy = price,
                            typical = materialValue,
                            pct = -discount,
                            valuePct = -discount,
                            net = profitUnit,
                            profit = total,
                            profitUnit = profitUnit,
                            estimateQty = estimateQty,
                            source = label,
                            sourceType = quote.source,
                            category = source.itemType == "Weapon" and "weapons" or "armor",
                            categoryLabel = source.itemType == "Weapon" and "Weapons" or "Armor",
                            trend = source.history and source.history.recent and source.history.recent.trend
                                or "stable",
                            ageDays = age / 86400,
                            discount = discount,
                            marketDetail = string.format(
                                "%s  ·  ilvl %d %s  ·  buy %s  ·  min DE value %s after 5%% cut  ·  %s  ·  net %s/unit  ·  est qty %d, total %s%s",
                                label,
                                itemLevel,
                                tostring(source.itemType or "item"),
                                money(formatMoney, price),
                                money(formatMoney, materialValue),
                                table.concat(parts, ", "),
                                money(formatMoney, profitUnit),
                                estimateQty,
                                money(formatMoney, total),
                                warning
                            ),
                        }
                        result[#result + 1] = row
                    end
                end
            end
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
