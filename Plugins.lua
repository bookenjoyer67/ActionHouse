local ADDON_NAME, ns = ...
local Plugins = ns.Plugins or {}
ns.Plugins = Plugins

local internal = Plugins.internal or {}
Plugins.internal = internal

local trim = internal.trim
local mainTabById = internal.mainTabById

local API = {}
API.APIVersion = Plugins.API_VERSION

local function unpackDescriptor(first, second)
    if type(first) == "table" and first.id ~= nil then
        return first
    end
    return second
end

local function constStringArg(first, second)
    return type(first) == "string" and first or second
end

local function pluginInfo(entry)
    local commandNames = {}
    for _, command in ipairs(entry.commands or {}) do
        commandNames[#commandNames + 1] = command.name
    end
    local capabilities = {}
    if Plugins:HasPage(entry) then
        capabilities[#capabilities + 1] = "page"
    end
    if Plugins:HasSettings(entry) then
        capabilities[#capabilities + 1] = "settings"
    end
    if #(entry.mainTabs or {}) > 0 then
        capabilities[#capabilities + 1] = "mainTabs"
    end
    if #commandNames > 0 then
        capabilities[#capabilities + 1] = "commands"
    end
    local hasEvents = false
    for _ in pairs(entry.events or {}) do
        hasEvents = true
        break
    end
    if hasEvents then
        capabilities[#capabilities + 1] = "events"
    end
    if #(entry.statusCallbacks or {}) > 0 then
        capabilities[#capabilities + 1] = "status"
    end
    if entry.providesMarketData then
        capabilities[#capabilities + 1] = "marketData"
    end
    if entry.providesScanner then
        capabilities[#capabilities + 1] = "scanner"
    end
    return {
        id = entry.id,
        name = entry.name,
        version = entry.version,
        description = entry.description,
        apiVersion = entry.apiVersion,
        enabled = Plugins:IsEnabled(entry),
        available = Plugins:IsAvailable(entry),
        hasPage = Plugins:HasPage(entry),
        hasSettings = Plugins:HasSettings(entry),
        mainTabs = #(entry.mainTabs or {}),
        commands = commandNames,
        capabilities = capabilities,
        lastError = entry.lastError,
    }
end

function API.RegisterPlugin(first, second)
    return Plugins:Register(unpackDescriptor(first, second))
end

function API.GetPlugins()
    local result = {}
    for _, entry in ipairs(Plugins:List()) do
        result[#result + 1] = pluginInfo(entry)
    end
    return result
end

function API.GetPlugin(first, second)
    local id = constStringArg(first, second)
    local entry = type(id) == "string" and Plugins:Get(id) or nil
    return entry and pluginInfo(entry) or nil
end

function API.IsPluginEnabled(first, second)
    local id = constStringArg(first, second)
    if type(id) ~= "string" then
        return false
    end
    return Plugins:IsEnabled(id)
end

function API.IsPluginAvailable(first, second)
    local id = constStringArg(first, second)
    local entry = type(id) == "string" and Plugins:Get(id) or nil
    return entry ~= nil and Plugins:IsAvailable(entry)
end

function API.GetStatusLines()
    return Plugins:StatusLines()
end

function API.UnregisterPlugin(first, second)
    local id = constStringArg(first, second)
    if type(id) ~= "string" then
        return false
    end
    return Plugins:Unregister(id)
end

local function providerArgs(first, second)
    if type(first) == "table" and type(first.pluginId) == "string" then
        return first.pluginId, first.provider
    end
    return first, second
end

function API.RegisterMarketData(first, second)
    local id, provider = providerArgs(first, second)
    if type(id) ~= "string" or type(provider) ~= "table" then
        return false
    end
    if ns.Market and type(ns.Market.RegisterProvider) == "function" then
        return ns.Market:RegisterProvider(id, provider)
    end
    return false
end

function API.RegisterScanProvider(first, second)
    local id, provider = providerArgs(first, second)
    if type(id) ~= "string" or type(provider) ~= "table" then
        return false
    end
    if ns.Scan and type(ns.Scan.RegisterProvider) == "function" then
        return ns.Scan:RegisterProvider(id, provider)
    end
    return false
end

function API.Notify(text, isError)
    if type(ns.Notify) == "function" then
        return ns:Notify(text, isError)
    end
end

function API.Now()
    if ns.Compat and type(ns.Compat.Now) == "function" then
        return ns.Compat.Now()
    end
    return 0
end

function API.IsAuctionHouseOpen()
    return ns.Compat and type(ns.Compat.IsAuctionHouseOpen) == "function" and ns.Compat:IsAuctionHouseOpen() or false
end

function API.IsScanBusy()
    local UI = ns.UI
    if UI and UI.state and UI.state.demo then
        return true, "demo"
    end
    if UI and type(UI.IsPromptOpen) == "function" and UI:IsPromptOpen() then
        return true, "prompt"
    end
    if UI and UI.confirm and UI.confirm:IsShown() then
        return true, "confirm"
    end
    if ns.Actions and (ns.Actions.job or ns.Actions.observe or ns.Actions.activeBuy) then
        return true, "actions"
    end
    if ns.Sell and (ns.Sell.form or ns.Sell.prefetch or ns.Sell.posting) then
        return true, "sell"
    end
    if
        ns.Auction
        and (
            (ns.Auction.IsItemBuyoutActive and ns.Auction:IsItemBuyoutActive())
            or (ns.Auction.IsCommodityPurchaseActive and ns.Auction:IsCommodityPurchaseActive())
        )
    then
        return true, "auction"
    end
    if ns.Manage and ns.Manage.IsCancelJobActive and ns.Manage:IsCancelJobActive() then
        return true, "cancel"
    end
    return false, nil
end

function API.RecordScanHistory()
    if ns.History and type(ns.History.RecordScan) == "function" then
        local ok, count = pcall(ns.History.RecordScan, ns.History)
        if ok then
            return count or 0
        end
    end
    return 0
end

function API.IsMarketQueryPending()
    return ns.Manage and type(ns.Manage.IsMarketQueryPending) == "function" and ns.Manage:IsMarketQueryPending() or false
end

function API.ScheduleMarketCheck(delay)
    if ns.Manage and type(ns.Manage.ScheduleMarketCheck) == "function" then
        pcall(ns.Manage.ScheduleMarketCheck, ns.Manage, delay)
    end
end

function API.ResumeSellPriceAfterMarket()
    if ns.Sell and type(ns.Sell.ResumePriceAfterMarket) == "function" then
        pcall(ns.Sell.ResumePriceAfterMarket, ns.Sell)
    end
end

function API.NotifyExternalDataChanged()
    if ns.Market and type(ns.Market.OnDatabaseUpdate) == "function" then
        ns.Market:OnDatabaseUpdate()
    end
end

function API.InvalidateMarket(refresh)
    if ns.Market and type(ns.Market.Invalidate) == "function" then
        ns.Market:Invalidate(refresh == true)
    end
end

function API.OpenMainTab(first, second)
    local id = constStringArg(first, second)
    if type(id) ~= "string" then
        return false, "tab id is required"
    end
    id = trim(id):lower()
    local tab = mainTabById[id]
    if not tab then
        return false, "Unknown main tab: " .. id
    end
    local entry = tab.entry
    if not entry.active or not Plugins:IsEnabled(entry) then
        return false, entry.name .. " is disabled. Enable it in Settings > Plugins."
    end
    if not Plugins:IsAvailable(entry) then
        return false, entry.name .. " is unavailable."
    end
    if not ns.UI or type(ns.UI.SetTab) ~= "function" or not ns.UI:TabAvailable(id) then
        return false, "Main tab is unavailable."
    end
    ns.UI:SetTab(id)
    return true
end

function API.RefreshUI()
    if ns.UI and type(ns.UI.RefreshPluginMainTabData) == "function" then
        pcall(ns.UI.RefreshPluginMainTabData, ns.UI)
    end
    if ns.UI and type(ns.UI.Refresh) == "function" then
        pcall(ns.UI.Refresh, ns.UI)
    end
end

function API.CheckPeriodicScan()
    if ns.Scan and type(ns.Scan.CheckPeriodic) == "function" then
        ns.Scan:CheckPeriodic()
    end
end

_G.ActionHouseAPI = API
