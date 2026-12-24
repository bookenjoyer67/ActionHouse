local ADDON_NAME, ns = ...
local Value = {}

ns.Value = Value

local WINDOW_SECONDS = 30 * 86400
local MIN_SAMPLES = 3
local MIN_SPAN_SECONDS = 3600
local BASIS_FIELD = "min"
local cache = {}
local cacheCount = 0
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
    local price = tonumber(row.price)
    if price and price > 0 then
        return price
    end
    price = tonumber(row.unitPrice)
    if price and price > 0 then
        return price
    end
    price = tonumber(row.buyout)
    if price and price > 0 then
        return price
    end
    return nil
end

local function summarize(key, record)
    local History = ns.History
    local updated = tonumber(record.updated) or 0
    local count = History:SampleCount(record)
    local lastTime = History:LastSampleTime(record)
    local revision = type(History.Revision) == "function" and History:Revision() or 0
    local now = History:Now()
    local bucket = math.floor(now / 60)
    local cached = cache[key]
    if
        cached
        and cached.updated == updated
        and cached.sampleCount == count
        and cached.lastTime == lastTime
        and cached.revision == revision
        and cached.bucket == bucket
    then
        return cached
    end
    local series = History:SeriesForKey(key, WINDOW_SECONDS, BASIS_FIELD)
    local summary = History:SummarizeSamples(series, {
        windowSeconds = WINDOW_SECONDS,
        field = BASIS_FIELD,
        now = now,
    })
    cached = {
        updated = updated,
        sampleCount = count,
        lastTime = lastTime,
        revision = revision,
        bucket = bucket,
        confident = false,
    }
    if summary and summary.count >= MIN_SAMPLES then
        local first = series[1]
        local newest = series[#series]
        local span = newest and first and ((tonumber(newest.t) or 0) - (tonumber(first.t) or 0)) or 0
        if span >= MIN_SPAN_SECONDS and summary.median and summary.median > 0 then
            local auctionatorCount = 0
            for _, sample in ipairs(series) do
                if sample.src == "auctionator" then
                    auctionatorCount = auctionatorCount + 1
                end
            end
            cached.confident = true
            cached.typical = summary.median
            cached.count = summary.count
            cached.span = span
            cached.auctionatorCount = auctionatorCount
        end
    end
    if not cache[key] and cacheCount >= MAX_CACHE_ENTRIES then
        cache = {}
        cacheCount = 0
    end
    if not cache[key] then
        cacheCount = cacheCount + 1
    end
    cache[key] = cached
    return cached
end

local function historyKeyFor(row)
    local itemID = row.itemID
    local itemKey = row.itemKey
    if row.__valueHistoryKeyReady and row.__valueHistoryKeyID == itemID and row.__valueHistoryKeyItemKey == itemKey then
        return row.__valueHistoryKey or nil
    end
    local History = ns.History
    if not History or type(History.KeyFor) ~= "function" then
        return nil
    end
    local key = History:KeyFor(itemID, itemKey)
    row.__valueHistoryKeyReady = true
    row.__valueHistoryKeyID = itemID
    row.__valueHistoryKeyItemKey = itemKey
    row.__valueHistoryKey = key or false
    return key
end

local function compareValues(self, row)
    if not eligible(row) then
        return nil
    end
    local price = self:PriceForRow(row)
    if not price or price <= 0 then
        return nil
    end
    local key = historyKeyFor(row)
    if not key then
        return nil
    end
    local record = ns.History:GetRecordByKey(key)
    if not record then
        return nil
    end
    local cached = summarize(key, record)
    if not cached.confident then
        return nil
    end
    local pct = ((price - cached.typical) / cached.typical) * 100
    local rounded = math.floor(pct + 0.5)
    return key, price, cached, pct, rounded
end

local function labelFor(cached, rounded)
    local labels = cached.labels
    if not labels then
        labels = {}
        cached.labels = labels
    end
    local label = labels[rounded]
    if label == nil then
        label = rounded == 0 and "typ" or string.format("%+d%%", rounded)
        labels[rounded] = label
    end
    return label
end

function Value:Compare(row)
    local key, price, cached, pct, rounded = compareValues(self, row)
    if not key then
        return nil
    end
    return {
        key = key,
        price = price,
        typical = cached.typical,
        pct = pct,
        rounded = rounded,
        count = cached.count,
        span = cached.span,
        auctionatorCount = cached.auctionatorCount or 0,
        label = labelFor(cached, rounded),
    }
end

function Value:Annotate(row)
    if type(row) ~= "table" then
        return row
    end
    local key, _, cached, pct, rounded = compareValues(self, row)
    if not key then
        row.valuePct = nil
        row.valueText = nil
        row.valueDetail = nil
        return row
    end
    local label = labelFor(cached, rounded)
    local details = cached.details
    if not details then
        details = {}
        cached.details = details
    end
    local detail = details[rounded]
    if detail == nil then
        local sourceNote = ""
        if (cached.auctionatorCount or 0) > 0 then
            sourceNote = string.format(", %d Auctionator", cached.auctionatorCount)
        end
        detail = string.format(
            "%s vs typical (%s, %d samples%s)",
            label,
            ns.Money.FormatShort(cached.typical),
            cached.count,
            sourceNote
        )
        details[rounded] = detail
    end
    row.valuePct = pct
    row.valueText = label
    row.valueDetail = detail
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
    cacheCount = 0
end

function Value:CacheCounts()
    return cacheCount
end
