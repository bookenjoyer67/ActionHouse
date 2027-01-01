local ADDON_NAME, ns = ...

local List = ns.UI.List
local internal = List.internal
local Cells = ns.UI.ListCells
local ListMouse = ns.UI.ListMouse

local S = Cells.S
local rowHeight = Cells.rowHeight
local nameIndent = Cells.nameIndent
local columnPad = Cells.columnPad
local blendColor = Cells.blendColor
local setTextureColor = Cells.setTextureColor
local cellText = Cells.cellText
local cellColor = Cells.cellColor
local mouseLeftDown = ListMouse.mouseLeftDown
local COLORS = internal.COLORS
local GAP = internal.GAP

local COLUMNS = {
    buy = {
        { key = "index", label = "#", width = 0.06, align = "RIGHT" },
        { key = "name", label = "ITEM", width = 0.35, align = "LEFT" },
        { key = "level", label = "LVL", width = 0.06, align = "RIGHT" },
        { key = "qty", label = "QTY", width = 0.08, align = "RIGHT" },
        { key = "price", label = "BID", width = 0.15, align = "RIGHT" },
        { key = "buyout", label = "BUYOUT", width = 0.20, align = "RIGHT" },
        { key = "time", label = "TIME", width = 0.10, align = "RIGHT" },
    },
    sell = {
        { key = "index", label = "#", width = 0.06, align = "RIGHT" },
        { key = "name", label = "ITEM", width = 0.44, align = "LEFT" },
        { key = "qty", label = "COUNT", width = 0.10, align = "RIGHT" },
        { key = "kind", label = "TYPE", width = 0.15, align = "LEFT" },
        { key = "status", label = "STATUS", width = 0.25, align = "LEFT" },
    },
    owned = {
        { key = "index", label = "#", width = 0.06, align = "RIGHT" },
        { key = "name", label = "ITEM", width = 0.24, align = "LEFT" },
        { key = "qty", label = "QTY", width = 0.06, align = "RIGHT" },
        { key = "price", label = "BID", width = 0.13, align = "RIGHT" },
        { key = "buyout", label = "BUYOUT", width = 0.14, align = "RIGHT" },
        { key = "time", label = "TIME", width = 0.08, align = "RIGHT" },
        { key = "status", label = "STATUS", width = 0.10, align = "LEFT" },
        { key = "market", label = "MARKET", width = 0.19, align = "LEFT" },
    },
    bids = {
        { key = "index", label = "#", width = 0.06, align = "RIGHT" },
        { key = "name", label = "ITEM", width = 0.31, align = "LEFT" },
        { key = "qty", label = "QTY", width = 0.07, align = "RIGHT" },
        { key = "price", label = "YOUR BID", width = 0.14, align = "RIGHT" },
        { key = "buyout", label = "BUYOUT", width = 0.14, align = "RIGHT" },
        { key = "time", label = "TIME", width = 0.10, align = "RIGHT" },
        { key = "status", label = "STATUS", width = 0.18, align = "LEFT" },
    },
}

List.COLUMNS = COLUMNS

local ROW_SIGNATURE_FIELDS = {
    "name",
    "valueText",
    "view",
    "itemKey",
    "itemID",
    "quality",
    "level",
    "qty",
    "quantity",
    "price",
    "bid",
    "buyout",
    "unitPrice",
    "time",
    "kind",
    "status",
    "marketLabel",
    "marketCode",
    "slot",
    "pct",
    "specText",
    "replacesText",
    "upgradeText",
    "gain",
    "valuePct",
    "buy",
    "vendor",
    "profit",
    "typical",
    "net",
    "source",
}

function List.CreateHeader(parent, spec)
    local header = CreateFrame("Frame", nil, parent)
    header:SetHeight(rowHeight())
    header.texts = {}
    header.spec = spec

    local width = math.max(1, header:GetWidth())
    local x = 0
    for index, column in ipairs(spec) do
        local text = ns.Fonts:Create(header, "ARTWORK", "GameFontNormalSmall")
        local cellWidth = width * column.width
        local indent = column.key == "name" and nameIndent() or 0
        local pad = columnPad(column)
        text:SetPoint("TOPLEFT", header, "TOPLEFT", x + pad + indent, 0)
        text:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", x + pad + indent, 0)
        text:SetWidth(math.max(S(8), cellWidth - S(GAP) - indent))
        text:SetJustifyH(column.align or "LEFT")
        text:SetJustifyV("MIDDLE")
        text:SetWordWrap(false)
        text:SetText(column.label)
        text:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
        header.texts[index] = text
        x = x + cellWidth
    end

    header.Layout = function(self)
        self:SetHeight(rowHeight())
        local total = math.max(1, self:GetWidth())
        local offset = 0
        for index, column in ipairs(self.spec) do
            local text = self.texts[index]
            local cellWidth = total * column.width
            local indent = column.key == "name" and nameIndent() or 0
            local pad = columnPad(column)
            text:ClearAllPoints()
            text:SetPoint("TOPLEFT", self, "TOPLEFT", offset + pad + indent, 0)
            text:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", offset + pad + indent, 0)
            text:SetWidth(math.max(S(8), cellWidth - S(GAP) - indent))
            offset = offset + cellWidth
        end
    end

    header:HookScript("OnSizeChanged", function(self)
        self:Layout()
    end)

    return header
end

function List:New(parent, state)
    local self = setmetatable({}, List)
    self.state = state
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    self.frame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    self.rowFrames = {}
    self.columns = COLUMNS.buy
    self.layoutWidth = 0
    self.mouseDrag = nil
    self.frame:EnableMouseWheel(true)
    self.frame:SetScript("OnSizeChanged", function()
        self:Refresh()
    end)
    self.frame:SetScript("OnMouseWheel", function(_, delta)
        if self.wheelTarget and self.wheelTarget:IsShown() then
            return
        end
        self:HandleWheel(delta)
    end)
    self:SetColumns(self.columns)
    return self
end

function List:HandleWheel(delta)
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    if self.mouseDrag then
        self:EndMouseDrag()
    end
    if ns.UI and ns.UI.HandleZoomWheel and ns.UI:HandleZoomWheel(delta) then
        return
    end
    self.state:Move(delta > 0 and -3 or 3)
    self:Refresh()
    if ns.UI and ns.UI.RefreshDetails then
        ns.UI:RefreshDetails()
    end
end

function List:SetColumns(spec)
    spec = spec or COLUMNS.buy
    if self.columns == spec then
        return
    end
    self:EndMouseDrag()
    self.columns = spec
end

function List:GetRowsVisible()
    local height = self.frame:GetHeight()
    return math.max(1, math.floor(height / rowHeight()))
end

function List:Refresh()
    if self.mouseDrag and not mouseLeftDown() then
        self:EndMouseDrag()
    end
    local width = math.max(1, self:GetWidth())
    local height = math.max(1, self:GetHeight())
    local scale = ns.Fonts:GetScale()
    local heightPerRow = rowHeight()

    if width ~= self.layoutWidth or scale ~= self.layoutScale then
        self.layoutWidth = width
        self.layoutScale = scale
        for _, row in ipairs(self.rowFrames) do
            self:LayoutRow(row)
        end
    end

    local visible = math.max(1, math.floor(height / heightPerRow))
    self:EnsureRows(visible)

    self.state:EnsureVisible(visible, ns.db and ns.db.scrolloff or 10)
    local first = self.state.top
    local last = math.min(#self.state.rows, first + visible - 1)
    local visualFrom, visualTo = self.state:GetVisualRange()
    local favoriteRevision = ns.Auction and ns.Auction.favoriteRevision or 0
    local cursor = self.state.cursor
    local shownCount = math.max(0, last - first + 1)

    for index = 1, shownCount do
        local row = self.rowFrames[index]
        local dataIndex = first + index - 1
        if row then
            local data = self.state.rows[dataIndex]
            local render = row.render
            row.dataIndex = dataIndex
            if row.__layoutColumns ~= self.columns then
                render.text = {}
                render.color = {}
                render.rowValues = {}
                render.indexSlot = nil
                render.indexCursor = nil
                render.indexValue = nil
                self:LayoutRow(row)
            end
            if not render.shown then
                row:Show()
                render.shown = true
            end
            local selected = dataIndex == self.state.cursor
            local inVisual = self.state.mode == "VISUAL" and dataIndex >= visualFrom and dataIndex <= visualTo

            -- Composite row highlights into the base background instead of
            -- stacking translucent textures. This keeps the cursor identical
            -- on alternating rows and avoids same-layer draw-order flicker.
            local base
            if selected or inVisual then
                base = COLORS.bg
            else
                base = dataIndex % 2 == 0 and COLORS.rowStripe2 or COLORS.rowStripe1
            end
            local red, green, blue = base[1], base[2], base[3]
            if inVisual then
                red, green, blue = blendColor(red, green, blue, COLORS.visualFill)
            end
            if selected then
                red, green, blue = blendColor(red, green, blue, COLORS.cursorFill)
            end
            local alpha = base[4] or 1
            if
                not render.bgSet
                or render.bgR ~= red
                or render.bgG ~= green
                or render.bgB ~= blue
                or render.bgA ~= alpha
            then
                row.bg:SetColorTexture(red, green, blue, alpha)
                render.bgSet = true
                render.bgR, render.bgG, render.bgB, render.bgA = red, green, blue, alpha
            end

            if inVisual then
                setTextureColor(row.visualBar, render.visualColor, COLORS.visualBar)
                if not render.visualShown then
                    row.visualBar:Show()
                    render.visualShown = true
                end
            elseif render.visualShown then
                row.visualBar:Hide()
                render.visualShown = false
            end
            if selected then
                setTextureColor(row.cursorBar, render.cursorColor, COLORS.cursorBar)
                setTextureColor(row.cursorTop, render.cursorTopColor, COLORS.cursorOutline)
                setTextureColor(row.cursorBottom, render.cursorBottomColor, COLORS.cursorOutline)
                if not render.cursorShown then
                    row.cursorBar:Show()
                    row.cursorTop:Show()
                    row.cursorBottom:Show()
                    render.cursorShown = true
                end
            elseif render.cursorShown then
                row.cursorBar:Hide()
                row.cursorTop:Hide()
                row.cursorBottom:Hide()
                render.cursorShown = false
            end

            if
                render.iconID ~= data.itemID
                or render.iconLink ~= data.itemLink
                or render.iconProvided ~= data.icon
                or not render.icon
            then
                render.iconID = data.itemID
                render.iconLink = data.itemLink
                render.iconProvided = data.icon
                local icon = ns.ItemIcon and ns.ItemIcon(data.itemID, data.itemLink, data.icon)
                if render.icon ~= icon then
                    render.icon = icon
                    if icon then
                        row.icon:SetTexture(icon)
                        row.icon:Show()
                    else
                        row.icon:Hide()
                    end
                end
            end

            local dataChanged = false
            local rowValues = render.rowValues
            for valueIndex, field in ipairs(ROW_SIGNATURE_FIELDS) do
                local fieldValue = data[field]
                if rowValues[valueIndex] ~= fieldValue then
                    rowValues[valueIndex] = fieldValue
                    dataChanged = true
                end
            end
            if render.favoriteRevision ~= favoriteRevision then
                render.favoriteRevision = favoriteRevision
                dataChanged = true
            end
            if render.indexSlot ~= dataIndex or render.indexCursor ~= cursor then
                render.indexSlot = dataIndex
                render.indexCursor = cursor
                render.indexValue = cellText("index", data, dataIndex, cursor)
            end
            local nameText
            local nameValue
            for columnIndex, column in ipairs(self.columns) do
                local text = row.texts[columnIndex]
                if text then
                    local value
                    if column.key == "index" then
                        value = render.indexValue
                    elseif dataChanged or render.text[columnIndex] == nil then
                        value = cellText(column.key, data, dataIndex, cursor)
                    else
                        value = render.text[columnIndex]
                    end
                    if render.text[columnIndex] ~= value then
                        text:SetText(value)
                        render.text[columnIndex] = value
                    end
                    local r, g, b = cellColor(column.key, data, selected or inVisual)
                    local colorIndex = columnIndex * 3
                    if
                        render.color[colorIndex] ~= r
                        or render.color[colorIndex + 1] ~= g
                        or render.color[colorIndex + 2] ~= b
                    then
                        text:SetTextColor(r, g, b)
                        render.color[colorIndex] = r
                        render.color[colorIndex + 1] = g
                        render.color[colorIndex + 2] = b
                    end
                    if column.key == "name" then
                        nameText = text
                        nameValue = value
                    end
                end
            end

            local isCommodity = data.kind == "commodity" or data.view == "commodity"
            if row.nameBox then
                if isCommodity and nameText then
                    if render.nameBoxText ~= nameValue or render.nameBoxScale ~= scale then
                        local textWidth = tonumber(nameText:GetStringWidth()) or 0
                        if textWidth <= 0 then
                            textWidth = 80
                        end
                        row.nameBox:ClearAllPoints()
                        row.nameBox:SetPoint("LEFT", nameText, "LEFT", -S(4), 0)
                        row.nameBox:SetSize(math.max(S(16), textWidth + S(10)), S(15))
                        render.nameBoxText = nameValue
                        render.nameBoxScale = scale
                    end
                    local gold = COLORS.gold
                    setTextureColor(row.nameBox.bg, render.nameBoxBgColor, gold, 0.04)
                    local edgeCache = render.nameBoxEdgeColor
                    if
                        edgeCache[1] ~= gold[1]
                        or edgeCache[2] ~= gold[2]
                        or edgeCache[3] ~= gold[3]
                        or edgeCache[4] ~= 0.35
                    then
                        for _, edge in ipairs(row.nameBox.edges or {}) do
                            edge:SetColorTexture(gold[1], gold[2], gold[3], 0.35)
                        end
                        edgeCache[1], edgeCache[2], edgeCache[3], edgeCache[4] = gold[1], gold[2], gold[3], 0.35
                    end
                    if not render.nameBoxShown then
                        row.nameBox:Show()
                        render.nameBoxShown = true
                    end
                elseif render.nameBoxShown then
                    row.nameBox:Hide()
                    render.nameBoxShown = false
                end
            end
        end
    end
    for index = shownCount + 1, self.renderedRows or 0 do
        local row = self.rowFrames[index]
        if row then
            row.dataIndex = nil
            if row.render.shown ~= false then
                row:Hide()
                row.render.shown = false
            end
        end
    end
    self.renderedRows = shownCount
end

function List:ApplyTheme()
    local headers = {}
    if ns.UI and ns.UI.listHeaders then
        for _, header in pairs(ns.UI.listHeaders) do
            headers[#headers + 1] = header
        end
    end
    if ns.UI and ns.UI.listHeader then
        headers[#headers + 1] = ns.UI.listHeader
    end
    for _, header in ipairs(headers) do
        if header.texts then
            for _, text in ipairs(header.texts) do
                text:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
            end
        end
    end
    self:Refresh()
end

function List:GetWidth()
    return self.frame:GetWidth()
end

function List:GetHeight()
    return self.frame:GetHeight()
end
