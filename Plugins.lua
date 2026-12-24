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
    if type(descriptor.create) ~= "function" then
        return nil, "plugin create factory is required"
    end
    if descriptor.available ~= nil and type(descriptor.available) ~= "function" then
        return nil, "plugin available must be a function"
    end
    return {
        id = id,
        name = name,
        version = tostring(descriptor.version or ""),
        description = trim(descriptor.description),
        create = descriptor.create,
        available = descriptor.available,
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
    if ns.UI and ns.UI.RefreshToolsTabs then
        ns.UI:RefreshToolsTabs()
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
    if ns.UI and ns.UI.RemoveToolsPlugin then
        ns.UI:RemoveToolsPlugin(id)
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
        }
    end
    return result
end

function API.UnregisterPlugin(first, second)
    local id = type(first) == "string" and first or second
    if type(id) ~= "string" then
        return false
    end
    return Plugins:Unregister(id)
end

_G.ActionHouseAPI = API
