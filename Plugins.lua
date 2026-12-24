local ADDON_NAME, ns = ...

local Plugins = {}
ns.Plugins = Plugins

Plugins.API_VERSION = 2
Plugins.MIN_API_VERSION = 1

local entries = {}
local byId = {}
local pluginCommands = {}

local function trim(value)
    if type(value) ~= "string" then
        return ""
    end
    return value:match("^%s*(.-)%s*$") or ""
end

local function recordError(entry, where, err)
    if entry then
        entry.lastError = tostring(where or "plugin") .. ": " .. tostring(err)
    end
end

local function shallowCopy(value)
    if type(value) ~= "table" then
        return value
    end
    local copy = {}
    for key, item in pairs(value) do
        copy[key] = item
    end
    return copy
end

local function normalizeChoices(item, id)
    if type(item.choices) ~= "table" or #item.choices == 0 then
        return nil, "setting " .. id .. " must define choices"
    end
    local choices = {}
    local seen = {}
    for _, choice in ipairs(item.choices) do
        if type(choice) ~= "table" or type(choice.value) ~= "string" or choice.value == "" then
            return nil, "setting " .. id .. " has an invalid choice value"
        end
        local choiceLabel = trim(choice.label)
        if choiceLabel == "" then
            return nil, "setting " .. id .. " has a choice without a label"
        end
        if seen[choice.value] then
            return nil, "setting " .. id .. " has duplicate choice " .. choice.value
        end
        seen[choice.value] = true
        choices[#choices + 1] = { value = choice.value, label = choiceLabel }
    end
    return choices
end

local function normalizeSettings(descriptor, name)
    local schema = descriptor.settings
    if schema == nil then
        return nil
    end
    if type(schema) ~= "table" then
        return nil, "plugin settings must be a table"
    end
    local items = schema.items
    if type(items) ~= "table" or #items == 0 then
        return nil, "plugin settings must contain at least one item"
    end
    local title = trim(schema.title)
    if title == "" then
        title = name
    end
    local definitions = {}
    local seen = {}
    local errors = {}
    for _, item in ipairs(items) do
        if type(item) ~= "table" then
            return nil, "plugin settings items must be tables"
        end
        local id = trim(item.id)
        if id == "" or not id:match("^[%w_%-%.]+$") then
            return nil, "plugin setting id is invalid"
        end
        if seen[id] then
            return nil, "plugin setting id is duplicated: " .. id
        end
        seen[id] = true
        local label = trim(item.label)
        if label == "" then
            return nil, "plugin setting " .. id .. " needs a label"
        end
        if type(item.get) ~= "function" or type(item.set) ~= "function" then
            return nil, "plugin setting " .. id .. " needs get and set functions"
        end
        local kind = item.kind
        if kind ~= "switch" and kind ~= "choice" and kind ~= "number" then
            return nil, "plugin setting " .. id .. " has an unsupported kind"
        end
        local definition = {
            id = id,
            key = id,
            label = label,
            description = trim(item.description),
            group = trim(item.group),
            kind = kind,
            aliases = {},
            get = function()
                local ok, value = pcall(item.get)
                if not ok then
                    errors[id] = tostring(value)
                    return nil
                end
                errors[id] = nil
                return value
            end,
            set = function(value)
                local ok, result, err = pcall(item.set, value)
                if not ok then
                    return false, "Plugin setting failed: " .. tostring(result)
                end
                if result == false then
                    return false, "Plugin rejected " .. label .. ": " .. tostring(err or "value not accepted")
                end
                return true
            end,
        }
        if definition.group == "" then
            definition.group = title
        end
        if kind == "choice" then
            local choices, err = normalizeChoices(item, id)
            if not choices then
                return nil, err
            end
            definition.choices = choices
        elseif kind == "number" then
            local minimum, maximum = tonumber(item.min), tonumber(item.max)
            if
                not minimum
                or not maximum
                or minimum ~= math.floor(minimum)
                or maximum ~= math.floor(maximum)
                or minimum > maximum
            then
                return nil, "plugin setting " .. id .. " needs a valid integer numeric range"
            end
            local step = item.step == nil and 1 or tonumber(item.step)
            if not step or step <= 0 or step ~= math.floor(step) then
                return nil, "plugin setting " .. id .. " needs a positive integer step"
            end
            definition.min = minimum
            definition.max = maximum
            definition.step = step
            definition.suffix = type(item.suffix) == "string" and item.suffix or ""
        end
        if item.unavailable ~= nil then
            if type(item.unavailable) ~= "function" then
                return nil, "plugin setting " .. id .. " unavailable must be a function"
            end
            definition.unavailable = item.unavailable
        end
        if item.aliases ~= nil then
            if type(item.aliases) ~= "table" then
                return nil, "plugin setting " .. id .. " aliases must be a table"
            end
            for _, alias in ipairs(item.aliases) do
                alias = trim(alias)
                if alias == "" or not alias:match("^[%w_%-%.]+$") then
                    return nil, "plugin setting " .. id .. " has an invalid alias"
                end
                definition.aliases[#definition.aliases + 1] = alias
            end
        end
        definitions[#definitions + 1] = definition
    end
    return {
        title = title,
        provider = ns.Settings.NewCollection(definitions, {
            kind = "plugin",
            pluginId = trim(descriptor.id),
            errors = errors,
        }),
    }
end

local function validate(descriptor)
    if type(descriptor) ~= "table" then
        return nil, "plugin descriptor must be a table"
    end
    local id = trim(descriptor.id)
    if id == "" or not id:match("^[%w_%-%.]+$") then
        return nil, "plugin id must contain letters, numbers, dots, dashes, or underscores"
    end
    if id == "settings" then
        return nil, "plugin id is reserved: settings"
    end
    if byId[id] then
        return nil, "plugin id is already registered: " .. id
    end
    if
        type(descriptor.apiVersion) ~= "number"
        or descriptor.apiVersion ~= math.floor(descriptor.apiVersion)
        or descriptor.apiVersion < Plugins.MIN_API_VERSION
        or descriptor.apiVersion > Plugins.API_VERSION
    then
        return nil, "plugin requires an unsupported ActionHouse API version"
    end
    local name = trim(descriptor.name)
    if name == "" then
        return nil, "plugin name is required"
    end
    if descriptor.create ~= nil and type(descriptor.create) ~= "function" then
        return nil, "plugin create must be a function"
    end
    if descriptor.available ~= nil and type(descriptor.available) ~= "function" then
        return nil, "plugin available must be a function"
    end
    if descriptor.onEnabledChanged ~= nil and type(descriptor.onEnabledChanged) ~= "function" then
        return nil, "plugin onEnabledChanged must be a function"
    end
    local settings, settingsErr = normalizeSettings(descriptor, name)
    if settingsErr then
        return nil, settingsErr
    end
    if type(descriptor.create) ~= "function" and not settings and descriptor.apiVersion < 2 then
        return nil, "plugin must provide a page factory, settings, or both"
    end
    return {
        id = id,
        name = name,
        version = tostring(descriptor.version or ""),
        description = trim(descriptor.description),
        apiVersion = descriptor.apiVersion,
        create = descriptor.create,
        available = descriptor.available,
        onEnabledChanged = descriptor.onEnabledChanged,
        settings = settings,
        commands = {},
        commandLookup = {},
        events = {},
        statusCallbacks = {},
        providesMarketData = false,
        providesScanner = false,
        lastError = nil,
        descriptor = descriptor,
    }
end

local function makeHandle(entry)
    local handle = {
        id = entry.id,
        apiVersion = entry.apiVersion,
        Unregister = function()
            return Plugins:Unregister(entry.id)
        end,
    }
    function handle:AddCommand(descriptor)
        return Plugins:AddCommand(entry.id, descriptor)
    end
    function handle:On(eventName, callback)
        return Plugins:On(entry.id, eventName, callback)
    end
    function handle:Off(eventName, callback)
        return Plugins:Off(entry.id, eventName, callback)
    end
    function handle:ProvideMarketData(provider)
        return Plugins:ProvideMarketProvider(entry.id, provider)
    end
    function handle:ProvideScanner(provider)
        return Plugins:ProvideScanProvider(entry.id, provider)
    end
    function handle:AddStatusLines(callback)
        return Plugins:AddStatusLines(entry.id, callback)
    end
    return handle
end

function Plugins:Register(descriptor)
    local entry, err = validate(descriptor)
    if not entry then
        return nil, err
    end
    entries[#entries + 1] = entry
    byId[entry.id] = entry
    entry.active = true
    if ns.UI and ns.UI.RefreshPluginPanels then
        ns.UI:RefreshPluginPanels()
    end
    return makeHandle(entry)
end

function Plugins:AddCommand(pluginId, descriptor)
    local entry = byId[pluginId]
    if not entry or not entry.active then
        return false, "Unknown plugin: " .. tostring(pluginId)
    end
    if type(descriptor) ~= "table" then
        return false, "plugin command descriptor must be a table"
    end
    local name = trim(descriptor.name):lower()
    if name == "" or not name:match("^[%w_%-%.]+$") then
        recordError(entry, "command", "invalid command name")
        return false, "plugin command name is invalid"
    end
    if type(descriptor.run) ~= "function" then
        recordError(entry, "command", name .. " needs run")
        return false, "plugin command " .. name .. " needs a run function"
    end
    if descriptor.complete ~= nil and type(descriptor.complete) ~= "function" then
        recordError(entry, "command", name .. " complete must be a function")
        return false, "plugin command " .. name .. " complete must be a function"
    end
    local names = { name }
    local aliases = {}
    if descriptor.aliases ~= nil then
        if type(descriptor.aliases) ~= "table" then
            return false, "plugin command " .. name .. " aliases must be a table"
        end
        for _, rawAlias in ipairs(descriptor.aliases) do
            local alias = trim(rawAlias):lower()
            if alias == "" or not alias:match("^[%w_%-%.]+$") then
                return false, "plugin command " .. name .. " has an invalid alias"
            end
            aliases[#aliases + 1] = alias
            names[#names + 1] = alias
        end
    end
    local seen = {}
    for _, candidate in ipairs(names) do
        if seen[candidate] then
            return false, "plugin command " .. name .. " has a duplicate alias: " .. candidate
        end
        seen[candidate] = true
        if pluginCommands[candidate] then
            return false, "plugin command name is already registered: " .. candidate
        end
        if ns.Commands and type(ns.Commands.IsCoreCommand) == "function" and ns.Commands:IsCoreCommand(candidate) then
            return false, "plugin command conflicts with a core command: " .. candidate
        end
    end
    local command = {
        name = name,
        aliases = aliases,
        usage = trim(descriptor.usage) ~= "" and trim(descriptor.usage) or name,
        desc = trim(descriptor.desc),
        complete = descriptor.complete,
        run = descriptor.run,
        allowDuringScan = descriptor.allowDuringScan == true,
        pluginId = entry.id,
    }
    entry.commands[#entry.commands + 1] = command
    for _, candidate in ipairs(names) do
        entry.commandLookup[candidate] = command
        pluginCommands[candidate] = command
    end
    return true
end

function Plugins:FindCommand(word)
    word = tostring(word or ""):lower()
    local command = pluginCommands[word]
    if not command then
        return nil
    end
    local entry = byId[command.pluginId]
    if not entry or not entry.active then
        return nil
    end
    return command, entry
end

function Plugins:CommandNames()
    local result = {}
    local seen = {}
    for _, entry in ipairs(entries) do
        if entry.active and self:IsEnabled(entry) then
            for _, command in ipairs(entry.commands) do
                if not seen[command.name] then
                    seen[command.name] = true
                    result[#result + 1] = command.name
                end
            end
        end
    end
    return result
end

function Plugins:On(pluginId, eventName, callback)
    local entry = byId[pluginId]
    if not entry or not entry.active then
        return nil, "Unknown plugin: " .. tostring(pluginId)
    end
    eventName = trim(eventName)
    if eventName == "" or not eventName:match("^[%w_%-%.]+$") then
        return nil, "invalid plugin event name"
    end
    if type(callback) ~= "function" then
        return nil, "plugin event callback must be a function"
    end
    local list = entry.events[eventName]
    if not list then
        list = {}
        entry.events[eventName] = list
    end
    list[#list + 1] = { callback = callback }
    local subscribed = true
    return function()
        if not subscribed then
            return false
        end
        subscribed = false
        return Plugins:Off(pluginId, eventName, callback)
    end
end

function Plugins:Off(pluginId, eventName, callback)
    local entry = byId[pluginId]
    if not entry then
        return false
    end
    eventName = trim(eventName)
    local list = entry.events[eventName]
    if not list then
        return false
    end
    if callback == nil then
        entry.events[eventName] = nil
        return true
    end
    for index, item in ipairs(list) do
        if item.callback == callback then
            table.remove(list, index)
            if #list == 0 then
                entry.events[eventName] = nil
            end
            return true
        end
    end
    return false
end

function Plugins:Emit(eventName, payload)
    eventName = trim(eventName)
    if eventName == "" then
        return 0
    end
    local delivered = 0
    for _, entry in ipairs(entries) do
        if entry.active and self:IsEnabled(entry) then
            local list = entry.events[eventName]
            if list and #list > 0 then
                local snapshot = {}
                for index, item in ipairs(list) do
                    snapshot[index] = item
                end
                for _, item in ipairs(snapshot) do
                    local ok, err = pcall(item.callback, shallowCopy(payload))
                    if ok then
                        delivered = delivered + 1
                    else
                        recordError(entry, "event " .. eventName, err)
                    end
                end
            end
        end
    end
    return delivered
end

function Plugins:AddStatusLines(pluginId, callback)
    local entry = byId[pluginId]
    if not entry or not entry.active then
        return false, "Unknown plugin: " .. tostring(pluginId)
    end
    if type(callback) ~= "function" then
        return false, "plugin status callback must be a function"
    end
    entry.statusCallbacks[#entry.statusCallbacks + 1] = callback
    return true
end

function Plugins:StatusLines()
    local result = {}
    for _, entry in ipairs(entries) do
        if entry.active and self:IsEnabled(entry) then
            for _, callback in ipairs(entry.statusCallbacks) do
                local ok, value = pcall(callback)
                if not ok then
                    recordError(entry, "status", value)
                    result[#result + 1] = entry.name .. ": status failed: " .. tostring(value)
                elseif type(value) == "string" and value ~= "" then
                    result[#result + 1] = entry.name .. ": " .. value
                elseif type(value) == "table" then
                    for _, line in ipairs(value) do
                        result[#result + 1] = entry.name .. ": " .. tostring(line)
                    end
                end
            end
        end
    end
    return result
end

function Plugins:ProvideMarketProvider(pluginId, provider)
    local entry = byId[pluginId]
    if not entry or not entry.active then
        return false, "Unknown plugin: " .. tostring(pluginId)
    end
    if type(provider) ~= "table" then
        return false, "market data provider must be a table"
    end
    if ns.Market and type(ns.Market.RegisterProvider) == "function" then
        local ok, err = ns.Market:RegisterProvider(pluginId, provider)
        if not ok then
            recordError(entry, "market data", err)
        else
            entry.providesMarketData = true
        end
        return ok, err
    end
    return false, "market data provider registry is unavailable"
end

function Plugins:ProvideScanProvider(pluginId, provider)
    local entry = byId[pluginId]
    if not entry or not entry.active then
        return false, "Unknown plugin: " .. tostring(pluginId)
    end
    if type(provider) ~= "table" then
        return false, "scan provider must be a table"
    end
    if ns.Scan and type(ns.Scan.RegisterProvider) == "function" then
        local ok, err = ns.Scan:RegisterProvider(pluginId, provider)
        if not ok then
            recordError(entry, "scan", err)
        else
            entry.providesScanner = true
        end
        return ok, err
    end
    return false, "scan provider registry is unavailable"
end

function Plugins:Unregister(id)
    local entry = byId[id]
    if not entry then
        return false
    end
    byId[id] = nil
    for index, candidate in ipairs(entries) do
        if candidate == entry then
            table.remove(entries, index)
            break
        end
    end
    for candidate, command in pairs(entry.commandLookup or {}) do
        if pluginCommands[candidate] == command then
            pluginCommands[candidate] = nil
        end
    end
    entry.commandLookup = {}
    entry.commands = {}
    entry.events = {}
    entry.statusCallbacks = {}
    entry.providesMarketData = false
    entry.providesScanner = false
    entry.active = false
    if ns.Market and type(ns.Market.UnregisterProvider) == "function" then
        pcall(ns.Market.UnregisterProvider, ns.Market, id)
    end
    if ns.Scan and type(ns.Scan.UnregisterProvider) == "function" then
        pcall(ns.Scan.UnregisterProvider, ns.Scan, id)
    end
    if ns.UI and ns.UI.RemovePluginPanels then
        ns.UI:RemovePluginPanels(id)
    end
    self:Emit("plugin_unregistered", { pluginId = id })
    return true
end

function Plugins:Get(id)
    return byId[id]
end

function Plugins:List()
    local result = {}
    for _, entry in ipairs(entries) do
        result[#result + 1] = entry
    end
    return result
end

function Plugins:IsAvailable(entry)
    if not entry or not entry.active then
        return false
    end
    if type(entry.available) ~= "function" then
        return true
    end
    local ok, available = pcall(entry.available)
    if not ok then
        recordError(entry, "availability", available)
        if ns.UI and ns.UI.SetMessage then
            ns.UI:SetMessage("Plugin " .. entry.name .. " could not check availability.", true)
        end
        return false
    end
    return available == true
end

function Plugins:NameForId(id)
    local entry = byId[id]
    return entry and entry.name or nil
end

function Plugins:IsEnabled(entryOrId)
    local entry = type(entryOrId) == "table" and entryOrId or byId[entryOrId]
    if not entry or not entry.active then
        return false
    end
    local disabled = ns.db and ns.db.disabledPlugins
    return not (type(disabled) == "table" and disabled[entry.id] == true)
end

function Plugins:SetEnabled(id, enabled)
    local entry = byId[id]
    if not entry then
        return false, "Unknown plugin: " .. tostring(id)
    end
    enabled = not not enabled
    local currentlyEnabled = self:IsEnabled(entry)
    if currentlyEnabled == enabled then
        return true, entry.name .. (enabled and " is already enabled." or " is already disabled.")
    end
    if ns.db then
        if type(ns.db.disabledPlugins) ~= "table" then
            ns.db.disabledPlugins = {}
        end
        if enabled then
            ns.db.disabledPlugins[entry.id] = nil
        else
            ns.db.disabledPlugins[entry.id] = true
        end
    end
    if ns.UI and ns.UI.RefreshPluginPanels then
        ns.UI:RefreshPluginPanels()
    end
    local callbackError
    if type(entry.onEnabledChanged) == "function" then
        local ok, err = pcall(entry.onEnabledChanged, enabled)
        if not ok then
            callbackError = tostring(err)
            recordError(entry, "onEnabledChanged", err)
        end
    end
    self:Emit("plugin_enabled_changed", { pluginId = entry.id, enabled = enabled })
    local message = entry.name .. (enabled and " enabled." or " disabled.")
    if callbackError then
        return true, message .. " Callback failed: " .. callbackError, true
    end
    return true, message
end

function Plugins:ManageableList()
    local result = {}
    for _, entry in ipairs(entries) do
        if not self:IsEnabled(entry) or self:IsAvailable(entry) then
            result[#result + 1] = entry
        end
    end
    return result
end

function Plugins:HasPage(entry)
    return entry ~= nil and type(entry.create) == "function"
end

function Plugins:HasSettings(entry)
    return entry ~= nil and entry.settings ~= nil and entry.settings.provider ~= nil
end

function Plugins:SettingsFor(entry)
    if not self:HasSettings(entry) then
        return nil
    end
    return entry.settings.provider
end

function Plugins:SettingsTitle(entry)
    if not self:HasSettings(entry) then
        return nil
    end
    return entry.settings.title
end

function Plugins:FindSetting(key)
    key = tostring(key or ""):lower()
    for _, entry in ipairs(entries) do
        if self:IsEnabled(entry) then
            local provider = self:SettingsFor(entry)
            if provider and type(provider.DefinitionForKey) == "function" then
                local definition = provider:DefinitionForKey(key)
                if definition then
                    return entry, provider, definition
                end
            end
        end
    end
    return nil
end

function Plugins:SettingCompletions()
    local result = {}
    local seen = {}
    local function add(key)
        key = tostring(key or ""):lower()
        if key ~= "" and not seen[key] then
            seen[key] = true
            result[#result + 1] = key .. "="
        end
    end
    for _, entry in ipairs(entries) do
        if self:IsEnabled(entry) then
            local provider = self:SettingsFor(entry)
            if provider then
                for _, definition in ipairs(provider:Definitions()) do
                    add(definition.key or definition.id)
                    for _, alias in ipairs(definition.aliases or {}) do
                        add(alias)
                    end
                end
            end
        end
    end
    return result
end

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

function API.OpenPluginPage(first, second)
    local id = constStringArg(first, second)
    if type(id) ~= "string" then
        return false, "plugin id is required"
    end
    local entry = Plugins:Get(id)
    if not entry then
        return false, "Unknown plugin: " .. id
    end
    if not Plugins:IsEnabled(entry) then
        return false, entry.name .. " is disabled. Enable it in Settings > Plugins."
    end
    if not Plugins:HasPage(entry) then
        return false, entry.name .. " has no plugin page. Its settings are in Settings."
    end
    if not Plugins:IsAvailable(entry) then
        return false, entry.name .. " is unavailable."
    end
    if ns.UI and type(ns.UI.OpenPlugins) == "function" then
        ns.UI:OpenPlugins(entry.id)
        return true
    end
    return false, "plugin pages are unavailable"
end

function API.RefreshUI()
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
