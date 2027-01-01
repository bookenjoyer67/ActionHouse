local ADDON_NAME, ns = ...
local History = ns.History or {}
ns.History = History

local internal = History.internal
local SAMPLE_STRIDE = internal.SAMPLE_STRIDE
local normalizeRecord = internal.normalizeRecord
local sampleCount = internal.sampleCount

local DEFAULT_WINDOW = 30 * 86400
local EMA_ALPHA = 0.35
local TREND_THRESHOLD_PCT = 0.5


function History:FindByName(text)
    text = tostring(text or ""):lower()
    if text == "" then
        return nil
    end
    local store = self:EnsureDB()
    if not store then
        return nil
    end
    local exactKey, exactRecord, exactUpdated
    local partialKey, partialRecord, partialUpdated
    for key, record in pairs(store.items) do
        local name = tostring(record.name or "")
        local lower = name:lower()
        local updated = tonumber(record.updated) or 0
        if lower == text then
            if
                not exactKey
                or updated > (exactUpdated or 0)
                or (updated == (exactUpdated or 0) and name < tostring(exactRecord.name or ""))
            then
                exactKey, exactRecord, exactUpdated = key, record, updated
            end
        elseif lower:find(text, 1, true) then
            if
                not partialKey
                or updated > (partialUpdated or 0)
                or (updated == (partialUpdated or 0) and name < tostring(partialRecord.name or ""))
            then
                partialKey, partialRecord, partialUpdated = key, record, updated
            end
        end
    end
    local key, record, updated = exactKey, exactRecord, exactUpdated
    if not key then
        key, record, updated = partialKey, partialRecord, partialUpdated
    end
    if not key then
        return nil
    end
    return {
        key = key,
        itemID = record.itemID,
        name = record.name,
        updated = updated,
        sampleCount = sampleCount(record),
    }
end

local function samplePrice(sample, field)
    if field and sample[field] then
        return tonumber(sample[field])
    end
    return tonumber(sample.market) or tonumber(sample.min)
end

local FIELD_OFFSET = {
    t = 0,
    min = 1,
    market = 2,
    qty = 3,
    count = 4,
    src = 5,
}

local function seriesFromRecord(record, windowSeconds, field, now)
    normalizeRecord(record)
    local window = windowSeconds
    if window == nil then
        window = DEFAULT_WINDOW
    end
    local cutoff = window > 0 and ((now or History:Now()) - window) or nil
    local packed = record.packed
    local count = sampleCount(record)
    local fieldOffset = field and FIELD_OFFSET[field] or nil
    local result = {}
    for index = 1, count do
        local offset = (index - 1) * SAMPLE_STRIDE + 1
        local value
        if fieldOffset then
            value = tonumber(packed[offset + fieldOffset])
        else
            value = tonumber(packed[offset + 2]) or tonumber(packed[offset + 1])
        end
        local t = tonumber(packed[offset]) or 0
        if value and value > 0 and (not cutoff or t >= cutoff) then
            result[#result + 1] = {
                t = t,
                min = tonumber(packed[offset + 1]),
                market = tonumber(packed[offset + 2]),
                qty = tonumber(packed[offset + 3]),
                count = tonumber(packed[offset + 4]),
                src = packed[offset + 5],
            }
        end
    end
    return result
end

function History:SeriesForKey(key, windowSeconds, field)
    local record = self:GetRecordByKey(key)
    if not record then
        return {}
    end
    return seriesFromRecord(record, windowSeconds, field, self:Now())
end

function History:SummarizeSamples(samples, opts)
    opts = opts or {}
    local field = opts.field
    local window = opts.windowSeconds
    if window == nil then
        window = DEFAULT_WINDOW
    end
    local now = tonumber(opts.now) or self:Now()
    local cutoff = window > 0 and (now - window) or nil

    local points = {}
    local values = {}
    for _, sample in ipairs(samples or {}) do
        local price = samplePrice(sample, field)
        local t = tonumber(sample.t)
        if price and price > 0 and t and (not cutoff or t >= cutoff) then
            points[#points + 1] = sample
            values[#values + 1] = price
        end
    end
    local n = #points
    if n == 0 then
        return nil
    end

    local minValue, maxValue, sum = values[1], values[1], 0
    local sorted = {}
    for index = 1, n do
        local value = values[index]
        sorted[index] = value
        sum = sum + value
        if value < minValue then
            minValue = value
        end
        if value > maxValue then
            maxValue = value
        end
    end
    table.sort(sorted)
    local average = sum / n
    local median
    if n % 2 == 1 then
        median = sorted[(n + 1) / 2]
    else
        median = (sorted[n / 2] + sorted[n / 2 + 1]) / 2
    end

    local variance = 0
    for index = 1, n do
        local diff = values[index] - average
        variance = variance + diff * diff
    end
    variance = variance / n
    local stdev = math.sqrt(variance)
    local volatility = average > 0 and (stdev / average) * 100 or 0

    local first = values[1]
    local current = values[n]
    local change = current - first
    local changePct = first > 0 and (change / first) * 100 or 0
    local previous = n > 1 and values[n - 1] or nil
    local prevChange = previous and (current - previous) or 0
    local prevPct = previous and previous > 0 and (prevChange / previous) * 100 or 0

    local slope = 0
    if n >= 2 then
        local startTime = tonumber(points[1].t) or 0
        local sumX, sumY, sumXY, sumXX = 0, 0, 0, 0
        for index = 1, n do
            local x = ((tonumber(points[index].t) or startTime) - startTime) / 86400
            local y = values[index]
            sumX = sumX + x
            sumY = sumY + y
            sumXY = sumXY + x * y
            sumXX = sumXX + x * x
        end
        local denominator = n * sumXX - sumX * sumX
        if denominator ~= 0 then
            slope = (n * sumXY - sumX * sumY) / denominator
        end
    end
    local slopePct = average > 0 and (slope / average) * 100 or 0
    local trend = "stable"
    if slopePct > TREND_THRESHOLD_PCT then
        trend = "rising"
    elseif slopePct < -TREND_THRESHOLD_PCT then
        trend = "falling"
    end

    local emaSeries = {}
    local ema = values[1]
    for index = 1, n do
        if index == 1 then
            ema = values[1]
        else
            ema = values[index] * EMA_ALPHA + ema * (1 - EMA_ALPHA)
        end
        emaSeries[index] = ema
    end

    return {
        count = n,
        points = points,
        values = values,
        current = current,
        first = first,
        min = minValue,
        max = maxValue,
        average = average,
        median = median,
        change = change,
        changePct = changePct,
        previous = previous,
        prevChange = prevChange,
        prevPct = prevPct,
        volatility = volatility,
        slope = slope,
        slopePct = slopePct,
        trend = trend,
        ema = emaSeries[n],
        emaSeries = emaSeries,
    }
end

function History:SummarizeKey(key, windowSeconds, field)
    local record = self:GetRecordByKey(key)
    if not record then
        return nil, {}, nil
    end
    local now = self:Now()
    local series = seriesFromRecord(record, windowSeconds, field, now)
    local summary = self:SummarizeSamples(series, {
        windowSeconds = windowSeconds,
        field = field,
        now = now,
    })
    return summary, series, record
end

function History:Summarize(itemID, itemKey, windowSeconds, field)
    return self:SummarizeKey(self:KeyFor(itemID, itemKey), windowSeconds, field)
end

function History:FormatAge(t, now)
    t = tonumber(t)
    if not t then
        return "?"
    end
    now = tonumber(now) or self:Now()
    local seconds = now - t
    if seconds < 0 then
        seconds = 0
    end
    if seconds < 60 then
        return "now"
    elseif seconds < 3600 then
        return string.format("%dm ago", math.floor(seconds / 60))
    elseif seconds < 86400 then
        return string.format("%dh ago", math.floor(seconds / 3600))
    end
    return string.format("%dd ago", math.floor(seconds / 86400))
end
