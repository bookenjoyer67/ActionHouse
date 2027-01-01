local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local SettingsPage = ns.UI.SettingsPage or {}
SettingsPage.__index = SettingsPage
ns.UI.SettingsPage = SettingsPage

local internal = SettingsPage.internal or {}
SettingsPage.internal = internal
