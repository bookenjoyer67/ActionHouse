local ADDON_NAME, ns = ...
local ThemePicker = {}
ThemePicker.__index = ThemePicker

ns.UI = ns.UI or {}
ns.UI.ThemePicker = ThemePicker

local COLORS = ns.Theme:Current()
local ROW_HEIGHT = 24
local MAX_ROWS = 10

local function S(value)
    return ns.Fonts:Scale(value)
end

local function paletteColor(palette, slot)
    local quality = slot:match("^quality([0-7])$")
    if quality then
        return palette.quality and palette.quality[tonumber(quality)]
    end
    return palette[slot]
end

function ThemePicker:New(parent)
    local self = setmetatable({}, ThemePicker)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetSize(540, 390)
    self.frame:SetPoint("CENTER", parent, "CENTER", 0, 20)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 70)
    self.frame:EnableMouse(true)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])

    self.borderTop = self.frame:CreateTexture(nil, "BORDER")
    self.borderTop:SetPoint("TOPLEFT")
    self.borderTop:SetPoint("TOPRIGHT")
    self.borderTop:SetHeight(1)
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])

    self.title = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontNormalLarge")
    self.title:SetPoint("TOPLEFT", 16, -14)
    self.title:SetText("Theme")
    self.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])

    self.rows = {}
    for index = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, self.frame)
        row:SetPoint("TOPLEFT", 16, -48 - ((index - 1) * ROW_HEIGHT))
        row:SetPoint("TOPRIGHT", -16, -48 - ((index - 1) * ROW_HEIGHT))
        row:SetHeight(ROW_HEIGHT - 2)
        row:EnableMouse(true)

        row.highlight = row:CreateTexture(nil, "BACKGROUND")
        row.highlight:SetAllPoints()
        row.highlight:SetColorTexture(
            COLORS.cursorFill[1],
            COLORS.cursorFill[2],
            COLORS.cursorFill[3],
            COLORS.cursorFill[4]
        )
        row.highlight:Hide()

        row.bar = row:CreateTexture(nil, "BORDER")
        row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
        row.bar:SetWidth(3)
        row.bar:SetColorTexture(COLORS.cursorBar[1], COLORS.cursorBar[2], COLORS.cursorBar[3], COLORS.cursorBar[4])
        row.bar:Hide()

        row.marker = ns.Fonts:Create(row, "ARTWORK", "ChatFontNormal")
        row.marker:SetPoint("LEFT", 10, 0)
        row.marker:SetWidth(16)
        row.marker:SetJustifyH("LEFT")

        row.name = ns.Fonts:Create(row, "ARTWORK", "ChatFontNormal")
        row.name:SetPoint("LEFT", row.marker, "RIGHT", 4, 0)
        row.name:SetWidth(330)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.swatches = {}
        for swatchIndex = 1, 5 do
            local swatch = row:CreateTexture(nil, "ARTWORK")
            swatch:SetSize(16, 14)
            swatch:SetPoint("RIGHT", row, "RIGHT", -((5 - swatchIndex) * 20), 0)
            row.swatches[swatchIndex] = swatch
        end

        row:SetScript("OnMouseDown", function(_, button)
            if button ~= 1 or not row.dataIndex then
                return
            end
            if self.view == "editor" then
                self.editorSelected = row.dataIndex
                self:RenderEditor()
            else
                self.selected = row.dataIndex
                self:Apply()
            end
        end)
        row:SetScript("OnEnter", function()
            if self.view ~= "themes" or not row.dataIndex or self.selected == row.dataIndex then
                return
            end
            self.selected = row.dataIndex
            self:SwitchToSelected(true)
        end)

        row:Hide()
        self.rows[index] = row
    end

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", 16, 14)
    self.footer:SetText("j/k switch   c new   e edit   Del delete   Esc close")
    self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])

    self.view = "themes"
    self.selected = 1
    self.names = {}
    self.editorSlots = {}
    self.editorSelected = 1
    self.visibleRows = MAX_ROWS
    self:Layout()
    return self
end

function ThemePicker:Layout()
    if not self.frame then
        return
    end
    local parent = self.frame:GetParent()
    local parentWidth = parent and parent.GetWidth and parent:GetWidth() or 0
    local parentHeight = parent and parent.GetHeight and parent:GetHeight() or 0
    local width = S(540)
    if parentWidth and parentWidth > 0 then
        width = math.min(width, math.max(1, parentWidth - S(20)))
    end
    local rowHeight = S(ROW_HEIGHT)
    local rowStart = S(48)
    local footerReserve = S(36)
    local maxHeight = S(390)
    if parentHeight and parentHeight > 0 then
        maxHeight = math.min(maxHeight, math.max(1, parentHeight - S(20)))
    end
    local visibleRows = math.max(1, math.min(MAX_ROWS, math.floor((maxHeight - rowStart - footerReserve) / rowHeight)))
    local height = maxHeight
    if visibleRows < MAX_ROWS then
        height = math.min(maxHeight, rowStart + (visibleRows * rowHeight) + footerReserve)
    end
    self.visibleRows = visibleRows
    self.frame:SetSize(width, height)
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", S(16), -S(14))
    local markerWidth = S(16)
    local nameWidth = math.max(S(80), width - S(32) - S(150))
    for index, row in ipairs(self.rows) do
        local y = -(rowStart + (index - 1) * rowHeight)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", S(16), y)
        row:SetPoint("TOPRIGHT", -S(16), y)
        row:SetHeight(rowHeight - S(2))
        row.bar:SetWidth(S(3))
        row.marker:ClearAllPoints()
        row.marker:SetPoint("LEFT", S(10), 0)
        row.marker:SetWidth(markerWidth)
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", row.marker, "RIGHT", S(4), 0)
        row.name:SetWidth(nameWidth)
        for swatchIndex, swatch in ipairs(row.swatches) do
            swatch:SetSize(S(16), S(14))
            swatch:ClearAllPoints()
            swatch:SetPoint("RIGHT", row, "RIGHT", -((5 - swatchIndex) * S(20)), 0)
        end
    end
    self.footer:ClearAllPoints()
    self.footer:SetPoint("BOTTOMLEFT", S(16), S(14))
end

function ThemePicker:IsShown()
    return self.frame and self.frame:IsShown()
end

function ThemePicker:ApplyTheme()
    if not self.frame then
        return
    end
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    self.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
    if self.names and #self.names > 0 then
        self:Render()
    end
end

function ThemePicker:StyleRow(row, _index, highlighted)
    if highlighted then
        row.highlight:SetColorTexture(
            COLORS.cursorFill[1],
            COLORS.cursorFill[2],
            COLORS.cursorFill[3],
            COLORS.cursorFill[4]
        )
        row.highlight:Show()
        row.bar:SetColorTexture(COLORS.cursorBar[1], COLORS.cursorBar[2], COLORS.cursorBar[3], COLORS.cursorBar[4])
        row.bar:Show()
        row.name:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    else
        row.highlight:Hide()
        row.bar:Hide()
        row.name:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
    end
    row.marker:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    row:Show()
end

function ThemePicker:RenderThemes()
    local names = ns.Theme:GetNames()
    self.names = names
    local total = #names
    if self.selected > total then
        self.selected = total
    end
    if self.selected < 1 then
        self.selected = 1
    end
    local visible = math.min(total, self.visibleRows or MAX_ROWS)
    local top = 1
    if total > visible then
        top = math.max(1, math.min(total - visible + 1, self.selected - math.floor(visible / 2)))
    end
    local current = ns.Theme:Name()
    for slot = 1, MAX_ROWS do
        local row = self.rows[slot]
        local index = top + slot - 1
        if index <= total then
            local themeName = names[index]
            local palette = ns.Theme:GetPalette(themeName)
            local display = ns.Theme:GetDisplayName(themeName)
            if not ns.Theme:IsBuiltin(themeName) then
                display = display .. "  (custom)"
            end
            row.dataIndex = index
            row.marker:SetText(themeName == current and "●" or "")
            row.name:SetText(display)
            self:StyleRow(row, index, index == self.selected)
            local swatchKeys = { "bg", "text", "gold", "cursorBar", "visualBar" }
            for swatchIndex, key in ipairs(swatchKeys) do
                local color = palette[key] or COLORS[key]
                row.swatches[swatchIndex]:SetColorTexture(color[1], color[2], color[3], 1)
                row.swatches[swatchIndex]:Show()
            end
        else
            row.dataIndex = nil
            row:Hide()
        end
    end
    self.title:SetText("Theme")
    self.footer:SetText(
        string.format("j/k switch   c new   e edit   Del delete   Esc close   %d/%d", self.selected, total)
    )
end

function ThemePicker:RenderEditor()
    local themeName = self.editThemeName
    local slots = ns.Theme:GetEditableSlots()
    self.editorSlots = slots
    local total = #slots
    if self.editorSelected > total then
        self.editorSelected = total
    end
    if self.editorSelected < 1 then
        self.editorSelected = 1
    end
    local visible = math.min(total, self.visibleRows or MAX_ROWS)
    local top = 1
    if total > visible then
        top = math.max(1, math.min(total - visible + 1, self.editorSelected - math.floor(visible / 2)))
    end
    local palette = ns.Theme:GetPalette(themeName)
    for slot = 1, MAX_ROWS do
        local row = self.rows[slot]
        local index = top + slot - 1
        if index <= total then
            local slotName = slots[index]
            local hex, overridden = ns.Theme:GetSlotInfo(themeName, slotName)
            row.dataIndex = index
            row.marker:SetText(overridden and "*" or "")
            row.name:SetText(string.format("%-16s %s", slotName, tostring(hex or "?")))
            self:StyleRow(row, index, index == self.editorSelected)
            local color = paletteColor(palette, slotName)
            if color then
                row.swatches[1]:SetColorTexture(color[1], color[2], color[3], 1)
            end
            row.swatches[1]:Show()
            for swatchIndex = 2, 5 do
                row.swatches[swatchIndex]:Hide()
            end
        else
            row.dataIndex = nil
            row:Hide()
        end
    end
    self.title:SetText("Edit " .. ns.Theme:GetDisplayName(themeName))
    self.footer:SetText(
        string.format("j/k select   Enter/Space edit   r reset   Esc back   %d/%d", self.editorSelected, total)
    )
end

function ThemePicker:Render()
    if self.view == "editor" then
        self:RenderEditor()
    else
        self:RenderThemes()
    end
end

function ThemePicker:Show()
    self.view = "themes"
    local names = ns.Theme:GetNames()
    local current = ns.Theme:Name()
    self.selected = 1
    for index, themeName in ipairs(names) do
        if themeName == current then
            self.selected = index
            break
        end
    end
    self:Layout()
    self:Render()
    self.frame:Show()
    if ns.UI then
        self.previousMode = ns.UI.state.mode
        ns.UI.state.mode = "THEME"
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end

function ThemePicker:Hide()
    if not self.frame then
        return
    end
    self.view = "themes"
    self.frame:Hide()
    if ns.UI then
        if ns.UI.state.mode == "THEME" then
            local returnMode = self.previousMode
            if returnMode == nil or returnMode == "THEME" then
                returnMode = "NORMAL"
            end
            ns.UI.state.mode = returnMode
        end
        self.previousMode = nil
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end

function ThemePicker:SwitchToSelected(preview)
    local names = self.names
    local themeName = names[self.selected]
    if not themeName then
        return
    end
    if themeName ~= ns.Theme:Name() then
        local ok, err = ns.Theme:Set(themeName, true, preview)
        if not ok then
            if ns.UI and ns.UI.SetMessage then
                ns.UI:SetMessage(err or "Unknown theme.", true)
            end
            return
        end
        if ns.UI and ns.UI.SetMessage then
            ns.UI:SetMessage("theme = " .. ns.Theme:Name())
        end
    end
    self:Render()
end

function ThemePicker:Select(index)
    local total = #(self.names or {})
    if total < 1 then
        return
    end
    while index < 1 do
        index = index + total
    end
    while index > total do
        index = index - total
    end
    self.selected = index
    self:SwitchToSelected(true)
end

function ThemePicker:Apply()
    local themeName = self.names[self.selected]
    self:SwitchToSelected(true)
    if themeName and ns.Theme:Name() == themeName and ns.UI and type(ns.UI.PlayThemeGag) == "function" then
        ns.UI:PlayThemeGag(themeName)
    end
    self:Hide()
    if ns.Tutorial and themeName then
        ns.Tutorial:Notify("theme_applied", { theme = themeName })
    end
end

function ThemePicker:OpenEditor(themeName)
    if ns.Theme:IsBuiltin(themeName) then
        if ns.UI and ns.UI.SetMessage then
            ns.UI:SetMessage("Press c to copy this built-in theme into a custom theme first.", true)
        end
        return
    end
    self.view = "editor"
    self.editThemeName = themeName
    self.editorSelected = 1
    self:RenderEditor()
end

function ThemePicker:EditSlot()
    local slots = self.editorSlots
    local slotName = slots[self.editorSelected]
    if not slotName then
        return
    end
    local themeName = self.editThemeName
    local hex = ns.Theme:GetSlotInfo(themeName, slotName)
    ns.UI.prompt:Open("clr", hex or "", "theme", function(text)
        local ok, result = ns.Theme:SetCustomColor(themeName, slotName, text)
        if not ok then
            ns.UI:SetMessage(result or "Invalid color.", true)
        else
            ns.UI:SetMessage(slotName .. " = " .. tostring(result))
        end
        self:RenderEditor()
    end)
end

function ThemePicker:CreateCustomPrompt()
    local baseName = self.names[self.selected] or ns.Theme:Name()
    ns.UI.prompt:Open("new", "", "theme", function(text)
        local ok, result = ns.Theme:CreateCustom(text, baseName)
        if not ok then
            ns.UI:SetMessage(result or "Could not create theme.", true)
            return
        end
        ns.Theme:Set(result, true)
        local names = ns.Theme:GetNames()
        for index, name in ipairs(names) do
            if name == result then
                self.selected = index
                break
            end
        end
        ns.UI:SetMessage("custom theme created: " .. result)
        self:Render()
    end)
end

function ThemePicker:DeleteSelected()
    local themeName = self.names[self.selected]
    if not themeName then
        return
    end
    if ns.Theme:IsBuiltin(themeName) then
        ns.UI:SetMessage("Cannot delete a built-in theme.", true)
        return
    end
    local display = ns.Theme:GetDisplayName(themeName)
    ns.UI:OpenConfirm("Delete custom theme " .. display .. "?", function()
        local ok, err = ns.Theme:DeleteCustom(themeName)
        if not ok then
            ns.UI:SetMessage(err or "Could not delete theme.", true)
        else
            ns.UI:SetMessage("deleted custom theme: " .. themeName)
        end
        self:Render()
    end, nil, "THEME")
end

function ThemePicker:EditorKey(token)
    if token == "Esc" or token == "q" or token == "Backspace" then
        self.view = "themes"
        local names = ns.Theme:GetNames()
        self.names = names
        for index, name in ipairs(names) do
            if name == self.editThemeName then
                self.selected = index
                break
            end
        end
        self:RenderThemes()
    elseif token == "j" or token == "Down" or token == "Tab" then
        local total = #(self.editorSlots or {})
        if total > 0 then
            self.editorSelected = self.editorSelected % total + 1
            self:RenderEditor()
        end
    elseif token == "k" or token == "Up" or token == "S-Tab" then
        local total = #(self.editorSlots or {})
        if total > 0 then
            self.editorSelected = ((self.editorSelected - 2) % total) + 1
            self:RenderEditor()
        end
    elseif token == "g" then
        self.editorSelected = 1
        self:RenderEditor()
    elseif token == "G" then
        self.editorSelected = #(self.editorSlots or {})
        self:RenderEditor()
    elseif token == "Enter" or token == "o" or token == "Space" then
        self:EditSlot()
    elseif token == "r" then
        local slotName = self.editorSlots[self.editorSelected]
        if slotName then
            ns.Theme:ResetCustomColor(self.editThemeName, slotName)
            ns.UI:SetMessage(slotName .. " reset to base")
            self:RenderEditor()
        end
    end
    return true
end

function ThemePicker:Key(token)
    if self.view == "editor" then
        return self:EditorKey(token)
    end
    if token == "Esc" or token == "q" or token == "Backspace" then
        self:Hide()
    elseif token == "j" or token == "Down" or token == "Tab" then
        self:Select(self.selected + 1)
    elseif token == "k" or token == "Up" or token == "S-Tab" then
        self:Select(self.selected - 1)
    elseif token == "g" then
        self:Select(1)
    elseif token == "G" then
        self:Select(#(self.names or {}))
    elseif token == "Enter" or token == "o" or token == "Space" then
        self:Apply()
    elseif token == "c" then
        self:CreateCustomPrompt()
    elseif token == "e" then
        local themeName = self.names[self.selected]
        if themeName then
            self:OpenEditor(themeName)
        end
    elseif token == "Delete" then
        self:DeleteSelected()
    elseif token == ":" then
        self:Hide()
        if ns.UI then
            ns.UI:OpenCommand()
        end
    end
    return true
end
