local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local SettingsPage = ns.UI.SettingsPage or {}
SettingsPage.__index = SettingsPage
ns.UI.SettingsPage = SettingsPage

local internal = SettingsPage.internal or {}
SettingsPage.internal = internal

local ROW_HEIGHT = 26
local MAX_VISIBLE = 18

local function S(value)
    return ns.Fonts:Scale(value)
end

local function currentTheme()
    return ns.Theme:Current()
end

local setColor = ns.SetTextColor

local function releaseEditorKeyboardLater(owner, edit)
    local function release()
        if owner.IsEditingText and owner:IsEditingText() then
            return
        end
        if edit.HasFocus then
            local ok, focused = pcall(edit.HasFocus, edit)
            if ok and focused then
                return
            end
        end
        if edit.SetPropagateKeyboardInput then
            pcall(edit.SetPropagateKeyboardInput, edit, true)
        end
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, 0, release)
        if ok then
            return
        end
    end
    release()
end

internal.ROW_HEIGHT = ROW_HEIGHT
internal.MAX_VISIBLE = MAX_VISIBLE
internal.S = S
internal.currentTheme = currentTheme
internal.setColor = setColor
internal.releaseEditorKeyboardLater = releaseEditorKeyboardLater

function SettingsPage:New(tools, parent, provider)
    local self = setmetatable({}, SettingsPage)
    self.tools = tools
    self.provider = provider or ns.Settings
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetAllPoints(parent)
    self.frame:EnableMouse(true)
    self.frame:EnableMouseWheel(true)
    self.frame:SetScript("OnMouseWheel", function(_, delta)
        if self.wheelTarget and self.wheelTarget:IsShown() then
            return
        end
        self:HandleWheel(delta)
    end)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()

    self.rows = {}
    for index = 1, MAX_VISIBLE do
        local row = CreateFrame("Frame", nil, self.frame)
        row:EnableMouse(true)
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta)
            if self.wheelTarget and self.wheelTarget ~= row then
                return
            end
            self:HandleWheel(delta)
        end)
        row.hovered = false
        row.valueHovered = false
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bar = row:CreateTexture(nil, "BORDER")
        row.bar:SetPoint("TOPLEFT")
        row.bar:SetPoint("BOTTOMLEFT")
        row.bar:SetWidth(3)

        row.label = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", S(12), 0)
        row.label:SetPoint("RIGHT", row, "RIGHT", -S(170), 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)

        row.value = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.value:SetPoint("RIGHT", -S(12), 0)
        row.value:SetWidth(S(140))
        row.value:SetJustifyH("RIGHT")
        row.value:SetWordWrap(false)

        row.note = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.note:SetPoint("RIGHT", row.value, "LEFT", -S(8), 0)
        row.note:SetWidth(S(130))
        row.note:SetJustifyH("RIGHT")
        row.note:SetWordWrap(false)

        row.minus = CreateFrame("Button", nil, row)
        row.minus:SetSize(S(20), S(20))
        row.minus:SetPoint("RIGHT", row.value, "RIGHT", -S(116), 0)
        row.minus.text = ns.Fonts:Create(row.minus, "ARTWORK", "GameFontNormalSmall")
        row.minus.text:SetAllPoints()
        row.minus.text:SetText("-")
        row.minus.text:SetJustifyH("CENTER")
        row.minus:SetScript("OnClick", function()
            if self:IsEditingText() then
                self:CancelLevelEdit(false)
            end
            if row.definition then
                self:Change(row.definition.id, nil, -1)
                if ns.UI then
                    ns.UI:FocusKeys()
                end
            end
        end)

        row.plus = CreateFrame("Button", nil, row)
        row.plus:SetSize(S(20), S(20))
        row.plus:SetPoint("LEFT", row.value, "LEFT", 0, 0)
        row.plus.text = ns.Fonts:Create(row.plus, "ARTWORK", "GameFontNormalSmall")
        row.plus.text:SetAllPoints()
        row.plus.text:SetText("+")
        row.plus.text:SetJustifyH("CENTER")
        row.plus:SetScript("OnClick", function()
            if self:IsEditingText() then
                self:CancelLevelEdit(false)
            end
            if row.definition then
                self:Change(row.definition.id, nil, 1)
                if ns.UI then
                    ns.UI:FocusKeys()
                end
            end
        end)

        row.valueHit = CreateFrame("Frame", nil, row)
        row.valueHit:SetSize(S(90), S(21))
        row.valueHit:EnableMouse(true)
        row.valueHit:EnableMouseWheel(true)
        row.valueHit:SetFrameLevel(row:GetFrameLevel() + 5)
        row.valueHit.edges = {}
        local function edge(name, anchorA, anchorB, width, height)
            local texture = row.valueHit:CreateTexture(nil, "BORDER")
            texture:SetPoint(anchorA)
            texture:SetPoint(anchorB)
            if width then
                texture:SetWidth(width)
            end
            if height then
                texture:SetHeight(height)
            end
            texture:SetColorTexture(1, 1, 1, 0)
            texture:Hide()
            row.valueHit.edges[name] = texture
        end
        local edgeSize = math.max(1, math.floor(S(1) + 0.5))
        edge("top", "TOPLEFT", "TOPRIGHT", nil, edgeSize)
        edge("bottom", "BOTTOMLEFT", "BOTTOMRIGHT", nil, edgeSize)
        edge("left", "TOPLEFT", "BOTTOMLEFT", edgeSize, nil)
        edge("right", "TOPRIGHT", "BOTTOMRIGHT", edgeSize, nil)
        row.valueHit:SetScript("OnMouseWheel", function(_, delta)
            if not row.definition then
                return
            end
            local definition = row.definition
            if definition.kind == "number" or definition.kind == "switch" or definition.kind == "choice" then
                self.cursor = row.itemIndex
                self:Change(definition.id, nil, delta > 0 and 1 or -1)
                if ns.UI then
                    ns.UI:FocusKeys()
                end
            end
        end)
        row.valueHit:SetScript("OnMouseDown", function(_, button)
            if not row.definition or not row.itemIndex then
                return
            end
            if self:IsEditingText() then
                self:CommitLevelEdit()
            end
            local definition = row.definition
            self.cursor = row.itemIndex
            if ns.Keys.IsRightClick(button) then
                self:ToggleRowRight(row)
            elseif ns.Keys.IsLeftClick(button) and definition.kind == "action" then
                self:Render()
                self:Activate()
            else
                self:Render()
            end
            if ns.UI then
                ns.UI:FocusKeys()
            end
        end)
        row.valueHit:SetScript("OnEnter", function()
            row.valueHovered = true
            self.hoveredValueRow = row
            self.wheelTarget = row.valueHit
            if ns.UI then
                ns.UI.wheelHoverTarget = row.valueHit
            end
            if self:IsShown() then
                self:Render()
            end
        end)
        row.valueHit:SetScript("OnLeave", function()
            row.valueHovered = false
            if self.hoveredValueRow == row then
                self.hoveredValueRow = nil
            end
            if self.wheelTarget == row.valueHit then
                self.wheelTarget = nil
                if ns.UI and ns.UI.wheelHoverTarget == row.valueHit then
                    ns.UI.wheelHoverTarget = nil
                end
            end
            if self:IsShown() then
                self:Render()
            end
        end)

        row:SetScript("OnMouseDown", function(_, button)
            if self:IsValueHovered() then
                return
            end
            if not row.itemIndex or not row.definition then
                return
            end
            if self:IsEditingText() then
                self:CommitLevelEdit()
            end
            local definition = row.definition
            if not definition then
                return
            end
            self.cursor = row.itemIndex
            if ns.Keys.IsRightClick(button) then
                self:ToggleRowRight(row)
            elseif ns.Keys.IsLeftClick(button) and definition.kind == "action" then
                self:Render()
                self:Activate()
            else
                self:Render()
            end
            if ns.UI then
                ns.UI:FocusKeys()
            end
        end)
        row:SetScript("OnEnter", function()
            row.hovered = true
            self.wheelTarget = row
            if ns.UI then
                ns.UI.wheelHoverTarget = row
            end
            if self:IsShown() then
                self:Render()
            end
        end)
        row:SetScript("OnLeave", function()
            row.hovered = false
            if self.wheelTarget == row then
                self.wheelTarget = nil
                if ns.UI and ns.UI.wheelHoverTarget == row then
                    ns.UI.wheelHoverTarget = nil
                end
            end
            if self:IsShown() then
                self:Render()
            end
        end)

        row:Hide()
        self.rows[index] = row
    end

    self.description = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.description:SetPoint("BOTTOMLEFT", S(12), S(4))
    self.description:SetPoint("BOTTOMRIGHT", -S(12), S(4))
    self.description:SetHeight(S(20))
    self.description:SetJustifyH("LEFT")
    self.description:SetWordWrap(false)

    self.editorFrame = CreateFrame("Frame", nil, self.frame)
    self.editorFrame:SetSize(S(100), S(21))
    self.editorFrame:SetFrameLevel(self.frame:GetFrameLevel() + 4)
    self.editorFrame:Hide()
    self.editorBg = self.editorFrame:CreateTexture(nil, "BACKGROUND")
    self.editorBg:SetAllPoints()
    self.editorFrame.border = self.editorFrame:CreateTexture(nil, "BORDER")
    self.editorFrame.border:SetPoint("TOPLEFT")
    self.editorFrame.border:SetPoint("TOPRIGHT")
    self.editorFrame.border:SetHeight(1)
    self.editorBox = CreateFrame("EditBox", nil, self.editorFrame)
    self.editorBox:SetPoint("LEFT", 4, 0)
    self.editorBox:SetPoint("RIGHT", -4, 0)
    self.editorBox:SetHeight(S(18))
    self.editorBox:SetAutoFocus(false)
    self.editorBox:SetMaxLetters(5)
    self.editorBox:SetFontObject(ChatFontNormal)
    ns.Fonts:Attach(self.editorBox)
    self.editorBox:SetTextInsets(1, 1, 0, 0)
    if ns.Gamepad then
        ns.Gamepad:Attach(self.editorBox)
    end
    self.editorBox:SetScript("OnKeyDown", function()
        if self.editorBox.SetPropagateKeyboardInput then
            self.editorBox:SetPropagateKeyboardInput(false)
        end
    end)
    self.editorBox:SetScript("OnEnterPressed", function()
        if self.editorBox.SetPropagateKeyboardInput then
            self.editorBox:SetPropagateKeyboardInput(false)
        end
        self:CommitLevelEdit()
    end)
    self.editorBox:SetScript("OnEscapePressed", function()
        if self.editorBox.SetPropagateKeyboardInput then
            self.editorBox:SetPropagateKeyboardInput(false)
        end
        self:CancelLevelEdit()
    end)
    self.editorBox:SetScript("OnEditFocusGained", function()
        if self.editorBox.SetPropagateKeyboardInput then
            self.editorBox:SetPropagateKeyboardInput(false)
        end
    end)
    self.editorBox:SetScript("OnEditFocusLost", function()
        releaseEditorKeyboardLater(self, self.editorBox)
    end)
    self.editorBox:SetScript("OnTextChanged", function(_, userInput)
        if not self.editing then
            return
        end
        local text = self.editorBox:GetText() or ""
        local digits = text:gsub("%D", ""):sub(1, 5)
        if digits ~= text and userInput then
            self.editorBox:SetText(digits)
            if self.editorBox.SetCursorPosition then
                self.editorBox:SetCursorPosition(#digits)
            end
        end
        self.editPreview = digits
        local item = self.items[self.cursor]
        if item and item.definition then
            item.definition._editPreview = digits
        end
        self:Render()
    end)

    self.cursor = 1
    self.top = 1
    self.visibleRows = 8
    self.items = {}
    self.editing = nil
    self.editPreview = nil
    self:BuildItems()
    for index, item in ipairs(self.items) do
        if item.definition then
            self.cursor = index
            break
        end
    end

    self:ApplyTheme()
    return self
end
function SettingsPage:ApplyTheme()
    local theme = currentTheme()
    if not theme.panelBg then
        return
    end
    self.bg:SetColorTexture(theme.panelBg[1], theme.panelBg[2], theme.panelBg[3], 0.98)
    for _, row in ipairs(self.rows) do
        row.bg:SetColorTexture(0, 0, 0, 0)
        row.bar:Hide()
        setColor(row.label, theme.text)
        setColor(row.value, theme.gold)
        setColor(row.note, theme.dim)
        setColor(row.minus.text, theme.text)
        setColor(row.plus.text, theme.text)
    end
    setColor(self.description, theme.dim)
    self.editorBg:SetColorTexture(theme.panelBg[1], theme.panelBg[2], theme.panelBg[3], 1)
    self.editorFrame.border:SetColorTexture(theme.border[1], theme.border[2], theme.border[3], theme.border[4])
    setColor(self.editorBox, theme.text)
    if self:IsShown() then
        self:Layout()
        self:Render()
    end
end
function SettingsPage:Layout()
    local height = self.frame:GetHeight() or 0
    local bodyHeight = math.max(S(ROW_HEIGHT), height - S(26))
    self.visibleRows = math.max(1, math.min(MAX_VISIBLE, math.floor(bodyHeight / S(ROW_HEIGHT))))
    local maxTop = math.max(1, #self.items - self.visibleRows + 1)
    if self.top > maxTop then
        self.top = maxTop
    end
    if self.top < 1 then
        self.top = 1
    end
end
function SettingsPage:EnsureCursorVisible()
    local visible = self.visibleRows or 8
    if self.cursor < self.top then
        self.top = self.cursor
    elseif self.cursor >= self.top + visible then
        self.top = self.cursor - visible + 1
    end
end
function SettingsPage:IsValueHovered()
    local row = self.hoveredValueRow
    return row ~= nil and row.valueHovered == true and row.definition ~= nil and row:IsShown()
end
function SettingsPage:PositionEditor()
    local function hideEditor()
        self.editorFrame:Hide()
        if ns.Gamepad then
            ns.Gamepad:SetFrameEnabled(self.editorBox, false)
        end
    end
    if not self.editing then
        hideEditor()
        return
    end
    local itemIndex
    for index, item in ipairs(self.items) do
        if item.definition and item.definition.id == self.editing then
            itemIndex = index
            break
        end
    end
    if not itemIndex then
        hideEditor()
        return
    end
    local rowIndex = itemIndex - (self.top or 1) + 1
    if rowIndex < 1 or rowIndex > (self.visibleRows or 1) then
        hideEditor()
        return
    end
    local rowHeight = S(ROW_HEIGHT)
    self.editorFrame:ClearAllPoints()
    self.editorFrame:SetPoint("TOPRIGHT", -S(30), -((rowIndex - 1) * rowHeight + S(2)))
    self.editorFrame:SetSize(S(82), S(21))
    self.editorFrame:Show()
    if ns.Gamepad then
        ns.Gamepad:SetFrameEnabled(self.editorBox, true)
    end
end
function SettingsPage:Render()
    self:Layout()
    local theme = currentTheme()
    local rowHeight = S(ROW_HEIGHT)
    local bodyHeight = math.max(rowHeight, (self.frame:GetHeight() or 0) - S(26))
    for index, row in ipairs(self.rows) do
        local itemIndex = self.top + index - 1
        local item = self.items[itemIndex]
        if item and (index - 1) * rowHeight < bodyHeight then
            row.itemIndex = itemIndex
            row.definition = item.definition
            row.heading = item.heading
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", S(2), -((index - 1) * rowHeight))
            row:SetPoint("TOPRIGHT", -S(2), -((index - 1) * rowHeight))
            row:SetHeight(rowHeight - S(2))
            row:Show()

            local selected = itemIndex == self.cursor
            if item.heading then
                row.label:SetText(item.heading:upper())
                setColor(row.label, theme.gold)
                row.value:SetText("")
                row.note:SetText("")
                row.minus:Hide()
                row.plus:Hide()
                row.valueHit:Hide()
                if self.hoveredValueRow == row then
                    self.hoveredValueRow = nil
                    row.valueHovered = false
                end
                row.bar:Hide()
                row.bg:SetColorTexture(0, 0, 0, 0)
            else
                local definition = item.definition
                local unavailable = self.provider:Unavailable(definition)
                local display = self.provider:Display(definition.id)
                if self.editing == definition.id then
                    display = ""
                end
                local readError = self.provider.ErrorFor and self.provider:ErrorFor(definition.id) or nil
                row.label:SetText(definition.label)
                setColor(row.label, selected and theme.text or ((unavailable or readError) and theme.dim or theme.text))
                row.value:SetText(display)
                setColor(row.value, (unavailable or readError) and theme.dim or theme.gold)
                row.note:SetText(readError and "Plugin error" or (unavailable and "Auctionator needed" or ""))
                setColor(row.note, theme.dim)

                local numeric = definition.kind == "number"
                row.minus:SetShown(numeric)
                row.plus:SetShown(numeric)
                row.minus:SetAlpha(selected and 1 or 0.55)
                row.plus:SetAlpha(selected and 1 or 0.55)

                if definition.kind == "number" then
                    row.value:ClearAllPoints()
                    row.value:SetPoint("RIGHT", -S(34), 0)
                    row.value:SetWidth(S(88))
                    row.minus:ClearAllPoints()
                    row.minus:SetPoint("LEFT", row.value, "LEFT", -S(2), 0)
                    row.plus:ClearAllPoints()
                    row.plus:SetPoint("RIGHT", -S(8), 0)
                else
                    row.value:ClearAllPoints()
                    row.value:SetPoint("RIGHT", -S(12), 0)
                    row.value:SetWidth(S(140))
                end

                row.valueHit:ClearAllPoints()
                if numeric then
                    row.valueHit:SetPoint("RIGHT", -S(30), 0)
                    row.valueHit:SetSize(S(88), rowHeight - S(7))
                else
                    local hitWidth = math.min(S(140), math.max(S(34), #display * S(7) + S(18)))
                    row.valueHit:SetPoint("RIGHT", -S(10), 0)
                    row.valueHit:SetSize(hitWidth, rowHeight - S(7))
                end
                row.valueHit:Show()
                for _, edge in pairs(row.valueHit.edges) do
                    if row.valueHovered then
                        edge:SetColorTexture(theme.gold[1], theme.gold[2], theme.gold[3], 0.7)
                        edge:Show()
                    else
                        edge:Hide()
                    end
                end

                if selected then
                    row.bg:SetColorTexture(
                        theme.cursorFill[1],
                        theme.cursorFill[2],
                        theme.cursorFill[3],
                        theme.cursorFill[4]
                    )
                    row.bar:SetColorTexture(
                        theme.cursorBar[1],
                        theme.cursorBar[2],
                        theme.cursorBar[3],
                        theme.cursorBar[4]
                    )
                    row.bar:Show()
                elseif row.hovered then
                    row.bg:SetColorTexture(theme.tabInactiveBg[1], theme.tabInactiveBg[2], theme.tabInactiveBg[3], 0.45)
                    row.bar:Hide()
                else
                    row.bg:SetColorTexture(0, 0, 0, 0)
                    row.bar:Hide()
                end
            end
        else
            row.itemIndex = nil
            row.definition = nil
            row.heading = nil
            row.valueHit:Hide()
            if self.hoveredValueRow == row then
                self.hoveredValueRow = nil
                row.valueHovered = false
            end
            row:Hide()
        end
    end
    self:PositionEditor()
    local selected = self.items[self.cursor]
    local definition = selected and selected.definition
    local readError = definition and self.provider.ErrorFor and self.provider:ErrorFor(definition.id) or nil
    if definition and readError then
        self.description:SetText("Plugin setting failed to load: " .. tostring(readError))
    else
        self.description:SetText(definition and definition.description or "")
    end
    setColor(self.description, readError and theme.red or theme.dim)
end
