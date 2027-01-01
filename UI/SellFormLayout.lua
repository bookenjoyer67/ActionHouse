local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local SellForm = ns.UI.SellForm or {}
SellForm.__index = SellForm
ns.UI.SellForm = SellForm

local internal = SellForm.internal or {}
SellForm.internal = internal

local FIELD_LINE_HEIGHT = 20
local MAX_FIELDS = 6
local MAX_PROGRESS_ROWS = 5
local PROGRESS_ROW_HEIGHT = 17
local PROGRESS_ROW_START = -34
local PROGRESS_PANEL_TOP = -216
local PROGRESS_PANEL_HEIGHT = 124
local DURATION_OPTION_WIDTH = 48
local DURATION_OPTION_HEIGHT = 18
local DURATION_OPTION_GAP = 4
local PRICE_PART_WIDTH = 58
local PRICE_PART_HEIGHT = 18
local PRICE_PART_GAP = 4
local PRICE_PARTS = {
    { key = "gold", copper = 10000, icon = "Interface\\MoneyFrame\\UI-GoldIcon" },
    { key = "silver", copper = 100, icon = "Interface\\MoneyFrame\\UI-SilverIcon" },
    { key = "copper", copper = 1, icon = "Interface\\MoneyFrame\\UI-CopperIcon" },
}
local DEFAULT_FOOTER =
    "j/k select   h/l price value   +/- adjust   i/e type price   Enter save/post   Esc back"
local COLORS = ns.Theme:Current()

local function S(value)
    return ns.Fonts:Scale(value)
end

local function zoomWheel(delta)
    return ns.UI and ns.UI.HandleZoomWheel and ns.UI:HandleZoomWheel(delta)
end

local function moneyParts(copper)
    copper = math.max(0, math.floor(tonumber(copper) or 0))
    return {
        gold = math.floor(copper / 10000),
        silver = math.floor((copper % 10000) / 100),
        copper = copper % 100,
    }
end

local function firstPricePart(copper)
    copper = math.max(0, math.floor(tonumber(copper) or 0))
    if math.floor(copper / 10000) > 0 then
        return "gold"
    end
    if math.floor((copper % 10000) / 100) > 0 then
        return "silver"
    end
    if copper % 100 > 0 then
        return "copper"
    end
    return "gold"
end

local function pricePartValue(key, text)
    local value = math.floor(tonumber(text) or 0)
    if key == "silver" or key == "copper" then
        return math.max(0, math.min(99, value))
    end
    return math.max(0, value)
end

internal.MAX_FIELDS = MAX_FIELDS
internal.MAX_PROGRESS_ROWS = MAX_PROGRESS_ROWS
internal.PRICE_PARTS = PRICE_PARTS
internal.DEFAULT_FOOTER = DEFAULT_FOOTER
internal.COLORS = COLORS
internal.moneyParts = moneyParts
internal.firstPricePart = firstPricePart
internal.pricePartValue = pricePartValue

function SellForm:StyleButton(button)
    local color = button.kind == "post" and COLORS.green or COLORS.red
    if button.disabled then
        color = COLORS.dim
    end
    local alpha
    if button.disabled then
        alpha = 0.1
    else
        alpha = button.hover and 0.34 or 0.18
    end
    button.bg:SetColorTexture(color[1], color[2], color[3], alpha)
    button.label:SetTextColor(color[1], color[2], color[3])
end

function SellForm:StylePricePart(part, rowIndex)
    if not part then
        return
    end
    local form = self.form
    local posting = ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting()
    local selected = form and form.selected == rowIndex
    local focused = selected and self.priceFocus == part.key
    local editing = self.input and self.input.row == rowIndex and self.input.part == part.key
    local selectedText = editing and self.input.replace
    local color
    local alpha
    if posting then
        color = COLORS.dim
        alpha = 0.08
    elseif editing then
        color = COLORS.gold
        alpha = selectedText and 0.18 or 0.36
    elseif focused then
        color = COLORS.gold
        alpha = part.hover and 0.36 or 0.26
    elseif part.hover then
        color = COLORS.gold
        alpha = 0.18
    else
        color = COLORS.text
        alpha = selected and 0.12 or 0.06
    end
    part.bg:SetColorTexture(color[1], color[2], color[3], alpha)
    if selectedText then
        local width = part.label.GetStringWidth and part.label:GetStringWidth() or (#part.label:GetText() * 6)
        local height = math.max(10, (part:GetHeight() or 18) - 4)
        part.selection:ClearAllPoints()
        part.selection:SetPoint("CENTER", part.label, "CENTER", 0, 0)
        part.selection:SetSize(math.min(math.max(8, (part:GetWidth() or 58) - 18), width + 4), height)
        part.selection:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.78)
        part.selection:Show()
        part.label:SetTextColor(COLORS.bg[1], COLORS.bg[2], COLORS.bg[3])
    else
        part.selection:Hide()
        part.label:SetTextColor(color[1], color[2], color[3])
    end
end

function SellForm:StyleDurationOption(option)
    local form = self.form
    local field = form and form.fields and form.fields[2]
    local selected = field and field.kind == "duration" and field.value == option.value
    local posting = ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting()
    option.selected = selected and true or false
    local color
    local alpha
    if posting then
        color = COLORS.dim
        alpha = 0.08
    elseif selected then
        color = COLORS.gold
        alpha = option.hover and 0.36 or 0.26
    else
        color = option.hover and COLORS.gold or COLORS.text
        alpha = option.hover and 0.18 or 0.06
    end
    option.bg:SetColorTexture(color[1], color[2], color[3], alpha)
    option.label:SetTextColor(color[1], color[2], color[3])
end

function SellForm:CreateButton(kind, label, onClick)
    local template = kind == "post" and "InsecureActionButtonTemplate" or nil
    local button = CreateFrame("Button", nil, self.frame, template)
    button.kind = kind
    button.disabled = false
    button:EnableMouse(true)
    if button.RegisterForClicks then
        button:RegisterForClicks("LeftButtonUp")
    end
    if button.SetFrameLevel then
        button:SetFrameLevel(self.frame:GetFrameLevel() + 2)
    end
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetAllPoints()
    button.label = ns.Fonts:Create(button, "ARTWORK", "GameFontNormalSmall")
    button.label:SetAllPoints()
    button.label:SetJustifyH("CENTER")
    button.label:SetJustifyV("MIDDLE")
    button.label:SetText(label)
    if kind == "post" then
        if button.SetAttribute then
            button:SetAttribute("useOnKeyDown", false)
            button:SetAttribute("type", "macro")
            button:SetAttribute("macrotext", '/run ActionHouseVimFrame:ProtectedClick("post")')
        end
    else
        button:SetScript("OnClick", function(_, mouseButton)
            if mouseButton == "RightButton" or mouseButton == 2 then
                return
            end
            if button.disabled then
                return
            end
            onClick()
        end)
    end
    button:SetScript("OnMouseDown", function()
        button.hover = true
        self:StyleButton(button)
    end)
    button:SetScript("OnMouseUp", function()
        self:StyleButton(button)
    end)
    button:SetScript("OnEnter", function()
        button.hover = true
        self:StyleButton(button)
    end)
    button:SetScript("OnLeave", function()
        button.hover = nil
        self:StyleButton(button)
    end)
    self:StyleButton(button)
    if ns.UI and ns.UI.BindKeyFocus then
        ns.UI:BindKeyFocus(button)
    end
    return button
end

function SellForm:New(parent)
    local self = setmetatable({}, SellForm)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetSize(620, 410)
    self.frame:SetPoint("CENTER", parent, "CENTER", 0, 20)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 50)
    self.frame:EnableMouse(true)
    self.frame:Hide()
    self.priceFocus = "copper"
    self.priceFocusManual = false
    self.hoveredPart = nil
    self.input = nil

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
    self.title:SetText("Post auction")
    self.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])

    self.itemLine = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlight")
    self.itemLine:SetPoint("TOPLEFT", 16, -42)
    self.itemLine:SetPoint("TOPRIGHT", -16, -42)
    self.itemLine:SetJustifyH("LEFT")
    self.itemLine:SetWordWrap(false)
    self.itemLine:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])

    self.viewport = CreateFrame("Frame", nil, self.frame)
    self.viewport:EnableMouse(true)
    if self.viewport.SetClipsChildren then
        self.viewport:SetClipsChildren(true)
    end
    if self.viewport.EnableMouseWheel then
        self.viewport:EnableMouseWheel(true)
    end
    self.viewport:SetScript("OnMouseWheel", function(_, delta)
        if zoomWheel(delta) then
            return
        end
        self:ScrollViewport(-(tonumber(delta) or 0) * S(20))
    end)
    if ns.UI and ns.UI.BindKeyFocus then
        ns.UI:BindKeyFocus(self.viewport)
    end
    self.scroll = 0

    self.fields = {}
    for index = 1, MAX_FIELDS do
        local row = CreateFrame("Frame", nil, self.viewport)
        row:SetPoint("TOPLEFT", 22, -70 - ((index - 1) * FIELD_LINE_HEIGHT))
        row:SetPoint("TOPRIGHT", -22, -70 - ((index - 1) * FIELD_LINE_HEIGHT))
        row:SetHeight(FIELD_LINE_HEIGHT)
        row:EnableMouse(true)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetColorTexture(0, 0, 0, 0)
        row.label = ns.Fonts:Create(row, "ARTWORK", "ChatFontNormal")
        row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.label:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
        row.label:SetHeight(FIELD_LINE_HEIGHT)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        row:SetScript("OnMouseDown", function(_, button)
            if button ~= nil and not ns.Keys.IsLeftClick(button) then
                return
            end
            local form = self.form
            if not form or not form.fields or not form.fields[index] then
                return
            end
            if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
                return
            end
            if self.input then
                self:ApplyInput()
                self.input = nil
            end
            form.selected = index
            self.ensureSelected = true
            self:Render()
            self:EditSelected()
        end)
        row:SetScript("OnEnter", function()
            row.hover = true
            self:StyleFieldRow(row, index)
        end)
        row:SetScript("OnLeave", function()
            row.hover = nil
            self:StyleFieldRow(row, index)
        end)
        if row.EnableMouseWheel then
            row:EnableMouseWheel(true)
        end
        row:SetScript("OnMouseWheel", function(_, delta)
            if zoomWheel(delta) then
                return
            end
            local form = self.form
            local field = form and form.fields and form.fields[index]
            if self.input then
                self:ApplyInput()
                self.input = nil
            end
            if field and field.kind == "money" then
                self:AdjustPart(index, "copper", delta)
            else
                self:AdjustRow(index, delta)
            end
        end)
        row:Hide()
        if ns.UI and ns.UI.BindKeyFocus then
            ns.UI:BindKeyFocus(row)
        end
        self.fields[index] = row
    end

    self.priceParts = {}
    for index, row in ipairs(self.fields) do
        local parts = {}
        for _, definition in ipairs(PRICE_PARTS) do
            local part = CreateFrame("Frame", nil, row)
            part.key = definition.key
            part.copper = definition.copper
            part:EnableMouse(true)
            if part.SetFrameLevel then
                part:SetFrameLevel(row:GetFrameLevel() + 1)
            end
            part.bg = part:CreateTexture(nil, "BACKGROUND")
            part.bg:SetAllPoints()
            part.selection = part:CreateTexture(nil, "BORDER")
            part.selection:Hide()
            part.icon = part:CreateTexture(nil, "ARTWORK")
            part.icon:SetTexture(definition.icon)
            part.icon:SetPoint("RIGHT", part, "RIGHT", -3, 0)
            part.label = ns.Fonts:Create(part, "ARTWORK", "ChatFontNormal")
            part.label:SetPoint("LEFT", part, "LEFT", 4, 0)
            part.label:SetPoint("RIGHT", part, "RIGHT", -20, 0)
            part.label:SetJustifyH("CENTER")
            part.label:SetJustifyV("MIDDLE")
            part:SetScript("OnMouseDown", function(_, button)
                if button ~= nil and not ns.Keys.IsLeftClick(button) then
                    return
                end
                local form = self.form
                if not form or not form.fields or not form.fields[index] then
                    return
                end
                if form.fields[index].kind ~= "money" then
                    return
                end
                if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
                    return
                end
                self:BeginInput(index, part.key)
            end)
            part:SetScript("OnEnter", function()
                part.hover = true
                self.hoveredPart = { row = index, part = part.key }
                self:StylePricePart(part, index)
            end)
            part:SetScript("OnLeave", function()
                part.hover = nil
                if
                    self.hoveredPart
                    and self.hoveredPart.row == index
                    and self.hoveredPart.part == part.key
                then
                    self.hoveredPart = nil
                end
                self:StylePricePart(part, index)
            end)
            if part.EnableMouseWheel then
                part:EnableMouseWheel(true)
            end
            part:SetScript("OnMouseWheel", function(_, delta)
                if zoomWheel(delta) then
                    return
                end
                if self.input then
                    self:ApplyInput()
                    self.input = nil
                end
                self:AdjustPart(index, part.key, delta)
            end)
            if ns.UI and ns.UI.BindKeyFocus then
                ns.UI:BindKeyFocus(part)
            end
            parts[#parts + 1] = part
            part:Hide()
        end
        self.priceParts[index] = parts
    end

    self.durationOptions = {}
    local durationRow = self.fields[2]
    for value = 1, 3 do
        local optionValue = value
        local option = CreateFrame("Frame", nil, durationRow)
        option.value = optionValue
        option:EnableMouse(true)
        if option.SetFrameLevel then
            option:SetFrameLevel(durationRow:GetFrameLevel() + 1)
        end
        option.bg = option:CreateTexture(nil, "BACKGROUND")
        option.bg:SetAllPoints()
        option.label = ns.Fonts:Create(option, "ARTWORK", "ChatFontNormal")
        option.label:SetAllPoints()
        option.label:SetJustifyH("CENTER")
        option.label:SetJustifyV("MIDDLE")
        option:SetScript("OnMouseDown", function(_, button)
            if button ~= nil and not ns.Keys.IsLeftClick(button) then
                return
            end
            local form = self.form
            if not form or not form.fields or not form.fields[2] then
                return
            end
            if form.fields[2].kind ~= "duration" then
                return
            end
            if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
                return
            end
            form.selected = 2
            self:SetDuration(optionValue)
        end)
        option:SetScript("OnEnter", function()
            option.hover = true
            self:StyleDurationOption(option)
        end)
        option:SetScript("OnLeave", function()
            option.hover = nil
            self:StyleDurationOption(option)
        end)
        if option.EnableMouseWheel then
            option:EnableMouseWheel(true)
        end
        option:SetScript("OnMouseWheel", function(_, delta)
            if zoomWheel(delta) then
                return
            end
            local form = self.form
            if not form or not form.fields or not form.fields[2] or form.fields[2].kind ~= "duration" then
                return
            end
            if self.input then
                self:ApplyInput()
                self.input = nil
            end
            self:AdjustRow(2, delta)
        end)
        if ns.UI and ns.UI.BindKeyFocus then
            ns.UI:BindKeyFocus(option)
        end
        self.durationOptions[value] = option
    end

    self.summary = ns.Fonts:Create(self.viewport, "ARTWORK", "GameFontHighlightSmall")
    self.summary:SetPoint("TOPLEFT", 22, -70 - (MAX_FIELDS * FIELD_LINE_HEIGHT) - 4)
    self.summary:SetPoint("TOPRIGHT", -22, -70 - (MAX_FIELDS * FIELD_LINE_HEIGHT) - 4)
    self.summary:SetJustifyH("LEFT")
    self.summary:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])

    self.priceHint = ns.Fonts:Create(self.viewport, "ARTWORK", "GameFontHighlightSmall")
    self.priceHint:SetJustifyH("LEFT")
    self.priceHint:SetWordWrap(false)
    self.priceHint:SetText("Type a value, then press Tab to go to the next box.")
    self.priceHint:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    self.priceHint:Hide()

    self.progress = CreateFrame("Frame", nil, self.viewport)
    self.progress:SetPoint("TOPLEFT", 22, PROGRESS_PANEL_TOP)
    self.progress:SetPoint("TOPRIGHT", -22, PROGRESS_PANEL_TOP)
    self.progress:SetHeight(PROGRESS_PANEL_HEIGHT)
    self.progress:Hide()

    self.progressTitle = ns.Fonts:Create(self.progress, "ARTWORK", "GameFontHighlightSmall")
    self.progressTitle:SetPoint("TOPLEFT", 0, 0)
    self.progressTitle:SetPoint("TOPRIGHT", 0, 0)
    self.progressTitle:SetJustifyH("LEFT")
    self.progressTitle:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])

    self.progressBar = CreateFrame("Frame", nil, self.progress)
    self.progressBar:SetPoint("TOPLEFT", 0, -22)
    self.progressBar:SetPoint("TOPRIGHT", 0, -22)
    self.progressBar:SetHeight(6)
    self.progressBarBg = self.progressBar:CreateTexture(nil, "BACKGROUND")
    self.progressBarBg:SetAllPoints()
    self.progressBarBg:SetColorTexture(COLORS.progressBg[1], COLORS.progressBg[2], COLORS.progressBg[3], 1)
    self.progressBarFill = self.progressBar:CreateTexture(nil, "ARTWORK")
    self.progressBarFill:SetPoint("TOPLEFT", self.progressBar, "TOPLEFT", 0, 0)
    self.progressBarFill:SetPoint("BOTTOMLEFT", self.progressBar, "BOTTOMLEFT", 0, 0)
    self.progressBarFill:SetWidth(1)
    self.progressBarFill:SetColorTexture(COLORS.progressFill[1], COLORS.progressFill[2], COLORS.progressFill[3], 1)
    self.progressBar:Hide()

    self.progressRows = {}
    for index = 1, MAX_PROGRESS_ROWS do
        local offset = PROGRESS_ROW_START - ((index - 1) * PROGRESS_ROW_HEIGHT)
        local row = CreateFrame("Frame", nil, self.progress)
        row:SetPoint("TOPLEFT", self.progress, "TOPLEFT", 0, offset)
        row:SetPoint("TOPRIGHT", self.progress, "TOPRIGHT", 0, offset)
        row:SetHeight(14)

        row.text = ns.Fonts:Create(row, "ARTWORK", "ChatFontNormal")
        row.text:SetPoint("LEFT", 0, 0)
        row.text:SetWidth(330)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)

        row:Hide()
        self.progressRows[index] = row
    end

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", 16, 48)
    self.footer:SetText(DEFAULT_FOOTER)
    self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])

    self.cancelButton = self:CreateButton("cancel", "Close", function()
        self:CancelOrClose()
    end)
    self.postButton = self:CreateButton("post", "Post Auction", function()
        self:Post()
    end)
    if ns.UI and ns.UI.BindKeyFocus then
        ns.UI:BindKeyFocus(self.frame)
    end

    self:Layout()
    self:UpdateButtons(false)
    return self
end

function SellForm:Layout()
    if not self.frame then
        return
    end
    local parent = self.frame:GetParent()
    local parentWidth = parent and parent.GetWidth and parent:GetWidth() or 0
    local parentHeight = parent and parent.GetHeight and parent:GetHeight() or 0
    local width = S(620)
    local height = S(410)
    if parentWidth and parentWidth > 0 then
        width = math.min(width, math.max(1, parentWidth - S(20)))
    end
    if parentHeight and parentHeight > 0 then
        height = math.min(height, math.max(1, parentHeight - S(20)))
    end
    self.frame:SetSize(width, height)

    local side = S(22)
    local innerWidth = math.max(1, width - side * 2)
    local rowTextWidth = math.max(1, innerWidth)

    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", S(16), -S(14))
    self.itemLine:ClearAllPoints()
    self.itemLine:SetPoint("TOPLEFT", S(16), -S(42))
    self.itemLine:SetPoint("TOPRIGHT", -S(16), -S(42))

    local viewportTop = S(66)
    local viewportBottom = S(62)
    local viewportHeight = math.max(1, height - viewportTop - viewportBottom)
    self.viewport:ClearAllPoints()
    self.viewport:SetPoint("TOPLEFT", 0, -viewportTop)
    self.viewport:SetPoint("TOPRIGHT", 0, -viewportTop)
    self.viewport:SetPoint("BOTTOMLEFT", 0, viewportBottom)
    self.viewport:SetPoint("BOTTOMRIGHT", 0, viewportBottom)

    local fieldLineHeight = S(FIELD_LINE_HEIGHT)
    local contentHeight = S(274)
    self.maxScroll = math.max(0, contentHeight - viewportHeight)
    self.scroll = math.max(0, math.min(self.maxScroll, self.scroll or 0))
    local form = self.form
    local selected = form and form.fields and tonumber(form.selected) or 0
    local resized = self.lastViewportHeight and math.abs(self.lastViewportHeight - viewportHeight) > 0.01
    if self.ensureSelected or resized then
        if selected and selected > 0 then
            local rowTop = (selected - 1) * fieldLineHeight
            local rowBottom = rowTop + fieldLineHeight
            if rowTop < self.scroll then
                self.scroll = rowTop
            elseif rowBottom > self.scroll + viewportHeight then
                self.scroll = rowBottom - viewportHeight
            end
            self.scroll = math.max(0, math.min(self.maxScroll, self.scroll))
        end
        self.ensureSelected = false
    end
    self.lastViewportHeight = viewportHeight
    local scroll = self.scroll

    for index, row in ipairs(self.fields) do
        local y = -((index - 1) * fieldLineHeight + scroll)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.viewport, "TOPLEFT", side, y)
        row:SetPoint("TOPRIGHT", self.viewport, "TOPRIGHT", -side, y)
        row:SetHeight(fieldLineHeight)
        row.label:ClearAllPoints()
        row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.label:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
        row.label:SetHeight(fieldLineHeight)
    end

    local labelArea = math.min(S(120), innerWidth * 0.45)
    local partHeight = S(PRICE_PART_HEIGHT)
    local partGap = S(PRICE_PART_GAP)
    local partWidth = math.min(S(PRICE_PART_WIDTH), math.max(1, (innerWidth - labelArea - (2 * partGap)) / 3))
    for index, row in ipairs(self.fields) do
        for partIndex, part in ipairs(self.priceParts[index] or {}) do
            part:SetSize(partWidth, partHeight)
            if part.icon then
                part.icon:SetSize(S(12), S(12))
            end
            part:ClearAllPoints()
            part:SetPoint("LEFT", row, "LEFT", labelArea + ((partIndex - 1) * (partWidth + partGap)), 0)
        end
    end

    local durationRow = self.fields[2]
    local optionHeight = S(DURATION_OPTION_HEIGHT)
    local optionGap = S(DURATION_OPTION_GAP)
    local optionWidth = math.min(S(DURATION_OPTION_WIDTH), math.max(1, (innerWidth - labelArea - (2 * optionGap)) / 3))
    for value, option in ipairs(self.durationOptions or {}) do
        option:SetSize(optionWidth, optionHeight)
        option:ClearAllPoints()
        option:SetPoint("LEFT", durationRow, "LEFT", labelArea + ((value - 1) * (optionWidth + optionGap)), 0)
    end

    local summaryY = -((MAX_FIELDS * fieldLineHeight) + S(4) + scroll)
    self.summary:ClearAllPoints()
    self.summary:SetPoint("TOPLEFT", side, summaryY)
    self.summary:SetPoint("TOPRIGHT", -side, summaryY)

    local fieldCount = form and form.fields and #form.fields or 3
    local hintY = -((fieldCount * fieldLineHeight) + S(6) + scroll)
    self.priceHint:ClearAllPoints()
    self.priceHint:SetPoint("TOPLEFT", side, hintY)
    self.priceHint:SetPoint("TOPRIGHT", -side, hintY)

    local progressY = -(S(150) + scroll)
    self.progress:ClearAllPoints()
    self.progress:SetPoint("TOPLEFT", side, progressY)
    self.progress:SetPoint("TOPRIGHT", -side, progressY)
    self.progress:SetHeight(S(PROGRESS_PANEL_HEIGHT))
    self.progressTitle:ClearAllPoints()
    self.progressTitle:SetPoint("TOPLEFT", 0, 0)
    self.progressTitle:SetPoint("TOPRIGHT", 0, 0)
    self.progressBar:ClearAllPoints()
    self.progressBar:SetPoint("TOPLEFT", 0, -S(22))
    self.progressBar:SetPoint("TOPRIGHT", 0, -S(22))
    self.progressBar:SetHeight(S(6))
    for index, row in ipairs(self.progressRows) do
        local offset = -(S(-PROGRESS_ROW_START) + (index - 1) * S(PROGRESS_ROW_HEIGHT))
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.progress, "TOPLEFT", 0, offset)
        row:SetPoint("TOPRIGHT", self.progress, "TOPRIGHT", 0, offset)
        row:SetHeight(S(15))
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", 0, 0)
        row.text:SetWidth(rowTextWidth)
    end
    self.footer:ClearAllPoints()
    self.footer:SetPoint("BOTTOMLEFT", S(16), S(48))
    local postWidth = S(110)
    local cancelWidth = S(130)
    local buttonHeight = S(26)
    local buttonGap = S(8)
    self.postButton:SetSize(postWidth, buttonHeight)
    self.postButton:ClearAllPoints()
    self.postButton:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -S(16), S(14))
    self.cancelButton:SetSize(cancelWidth, buttonHeight)
    self.cancelButton:ClearAllPoints()
    self.cancelButton:SetPoint("BOTTOMRIGHT", self.postButton, "BOTTOMLEFT", -buttonGap, 0)
    self.layoutParentWidth = parentWidth
    self.layoutParentHeight = parentHeight
    self.layoutScale = ns.Fonts:GetPercent()
    self.layoutScroll = self.scroll
    self.layoutSelected = selected
    self.layoutFieldCount = form and form.fields and #form.fields or 0
end

function SellForm:IsShown()
    return self.frame and self.frame:IsShown()
end

function SellForm:ScrollViewport(delta)
    if not self.frame or not self.frame:IsShown() then
        return
    end
    local maxScroll = self.maxScroll or 0
    if maxScroll <= 0 then
        return
    end
    self.scroll = math.max(0, math.min(maxScroll, (self.scroll or 0) + (tonumber(delta) or 0)))
    self:Layout()
end

function SellForm:GetForm()
    return self.form
end

function SellForm:Show(form)
    if not form then
        return
    end
    self.form = form
    self.priceFocus = "copper"
    self.priceFocusManual = false
    self.hoveredPart = nil
    self.input = nil
    self.scroll = 0
    self.ensureSelected = true
    self:Layout()
    self:Render()
    self.frame:Show()
    if ns.UI then
        ns.UI.state.mode = "SELLFORM"
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end

function SellForm:Hide()
    if not self.frame then
        return
    end
    if ns.UI and ns.UI.IsPromptOpen and ns.UI:IsPromptOpen() and ns.UI.prompt then
        ns.UI.prompt:Close(false)
    end
    self.frame:Hide()
    self.form = nil
    self.input = nil
    self.hoveredPart = nil
    self.scroll = 0
    self.lastViewportHeight = nil
    self.maxScroll = 0
    self.progressSnapshot = nil
    self.progressState = nil
    if self.progress then
        self.progress:Hide()
    end
    if self.progressBar then
        self.progressBar:Hide()
    end
    if self.footer then
        self.footer:SetText(DEFAULT_FOOTER)
        self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
    end
    self:UpdateButtons(false)
    if ns.Sell then
        ns.Sell:CloseForm()
    end
    if ns.UI and ns.UI.state.mode == "SELLFORM" then
        ns.UI.state.mode = "NORMAL"
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end

function SellForm:ApplyTheme()
    if not self.frame then
        return
    end
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    self.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    self.itemLine:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
    self.summary:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
    self.progressTitle:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    self.progressBarBg:SetColorTexture(COLORS.progressBg[1], COLORS.progressBg[2], COLORS.progressBg[3], 1)
    self.progressBarFill:SetColorTexture(COLORS.progressFill[1], COLORS.progressFill[2], COLORS.progressFill[3], 1)
    self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
    self:StyleButton(self.postButton)
    self:StyleButton(self.cancelButton)
    for _, option in ipairs(self.durationOptions or {}) do
        self:StyleDurationOption(option)
    end
    self.progressState = nil
    self.progressSnapshot = nil
    if self.form then
        self:Render()
    end
end
