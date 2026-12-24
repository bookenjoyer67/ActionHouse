local ADDON_NAME, ns = ...
local Value = {}

ns.Value = Value

local WINDOW_SECONDS = 30 * 86400
local MIN_SAMPLES = 3
local MIN_SPAN_SECONDS = 3600
local BASIS_FIELD = "min"
local cache = {}
local attempted = {}
local cacheCount = 0
local attemptedCount = 0
local MAX_CACHE_ENTRIES = 500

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

local function canImportAuctionator()
    return settings().auctionatorPrices ~= false
        and ns.Auctionator ~= nil
        and type(ns.History.ImportAuctionatorHistory) == "function"
end

local function tryImportAuctionator(row, key)
    if attempted[key] or not canImportAuctionator() then
        return false
    end
    if attemptedCount >= MAX_CACHE_ENTRIES then
        attempted = {}
        attemptedCount = 0
    end
    attempted[key] = true
    attemptedCount = attemptedCount + 1
    if type(ns.Auctionator.Available) == "function" and not ns.Auctionator:Available() then
        return false
    end
    local ok, added = pcall(ns.History.ImportAuctionatorHistory, ns.History, row.itemID, row.itemKey, row.name, {
        itemLink = row.itemLink,
    })
    return ok and tonumber(added) and tonumber(added) > 0
end

local function summarize(key, record)
    local count = type(ns.History.SampleCount) == "function" and ns.History:SampleCount(record) or 0
    local lastTime = type(ns.History.LastSampleTime) == "function" and ns.History:LastSampleTime(record) or 0
    local revision = tostring(record.updated or 0) .. ":" .. tostring(count) .. ":" .. tostring(lastTime)
    local cached = cache[key]
    if cached and cached.revision == revision then
        return cached
    end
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
            local auctionatorCount = 0
            for _, sample in ipairs(series) do
                if sample.src == "auctionator" then
                    auctionatorCount = auctionatorCount + 1
                end
            end
            cached = {
                revision = revision,
                confident = true,
                typical = summary.median,
                count = summary.count,
                span = span,
                auctionatorCount = auctionatorCount,
            }
        end
    end
    if not cache[key] then
        if cacheCount >= MAX_CACHE_ENTRIES then
            cache = {}
            cacheCount = 0
        end
        cacheCount = cacheCount + 1
    end
    cache[key] = cached
    return cached
end

function Value:Compare(row)
    if not eligible(row) then
        return nil
    end
    local price = self:PriceForRow(row)
    if not price or price <= 0 then
        return nil
    end
    local History = ns.History
    local exactKey = History and History.KeyFor and History:KeyFor(row.itemID, row.itemKey) or nil
    local key, record = recordFor(row)
    if exactKey then
        key = exactKey
        record = History:GetRecordByKey(exactKey)
    end
    if not key then
        return nil
    end
    if not record then
        if tryImportAuctionator(row, key) then
            record = History:GetRecordByKey(key)
        end
        if not record then
            return nil
        end
    end
    local cached = summarize(key, record)
    if not cached.confident and tryImportAuctionator(row, key) then
        record = History:GetRecordByKey(key)
        if record then
            cached = summarize(key, record)
        end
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
        auctionatorCount = cached.auctionatorCount or 0,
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
        local sourceNote = ""
        if (compare.auctionatorCount or 0) > 0 then
            sourceNote = string.format(", %d Auctionator", compare.auctionatorCount)
        end
        row.valueDetail = string.format(
            "%s vs typical (%s, %d samples%s)",
            compare.label,
            ns.Money.FormatShort(compare.typical),
            compare.count,
            sourceNote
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
    attempted = {}
    cacheCount = 0
    attemptedCount = 0
end

function Value:CacheCounts()
    return cacheCount, attemptedCount
end
