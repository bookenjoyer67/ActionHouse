local ADDON_NAME, ns = ...
local Filters = {}

ns.Filters = Filters

local QUALITY_DEFS = {
    { key = "poor", label = "Poor", enumName = "PoorQuality", fallback = 6 },
    { key = "common", label = "Common", enumName = "CommonQuality", fallback = 7 },
    { key = "uncommon", label = "Uncommon", enumName = "UncommonQuality", fallback = 8 },
    { key = "rare", label = "Rare", enumName = "RareQuality", fallback = 9 },
    { key = "epic", label = "Epic", enumName = "EpicQuality", fallback = 10 },
    { key = "legendary", label = "Legendary", enumName = "LegendaryQuality", fallback = 11 },
    { key = "artifact", label = "Artifact", enumName = "ArtifactQuality", fallback = 12 },
}

local MAX_LEVEL = 1000

local function trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function enumFilter(name, fallback)
    local enum = rawget(_G, "Enum")
    local values = enum and enum.AuctionHouseFilter
    if values and type(values[name]) == "number" then
        return values[name]
    end
    return fallback
end

function Filters.Qualities()
    return QUALITY_DEFS
end

function Filters.Default()
    local rarities = {}
    for _, def in ipairs(QUALITY_DEFS) do
        rarities[def.key] = true
    end
    return {
        minLevel = nil,
        maxLevel = nil,
        uncollected = false,
        usable = false,
        rarities = rarities,
    }
end

local function validLevel(value)
    return type(value) == "number" and value >= 1 and value <= MAX_LEVEL and value == math.floor(value)
end

function Filters.Copy(state)
    local base = type(state) == "table" and state or Filters.Default()
    local rarities = {}
    for _, def in ipairs(QUALITY_DEFS) do
        rarities[def.key] = not (type(base.rarities) == "table" and base.rarities[def.key] == false)
    end
    local minLevel = validLevel(base.minLevel) and base.minLevel or nil
    local maxLevel = validLevel(base.maxLevel) and base.maxLevel or nil
    return {
        minLevel = minLevel,
        maxLevel = maxLevel,
        uncollected = base.uncollected == true,
        usable = base.usable == true,
        rarities = rarities,
    }
end

function Filters.Validate(state)
    if type(state) ~= "table" then
        return false, "Invalid filter state."
    end
    local minLevel = state.minLevel
    local maxLevel = state.maxLevel
    if minLevel ~= nil and not validLevel(minLevel) then
        return false, "Minimum level must be a whole number between 1 and " .. tostring(MAX_LEVEL) .. "."
    end
    if maxLevel ~= nil and not validLevel(maxLevel) then
        return false, "Maximum level must be a whole number between 1 and " .. tostring(MAX_LEVEL) .. "."
    end
    if minLevel and maxLevel and minLevel > maxLevel then
        return false, "Minimum level cannot be greater than maximum level."
    end
    local selected = 0
    for _, def in ipairs(QUALITY_DEFS) do
        if type(state.rarities) ~= "table" or state.rarities[def.key] ~= false then
            selected = selected + 1
        end
    end
    if selected == 0 then
        return false, "Keep at least one rarity selected."
    end
    return true
end

function Filters.ParseLevel(text)
    local raw = trim(text)
    if raw == "" then
        return nil, nil
    end
    if not raw:match("^%d+$") then
        return nil, "Enter a whole level number or leave it blank."
    end
    local value = tonumber(raw)
    if not value or value < 1 or value > MAX_LEVEL then
        return nil, "Level must be between 1 and " .. tostring(MAX_LEVEL) .. "."
    end
    return value, nil
end

function Filters.IsDefault(state)
    local value = Filters.Copy(state)
    if value.minLevel ~= nil or value.maxLevel ~= nil or value.uncollected or value.usable then
        return false
    end
    for _, def in ipairs(QUALITY_DEFS) do
        if value.rarities[def.key] == false then
            return false
        end
    end
    return true
end

function Filters.LevelFields(state)
    local value = Filters.Copy(state)
    return value.minLevel, value.maxLevel
end

function Filters.BuildFilterList(state, exactSearch)
    local value = Filters.Copy(state)
    local result = {}
    if exactSearch then
        result[#result + 1] = enumFilter("ExactMatch", 5)
    end

    local allSelected = true
    local selected = {}
    for _, def in ipairs(QUALITY_DEFS) do
        if value.rarities[def.key] == false then
            allSelected = false
        else
            selected[#selected + 1] = def
        end
    end
    if exactSearch or not allSelected then
        for _, def in ipairs(selected) do
            result[#result + 1] = enumFilter(def.enumName, def.fallback)
        end
    end
    if value.uncollected then
        result[#result + 1] = enumFilter("UncollectedOnly", 1)
    end
    if value.usable then
        result[#result + 1] = enumFilter("UsableOnly", 2)
    end
    return result
end

function Filters.Summary(state)
    if Filters.IsDefault(state) then
        return nil
    end
    local value = Filters.Copy(state)
    local parts = {}
    if value.minLevel and value.maxLevel then
        parts[#parts + 1] = string.format("lvl %d-%d", value.minLevel, value.maxLevel)
    elseif value.minLevel then
        parts[#parts + 1] = string.format("lvl %d+", value.minLevel)
    elseif value.maxLevel then
        parts[#parts + 1] = string.format("lvl <=%d", value.maxLevel)
    end
    if value.uncollected then
        parts[#parts + 1] = "uncollected"
    end
    if value.usable then
        parts[#parts + 1] = "usable"
    end
    local missing = {}
    for _, def in ipairs(QUALITY_DEFS) do
        if value.rarities[def.key] == false then
            missing[#missing + 1] = def.label
        end
    end
    if #missing > 0 then
        parts[#parts + 1] = "rarity:not " .. table.concat(missing, ",")
    end
    return table.concat(parts, " ")
end

return Filters
