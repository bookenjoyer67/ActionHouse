local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local SettingsPage = ns.UI.SettingsPage or {}
ns.UI.SettingsPage = SettingsPage

local internal = SettingsPage.internal or {}
SettingsPage.internal = internal

local releaseEditorKeyboardLater = internal.releaseEditorKeyboardLater

function SettingsPage:ToggleRowRight(row)
    if not row or not row.definition or not row.itemIndex then
        return
    end
    local definition = row.definition
    self.cursor = row.itemIndex
    if definition.kind == "number" then
        self.cursor = row.itemIndex
        self:BeginLevelEdit(definition)
    elseif definition.kind == "switch" or definition.kind == "choice" then
        self:Change(definition.id, nil, 1)
    else
        self:Render()
    end
    if ns.UI then
        ns.UI:FocusKeys()
    end
end
function SettingsPage:IsEditingText()
    return self.editing ~= nil and self.editorFrame and self.editorFrame:IsShown()
end
function SettingsPage:HandleWheel(delta)
    if self:IsValueHovered() then
        return
    end
    self:Scroll(delta > 0 and -2 or 2)
end
function SettingsPage:Scroll(delta)
    local maxTop = math.max(1, #self.items - (self.visibleRows or 8) + 1)
    self.top = math.max(1, math.min(maxTop, (self.top or 1) + delta))
    self:Render()
    if ns.UI then
        ns.UI:FocusKeys()
    end
end
function SettingsPage:BeginLevelEdit(definition, initialText)
    local initial = initialText
    if initial == nil then
        initial = tostring(self.provider:Get(definition.id) or "")
    end
    self.editing = definition.id
    self.editPreview = initial
    self:Render()
    self:PositionEditor()
    self.editorBox:SetText(initial)
    self.editorToken = (self.editorToken or 0) + 1
    ns.Keys.DeferEditorFocus(self, self.editorToken, self.editorBox, initialText == nil, initial)
end
function SettingsPage:CloseLevelEdit(refocus)
    self.editorToken = (self.editorToken or 0) + 1
    self.editing = nil
    self.editPreview = nil
    if self.editorBox then
        if self.editorBox.ClearFocus then
            self.editorBox:ClearFocus()
        end
        if ns.Gamepad then
            ns.Gamepad:SetFrameEnabled(self.editorBox, false)
        end
        releaseEditorKeyboardLater(self, self.editorBox)
        self.editorBox:SetText("")
    end
    if self.editorFrame then
        self.editorFrame:Hide()
    end
    self:Render()
    if refocus and ns.UI then
        if ns.UI.RestoreInputFocus then
            ns.UI:RestoreInputFocus()
        else
            ns.UI:FocusKeys()
        end
    end
end
function SettingsPage:CommitLevelEdit()
    if not self.editing then
        return
    end
    local id = self.editing
    local text = self.editorBox:GetText() or ""
    self:CloseLevelEdit(false)
    self:Change(id, text)
    if ns.UI then
        ns.UI:FocusKeys()
    end
end
function SettingsPage:CancelLevelEdit(refocus)
    if not self.editing then
        return
    end
    self:CloseLevelEdit(refocus ~= false)
end
function SettingsPage:EditingKey(token, raw, isRepeat)
    if not self:IsEditingText() then
        return false
    end
    if token == "Esc" then
        self:CancelLevelEdit(true)
        return true
    elseif token == "Enter" then
        self:CommitLevelEdit()
        return true
    elseif token == "Backspace" then
        local text = (self.editorBox:GetText() or ""):sub(1, -2)
        self.editorBox:SetText(text)
        return true
    elseif token == "-" or token == "=" or token == "+" then
        local definition
        for _, candidate in ipairs(self.provider:Definitions()) do
            if candidate.id == self.editing then
                definition = candidate
                break
            end
        end
        if definition and definition.kind == "number" then
            local current = tonumber(self.editorBox:GetText() or "") or definition.min
            local nextValue = current + (token == "-" and -1 or 1)
            nextValue = math.max(definition.min, math.min(definition.max, nextValue))
            self.editorBox:SetText(tostring(nextValue))
            if self.editorBox.SetCursorPosition then
                self.editorBox:SetCursorPosition(#tostring(nextValue))
            end
        end
        return true
    end
    local char = token
    if type(raw) == "string" and #raw == 1 then
        char = raw
    end
    if type(char) == "string" and #char == 1 and char:match("%d") then
        local text = (self.editorBox:GetText() or "") .. char
        if #text <= 5 then
            self.editorBox:SetText(text)
            if self.editorBox.SetCursorPosition then
                self.editorBox:SetCursorPosition(#text)
            end
        end
    end
    return true
end
function SettingsPage:Move(delta)
    local index = self.cursor
    local total = #self.items
    while true do
        index = index + delta
        if index < 1 or index > total then
            break
        end
        if self.items[index].definition then
            self.cursor = index
            break
        end
    end
    self:EnsureCursorVisible()
    self:Layout()
    self:Render()
end
function SettingsPage:MoveTo(index)
    while index >= 1 and index <= #self.items and not self.items[index].definition do
        index = index + (index < self.cursor and -1 or 1)
    end
    if index >= 1 and index <= #self.items then
        self.cursor = index
    end
    self:EnsureCursorVisible()
    self:Layout()
    self:Render()
end
function SettingsPage:SelectId(id)
    for index, item in ipairs(self.items) do
        if item.definition and item.definition.id == id then
            self.cursor = index
            self:EnsureCursorVisible()
            self:Layout()
            self:Render()
            return true
        end
    end
    return false
end
function SettingsPage:JumpSection(direction)
    local index = self.cursor
    if direction > 0 then
        index = index + 1
        while index <= #self.items and not self.items[index].heading do
            index = index + 1
        end
        while index <= #self.items and not self.items[index].definition do
            index = index + 1
        end
    else
        local headingIndex
        index = index - 1
        while index >= 1 do
            if self.items[index].heading then
                headingIndex = index
                break
            end
            index = index - 1
        end
        if headingIndex then
            index = headingIndex - 1
            while index >= 1 and not self.items[index].heading do
                index = index - 1
            end
            if index < 1 then
                index = 1
            end
            while index <= #self.items and not self.items[index].definition do
                index = index + 1
            end
        else
            index = 1
            while index <= #self.items and not self.items[index].definition do
                index = index + 1
            end
        end
    end
    if index >= 1 and index <= #self.items and self.items[index].definition then
        self.cursor = index
        self:EnsureCursorVisible()
        self:Layout()
        self:Render()
    end
end
function SettingsPage:Key(token, isRepeat)
    if not self:IsEditingText() then
        local targetRow = self.hoveredValueRow
        local targetDefinition = targetRow and targetRow.definition
        local targetIndex = targetRow and targetRow.itemIndex
        if not (targetDefinition and targetDefinition.kind == "number") then
            local item = self.items[self.cursor]
            targetDefinition = item and item.definition
            targetIndex = self.cursor
        end
        if targetDefinition and targetDefinition.kind == "number" then
            if token == "i" or token == "e" then
                self.cursor = targetIndex
                self:BeginLevelEdit(targetDefinition)
                return true
            elseif type(token) == "string" and token:match("^%d$") then
                self.cursor = targetIndex
                self:BeginLevelEdit(targetDefinition, token)
                return true
            end
        end
    end
    local navigation = ns.Keys.Navigation(token)
    if token == "{" then
        self:JumpSection(-1)
    elseif token == "}" then
        self:JumpSection(1)
    elseif token == "/" then
        local ui = ns.UI
        if ui and ui.prompt then
            ui.prompt:Open("/", "", "search", function(text)
                if ui.settingsPanel and ui.settingsPanel.FindSetting then
                    ui.settingsPanel:FindSetting(text)
                end
                if ui.FocusKeys then
                    ui:FocusKeys()
                end
            end, nil, true)
        end
    elseif navigation == "Down" then
        self:Move(1)
    elseif navigation == "Up" then
        self:Move(-1)
    elseif token == "C-d" or token == "PageDown" then
        self:Move(self.visibleRows or 5)
    elseif token == "C-u" or token == "PageUp" then
        self:Move(-(self.visibleRows or 5))
    elseif token == "Home" or token == "g" then
        self:MoveTo(1)
    elseif token == "G" or token == "End" then
        self:MoveTo(#self.items)
    elseif token == "Enter" or token == "o" or token == "Space" then
        if not isRepeat then
            self:Activate()
        end
    elseif token == "Left" or token == "-" then
        local item = self.items[self.cursor]
        local definition = item and item.definition
        if definition and definition.kind ~= "action" then
            self:Change(definition.id, nil, -1)
        end
    elseif token == "Right" or token == "=" or token == "+" then
        local item = self.items[self.cursor]
        local definition = item and item.definition
        if definition and definition.kind ~= "action" then
            self:Change(definition.id, nil, 1)
        end
    end
    return true
end
