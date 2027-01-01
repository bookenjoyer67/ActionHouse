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

local internal = Sell.internal or {}
Sell.internal = internal

internal.DURATION_ORDER = DURATION_ORDER
