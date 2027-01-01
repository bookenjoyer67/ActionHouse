local ADDON_NAME, ns = ...

ns.CommandTables = ns.CommandTables or {}

ns.CommandTables.plugins = {
    {
        name = "upgrades",
        aliases = { "cu" },
        usage = "upgrades",
        desc = "Open the Cheap Upgrades plugin page, when its addon is installed and enabled.",
        run = function()
            local entry = ns.Plugins:Get("actionhouse.cheap-upgrades")
            if not entry then
                ns.UI:SetMessage(
                    "Cheap Upgrades plugin addon is not installed or is disabled in the AddOns list.",
                    true
                )
                return
            end
            if not ns.Plugins:IsEnabled(entry) then
                ns.UI:SetMessage("Cheap Upgrades plugin is disabled. Enable it in Settings > Plugins.", true)
                return
            end
            if not ns.Plugins:HasPage(entry) or not ns.Plugins:IsAvailable(entry) then
                ns.UI:SetMessage("Cheap Upgrades addon is not available. Enable it in the AddOns list.", true)
                return
            end
            ns.UI:OpenPlugins(entry.id)
        end,
    },
    {
        name = "settings",
        aliases = { "prefs" },
        usage = "settings",
        desc = "Open ActionHouse and plugin settings.",
        run = function()
            ns.UI:OpenSettings()
        end,
    },
}
