local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local Filters = ns.UI.Filters or {}
Filters.__index = Filters
ns.UI.Filters = Filters

local internal = Filters.internal or {}
Filters.internal = internal

local ROW_COUNT = 11
local VALUE_LEFT = 220
local VALUE_WIDTH = 80

local function S(value)
    return ns.Fonts:Scale(value)
end

local colors = ns.Theme.Current

local setColor = ns.SetTextColor

local function isNumericItem(item)
    return item ~= nil and (item.kind == "level" or item.kind == "number")
end

local function copyFilterTable(source)
    if type(source) ~= "table" then
        return source
    end
    local copy = {}
    for key, value in pairs(source) do
        if type(value) == "table" then
            local nested = {}
            for nestedKey, nestedValue in pairs(value) do
                nested[nestedKey] = nestedValue
            end
            copy[key] = nested
        else
            copy[key] = value
        end
    end
    return copy
end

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
internal.ROW_COUNT = ROW_COUNT
internal.VALUE_LEFT = VALUE_LEFT
internal.VALUE_WIDTH = VALUE_WIDTH
internal.S = S
internal.isNumericItem = isNumericItem
internal.copyFilterTable = copyFilterTable
internal.releaseEditorKeyboardLater = releaseEditorKeyboardLater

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
        row.valueHovered = false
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
            if item and isNumericItem(item) then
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
            if item and isNumericItem(item) then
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
            if row.itemIndex and self.items[row.itemIndex] and isNumericItem(self.items[row.itemIndex]) then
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
            if not item or not isNumericItem(item) then
                return
            end
            self.cursor = row.itemIndex
            self:AdjustLevel(item.which, (delta > 0 and 1 or -1) * self:AdjustStep())
        end)
        row.valueHit:SetScript("OnMouseDown", function(_, button)
            if not row.itemIndex then
                return
            end
            self.cursor = row.itemIndex
            self:Render()
            if ns.Keys.IsRightClick(button) then
                local item = self.items[row.itemIndex]
                if item and isNumericItem(item) then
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
            if row.valueHovered == true then
                return
            end
            if self.editing then
                self:CommitLevelEdit()
            end
            local itemIndex = (self.top or 1) + index - 1
            local item = self.items[itemIndex]
            self.cursor = itemIndex
            if ns.Keys.IsRightClick(button) and item then
                if isNumericItem(item) then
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
            if row.valueHovered == true then
                return
            end
            local itemIndex = (self.top or 1) + index - 1
            local item = self.items[itemIndex]
            if self.editing then
                self:CommitLevelEdit()
                itemIndex = (self.top or 1) + index - 1
                item = self.items[itemIndex]
            end
            if not item or not isNumericItem(item) then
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

function Filters:NumberDisplay(field, value)
    value = tonumber(value)
    if value == nil or (field.zeroIsAny and value == 0) then
        return "any"
    end
    if field.money then
        return ns.Money.FormatShort(value)
    end
    return tostring(value) .. tostring(field.suffix or "")
end

function Filters:ChoiceDisplay(field, value)
    for _, option in ipairs(field.options or {}) do
        if option.value == value then
            return option.label
        end
    end
    return tostring(value or "")
end

function Filters:BuildPluginItems()
    local draft = self.draft or {}
    local items = {}
    for _, field in ipairs(self.provider and self.provider.fields or {}) do
        if field.kind == "multi" then
            local group = type(draft[field.id]) == "table" and draft[field.id] or {}
            for _, option in ipairs(field.options or {}) do
                items[#items + 1] = {
                    kind = "multi",
                    group = field.id,
                    key = option.value,
                    label = field.label .. "  ·  " .. option.label,
                    checked = group[option.value] ~= false,
                }
            end
        elseif field.kind == "choice" then
            items[#items + 1] = {
                kind = "choice",
                field = field.id,
                label = field.label,
                options = field.options,
                value = self:ChoiceDisplay(field, draft[field.id]),
            }
        elseif field.kind == "toggle" then
            items[#items + 1] = {
                kind = "toggle",
                key = field.id,
                label = field.label,
                checked = draft[field.id] == true,
            }
        elseif field.kind == "number" then
            local value = draft[field.id]
            items[#items + 1] = {
                kind = "number",
                which = field.id,
                field = field.id,
                label = field.label,
                value = self:NumberDisplay(field, value),
                min = field.min,
                max = field.max,
                step = field.step,
                money = field.money == true,
                zeroIsAny = field.zeroIsAny == true,
                suffix = field.suffix,
                maxDigits = field.maxDigits or (field.money and 14 or 6),
            }
        end
    end
    return items
end

function Filters:BuildItems()
    if self.providerKind == "plugin" and self.provider then
        return self:BuildPluginItems()
    end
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
    local activeText
    if self.providerKind == "plugin" and self.provider and type(self.provider.summary) == "function" then
        local ok, value = pcall(self.provider.summary, self.provider.get and self.provider.get() or self.draft)
        activeText = ok and value or "defaults"
    else
        activeText = ns.Auction:GetFilterSummary()
    end
    local noteText = "Changes are staged until applied.  Press A to apply.  Active: "
        .. tostring(activeText or "defaults")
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
            self.hoveredLevelIndex = item and isNumericItem(item) and itemIndex or nil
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
                if item.kind == "toggle" or item.kind == "rarity" or item.kind == "multi" then
                    label = (item.checked and "[x] " or "[ ] ") .. label
                end
                local value = tostring(item.value or "")
                if isNumericItem(item) and self.editing == item.which then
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
            setColor(frame.value, isNumericItem(item) and theme.gold or theme.dim)
            if isNumericItem(item) then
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

function Filters:AdjustStep()
    return ns.Compat.IsShiftDown and ns.Compat.IsShiftDown() and 5 or 1
end

function Filters:ItemForEdit(which)
    for _, item in ipairs(self.items or {}) do
        if isNumericItem(item) and item.which == which then
            return item
        end
    end
    return nil
end

function Filters:FieldKey(item)
    if item.kind == "level" then
        return item.which == "min" and "minLevel" or "maxLevel"
    end
    return item.field or item.which
end
