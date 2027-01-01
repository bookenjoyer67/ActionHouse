local ADDON_NAME, ns = ...

local PluginManager = {}
PluginManager.__index = PluginManager

ns.UI = ns.UI or {}
ns.UI.PluginManager = PluginManager

local ROW_HEIGHT = 28
local MAX_VISIBLE = 14

local function S(value)
    return ns.Fonts:Scale(value)
end

local function currentTheme()
    return ns.Theme:Current()
end

local setColor = ns.SetTextColor

function PluginManager:New(host, parent)
    local self = setmetatable({}, PluginManager)
    self.host = host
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
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bar = row:CreateTexture(nil, "BORDER")
        row.bar:SetPoint("TOPLEFT")
        row.bar:SetPoint("BOTTOMLEFT")
        row.bar:SetWidth(3)

        row.label = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", S(12), 0)
        row.label:SetPoint("RIGHT", row, "RIGHT", -S(190), 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)

        row.note = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.note:SetPoint("RIGHT", -S(76), 0)
        row.note:SetWidth(S(150))
        row.note:SetJustifyH("RIGHT")
        row.note:SetWordWrap(false)

        row.value = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.value:SetPoint("RIGHT", -S(12), 0)
        row.value:SetWidth(S(56))
        row.value:SetJustifyH("RIGHT")
        row.value:SetWordWrap(false)

        row:SetScript("OnMouseDown", function(_, button)
            if not row.entryId then
                return
            end
            self.cursor = row.itemIndex
            if ns.Keys.IsRightClick(button) then
                self:Change(row.entryId)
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
    self.description:SetText("Enter/Space toggles a plugin. Disabled plugins receive no ActionHouse callbacks.")

    self.entries = {}
    self.cursor = 1
    self.top = 1
    self.visibleRows = 8
    self:ApplyTheme()
    return self
end

function PluginManager:IsShown()
    return self.frame and self.frame:IsShown()
end

function PluginManager:Show()
    self.frame:Show()
    self:Layout()
    self:Render()
end

function PluginManager:Hide()
    if self.frame then
        self.frame:Hide()
    end
end

function PluginManager:ContributionText(entry)
    local parts = {}
    if ns.Plugins:HasPage(entry) then
        parts[#parts + 1] = "Page"
    end
    if ns.Plugins:HasSettings(entry) then
        parts[#parts + 1] = "Settings"
    end
    return table.concat(parts, " + ")
end

function PluginManager:ApplyTheme()
    local c = currentTheme()
    if not c.panelBg then
        return
    end
    self.bg:SetColorTexture(c.panelBg[1], c.panelBg[2], c.panelBg[3], 0.98)
    for _, row in ipairs(self.rows) do
        row.bg:SetColorTexture(0, 0, 0, 0)
        row.bar:Hide()
        setColor(row.label, c.text)
        setColor(row.note, c.dim)
        setColor(row.value, c.gold)
    end
    setColor(self.description, c.dim)
    if self:IsShown() then
        self:Layout()
        self:Render()
    end
end

function PluginManager:Layout()
    local height = self.frame:GetHeight() or 0
    local bodyHeight = math.max(S(ROW_HEIGHT), height - S(26))
    self.visibleRows = math.max(1, math.min(MAX_VISIBLE, math.floor(bodyHeight / S(ROW_HEIGHT))))
    local maxTop = math.max(1, #self.entries - self.visibleRows + 1)
    if self.top > maxTop then
        self.top = maxTop
    end
    if self.top < 1 then
        self.top = 1
    end
end

function PluginManager:EnsureCursorVisible()
    local visible = self.visibleRows or 8
    if self.cursor < self.top then
        self.top = self.cursor
    elseif self.cursor >= self.top + visible then
        self.top = self.cursor - visible + 1
    end
end

function PluginManager:HandleWheel(delta)
    self:Scroll(delta > 0 and -2 or 2)
end

function PluginManager:Scroll(delta)
    local maxTop = math.max(1, #self.entries - (self.visibleRows or 8) + 1)
    self.top = math.max(1, math.min(maxTop, (self.top or 1) + delta))
    self:Render()
    if ns.UI then
        ns.UI:FocusKeys()
    end
end

function PluginManager:SetMessage(text, isError)
    if self.host and self.host.SetPageMessage then
        self.host:SetPageMessage(text, isError)
    end
end

function PluginManager:Change(id)
    local enabled = ns.Plugins:IsEnabled(id)
    local ok, message, callbackError = ns.Plugins:SetEnabled(id, not enabled)
    self:Render()
    self:SetMessage(message or "", not ok or callbackError == true)
end

function PluginManager:ToggleSelected()
    local entry = self.entries[self.cursor]
    if entry then
        self:Change(entry.id)
    end
end

function PluginManager:Move(delta)
    if #self.entries == 0 then
        return
    end
    self.cursor = math.max(1, math.min(#self.entries, self.cursor + delta))
    self:EnsureCursorVisible()
    self:Layout()
    self:Render()
end

function PluginManager:MoveTo(index)
    if #self.entries == 0 then
        return
    end
    self.cursor = math.max(1, math.min(#self.entries, index))
    self:EnsureCursorVisible()
    self:Layout()
    self:Render()
end

function PluginManager:SelectId(id)
    for index, entry in ipairs(self.entries) do
        if entry.id == id then
            self.cursor = index
            self:EnsureCursorVisible()
            self:Render()
            return true
        end
    end
    return false
end

function PluginManager:Render()
    local selected = self.entries[self.cursor]
    local selectedId = selected and selected.id
    self.entries = ns.Plugins:ManageableList()
    self.cursor = 1
    if selectedId then
        for index, entry in ipairs(self.entries) do
            if entry.id == selectedId then
                self.cursor = index
                break
            end
        end
    end
    self:Layout()

    local c = currentTheme()
    local rowHeight = S(ROW_HEIGHT)
    local bodyHeight = math.max(rowHeight, (self.frame:GetHeight() or 0) - S(26))
    for index, row in ipairs(self.rows) do
        local entryIndex = self.top + index - 1
        local entry = self.entries[entryIndex]
        if entry and (index - 1) * rowHeight < bodyHeight then
            row.itemIndex = entryIndex
            row.entryId = entry.id
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", S(2), -((index - 1) * rowHeight))
            row:SetPoint("TOPRIGHT", -S(2), -((index - 1) * rowHeight))
            row:SetHeight(rowHeight - S(2))
            row:Show()

            local enabled = ns.Plugins:IsEnabled(entry)
            row.label:SetText(entry.version ~= "" and (entry.name .. "  v" .. entry.version) or entry.name)
            row.note:SetText(self:ContributionText(entry))
            row.value:SetText(enabled and "On" or "Off")
            setColor(row.label, c.text)
            setColor(row.note, c.dim)
            setColor(row.value, enabled and c.gold or c.dim)
            if entryIndex == self.cursor then
                row.bg:SetColorTexture(c.cursorFill[1], c.cursorFill[2], c.cursorFill[3], c.cursorFill[4])
                row.bar:SetColorTexture(c.cursorBar[1], c.cursorBar[2], c.cursorBar[3], c.cursorBar[4])
                row.bar:Show()
            elseif row.hovered then
                row.bg:SetColorTexture(c.tabInactiveBg[1], c.tabInactiveBg[2], c.tabInactiveBg[3], 0.45)
                row.bar:Hide()
            else
                row.bg:SetColorTexture(0, 0, 0, 0)
                row.bar:Hide()
            end
        else
            row.itemIndex = nil
            row.entryId = nil
            row:Hide()
        end
    end

    local chosen = self.entries[self.cursor]
    if chosen then
        local description = chosen.description ~= "" and chosen.description or "No description."
        self.description:SetText(
            string.format(
                "%s is %s. %s  ·  Enter/Space toggles; disabled plugins receive no ActionHouse callbacks.",
                chosen.name,
                ns.Plugins:IsEnabled(chosen) and "enabled" or "disabled",
                description
            )
        )
    else
        self.description:SetText("No plugins available.")
    end
    setColor(self.description, c.dim)
end

function PluginManager:Key(token, isRepeat)
    local navigation = ns.Keys.Navigation(token)
    if navigation == "Down" then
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
        self:MoveTo(#self.entries)
    elseif token == "Enter" or token == "o" or token == "Space" or token == "Left" or token == "Right" then
        if not isRepeat then
            self:ToggleSelected()
        end
    end
    return true
end
