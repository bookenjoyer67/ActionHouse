local ADDON_NAME, ns = ...

local DEFAULTS = {
    auctionatorPrices = true,
    auctionatorAutoScan = false,
    auctionatorScanAfterAction = false,
    auctionatorPeriodicScan = false,
    auctionatorScanInterval = 60,
    auctionatorLastScanAt = 0,
    migrated = false,
}

local LEGACY_KEYS = {
    "auctionatorPrices",
    "auctionatorAutoScan",
    "auctionatorScanAfterAction",
    "auctionatorPeriodicScan",
    "auctionatorScanInterval",
    "auctionatorLastScanAt",
}

local function initDatabase()
    local db = rawget(_G, "ActionHouseAuctionatorDB")
    if type(db) ~= "table" then
        db = {}
        _G.ActionHouseAuctionatorDB = db
    end
    local legacy = rawget(_G, "ActionHouseDB")
    if type(legacy) == "table" and db.migrated ~= true then
        for _, key in ipairs(LEGACY_KEYS) do
            if legacy[key] ~= nil then
                db[key] = legacy[key]
            end
        end
    end
    for key, value in pairs(DEFAULTS) do
        if db[key] == nil then
            db[key] = value
        end
    end
    db.migrated = true
    ns.db = db
end

local function addonVersion()
    local cAddons = rawget(_G, "C_AddOns")
    local get = cAddons and cAddons.GetAddOnMetadata or rawget(_G, "GetAddOnMetadata")
    if type(get) == "function" then
        local ok, value = pcall(get, ADDON_NAME, "Version")
        if ok and type(value) == "string" and value ~= "" then
            return value
        end
    end
    return "1"
end

local function definition(item)
    local get = item.get
    local set = item.set
    return {
        id = item.id,
        aliases = item.aliases,
        label = item.label,
        description = item.description,
        group = "Auctionator",
        kind = item.kind,
        min = item.min,
        max = item.max,
        step = item.step,
        suffix = item.suffix,
        get = get,
        set = set,
        unavailable = function()
            return not ns.Auctionator:Available()
        end,
    }
end

local function register()
    local api = rawget(_G, "ActionHouseAPI")
    if type(api) ~= "table" or type(api.APIVersion) ~= "number" or api.APIVersion < 1 or type(api.RegisterPlugin) ~= "function" then
        return
    end
    ns.api = api
    ns.enabled = true
    ns.onDatabaseUpdate = function()
        if type(api.NotifyExternalDataChanged) == "function" then
            pcall(api.NotifyExternalDataChanged)
        end
    end

    local provider = ns.Auctionator
    local scan = ns.Scan

    local settings = {
        title = "Auctionator",
        items = {
            definition({
                id = "ator",
                aliases = { "auctionator" },
                label = "Auctionator fallback prices",
                description = "Use Auctionator's last low as a labelled fallback when live data is unavailable.",
                kind = "switch",
                get = function()
                    return ns.db.auctionatorPrices
                end,
                set = function(value)
                    ns.db.auctionatorPrices = value
                    if type(api.InvalidateMarket) == "function" then
                        api.InvalidateMarket(true)
                    end
                    if type(api.RefreshUI) == "function" then
                        api.RefreshUI()
                    end
                end,
            }),
            definition({
                id = "autoscan",
                label = "Scan when auction house opens",
                description = "Start one incremental Auctionator scan after the auction house opens.",
                kind = "switch",
                get = function()
                    return ns.db.auctionatorAutoScan
                end,
                set = function(value)
                    ns.db.auctionatorAutoScan = value
                end,
            }),
            definition({
                id = "actionscan",
                label = "Scan after auction actions",
                description = "Start an incremental scan after a successful buy, bid, post, or cancellation finishes.",
                kind = "switch",
                get = function()
                    return ns.db.auctionatorScanAfterAction
                end,
                set = function(value)
                    ns.db.auctionatorScanAfterAction = value
                end,
            }),
            definition({
                id = "periodicscan",
                label = "Periodic scan while auction house is open",
                description = "Start an incremental scan when the last completed scan is older than the interval.",
                kind = "switch",
                get = function()
                    return ns.db.auctionatorPeriodicScan
                end,
                set = function(value)
                    ns.db.auctionatorPeriodicScan = value
                end,
            }),
            definition({
                id = "scaninterval",
                aliases = { "scanminutes" },
                label = "Scan interval",
                description = "Minutes between periodic scans while the auction house is open.",
                kind = "number",
                min = 5,
                max = 1440,
                step = 5,
                suffix = " min",
                get = function()
                    return tonumber(ns.db.auctionatorScanInterval) or 60
                end,
                set = function(value)
                    ns.db.auctionatorScanInterval = value
                    if type(api.CheckPeriodicScan) == "function" then
                        api.CheckPeriodicScan()
                    end
                end,
            }),
        },
    }

    local handle = api.RegisterPlugin({
        id = "actionhouse.auctionator",
        name = "Auctionator",
        version = addonVersion(),
        apiVersion = api.APIVersion,
        description = "Auctionator fallback prices, scanning, history, and shopping lists.",
        available = function()
            return provider:Available()
        end,
        onEnabledChanged = function(enabled)
            ns.enabled = enabled and true or false
            if not ns.enabled and type(scan.OnDisabled) == "function" then
                pcall(scan.OnDisabled, scan)
            end
            if type(api.InvalidateMarket) == "function" then
                pcall(api.InvalidateMarket, true)
            end
            if type(api.NotifyExternalDataChanged) == "function" then
                pcall(api.NotifyExternalDataChanged)
            end
        end,
        settings = settings,
    })
    if handle and type(handle.ProvideMarketData) == "function" then
        handle:ProvideMarketData(provider)
    elseif type(api.RegisterMarketData) == "function" then
        api.RegisterMarketData("actionhouse.auctionator", provider)
    end
    if handle and type(handle.ProvideScanner) == "function" then
        handle:ProvideScanner(scan)
    elseif type(api.RegisterScanProvider) == "function" then
        api.RegisterScanProvider("actionhouse.auctionator", scan)
    end
    if handle and type(handle.AddStatusLines) == "function" then
        handle:AddStatusLines(function()
            return provider:StatusLines()
        end)
    end
end

initDatabase()
register()
