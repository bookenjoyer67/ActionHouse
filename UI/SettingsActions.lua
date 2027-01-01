local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local SettingsPage = ns.UI.SettingsPage or {}
ns.UI.SettingsPage = SettingsPage

local internal = SettingsPage.internal or {}
SettingsPage.internal = internal

function SettingsPage:IsShown()
    return self.frame and self.frame:IsShown()
end
function SettingsPage:Show()
    self.frame:Show()
    self:EnsureCursorVisible()
    self:Layout()
    self:Render()
end
function SettingsPage:Hide()
    if self:IsEditingText() then
        self:CancelLevelEdit(false)
    end
    if self.frame then
        self.frame:Hide()
    end
end
function SettingsPage:BuildItems()
    local items = {}
    local lastGroup
    for _, definition in ipairs(self.provider:Definitions()) do
        if definition.group ~= lastGroup then
            lastGroup = definition.group
            items[#items + 1] = { heading = definition.group }
        end
        items[#items + 1] = { definition = definition }
    end
    self.items = items
    if self.cursor > #items then
        self.cursor = 1
    end
end
function SettingsPage:SetMessage(text, isError)
    if self.tools and self.tools.SetPageMessage then
        self.tools:SetPageMessage(text, isError)
    elseif ns.UI then
        ns.UI:SetMessage(text, isError)
    end
end
function SettingsPage:Change(id, rawValue, direction)
    local definition
    for _, candidate in ipairs(self.provider:Definitions()) do
        if candidate.id == id then
            definition = candidate
            break
        end
    end
    if not definition then
        return
    end
    local ok, message
    if direction then
        ok, message = self.provider:Step(id, direction)
    else
        ok, message = self.provider:Set(id, rawValue)
    end
    self:Render()
    self:SetMessage(message or "", not ok)
    if ok and ns.UI and ns.UI.Refresh then
        ns.UI:Refresh()
    end
end
function SettingsPage:Activate()
    local item = self.items[self.cursor]
    local definition = item and item.definition
    if not definition then
        return
    end
    if definition.kind == "action" and definition.action == "theme" then
        if ns.UI and ns.UI.OpenThemePicker then
            ns.UI:OpenThemePicker()
        end
    elseif definition.kind == "number" then
        self:BeginLevelEdit(definition)
    elseif definition.kind == "switch" or definition.kind == "choice" then
        self:Change(definition.id, nil, 1)
    end
end
