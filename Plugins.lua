local ADDON_NAME, ns = ...

local Plugins = {}
ns.Plugins = Plugins

Plugins.API_VERSION = 2
Plugins.MIN_API_VERSION = 1

local entries = {}
local byId = {}
local pluginCommands = {}
local mainTabs = {}
local mainTabById = {}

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

local function normalizeTabColumns(columns)
    if type(columns) ~= "table" or #columns == 0 then
        return nil, "main tab must define at least one column"
    end
    local normalized = {}
    local seen = {}
    for _, column in ipairs(columns) do
        if type(column) ~= "table" then
            return nil, "main tab columns must be tables"
        end
        local key = trim(column.key)
        if key == "" or not key:match("^[%w_%-%.]+$") then
            return nil, "main tab column key is invalid"
        end
        if seen[key] then
            return nil, "main tab has duplicate column key: " .. key
        end
        seen[key] = true
        local label = trim(column.label)
        if label == "" then
            return nil, "main tab column " .. key .. " needs a label"
        end
        local width = tonumber(column.width)
        if not width or width <= 0 then
            return nil, "main tab column " .. key .. " needs a positive width"
        end
        local align = column.align == "RIGHT" and "RIGHT" or (column.align == "CENTER" and "CENTER" or "LEFT")
        normalized[#normalized + 1] = {
            key = key,
            label = label,
            width = width,
            align = align,
        }
    end
    return normalized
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
        mainTabs = {},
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
    function handle:AddMainTab(descriptor)
        return Plugins:AddMainTab(entry.id, descriptor)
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

function Plugins:AddMainTab(pluginId, descriptor)
    local entry = byId[pluginId]
    if not entry or not entry.active then
        return false, "Unknown plugin: " .. tostring(pluginId)
    end
    if type(descriptor) ~= "table" then
        return false, "main tab descriptor must be a table"
    end
    local id = trim(descriptor.id):lower()
    if id == "" or not id:match("^[%w_%-%.]+$") then
        recordError(entry, "main tab", "invalid tab id")
        return false, "main tab id is invalid"
    end
    local coreLabels = ns.State and ns.State.TAB_LABELS or {}
    if coreLabels[id] then
        recordError(entry, "main tab", "reserved tab id " .. id)
        return false, "main tab id is reserved: " .. id
    end
    if mainTabById[id] then
        recordError(entry, "main tab", "duplicate tab id " .. id)
        return false, "main tab id is already registered: " .. id
    end
    local name = trim(descriptor.name)
    if name == "" then
        recordError(entry, "main tab", id .. " needs a name")
        return false, "main tab " .. id .. " needs a name"
    end
    if type(descriptor.getRows) ~= "function" then
        recordError(entry, "main tab", id .. " needs getRows")
        return false, "main tab " .. id .. " needs getRows"
    end
    if descriptor.onKey ~= nil and type(descriptor.onKey) ~= "function" then
        recordError(entry, "main tab", id .. " onKey must be a function")
        return false, "main tab " .. id .. " onKey must be a function"
    end
    if descriptor.getFilter ~= nil and type(descriptor.getFilter) ~= "function" then
        recordError(entry, "main tab", id .. " getFilter must be a function")
        return false, "main tab " .. id .. " getFilter must be a function"
    end
    if descriptor.setFilter ~= nil and type(descriptor.setFilter) ~= "function" then
        recordError(entry, "main tab", id .. " setFilter must be a function")
        return false, "main tab " .. id .. " setFilter must be a function"
    end
    if descriptor.filters ~= nil then
        local filters = descriptor.filters
        if type(filters) ~= "table" or type(filters.fields) ~= "table" or #filters.fields == 0 then
            recordError(entry, "main tab", id .. " filter schema must define fields")
            return false, "main tab " .. id .. " filter schema must define fields"
        end
        if type(filters.get) ~= "function" or type(filters.set) ~= "function" then
            recordError(entry, "main tab", id .. " filter schema needs get and set")
            return false, "main tab " .. id .. " filter schema needs get and set"
        end
        for _, field in ipairs(filters.fields) do
            if
                type(field) ~= "table"
                or trim(field.id) == ""
                or trim(field.label) == ""
                or (field.kind ~= "multi" and field.kind ~= "choice" and field.kind ~= "toggle" and field.kind ~= "number")
            then
                recordError(entry, "main tab", id .. " has an invalid filter field")
                return false, "main tab " .. id .. " has an invalid filter field"
            end
        end
    end
    local columns, columnErr = normalizeTabColumns(descriptor.columns)
    if not columns then
        recordError(entry, "main tab", columnErr)
        return false, columnErr
    end
    local defaultSort = descriptor.defaultSort
    local sortField = "price"
    local sortAsc = true
    if defaultSort ~= nil then
        if type(defaultSort) ~= "table" or trim(defaultSort.field) == "" then
            recordError(entry, "main tab", "invalid defaultSort")
            return false, "main tab defaultSort must define a field"
        end
        sortField = trim(defaultSort.field)
        sortAsc = defaultSort.asc ~= false
    end
    local tab = {
        id = id,
        name = name,
        pluginId = entry.id,
        entry = entry,
        columns = columns,
        getRows = descriptor.getRows,
        onKey = descriptor.onKey,
        getFilter = descriptor.getFilter,
        setFilter = descriptor.setFilter,
        filters = descriptor.filters,
        defaultSort = { field = sortField, asc = sortAsc },
        emptyText = trim(descriptor.emptyText),
        hint = trim(descriptor.hint),
    }
    entry.mainTabs[#entry.mainTabs + 1] = tab
    mainTabs[#mainTabs + 1] = tab
    mainTabById[id] = tab
    if ns.UI and type(ns.UI.RefreshPluginMainTabs) == "function" then
        pcall(ns.UI.RefreshPluginMainTabs, ns.UI)
    end
    return true
end

local function removeMainTabs(pluginId)
    local kept = {}
    for _, tab in ipairs(mainTabs) do
        if tab.pluginId == pluginId then
            mainTabById[tab.id] = nil
        else
            kept[#kept + 1] = tab
        end
    end
    mainTabs = kept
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

function Plugins:MainTabs()
    local result = {}
    for _, tab in ipairs(mainTabs) do
        if tab.entry.active and self:IsEnabled(tab.entry) and self:IsAvailable(tab.entry) then
            result[#result + 1] = tab
        end
    end
    return result
end

function Plugins:MainTab(id)
    id = trim(id):lower()
    local tab = mainTabById[id]
    if not tab then
        return nil
    end
    if not tab.entry.active or not self:IsEnabled(tab.entry) or not self:IsAvailable(tab.entry) then
        return nil
    end
    return tab
end

function Plugins:MakeMainTabContext(tab)
    local function ui()
        return ns.UI
    end
    return {
        apiVersion = Plugins.API_VERSION,
        pluginId = tab.pluginId,
        tabId = tab.id,
        getBuyRows = function()
            local current = ui()
            if current and type(current.GetBuyRowsSnapshot) == "function" then
                return current:GetBuyRowsSnapshot()
            end
            return {}
        end,
        getDealUniverse = function()
            local current = ui()
            if current and type(current.GetDealUniverseSnapshot) == "function" then
                return current:GetDealUniverseSnapshot()
            end
            return {}
        end,
        getDealUniverseView = function()
            local current = ui()
            if current and type(current.GetDealUniverseView) == "function" then
                return current:GetDealUniverseView()
            end
            return {}
        end,
        getDataRevisions = function()
            local current = ui()
            if current and type(current.SnapshotRevisions) == "function" then
                local ok, revisions = pcall(current.SnapshotRevisions, current)
                if ok and type(revisions) == "table" then
                    return revisions
                end
            end
            return {
                history = 0,
                market = 0,
                marketProvider = "none",
                buyRows = 0,
                itemMeta = 0,
                nowBucket = 0,
            }
        end,
        getTab = function()
            local current = ui()
            return current and current.state and current.state.tab or nil
        end,
        getMode = function()
            local current = ui()
            return current and current.state and current.state.mode or nil
        end,
        setMessage = function(text, isError)
            local current = ui()
            if current and type(current.PluginMessage) == "function" then
                current:PluginMessage(text, isError)
            elseif type(ns.Notify) == "function" then
                ns:Notify(text, isError)
            end
        end,
        openPrompt = function(options, onSubmit)
            local current = ui()
            if not current or not current.prompt or type(options) ~= "table" then
                return false
            end
            local text = options.text
            if text == nil then
                text = options.initialText
            end
            current.prompt:Open(
                options.prefix or ":",
                tostring(text or ""),
                options.historyKey,
                onSubmit,
                options.completion,
                options.selectAll,
                options.suggest,
                options.onChange,
                options.onClosed
            )
            return true
        end,
        refreshTab = function()
            local current = ui()
            if not current then
                return
            end
            if type(current.RefreshPluginMainTabData) == "function" then
                current:RefreshPluginMainTabData()
            end
            if type(current.Refresh) == "function" then
                current:Refresh()
            end
        end,
        formatMoney = function(copper)
            if ns.Money and type(ns.Money.FormatShort) == "function" then
                return ns.Money.FormatShort(tonumber(copper) or 0)
            end
            return tostring(copper or 0)
        end,
        notify = function(text, isError)
            if type(ns.Notify) == "function" then
                return ns:Notify(text, isError)
            end
        end,
        getAuctionHouseState = function()
            local current = ui()
            local state = current and current.state
            return {
                open = ns.Compat and type(ns.Compat.IsAuctionHouseOpen) == "function"
                        and ns.Compat:IsAuctionHouseOpen()
                    or false,
                shown = current and type(current.IsShown) == "function" and current:IsShown() or false,
                demo = state and state.demo == true or false,
                live = state and state.live == true or false,
                scanLocked = current and type(current.IsScanLocked) == "function" and current:IsScanLocked() or false,
            }
        end,
        isPluginEnabled = function(pluginId)
            return self:IsEnabled(pluginId)
        end,
    }
end

function Plugins:MainTabKey(id, token, isRepeat)
    local tab = mainTabById[trim(id):lower()]
    if
        not tab
        or not tab.onKey
        or not tab.entry.active
        or not self:IsEnabled(tab.entry)
        or not self:IsAvailable(tab.entry)
    then
        return false
    end
    local ok, handled = pcall(tab.onKey, token, isRepeat, self:MakeMainTabContext(tab))
    if not ok then
        recordError(tab.entry, "main tab key " .. tab.id, handled)
        return false
    end
    return handled == true
end

function Plugins:MainTabRows(id)
    local tab = mainTabById[trim(id):lower()]
    if not tab or not tab.entry.active or not self:IsEnabled(tab.entry) or not self:IsAvailable(tab.entry) then
        return {}
    end
    local ok, rows = pcall(tab.getRows, self:MakeMainTabContext(tab))
    if not ok then
        recordError(tab.entry, "main tab " .. tab.id, rows)
        return {}, tostring(rows)
    end
    if type(rows) ~= "table" then
        recordError(tab.entry, "main tab " .. tab.id, "getRows did not return a table")
        return {}, "getRows did not return a table"
    end
    return rows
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
    entry.mainTabs = {}
    removeMainTabs(id)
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
