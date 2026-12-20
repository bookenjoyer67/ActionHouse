local ADDON_NAME, ns = ...
local Value = {}

ns.Value = Value

local WINDOW_SECONDS = 30 * 86400
local MIN_SAMPLES = 3
local MIN_SPAN_SECONDS = 3600
local BASIS_FIELD = "min"
local cache = {}

local function settings()
    return ns.db or {}
end

local function eligible(row)
    if type(row) ~= "table" or not row.itemID then
        return false
    end
    return row.view == "browse" or row.view == "commodity" or row.view == "upgrade"
end

function Value:PriceForRow(row)
    if type(row) ~= "table" then
        return nil
    end
    if row.view == "commodity" then
        return tonumber(row.price or row.unitPrice)
    end
    local values = { row.price, row.unitPrice, row.buyout }
    for index = 1, #values do
        local price = tonumber(values[index])
        if price and price > 0 then
            return price
        end
    end
    return nil
end

local function recordFor(row)
    local History = ns.History
    if not History or type(History.KeyFor) ~= "function" then
        return nil, nil
    end
    local key = History:KeyFor(row.itemID, row.itemKey)
    local record = key and History:GetRecordByKey(key) or nil
    if record then
        return key, record
    end
    if type(row.itemKey) ~= "table" then
        return History:FindRecord(row.itemID, row.itemKey)
    end
    return nil, nil
end

function Value:Compare(row)
    if not eligible(row) then
        return nil
    end
    local price = self:PriceForRow(row)
    if not price or price <= 0 then
        return nil
    end
    local key, record = recordFor(row)
    if not key or not record then
        return nil
    end
    local samples = record.samples or {}
    local last = samples[#samples]
    local revision = tostring(record.updated or 0) .. ":" .. tostring(#samples) .. ":" .. tostring(last and last.t or 0)
    local cached = cache[key]
    if not cached or cached.revision ~= revision then
        local series = ns.History:SeriesForKey(key, WINDOW_SECONDS, BASIS_FIELD)
        local summary = ns.History:SummarizeSamples(series, {
            windowSeconds = WINDOW_SECONDS,
            field = BASIS_FIELD,
            now = ns.History:Now(),
        })
        if not summary or summary.count < MIN_SAMPLES then
            cached = { revision = revision, confident = false }
        else
            local first = series[1]
            local newest = series[#series]
            local span = newest and first and ((tonumber(newest.t) or 0) - (tonumber(first.t) or 0)) or 0
            if span < MIN_SPAN_SECONDS or not summary.median or summary.median <= 0 then
                cached = { revision = revision, confident = false }
            else
                cached = {
                    revision = revision,
                    confident = true,
                    typical = summary.median,
                    count = summary.count,
                    span = span,
                }
            end
        end
        cache[key] = cached
    end
    if not cached.confident then
        return nil
    end
    local pct = ((price - cached.typical) / cached.typical) * 100
    local rounded = math.floor(pct + 0.5)
    return {
        key = key,
        price = price,
        typical = cached.typical,
        pct = pct,
        rounded = rounded,
        count = cached.count,
        span = cached.span,
        label = rounded == 0 and "typ" or string.format("%+d%%", rounded),
    }
end

function Value:Annotate(row)
    if type(row) ~= "table" then
        return row
    end
    local compare = self:Compare(row)
    row.valuePct = compare and compare.pct or nil
    row.valueText = compare and compare.label or nil
    row.valueDetail = nil
    if compare then
        row.valueDetail = string.format(
            "%s vs typical (%s, %d samples)",
            compare.label,
            ns.Money.FormatShort(compare.typical),
            compare.count
        )
    end
    return row
end

function Value:DecorateRows(rows)
    local enabled = settings().valueLens ~= false
    for _, row in ipairs(rows or {}) do
        if enabled then
            self:Annotate(row)
        else
            row.valuePct = nil
            row.valueText = nil
            row.valueDetail = nil
        end
    end
    return rows
end

function Value:ClearCache()
    cache = {}
end
