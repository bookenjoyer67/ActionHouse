local ADDON_NAME, ns = ...
local Filters = {}
Filters.__index = Filters

ns.UI = ns.UI or {}
ns.UI.Filters = Filters

local ROW_COUNT = 11
local VALUE_LEFT = 220
local VALUE_WIDTH = 80

local function S(value)
    return ns.Fonts:Scale(value)
end

local colors = ns.Theme.Current

local setColor = ns.SetTextColor

function Filters:New(parent)
    local self = setmetatable({}, Filters)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetAllPoints(parent)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 8)
    self.frame:EnableMouse(true)
    self.frame:EnableMouseWheel(true)
    self.frame:SetScript("OnMouseWheel", function()
        return true
    end)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()
    self.bg:SetColorTexture(0.04, 0.04, 0.04, 0.94)

    self.borderTop = self.frame:CreateTexture(nil, "BORDER")
    self.borderTop:SetPoint("TOPLEFT")
    self.borderTop:SetPoint("TOPRIGHT")
    self.borderTop:SetHeight(1)

    self.title = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontNormalLarge")
    self.title:SetPoint("TOPLEFT", S(12), -S(8))
    self.title:SetText("Buy Filters")

    self.note = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.note:SetPoint("TOPLEFT", S(12), -S(31))
    self.note:SetPoint("TOPRIGHT", -S(12), -S(31))
    self.note:SetJustifyH("LEFT")
    self.note:SetWordWrap(false)

    self.rows = {}
    for index = 1, ROW_COUNT do
        local row = CreateFrame("Frame", nil, self.frame)
        row:SetHeight(S(23))
        row:EnableMouse(true)
        row:EnableMouseWheel(true)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bar = row:CreateTexture(nil, "BORDER")
        row.bar:SetPoint("TOPLEFT")
        row.bar:SetPoint("BOTTOMLEFT")
        row.bar:SetWidth(3)
        row.label = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.label:SetJustifyH("LEFT")
        row.label:SetJustifyV("MIDDLE")
        row.label:SetWordWrap(false)
        row.value = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.value:SetPoint("LEFT", S(VALUE_LEFT), 0)
        row.value:SetWidth(S(VALUE_WIDTH))
        row.value:SetJustifyH("RIGHT")

        row.minus = CreateFrame("Button", nil, row)
        row.minus:SetSize(S(20), S(20))
        row.minus.text = ns.Fonts:Create(row.minus, "ARTWORK", "GameFontNormalSmall")
        row.minus.text:SetAllPoints()
        row.minus.text:SetText("-")
        row.minus.text:SetJustifyH("CENTER")
        row.minus:SetScript("OnClick", function()
            if self.editing then
                self:CommitLevelEdit()
            end
            local itemIndex = (self.top or 1) + index - 1
            local item = self.items[itemIndex]
            if item and item.kind == "level" then
                self:AdjustLevel(item.which, -self:AdjustStep())
            end
        end)

        row.plus = CreateFrame("Button", nil, row)
        row.plus:SetSize(S(20), S(20))
        row.plus.text = ns.Fonts:Create(row.plus, "ARTWORK", "GameFontNormalSmall")
        row.plus.text:SetAllPoints()
        row.plus.text:SetText("+")
        row.plus.text:SetJustifyH("CENTER")
        row.plus:SetScript("OnClick", function()
            if self.editing then
                self:CommitLevelEdit()
            end
            local itemIndex = (self.top or 1) + index - 1
            local item = self.items[itemIndex]
            if item and item.kind == "level" then
                self:AdjustLevel(item.which, self:AdjustStep())
            end
        end)

        row.valueHit = CreateFrame("Frame", nil, row)
        row.valueHit:SetSize(S(VALUE_WIDTH), S(21))
        row.valueHit:EnableMouse(true)
        row.valueHit:EnableMouseWheel(true)
        row.valueHit:SetFrameLevel(row:GetFrameLevel() + 5)
        row.valueHit:Hide()
        row.valueHit:SetScript("OnEnter", function()
            row.valueHovered = true
            if row.itemIndex and self.items[row.itemIndex] and self.items[row.itemIndex].kind == "level" then
                self.hoveredLevelIndex = row.itemIndex
            end
        end)
        row.valueHit:SetScript("OnLeave", function()
            row.valueHovered = false
            if self.hoveredLevelIndex == row.itemIndex then
                self.hoveredLevelIndex = nil
            end
        end)
        row.valueHit:SetScript("OnMouseWheel", function(_, delta)
            local item = row.itemIndex and self.items[row.itemIndex]
            if not item or item.kind ~= "level" then
                return
            end
            self._valueWheelAt = ns.Compat.Now()
            self.cursor = row.itemIndex
            self:AdjustLevel(item.which, (delta > 0 and 1 or -1) * self:AdjustStep())
        end)
        row.valueHit:SetScript("OnMouseDown", function(_, button)
            if not row.itemIndex then
                return
            end
            self.cursor = row.itemIndex
            self:Render()
            if button == "RightButton" or button == 2 then
                local item = self.items[row.itemIndex]
                if item and item.kind == "level" then
                    self:BeginLevelEdit(item.which)
                elseif item then
                    self:ToggleSelected()
                end
            end
            if ns.UI then
                ns.UI:FocusKeys()
            end
        end)

        row.label:SetPoint("LEFT", S(12), 0)
        row.label:SetPoint("RIGHT", row.value, "LEFT", -S(8), 0)
        row.value:SetJustifyV("MIDDLE")
        row.value:SetWordWrap(false)
        row:SetScript("OnMouseDown", function(_, button)
            if self.editing then
                self:CommitLevelEdit()
            end
            local itemIndex = (self.top or 1) + index - 1
            local item = self.items[itemIndex]
            self.cursor = itemIndex
            if (button == "RightButton" or button == 2) and item then
                if item.kind == "level" then
                    self:BeginLevelEdit(item.which)
                else
                    self:ToggleSelected()
                end
            else
                self:Render()
            end
            if ns.UI then
                ns.UI:FocusKeys()
            end
        end)
        row:SetScript("OnMouseWheel", function(_, delta)
            if self:ConsumeValueWheel() then
                return
            end
            local itemIndex = (self.top or 1) + index - 1
            local item = self.items[itemIndex]
            if self.editing then
                self:CommitLevelEdit()
                itemIndex = (self.top or 1) + index - 1
                item = self.items[itemIndex]
            end
            if not item or item.kind ~= "level" then
                return
            end
            self.cursor = itemIndex
            self:AdjustLevel(item.which, (delta > 0 and 1 or -1) * self:AdjustStep())
        end)
        row:SetScript("OnEnter", function()
            row.hovered = true
            if row.itemIndex then
                self.hoveredIndex = row.itemIndex
            end
        end)
        row:SetScript("OnLeave", function()
            row.hovered = false
            if self.hoveredIndex == row.itemIndex then
                self.hoveredIndex = nil
            end
        end)
        row:Hide()
        self.rows[index] = row
    end

    self.editorFrame = CreateFrame("Frame", nil, self.frame)
    self.editorFrame:SetSize(S(VALUE_WIDTH), S(21))
    self.editorFrame:SetFrameLevel(self.frame:GetFrameLevel() + 4)
    self.editorFrame:Hide()
    self.editorBg = self.editorFrame:CreateTexture(nil, "BACKGROUND")
    self.editorBg:SetAllPoints()
    self.editorBox = CreateFrame("EditBox", nil, self.editorFrame)
    self.editorBox:SetPoint("LEFT", 4, 0)
    self.editorBox:SetPoint("RIGHT", -4, 0)
    self.editorBox:SetHeight(S(18))
    self.editorBox:SetAutoFocus(false)
    self.editorBox:SetMaxLetters(4)
    self.editorBox:SetFontObject(ChatFontNormal)
    ns.Fonts:Attach(self.editorBox)
    self.editorBox:SetTextInsets(1, 1, 0, 0)
    self.editorBox:SetScript("OnEnterPressed", function()
        self:CommitLevelEdit()
    end)
    self.editorBox:SetScript("OnEscapePressed", function()
        self:CancelLevelEdit()
    end)
    self.editorBox:SetScript("OnTextChanged", function(_, userInput)
        if not self.editing then
            return
        end
        local text = self.editorBox:GetText() or ""
        local digits = text:gsub("%D", "")
        if #digits > 4 then
            digits = digits:sub(1, 4)
        end
        if digits ~= text and userInput then
            self.editorBox:SetText(digits)
            if self.editorBox.SetCursorPosition then
                self.editorBox:SetCursorPosition(#digits)
            end
        end
        self.editPreview = digits
        self.itemsDirty = true
        self:Render()
    end)

    self.applyButton = CreateFrame("Button", nil, self.frame)
    self.applyButton:SetSize(S(54), S(18))
    self.applyButton.text = ns.Fonts:Create(self.applyButton, "ARTWORK", "GameFontNormalSmall")
    self.applyButton.text:SetAllPoints()
    self.applyButton.text:SetText("Apply")
    self.applyButton.text:SetJustifyH("CENTER")
    self.applyButton:SetScript("OnClick", function()
        if self.editing then
            self:CommitLevelEdit()
        end
        self:Apply()
    end)

    self.clearButton = CreateFrame("Button", nil, self.frame)
    self.clearButton:SetSize(S(54), S(18))
    self.clearButton.text = ns.Fonts:Create(self.clearButton, "ARTWORK", "GameFontNormalSmall")
    self.clearButton.text:SetAllPoints()
    self.clearButton.text:SetText("Clear")
    self.clearButton.text:SetJustifyH("CENTER")
    self.clearButton:SetScript("OnClick", function()
        if self.editing then
            self:CancelLevelEdit(false)
        end
        self:Clear()
    end)

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", S(12), S(12))
    self.footer:SetPoint("BOTTOMRIGHT", -S(12), S(12))
    self.footer:SetJustifyH("LEFT")
    self.footer:SetWordWrap(false)
    self.footer:SetText("j/k/w/s move  wheel/± level  right-click toggle  A apply  C clear  Esc close")

    self.cursor = 1
    self.top = 1
    self.visibleRows = ROW_COUNT
    self.items = {}
    self.itemsDirty = true
    self.draft = nil
    self.editing = nil
    self.editPreview = nil
    self.previousMode = nil
    self.pendingG = false
    self.hoveredIndex = nil
    self.hoveredLevelIndex = nil

    self:ApplyTheme()
    return self
end

function Filters:IsShown()
    return self.frame and self.frame:IsShown()
end

function Filters:Layout()
    if not self.frame then
        return
    end
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", S(12), -S(8))
    self.note:ClearAllPoints()
    self.note:SetPoint("TOPLEFT", S(12), -S(31))
    self.note:SetPoint("TOPRIGHT", -S(12), -S(31))

    local rowHeight = S(23)
    local firstTop = S(54)
    local bottomReserve = S(40)
    local height = self.frame:GetHeight() or 0
    local available = ROW_COUNT
    if height and height > 0 then
        available = math.floor((height - firstTop - bottomReserve) / rowHeight)
    end
    self.visibleRows = math.max(1, math.min(ROW_COUNT, available))

    for index, row in ipairs(self.rows) do
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", S(8), -(firstTop + (index - 1) * rowHeight))
        row:SetPoint("TOPRIGHT", -S(8), -(firstTop + (index - 1) * rowHeight))
        row:SetHeight(rowHeight)
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", S(12), 0)
        row.label:SetPoint("RIGHT", row.value, "LEFT", -S(8), 0)
        row.value:ClearAllPoints()
        row.value:SetPoint("LEFT", S(VALUE_LEFT), 0)
        row.value:SetWidth(S(VALUE_WIDTH))
    end
    self.footer:ClearAllPoints()
    self.footer:SetPoint("BOTTOMLEFT", S(12), S(12))
    self.footer:SetPoint("BOTTOMRIGHT", -S(132), S(12))
    self.applyButton:ClearAllPoints()
    self.applyButton:SetPoint("BOTTOMLEFT", -S(118), S(11))
    self.applyButton:SetSize(S(54), S(18))
    self.clearButton:ClearAllPoints()
    self.clearButton:SetPoint("BOTTOMLEFT", -S(60), S(11))
    self.clearButton:SetSize(S(54), S(18))
    self.layoutHeight = height
    self.layoutScale = ns.Fonts:GetPercent()
end

function Filters:ApplyTheme()
    local theme = colors()
    if not theme.panelBg then
        return
    end
    self.bg:SetColorTexture(theme.panelBg[1], theme.panelBg[2], theme.panelBg[3], 0.98)
    self.borderTop:SetColorTexture(theme.border[1], theme.border[2], theme.border[3], theme.border[4])
    setColor(self.title, theme.gold)
    setColor(self.note, theme.dim)
    setColor(self.footer, theme.dim)
    setColor(self.applyButton.text, theme.gold)
    setColor(self.clearButton.text, theme.gold)
    self.editorBg:SetColorTexture(theme.panelBg[1], theme.panelBg[2], theme.panelBg[3], 1)
    setColor(self.editorBox, theme.text)
    if self:IsShown() then
        self:Render()
    end
end

function Filters:LevelDisplay(which, value)
    if self.editing == which and self.editPreview ~= nil then
        local preview = ns.Compat.Trim(self.editPreview)
        return preview ~= "" and preview or "any"
    end
    return value and tostring(value) or "any"
end

function Filters:BuildItems()
    local draft = self.draft
    local items = {
        {
            kind = "level",
            which = "min",
            label = "Level Range  ·  Minimum",
            value = self:LevelDisplay("min", draft.minLevel),
        },
        {
            kind = "level",
            which = "max",
            label = "Level Range  ·  Maximum",
            value = self:LevelDisplay("max", draft.maxLevel),
        },
        {
            kind = "toggle",
            key = "uncollected",
            label = "Uncollected Only",
            checked = draft.uncollected == true,
        },
        {
            kind = "toggle",
            key = "usable",
            label = "Usable Only",
            checked = draft.usable == true,
        },
    }
    for _, def in ipairs(ns.Filters.Qualities()) do
        items[#items + 1] = {
            kind = "rarity",
            key = def.key,
            label = "Rarity  ·  " .. def.label,
            checked = draft.rarities[def.key] ~= false,
        }
    end
    return items
end

function Filters:Clamp()
    local total = #self.items
    if total == 0 then
        self.cursor = 1
        self.top = 1
        return
    end
    self.cursor = math.max(1, math.min(total, self.cursor or 1))
    local visible = self.visibleRows or ROW_COUNT
    self.top = math.max(1, math.min(self.top or 1, math.max(1, total - visible + 1)))
    if self.cursor < self.top then
        self.top = self.cursor
    elseif self.cursor > self.top + visible - 1 then
        self.top = self.cursor - visible + 1
    end
end

function Filters:Render()
    if not self:IsShown() then
        return
    end
    local theme = colors()
    local height = self.frame:GetHeight() or 0
    if self.layoutHeight ~= height or self.layoutScale ~= ns.Fonts:GetPercent() then
        self:Layout()
    end
    if self.itemsDirty or not self.items or #self.items == 0 then
        self.items = self:BuildItems()
        self.itemsDirty = false
    end
    if self.lastRenderEditing ~= self.editing then
        self.lastRenderEditing = self.editing
        for _, frame in ipairs(self.rows) do
            local render = rawget(frame, "render")
            if render then
                render.label = nil
            end
        end
    end
    self:Clamp()
    local visible = self.visibleRows or ROW_COUNT
    local noteText = "Changes are staged until applied.  Press A to apply.  Active: "
        .. tostring(ns.Auction:GetFilterSummary() or "defaults")
    if self.noteText ~= noteText then
        self.noteText = noteText
        self.note:SetText(noteText)
    end
    for index = 1, ROW_COUNT do
        local frame = self.rows[index]
        local itemIndex = self.top + index - 1
        local item = self.items[itemIndex]
        frame.itemIndex = itemIndex
        if frame.hovered then
            self.hoveredIndex = item and itemIndex or nil
        end
        if frame.valueHovered then
            self.hoveredLevelIndex = item and item.kind == "level" and itemIndex or nil
        end
        local render = rawget(frame, "render")
        if not render then
            render = {}
            frame.render = render
        end
        if index <= visible and item then
            local highlighted = itemIndex == self.cursor
            if render.shown ~= true then
                frame:Show()
                render.shown = true
            end
            if highlighted then
                ns.SetTextureColor(frame.bg, theme.tabActiveBg, 0.9)
                ns.SetTextureColor(frame.bar, theme.cursorBar, 1)
                if render.barShown ~= true then
                    frame.bar:Show()
                    render.barShown = true
                end
            else
                ns.SetTextureColor(frame.bg, theme.panelBg, 0.35)
                if render.barShown ~= false then
                    frame.bar:Hide()
                    render.barShown = false
                end
            end
            if render.item ~= item or render.label == nil then
                local label = item.label
                if item.kind == "toggle" or item.kind == "rarity" then
                    label = (item.checked and "[x] " or "[ ] ") .. label
                end
                local value = tostring(item.value or "")
                if item.kind == "level" and self.editing == item.which then
                    value = ""
                end
                render.item = item
                if render.label ~= label then
                    render.label = label
                    frame.label:SetText(label)
                end
                if render.value ~= value then
                    render.value = value
                    frame.value:SetText(value)
                end
            end
            setColor(frame.label, highlighted and (theme.selectedText or theme.text) or theme.text)
            setColor(frame.value, item.kind == "level" and theme.gold or theme.dim)
            if item.kind == "level" then
                frame.valueHit:ClearAllPoints()
                frame.valueHit:SetPoint("LEFT", S(VALUE_LEFT + 18), 0)
                frame.valueHit:SetSize(S(VALUE_WIDTH), frame:GetHeight())
                frame.valueHit:Show()
            else
                frame.valueHit:Hide()
                if self.hoveredLevelIndex == itemIndex then
                    self.hoveredLevelIndex = nil
                end
            end
        elseif render.shown ~= false then
            frame.valueHit:Hide()
            if frame.valueHovered then
                frame.valueHovered = false
                if self.hoveredLevelIndex == frame.itemIndex then
                    self.hoveredLevelIndex = nil
                end
            end
            frame:Hide()
            render.shown = false
        end
    end
    self:PositionEditor()
end

function Filters:Selected()
    return self.items[self.cursor]
end

function Filters:Move(delta)
    local total = #self.items
    if total == 0 then
        return
    end
    self.cursor = math.max(1, math.min(total, self.cursor + (delta or 1)))
    self.pendingG = false
    self:Render()
end

function Filters:ConsumeValueWheel()
    if not self._valueWheelAt then
        return false
    end
    local elapsed = ns.Compat.Now() - self._valueWheelAt
    self._valueWheelAt = nil
    return elapsed >= 0 and elapsed < 0.05
end

function Filters:AdjustStep()
    return ns.Compat.IsShiftDown and ns.Compat.IsShiftDown() and 5 or 1
end

function Filters:AdjustLevel(which, delta)
    local field = which == "min" and "minLevel" or "maxLevel"
    local maxLevel = ns.Filters.MAX_LEVEL or 1000
    local value = self.draft[field]
    if value == nil then
        if which == "min" then
            if delta > 0 then
                value = 1
            else
                return
            end
        elseif delta < 0 then
            value = maxLevel
        else
            return
        end
    else
        value = value + delta
    end
    value = math.max(1, math.min(maxLevel, value))
    local previous = self.draft[field]
    self.draft[field] = value
    local ok, err = ns.Filters.Validate(self.draft)
    if not ok then
        self.draft[field] = previous
        ns.UI:SetMessage(err or "Invalid level range.", true)
        return
    end
    self.itemsDirty = true
    local label = which == "min" and "Minimum level" or "Maximum level"
    ns.UI:SetMessage(label .. ": " .. tostring(value))
    self:Render()
    if ns.UI then
        ns.UI:FocusKeys()
    end
end

function Filters:IsEditingText()
    return self.editing ~= nil and self.editorFrame and self.editorFrame:IsShown()
end

function Filters:PositionEditor()
    if not self.editing then
        self.editorFrame:Hide()
        return
    end
    local itemIndex
    for index, item in ipairs(self.items) do
        if item.kind == "level" and item.which == self.editing then
            itemIndex = index
            break
        end
    end
    if not itemIndex then
        self.editorFrame:Hide()
        return
    end
    local rowIndex = itemIndex - (self.top or 1) + 1
    if rowIndex < 1 or rowIndex > (self.visibleRows or ROW_COUNT) then
        self.editorFrame:Hide()
        return
    end
    local firstTop = S(54)
    local rowHeight = S(23)
    self.editorFrame:ClearAllPoints()
    self.editorFrame:SetPoint("TOPLEFT", S(VALUE_LEFT + 18), -(firstTop + (rowIndex - 1) * rowHeight + S(1)))
    self.editorFrame:SetSize(S(VALUE_WIDTH), S(21))
    self.editorFrame:Show()
end

function Filters:BeginLevelEdit(which, initialText)
    local field = which == "min" and "minLevel" or "maxLevel"
    local initial = initialText
    if initial == nil then
        initial = self.draft[field] and tostring(self.draft[field]) or ""
    end
    self.editing = which
    self.editPreview = initial
    self.itemsDirty = true
    self:Render()
    self:PositionEditor()
    self.editorBox:SetText(initial)
    self.editorToken = (self.editorToken or 0) + 1
    local token = self.editorToken
    local selectAll = initialText == nil
    local function focus()
        if self.editorToken ~= token or not self:IsEditingText() then
            return
        end
        self.editorBox:SetFocus()
        if selectAll and self.editorBox.HighlightText then
            self.editorBox:HighlightText()
        elseif not selectAll and self.editorBox.SetCursorPosition then
            self.editorBox:SetCursorPosition(#initial)
        end
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, 0, focus)
        if ok then
            return
        end
    end
    focus()
end

function Filters:CloseLevelEditor(refocus)
    self.editorToken = (self.editorToken or 0) + 1
    self.editing = nil
    self.editPreview = nil
    self.itemsDirty = true
    if self.editorBox then
        self.editorBox:ClearFocus()
        self.editorBox:SetText("")
    end
    if self.editorFrame then
        self.editorFrame:Hide()
    end
    self:Render()
    if refocus and ns.UI then
        ns.UI:FocusKeys()
    end
end

function Filters:CommitLevelEdit()
    if not self.editing then
        return
    end
    local which = self.editing
    local field = which == "min" and "minLevel" or "maxLevel"
    local text = self.editorBox:GetText() or ""
    local value, err = ns.Filters.ParseLevel(text)
    if err then
        ns.UI:SetMessage(err, true)
        self:CloseLevelEditor(true)
        return
    end
    local previous = self.draft[field]
    self.draft[field] = value
    local ok, validateErr = ns.Filters.Validate(self.draft)
    if not ok then
        self.draft[field] = previous
        ns.UI:SetMessage(validateErr or "Invalid level range.", true)
    else
        local label = which == "min" and "Minimum level" or "Maximum level"
        ns.UI:SetMessage(label .. ": " .. (value and tostring(value) or "any"))
    end
    self:CloseLevelEditor(true)
end

function Filters:CancelLevelEdit(refocus)
    if not self.editing then
        return
    end
    self:CloseLevelEditor(refocus ~= false)
end

function Filters:EditingKey(token, raw, isRepeat)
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
        local maxLevel = ns.Filters.MAX_LEVEL or 1000
        local current = tonumber(self.editorBox:GetText() or "") or 0
        local nextValue = current + (token == "-" and -1 or 1)
        nextValue = math.max(1, math.min(maxLevel, nextValue))
        self.editorBox:SetText(tostring(nextValue))
        if self.editorBox.SetCursorPosition then
            self.editorBox:SetCursorPosition(#tostring(nextValue))
        end
        return true
    end
    local char = token
    if char == "Space" then
        char = " "
    elseif type(raw) == "string" and #raw == 1 then
        char = raw
    end
    if type(char) == "string" and #char == 1 and char:match("%d") then
        local text = (self.editorBox:GetText() or "") .. char
        if #text <= 4 then
            self.editorBox:SetText(text)
            if self.editorBox.SetCursorPosition then
                self.editorBox:SetCursorPosition(#text)
            end
        end
    end
    return true
end

function Filters:ToggleSelected()
    local item = self:Selected()
    if not item then
        return
    end
    if item.kind == "level" then
        self:BeginLevelEdit(item.which)
        return
    end
    if item.kind == "toggle" then
        self.draft[item.key] = not self.draft[item.key]
        self.itemsDirty = true
        self:Render()
        return
    end
    if item.kind == "rarity" then
        local selected = 0
        for _, def in ipairs(ns.Filters.Qualities()) do
            if self.draft.rarities[def.key] ~= false then
                selected = selected + 1
            end
        end
        local current = self.draft.rarities[item.key] ~= false
        if current and selected <= 1 then
            ns.UI:SetMessage("Keep at least one rarity selected.", true)
            return
        end
        self.draft.rarities[item.key] = not current
        self.itemsDirty = true
        ns.UI:SetMessage("")
        self:Render()
    end
end

function Filters:Apply()
    local ok, err = ns.Filters.Validate(self.draft)
    if not ok then
        ns.UI:SetMessage(err or "Invalid filters.", true)
        return
    end
    local applied, applyErr = ns.Auction:SetFilters(self.draft)
    if not applied then
        ns.UI:SetMessage(applyErr or "Could not apply filters.", true)
        return
    end
    self:Hide()
    ns.UI:SetMessage("Buy filters applied.")
    ns.UI:UpdateStatus()
end

function Filters:Clear()
    local applied, err = ns.Auction:ClearFilters()
    if not applied then
        ns.UI:SetMessage(err or "Could not clear filters.", true)
        return
    end
    self:Hide()
    ns.UI:SetMessage("Buy filters cleared.")
    ns.UI:UpdateStatus()
end

function Filters:Show()
    if not self.frame then
        return false
    end
    if not ns.Filters or not ns.Auction or not ns.Auction.GetFilters then
        return false
    end
    local applied = ns.Auction:GetFilters()
    if not applied then
        return false
    end
    if not self:IsShown() then
        self.previousMode = ns.UI and ns.UI.state and ns.UI.state.mode or nil
        if self.previousMode == "FILTERS" then
            self.previousMode = nil
        end
    end
    self.draft = ns.Filters.Copy(applied)
    self.editing = nil
    self.editPreview = nil
    self.itemsDirty = true
    self.cursor = 1
    self.top = 1
    self.pendingG = false
    if ns.UI and ns.UI.listHeader then
        ns.UI.listHeader:Hide()
    end
    if ns.UI and ns.UI.listArea then
        ns.UI.listArea:Hide()
    end
    self.frame:Show()
    if ns.UI then
        ns.UI.state.mode = "FILTERS"
        ns.UI:Refresh()
        ns.UI:FocusKeys()
    end
    return true
end

function Filters:Hide(skipRefresh)
    if not self.frame or not self:IsShown() then
        return
    end
    if self.editing then
        self:CloseLevelEditor(false)
    end
    self.frame:Hide()
    if ns.UI then
        if ns.UI.listHeader then
            ns.UI.listHeader:Show()
        end
        if ns.UI.listArea then
            ns.UI.listArea:Show()
        end
        if ns.UI.state and ns.UI.state.mode == "FILTERS" then
            local returnMode = self.previousMode
            if not returnMode or returnMode == "FILTERS" then
                returnMode = "NORMAL"
            end
            ns.UI.state.mode = returnMode
        end
        self.previousMode = nil
        if not skipRefresh then
            ns.UI:Refresh()
            ns.UI:FocusKeys()
        end
        ns.UI:UpdateStatus()
    end
end

function Filters:Key(token, isRepeat)
    if self.pendingG then
        self.pendingG = false
        if token == "g" then
            self.cursor = 1
            self.top = 1
            self:Render()
        end
        return true
    end
    if not self:IsEditingText() then
        local targetIndex = self.hoveredLevelIndex
        local target = targetIndex and self.items[targetIndex]
        if not (target and target.kind == "level") then
            targetIndex = self.cursor
            target = self.items[targetIndex]
        end
        if target and target.kind == "level" then
            if token == "i" or token == "e" then
                self.cursor = targetIndex
                self:BeginLevelEdit(target.which)
                return true
            elseif type(token) == "string" and token:match("^%d$") then
                self.cursor = targetIndex
                self:BeginLevelEdit(target.which, token)
                return true
            end
        end
    end
    if token == "-" or token == "=" or token == "+" then
        local item = self:Selected()
        if item and item.kind == "level" then
            self:AdjustLevel(item.which, (token == "-" and -1 or 1) * self:AdjustStep())
        end
        return true
    end
    if token == "Esc" or token == "q" or token == "Q" then
        self:Hide()
    elseif token == "j" or token == "s" or token == "Down" then
        self:Move(1)
    elseif token == "k" or token == "w" or token == "Up" then
        self:Move(-1)
    elseif token == "g" then
        self.pendingG = true
    elseif token == "G" or token == "End" then
        self.cursor = #self.items
        self:Render()
    elseif token == "Home" then
        self.cursor = 1
        self:Render()
    elseif token == "C-d" or token == "PageDown" then
        self:Move(self.visibleRows or 5)
    elseif token == "C-u" or token == "PageUp" then
        self:Move(-(self.visibleRows or 5))
    elseif token == "Enter" or token == "o" or token == "Space" then
        if not isRepeat then
            self:ToggleSelected()
        end
    elseif token == "A" then
        if not isRepeat then
            self:Apply()
        end
    elseif token == "C" then
        if not isRepeat then
            self:Clear()
        end
    elseif token == "Tab" or token == "d" or token == "l" then
        self:Hide(true)
        ns.UI:NextTab(1)
        ns.UI:FocusKeys()
    elseif token == "S-Tab" or token == "a" or token == "h" then
        self:Hide(true)
        ns.UI:NextTab(-1)
        ns.UI:FocusKeys()
    end
    return true
end
