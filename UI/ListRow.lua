local ADDON_NAME, ns = ...

local List = ns.UI.List
local internal = List.internal
local Cells = ns.UI.ListCells

local S = Cells.S
local rowHeight = Cells.rowHeight
local nameIndent = Cells.nameIndent
local columnPad = Cells.columnPad
local COLORS = internal.COLORS
local ICON_SIZE = internal.ICON_SIZE
local GAP = internal.GAP

local MAX_ROWS = 120
local EDGE_WIDTH = 3

function List:LayoutRow(row)
    row.__layoutColumns = self.columns
    local total = math.max(1, self.frame:GetWidth())
    local offset = 0
    local height = rowHeight()
    for index, column in ipairs(self.columns) do
        local text = row.texts[index]
        if not text then
            text = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
            row.texts[index] = text
        end
        local cellWidth = total * column.width
        local indent = column.key == "name" and nameIndent() or 0
        local pad = columnPad(column)
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", row, "TOPLEFT", pad + offset + indent, 0)
        text:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", pad + offset + indent, 0)
        text:SetWidth(math.max(S(8), cellWidth - S(GAP) - indent))
        text:SetJustifyH(column.align or "LEFT")
        text:SetJustifyV("MIDDLE")
        text:SetWordWrap(false)
        text:Show()
        if column.key == "name" and row.icon then
            row.icon:ClearAllPoints()
            row.icon:SetPoint("LEFT", row, "LEFT", pad + offset, 0)
            row.icon:SetSize(S(ICON_SIZE), S(ICON_SIZE))
        end
        offset = offset + cellWidth
    end
    for index = #self.columns + 1, #row.texts do
        row.texts[index]:Hide()
    end
    row:SetHeight(height)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, -((row.index - 1) * height))
    row:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", 0, -((row.index - 1) * height))
end

function List:LayoutForTextScale()
    for _, row in ipairs(self.rowFrames) do
        self:LayoutRow(row)
    end
    self.layoutWidth = self.frame:GetWidth()
    self.layoutScale = ns.Fonts:GetScale()
end

function List:CreateRow(index)
    local row = CreateFrame("Frame", nil, self.frame)
    row.index = index
    row:SetHeight(rowHeight())
    row:EnableMouse(true)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta)
        if self.wheelTarget and self.wheelTarget ~= row then
            return
        end
        self:HandleWheel(delta)
    end)

    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()

    row.visualBar = row:CreateTexture(nil, "BORDER")
    row.visualBar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.visualBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.visualBar:SetWidth(S(EDGE_WIDTH))
    row.visualBar:SetColorTexture(COLORS.visualBar[1], COLORS.visualBar[2], COLORS.visualBar[3], COLORS.visualBar[4])
    row.visualBar:Hide()

    row.cursorBar = row:CreateTexture(nil, "BORDER")
    row.cursorBar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.cursorBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.cursorBar:SetWidth(S(EDGE_WIDTH))
    row.cursorBar:SetColorTexture(COLORS.cursorBar[1], COLORS.cursorBar[2], COLORS.cursorBar[3], COLORS.cursorBar[4])
    row.cursorBar:Hide()

    row.cursorTop = row:CreateTexture(nil, "BORDER")
    row.cursorTop:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.cursorTop:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
    row.cursorTop:SetHeight(1)
    row.cursorTop:SetColorTexture(
        COLORS.cursorOutline[1],
        COLORS.cursorOutline[2],
        COLORS.cursorOutline[3],
        COLORS.cursorOutline[4]
    )
    row.cursorTop:Hide()

    row.cursorBottom = row:CreateTexture(nil, "BORDER")
    row.cursorBottom:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.cursorBottom:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
    row.cursorBottom:SetHeight(1)
    row.cursorBottom:SetColorTexture(
        COLORS.cursorOutline[1],
        COLORS.cursorOutline[2],
        COLORS.cursorOutline[3],
        COLORS.cursorOutline[4]
    )
    row.cursorBottom:Hide()

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(S(ICON_SIZE), S(ICON_SIZE))
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.icon:Hide()

    row.nameBox = CreateFrame("Frame", nil, row)
    row.nameBox:SetSize(S(80), S(16))
    row.nameBox.bg = row.nameBox:CreateTexture(nil, "BACKGROUND")
    row.nameBox.bg:SetAllPoints()
    row.nameBox.bg:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.04)
    row.nameBox.edges = {}
    local function nameBoxEdge(pointA, pointB, width, height)
        local edge = row.nameBox:CreateTexture(nil, "BORDER")
        edge:SetPoint(pointA)
        edge:SetPoint(pointB)
        if width then
            edge:SetWidth(width)
        end
        if height then
            edge:SetHeight(height)
        end
        edge:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.35)
        row.nameBox.edges[#row.nameBox.edges + 1] = edge
    end
    nameBoxEdge("TOPLEFT", "TOPRIGHT", nil, 1)
    nameBoxEdge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    nameBoxEdge("TOPLEFT", "BOTTOMLEFT", 1, nil)
    nameBoxEdge("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
    -- The name overlay stays click-transparent so left/right/middle clicks
    -- always reach the row handler; it still owns wheel forwarding.
    row.nameBox:EnableMouseWheel(true)
    row.nameBox:SetScript("OnMouseWheel", function(_, delta)
        self:HandleWheel(delta)
    end)
    row.nameBox:SetScript("OnEnter", function()
        self.wheelTarget = row.nameBox
        if ns.UI then
            ns.UI.wheelHoverTarget = row.nameBox
        end
    end)
    row.nameBox:SetScript("OnLeave", function()
        if self.wheelTarget == row.nameBox then
            self.wheelTarget = nil
            if ns.UI and ns.UI.wheelHoverTarget == row.nameBox then
                ns.UI.wheelHoverTarget = nil
            end
        end
    end)
    -- Setting OnEnter/OnLeave scripts implicitly enables mouse clicks in WoW;
    -- disable mouse again so nameBox remains click-through to the row.
    row.nameBox:EnableMouse(false)
    row.nameBox:Hide()

    row.texts = {}
    for columnIndex = 1, #self.columns do
        row.texts[columnIndex] = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
    end

    row:SetScript("OnMouseDown", function(_, button)
        if ns.Gamepad then
            ns.Gamepad:StopRepeat()
        end
        self:HandleRowMouseDown(row, button)
    end)

    row:SetScript("OnMouseUp", function(_, button)
        self:HandleRowMouseUp(row, button)
    end)

    row:SetScript("OnEnter", function()
        self.wheelTarget = row
        if ns.UI then
            ns.UI.wheelHoverTarget = row
        end
        if ns.Gamepad then
            ns.Gamepad:StopRepeat()
        end
        self:HandleRowDragEnter(row)
        local dataIndex = row.dataIndex
        local data = dataIndex and self.state.rows[dataIndex]
        if ns.UI then
            ns.UI.hoverUpgrade = data
            ns.UI.hoverUpgradeRow = row
            local shiftActive = ns.UI.IsShiftComparisonActive and ns.UI:IsShiftComparisonActive()
            if not shiftActive and data and data.view == "upgrade" and data.itemLink and ns.UI.ShowUpgradeTooltip then
                ns.UI:ShowUpgradeTooltip(data, row, false)
            end
        end
    end)

    row:SetScript("OnLeave", function()
        if self.wheelTarget == row then
            self.wheelTarget = nil
            if ns.UI and ns.UI.wheelHoverTarget == row then
                ns.UI.wheelHoverTarget = nil
            end
        end
        local dataIndex = row.dataIndex
        local data = dataIndex and self.state.rows[dataIndex]
        if ns.UI and ns.UI.hoverUpgrade == data then
            ns.UI.hoverUpgrade = nil
            ns.UI.hoverUpgradeRow = nil
        end
        local shiftActive = ns.UI and ns.UI.IsShiftComparisonActive and ns.UI:IsShiftComparisonActive()
        if not shiftActive then
            local tooltip = rawget(_G, "GameTooltip")
            if tooltip then
                tooltip:Hide()
            end
        end
    end)

    self:LayoutRow(row)
    if ns.UI and ns.UI.BindKeyFocus then
        ns.UI:BindKeyFocus(row)
    end
    row.render = {
        text = {},
        color = {},
        rowValues = {},
        visualColor = {},
        cursorColor = {},
        cursorTopColor = {},
        cursorBottomColor = {},
        nameBoxBgColor = {},
        nameBoxEdgeColor = {},
        shown = false,
    }
    row:Hide()
    self.rowFrames[index] = row
    return row
end

function List:EnsureRows(count)
    for index = #self.rowFrames + 1, math.min(count, MAX_ROWS) do
        self:CreateRow(index)
    end
end
