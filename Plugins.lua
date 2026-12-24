local ADDON_NAME, ns = ...

local Plugins = {}
ns.Plugins = Plugins

Plugins.API_VERSION = 1

local entries = {}
local byId = {}

local function trim(value)
    if type(value) ~= "string" then
        return ""
    end
    return value:match("^%s*(.-)%s*$") or ""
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
    if type(descriptor.apiVersion) ~= "number" or descriptor.apiVersion ~= Plugins.API_VERSION then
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
    if type(descriptor.create) ~= "function" and not settings then
        return nil, "plugin must provide a page factory, settings, or both"
    end
    return {
        id = id,
        name = name,
        version = tostring(descriptor.version or ""),
        description = trim(descriptor.description),
        create = descriptor.create,
        available = descriptor.available,
        onEnabledChanged = descriptor.onEnabledChanged,
        settings = settings,
        descriptor = descriptor,
    }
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
    return {
        id = entry.id,
        Unregister = function()
            return Plugins:Unregister(entry.id)
        end,
    }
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
    entry.active = false
    if ns.UI and ns.UI.RemovePluginPanels then
        ns.UI:RemovePluginPanels(id)
    end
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
        end
    end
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

local API = {}
API.APIVersion = Plugins.API_VERSION

local function unpackDescriptor(first, second)
    if type(first) == "table" and first.id ~= nil then
        return first
    end
    return second
end

function API.RegisterPlugin(first, second)
    return Plugins:Register(unpackDescriptor(first, second))
end

function API.GetPlugins()
    local result = {}
    for _, entry in ipairs(Plugins:List()) do
        result[#result + 1] = {
            id = entry.id,
            name = entry.name,
            version = entry.version,
            description = entry.description,
            enabled = Plugins:IsEnabled(entry),
            hasPage = Plugins:HasPage(entry),
            hasSettings = Plugins:HasSettings(entry),
        }
    end
    return result
end

function API.IsPluginEnabled(first, second)
    local id = type(first) == "string" and first or second
    if type(id) ~= "string" then
        return false
    end
    return Plugins:IsEnabled(id)
end

function API.UnregisterPlugin(first, second)
    local id = type(first) == "string" and first or second
    if type(id) ~= "string" then
        return false
    end
    return Plugins:Unregister(id)
end

_G.ActionHouseAPI = API
