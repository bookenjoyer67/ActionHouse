local ADDON_NAME, ns = ...

local Memory = {}

ns.Memory = Memory

local baseline
local closeToken = 0
local searchGCToken = 0
local lastGCAt = 0
local lastGCReason = nil
local gcBaseline = nil
local IDLE_GC_STEP_KIB = 8192

local function nowSeconds()
    local fn = rawget(_G, "GetTime")
    if type(fn) == "function" then
        local ok, value = pcall(fn)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    local wall = rawget(_G, "time")
    if type(wall) == "function" then
        local ok, value = pcall(wall)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    return 0
end

local function collect(reason)
    local heapBefore = collectgarbage("count")
    collectgarbage("collect")
    local heapAfter = collectgarbage("count")
    lastGCAt = nowSeconds()
    lastGCReason = reason
    gcBaseline = heapAfter
    return heapBefore, heapAfter
end

function Memory:CancelScheduledGC()
    closeToken = closeToken + 1
    searchGCToken = searchGCToken + 1
end

function Memory:ScheduleSearchGC()
    searchGCToken = searchGCToken + 1
    local token = searchGCToken
    local timer = rawget(_G, "C_Timer")
    if type(timer) ~= "table" or type(timer.After) ~= "function" then
        return
    end
    timer.After(2.5, function()
        if searchGCToken ~= token then
            return
        end
        local UI = ns.UI
        if UI and type(UI.IsShown) == "function" and not UI:IsShown() then
            return
        end
        if ns.Actions and (ns.Actions.job or ns.Actions.observe or ns.Actions.activeBuy) then
            return
        end
        collect("search-idle")
    end)
end

function Memory:OnAuctionHouseClosed()
    closeToken = closeToken + 1
    searchGCToken = searchGCToken + 1
    local token = closeToken
    local timer = rawget(_G, "C_Timer")
    if type(timer) ~= "table" or type(timer.After) ~= "function" then
        return
    end
    timer.After(30, function()
        if closeToken ~= token then
            return
        end
        if ns.Compat and ns.Compat:IsAuctionHouseOpen() then
            return
        end
        collect("close")
    end)
end

function Memory:MaybeIdleGC()
    local heap = collectgarbage("count")
    if not gcBaseline then
        gcBaseline = heap
        return false
    end
    if heap - gcBaseline < IDLE_GC_STEP_KIB then
        return false
    end
    local UI = ns.UI
    if not UI or not UI.state then
        return false
    end
    if UI.state.mode == "CONFIRM" or UI.state.mode == "SELLFORM" or UI.state.mode == "INSERT" then
        return false
    end
    if UI.confirm and UI.confirm:IsShown() then
        return false
    end
    if type(UI.IsPromptOpen) == "function" and UI:IsPromptOpen() then
        return false
    end
    if ns.Actions and (ns.Actions.job or ns.Actions.observe or ns.Actions.activeBuy) then
        return false
    end
    collect("idle")
    return true
end

local function historyStats()
    local store = ns.db and ns.db.priceHistory
    local items = store and store.items
    local itemCount = 0
    local sampleCount = 0
    local maxSamples = 0
    if type(items) == "table" then
        for _, record in pairs(items) do
            itemCount = itemCount + 1
            local count = 0
            if type(record) == "table" then
                if ns.History and type(ns.History.SampleCount) == "function" then
                    count = ns.History:SampleCount(record)
                else
                    local samples = record.samples
                    count = type(samples) == "table" and #samples or 0
                end
            end
            sampleCount = sampleCount + count
            if count > maxSamples then
                maxSamples = count
            end
        end
    end
    return itemCount, sampleCount, maxSamples
end

function Memory:Snapshot()
    local heapKiB = collectgarbage("count")
    local historyItems, historySamples, historyMaxSamples = historyStats()
    local auction = ns.Auction or {}
    local diagnostics = auction.diagnostics or {}
    local caches = auction.cacheSizes or {}
    local uiState = ns.UI and ns.UI.state
    local uiRows = uiState and type(uiState.rows) == "table" and #uiState.rows or 0
    local scan = ns.Scan and type(ns.Scan.GetDiagnostics) == "function" and ns.Scan:GetDiagnostics() or {}
    local marketCount = 0
    if ns.Manage and type(ns.Manage.marketResults) == "table" then
        for _ in pairs(ns.Manage.marketResults) do
            marketCount = marketCount + 1
        end
    end
    local sellRows = ns.Sell and type(ns.Sell.rows) == "table" and #ns.Sell.rows or 0
    local atorCache = ns.Auctionator and type(ns.Auctionator.priceCache) == "table"
            and ns.Auctionator.cacheCount
        or 0
    local valueCache, valueAttempted = 0, 0
    if ns.Value and type(ns.Value.CacheCounts) == "function" then
        valueCache, valueAttempted = ns.Value:CacheCounts()
    end
    local priceDiag = ns.Sell and type(ns.Sell.GetPriceDiagnostics) == "function"
            and ns.Sell:GetPriceDiagnostics()
        or {}
    return {
        heapKiB = heapKiB,
        historyItems = historyItems,
        historySamples = historySamples,
        historyMaxSamples = historyMaxSamples,
        auctionRows = type(auction.rows) == "table" and #auction.rows or 0,
        rawBrowse = type(auction.rawBrowse) == "table" and #auction.rawBrowse or 0,
        uiRows = uiRows,
        logEntries = ns.UI and type(ns.UI.log) == "table" and #ns.UI.log or 0,
        itemMeta = caches.itemMeta or 0,
        keyInfo = caches.keyInfo or 0,
        rowKeyCache = caches.rowKeyCache or 0,
        favoriteCache = caches.favoriteCache or 0,
        browseTokens = type(auction.browseRequests) == "table" and #auction.browseRequests or 0,
        buildRowsCalls = diagnostics.buildRowsCalls or 0,
        browseUpdates = diagnostics.browseUpdates or 0,
        browseBuildsDuringScan = diagnostics.browseBuildsDuringScan or 0,
        ignoredBrowseEvents = diagnostics.ignoredBrowseEvents or 0,
        queuedSearches = diagnostics.queuedSearches or 0,
        supersededSearches = diagnostics.supersededSearches or 0,
        maxBrowseRows = diagnostics.maxBrowseRows or 0,
        snapshotCalls = scan.snapshotCalls or 0,
        marketCache = marketCount,
        marketProbe = ns.Manage and ns.Manage.marketProbe and 1 or 0,
        ownedRows = ns.Manage and type(ns.Manage.ownedRows) == "table" and #ns.Manage.ownedRows or 0,
        bidRows = ns.Manage and type(ns.Manage.bidRows) == "table" and #ns.Manage.bidRows or 0,
        sellRows = sellRows,
        auctionatorCache = tonumber(atorCache) or 0,
        valueCache = valueCache,
        valueAttempted = valueAttempted,
        priceLatencyMs = tonumber(priceDiag.latencyMs) or 0,
        lastGCReason = lastGCReason,
        lastGCAt = lastGCAt,
        itemIndex = ns.db and type(ns.db.itemIndex) == "table" and type(ns.db.itemIndex.items) == "table"
                and (function()
                    local count = 0
                    for _ in pairs(ns.db.itemIndex.items) do
                        count = count + 1
                    end
                    return count
                end)()
            or 0,
    }
end

function Memory:Mark()
    baseline = self:Snapshot()
    return baseline
end

function Memory:Collect()
    collectgarbage("collect")
    return self:Snapshot()
end

function Memory:Format(snapshot)
    snapshot = snapshot or self:Snapshot()
    local before = baseline
    local function delta(field)
        if not before then
            return ""
        end
        local change = (snapshot[field] or 0) - (before[field] or 0)
        if change == 0 then
            return " (0)"
        end
        return string.format(" (%+d)", change)
    end
    local function heapDelta()
        if not before then
            return ""
        end
        return string.format(" (%+.1f KiB)", snapshot.heapKiB - before.heapKiB)
    end
    return {
        string.format("Lua heap: %.1f KiB (all loaded addons)%s", snapshot.heapKiB, heapDelta()),
        string.format(
            "priceHistory: %d items, %d samples, largest record %d samples%s",
            snapshot.historyItems,
            snapshot.historySamples,
            snapshot.historyMaxSamples,
            delta("historySamples")
        ),
        string.format(
            "browse: %d rows, %d raw, %d UI rows, peak %d%s%s",
            snapshot.auctionRows,
            snapshot.rawBrowse,
            snapshot.uiRows,
            snapshot.maxBrowseRows,
            delta("auctionRows"),
            delta("uiRows")
        ),
        string.format(
            "browse work: %d updates, %d full builds, %d during scans, %d unsolicited ignored, %d searches coalesced (%d discarded)%s",
            snapshot.browseUpdates,
            snapshot.buildRowsCalls,
            snapshot.browseBuildsDuringScan,
            snapshot.ignoredBrowseEvents,
            snapshot.queuedSearches or 0,
            snapshot.supersededSearches or 0,
            delta("browseUpdates")
        ),
        string.format(
            "caches: itemMeta=%d keyInfo=%d rowKeys=%d favorites=%d browseTokens=%d%s",
            snapshot.itemMeta,
            snapshot.keyInfo,
            snapshot.rowKeyCache,
            snapshot.favoriteCache,
            snapshot.browseTokens,
            delta("browseTokens")
        ),
        string.format(
            "scan snapshots: %d calls%s; UI log entries: %d%s",
            snapshot.snapshotCalls,
            delta("snapshotCalls"),
            snapshot.logEntries,
            delta("logEntries")
        ),
        string.format(
            "session data: market=%d probe=%d owned=%d bids=%d sell=%d auctionator=%d itemIndex=%d value=%d/%d",
            snapshot.marketCache,
            snapshot.marketProbe,
            snapshot.ownedRows,
            snapshot.bidRows,
            snapshot.sellRows,
            snapshot.auctionatorCache,
            snapshot.itemIndex,
            snapshot.valueCache,
            snapshot.valueAttempted
        ),
        string.format(
            "forced GC: %s%s; last sell price fetch: %dms",
            snapshot.lastGCReason or "none",
            snapshot.lastGCAt and snapshot.lastGCAt > 0 and string.format(" at %.0f", snapshot.lastGCAt) or "",
            snapshot.priceLatencyMs or 0
        ),
    }
end

function Memory:ResetBaseline()
    baseline = nil
end
