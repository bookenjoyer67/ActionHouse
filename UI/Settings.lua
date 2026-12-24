local ADDON_NAME, ns = ...

local SettingsPage = {}
SettingsPage.__index = SettingsPage

ns.UI = ns.UI or {}
ns.UI.SettingsPage = SettingsPage

local ROW_HEIGHT = 26
local MAX_VISIBLE = 18

local function S(value)
    return ns.Fonts:Scale(value)
end

local function currentTheme()
    return ns.Theme:Current()
end

local setColor = ns.SetTextColor

function SettingsPage:New(tools, parent, provider)
    local self = setmetatable({}, SettingsPage)
    self.tools = tools
    self.provider = provider or ns.Settings
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetAllPoints(parent)
    self.frame:EnableMouse(true)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()

    self.rows = {}
    for index = 1, MAX_VISIBLE do
        local row = CreateFrame("Frame", nil, self.frame)
        row:EnableMouse(true)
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
            if row.definition then
                self:Change(row.definition.id, nil, 1)
                if ns.UI then
                    ns.UI:FocusKeys()
                end
            end
        end)

        row:SetScript("OnMouseDown", function(_, button)
            if button ~= 1 or not row.itemIndex then
                return
            end
            if row.definition then
                self.cursor = row.itemIndex
                if row.definition.kind ~= "number" then
                    self:Activate()
                end
            elseif row.heading then
                self.cursor = row.itemIndex
            end
            self:Render()
            if ns.UI then
                ns.UI:FocusKeys()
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

    self.cursor = 1
    self.top = 1
    self.visibleRows = 8
    self.items = {}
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

function SettingsPage:IsShown()
    return self.frame and self.frame:IsShown()
end

function SettingsPage:Show()
    self.frame:Show()
    self:Layout()
    self:Render()
end

function SettingsPage:Hide()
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
    if self:IsShown() then
        self:Layout()
        self:Render()
    end
end

function SettingsPage:Layout()
    local height = self.frame:GetHeight() or 0
    local bodyHeight = math.max(S(ROW_HEIGHT), height - S(26))
    self.visibleRows = math.max(1, math.min(MAX_VISIBLE, math.floor(bodyHeight / S(ROW_HEIGHT))))
    if self.cursor < self.top then
        self.top = self.cursor
    elseif self.cursor >= self.top + self.visibleRows then
        self.top = self.cursor - self.visibleRows + 1
    end
    local maxTop = math.max(1, #self.items - self.visibleRows + 1)
    if self.top > maxTop then
        self.top = maxTop
    end
    if self.top < 1 then
        self.top = 1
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

function SettingsPage:OpenNumberPrompt(definition)
    local ui = ns.UI
    if not ui or not ui.prompt then
        return
    end
    ui.prompt:Open(definition.key .. " = ", tostring(self.provider:Get(definition.id) or ""), nil, function(text)
        self:Change(definition.id, text)
    end, function()
        return {}
    end, true)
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
        self:OpenNumberPrompt(definition)
    elseif definition.kind == "switch" or definition.kind == "choice" then
        self:Change(definition.id, nil, 1)
    end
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
    self:Layout()
    self:Render()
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
                row.bar:Hide()
                row.bg:SetColorTexture(0, 0, 0, 0)
            else
                local definition = item.definition
                local unavailable = self.provider:Unavailable(definition)
                local display = self.provider:Display(definition.id)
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
                else
                    row.bg:SetColorTexture(0, 0, 0, 0)
                    row.bar:Hide()
                end
            end
        else
            row.itemIndex = nil
            row.definition = nil
            row.heading = nil
            row:Hide()
        end
    end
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

function SettingsPage:Key(token, isRepeat)
    if token == "j" or token == "Down" then
        self:Move(1)
    elseif token == "k" or token == "Up" then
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
    elseif token == "Left" then
        local item = self.items[self.cursor]
        local definition = item and item.definition
        if definition and definition.kind ~= "action" then
            self:Change(definition.id, nil, -1)
        end
    elseif token == "Right" then
        local item = self.items[self.cursor]
        local definition = item and item.definition
        if definition and definition.kind ~= "action" then
            self:Change(definition.id, nil, 1)
        end
    end
    return true
end
