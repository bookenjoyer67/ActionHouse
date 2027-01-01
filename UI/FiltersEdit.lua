local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local Filters = ns.UI.Filters or {}
ns.UI.Filters = Filters

local internal = Filters.internal or {}
Filters.internal = internal

local ROW_COUNT = internal.ROW_COUNT
local VALUE_LEFT = internal.VALUE_LEFT
local VALUE_WIDTH = internal.VALUE_WIDTH
local S = internal.S
local isNumericItem = internal.isNumericItem
local releaseEditorKeyboardLater = internal.releaseEditorKeyboardLater

function Filters:ValidateDraft()
    if self.providerKind == "plugin" and self.provider and type(self.provider.validate) == "function" then
        local ok, valid, err = pcall(self.provider.validate, self.draft)
        if not ok then
            return false, tostring(valid)
        end
        if valid == false then
            return false, err
        end
        return true
    end
    return ns.Filters.Validate(self.draft)
end

function Filters:AdjustLevel(which, delta)
    local item = self:ItemForEdit(which)
    if not item then
        return
    end
    local field = self:FieldKey(item)
    local step = (tonumber(item.step) or 1) * (delta or 1)
    local minValue = tonumber(item.min) or 1
    local maxValue = tonumber(item.max) or (ns.Filters.MAX_LEVEL or 1000)
    local previous = self.draft[field]
    local value = previous
    if value == nil then
        if item.kind == "level" then
            if item.which == "min" then
                if step > 0 then
                    value = 1
                else
                    return
                end
            elseif step < 0 then
                value = maxValue
            else
                return
            end
        else
            value = 0
        end
    else
        value = value + step
    end
    value = math.max(minValue, math.min(maxValue, value))
    self.draft[field] = value
    local ok, err = self:ValidateDraft()
    if not ok then
        self.draft[field] = previous
        ns.UI:SetMessage(err or "Invalid filters.", true)
        return
    end
    self.itemsDirty = true
    local label = item.label or field
    local display = item.money and ns.Money.FormatShort(value) or tostring(value) .. tostring(item.suffix or "")
    ns.UI:SetMessage(label .. ": " .. display)
    self:Render()
    if ns.UI then
        ns.UI:FocusKeys()
    end
end

function Filters:IsEditingText()
    return self.editing ~= nil and self.editorFrame and self.editorFrame:IsShown()
end

function Filters:PositionEditor()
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
        if isNumericItem(item) and item.which == self.editing then
            itemIndex = index
            break
        end
    end
    if not itemIndex then
        hideEditor()
        return
    end
    local rowIndex = itemIndex - (self.top or 1) + 1
    if rowIndex < 1 or rowIndex > (self.visibleRows or ROW_COUNT) then
        hideEditor()
        return
    end
    local firstTop = S(54)
    local rowHeight = S(23)
    self.editorFrame:ClearAllPoints()
    self.editorFrame:SetPoint("TOPLEFT", S(VALUE_LEFT + 18), -(firstTop + (rowIndex - 1) * rowHeight + S(1)))
    self.editorFrame:SetSize(S(VALUE_WIDTH), S(21))
    self.editorFrame:Show()
    if ns.Gamepad then
        ns.Gamepad:SetFrameEnabled(self.editorBox, true)
    end
end

function Filters:BeginLevelEdit(which, initialText)
    local item = self:ItemForEdit(which)
    if not item then
        return
    end
    local field = self:FieldKey(item)
    local initial = initialText
    if initial == nil then
        local value = self.draft[field]
        if item.money then
            initial = value and tonumber(value) > 0 and ns.Money.Format(value) or ""
        else
            initial = value and tostring(value) or ""
        end
    end
    self.editing = which
    self.editPreview = initial
    self.itemsDirty = true
    self:Render()
    self:PositionEditor()
    self.editorBox:SetMaxLetters(item.money and 14 or item.maxDigits or (item.kind == "level" and 4 or 6))
    self.editorBox:SetText(initial)
    self.editorToken = (self.editorToken or 0) + 1
    ns.Keys.DeferEditorFocus(self, self.editorToken, self.editorBox, initialText == nil, initial)
end

function Filters:CloseLevelEditor(refocus)
    self.editorToken = (self.editorToken or 0) + 1
    self.editing = nil
    self.editPreview = nil
    self.itemsDirty = true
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

function Filters:CommitLevelEdit()
    if not self.editing then
        return
    end
    local which = self.editing
    local item = self:ItemForEdit(which)
    if not item then
        self:CloseLevelEditor(true)
        return
    end
    local field = self:FieldKey(item)
    local text = ns.Compat.Trim(self.editorBox:GetText() or "")
    local value, err
    if item.money then
        if text == "" then
            value = 0
        else
            value, err = ns.Money.Parse(text)
        end
    elseif item.kind == "level" then
        value, err = ns.Filters.ParseLevel(text)
    elseif text == "" then
        value = 0
    else
        value = tonumber(text)
        if not value then
            err = "Invalid number"
        else
            value = math.floor(value)
        end
    end
    if err then
        ns.UI:SetMessage(err, true)
        self:CloseLevelEditor(true)
        return
    end
    local minValue = tonumber(item.min)
    local maxValue = tonumber(item.max)
    if value ~= nil then
        if minValue and value < minValue then
            value = minValue
        elseif maxValue and value > maxValue then
            value = maxValue
        end
    end
    local previous = self.draft[field]
    self.draft[field] = value
    local ok, validateErr = self:ValidateDraft()
    if not ok then
        self.draft[field] = previous
        ns.UI:SetMessage(validateErr or "Invalid filters.", true)
    else
        local label = item.label or field
        local display
        if value == nil then
            display = "any"
        elseif item.money then
            display = ns.Money.FormatShort(value)
        else
            display = tostring(value) .. tostring(item.suffix or "")
        end
        ns.UI:SetMessage(label .. ": " .. display)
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
        local item = self:ItemForEdit(self.editing)
        local text = self.editorBox:GetText() or ""
        local current
        if item and item.money then
            current = ns.Money.Parse(text) or tonumber(text) or 0
        else
            current = tonumber(text) or 0
        end
        local step = item and tonumber(item.step) or 1
        local minValue = item and tonumber(item.min)
        local maxValue = item and tonumber(item.max) or (ns.Filters.MAX_LEVEL or 1000)
        local nextValue = current + (token == "-" and -step or step)
        if minValue then
            nextValue = math.max(minValue, nextValue)
        end
        nextValue = math.min(maxValue, nextValue)
        self.editorBox:SetText(tostring(nextValue))
        if self.editorBox.SetCursorPosition then
            self.editorBox:SetCursorPosition(#tostring(nextValue))
        end
        return true
    end
    local item = self:ItemForEdit(self.editing)
    local char = token
    if char == "Space" then
        char = " "
    elseif type(raw) == "string" and #raw == 1 then
        char = raw
    end
    local allowed = false
    if type(char) == "string" and #char == 1 then
        if item and item.money then
            allowed = char:match("^[%dGgSsCc%s]$") ~= nil
        else
            allowed = char:match("^%d$") ~= nil
        end
    end
    if allowed then
        local maxLength = item and (item.money and 14 or item.maxDigits or (item.kind == "level" and 4 or 6)) or 4
        local text = (self.editorBox:GetText() or "") .. char
        if #text <= maxLength then
            self.editorBox:SetText(text)
            if self.editorBox.SetCursorPosition then
                self.editorBox:SetCursorPosition(#text)
            end
        end
    end
    return true
end

function Filters:CycleChoice(item, delta)
    local options = item.options or {}
    if #options == 0 then
        return
    end
    local index = 1
    for position, option in ipairs(options) do
        if option.value == self.draft[item.field] then
            index = position
            break
        end
    end
    index = index + (delta or 1)
    if index > #options then
        index = 1
    elseif index < 1 then
        index = #options
    end
    self.draft[item.field] = options[index].value
    self.itemsDirty = true
    self:Render()
end

function Filters:ToggleSelected()
    local item = self:Selected()
    if not item then
        return
    end
    if isNumericItem(item) then
        self:BeginLevelEdit(item.which)
        return
    end
    if item.kind == "toggle" then
        self.draft[item.key] = not self.draft[item.key]
        self.itemsDirty = true
        self:Render()
        return
    end
    if item.kind == "choice" then
        self:CycleChoice(item, 1)
        return
    end
    if item.kind == "multi" then
        local group = type(self.draft[item.group]) == "table" and self.draft[item.group] or {}
        local selected = 0
        for _, value in pairs(group) do
            if value ~= false then
                selected = selected + 1
            end
        end
        local current = group[item.key] ~= false
        if current and selected <= 1 then
            ns.UI:SetMessage("Keep at least one option selected.", true)
            return
        end
        group[item.key] = not current
        self.draft[item.group] = group
        self.itemsDirty = true
        ns.UI:SetMessage("")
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
    local ok, err = self:ValidateDraft()
    if not ok then
        ns.UI:SetMessage(err or "Invalid filters.", true)
        return
    end
    if self.providerKind == "plugin" and self.provider then
        local pcallOk, applied, applyErr = pcall(self.provider.set, self.draft)
        if not pcallOk then
            ns.UI:SetMessage("Could not apply filters: " .. tostring(applied), true)
            return
        end
        if applied == false then
            ns.UI:SetMessage(applyErr or "Could not apply filters.", true)
            return
        end
        ns.UI:RefreshPluginMainTabData()
        self:Hide()
        ns.UI:SetMessage((self.provider.title or "Deal Finder") .. " applied.")
        ns.UI:UpdateStatus()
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
    if self.providerKind == "plugin" and self.provider then
        local pcallOk, applied, err = pcall(self.provider.clear or self.provider.set, {})
        if not pcallOk then
            ns.UI:SetMessage("Could not clear filters: " .. tostring(applied), true)
            return
        end
        if applied == false then
            ns.UI:SetMessage(err or "Could not clear filters.", true)
            return
        end
        ns.UI:RefreshPluginMainTabData()
        self:Hide()
        ns.UI:SetMessage((self.provider.title or "Deal Finder") .. " cleared.")
        ns.UI:UpdateStatus()
        return
    end
    local applied, err = ns.Auction:ClearFilters()
    if not applied then
        ns.UI:SetMessage(err or "Could not clear filters.", true)
        return
    end
    self:Hide()
    ns.UI:SetMessage("Buy filters cleared.")
    ns.UI:UpdateStatus()
end
