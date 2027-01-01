local ADDON_NAME, ns = ...

local CheapUpgrades = ns.CheapUpgrades
local Upgrades = CheapUpgrades.Upgrades
local Page = CheapUpgrades.Page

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

local function registerPlugin()
    local api = rawget(_G, "ActionHouseAPI")
    if type(api) ~= "table" or type(api.APIVersion) ~= "number" or api.APIVersion < 1 or type(api.RegisterPlugin) ~= "function" then
        return
    end
    api.RegisterPlugin({
        id = "actionhouse.cheap-upgrades",
        name = "Cheap Upgrades",
        version = addonVersion(),
        apiVersion = api.APIVersion,
        description = "Cheap Upgrades suggestions and comparisons.",
        available = function()
            return Upgrades:Available()
        end,
        create = function(context)
            return Page:New(context)
        end,
    })
end

registerPlugin()
