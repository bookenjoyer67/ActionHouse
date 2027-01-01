local ADDON_NAME, ns = ...
local List = {}
List.__index = List

ns.UI = ns.UI or {}
ns.UI.List = List

local ROW_HEIGHT = 18
local MAX_ROWS = 120
local GAP = 4
local ICON_SIZE = 16
local EDGE_WIDTH = 3

local function S(value)
    return ns.Fonts:Scale(value)
end

local function rowHeight()
    return S(ROW_HEIGHT)
end

local function nameIndent()
    return S(ICON_SIZE) + S(GAP)
end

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

local QUALITY_FALLBACK = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 1.0, 1.0, 1.0 },
    [2] = { 0.12, 1.0, 0.0 },
    [3] = { 0.0, 0.44, 0.87 },
    [4] = { 0.64, 0.21, 0.93 },
    [5] = { 1.0, 0.5, 0.0 },
    [6] = { 0.9, 0.8, 0.5 },
    [7] = { 0.9, 0.8, 0.5 },
}

local COLORS = ns.Theme:Current()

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

local function qualityColor(quality)
    local override = COLORS.quality and COLORS.quality[quality]
    if override and override[1] then
        return override[1], override[2], override[3]
    end
    local entry = _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[quality]
    if entry and entry.color then
        return entry.color.r, entry.color.g, entry.color.b
    end
    local fallback = QUALITY_FALLBACK[quality] or QUALITY_FALLBACK[1]
    return fallback[1], fallback[2], fallback[3]
end

local function shortText(text, maxBytes)
    text = tostring(text or "")
    if #text <= maxBytes then
        return text
    end
    return text:sub(1, math.max(1, maxBytes - 3)) .. "..."
end

local function kindText(kind)
    if kind == "commodity" then
        return "commodity"
    elseif kind == "item" then
        return "item"
    end
    return tostring(kind or "")
end

local function moneyText(value)
    local number = tonumber(value)
    if not number or number <= 0 then
        return ""
    end
    return ns.Money.FormatShort(number)
end

local function isCommodityRow(row)
    return row ~= nil and (row.kind == "commodity" or row.view == "commodity")
end

local function usesBuyoutColumn(row)
    return isCommodityRow(row) or (row ~= nil and row.view == "browse")
end

local function commodityPrice(row)
    if not row then
        return nil
    end
    local number = tonumber(row.price)
    if number and number > 0 then
        return number
    end
    number = tonumber(row.unitPrice)
    if number and number > 0 then
        return number
    end
    number = tonumber(row.buyout)
    if number and number > 0 then
        return number
    end
    return nil
end

local function blendColor(red, green, blue, overlay)
    local alpha = overlay[4] or 1
    local inverse = 1 - alpha
    return red * inverse + overlay[1] * alpha, green * inverse + overlay[2] * alpha, blue * inverse + overlay[3] * alpha
end

local function setTextureColor(texture, cache, color, alphaOverride)
    local red, green, blue = color[1], color[2], color[3]
    local alpha = alphaOverride or color[4] or 1
    if cache[1] ~= red or cache[2] ~= green or cache[3] ~= blue or cache[4] ~= alpha then
        texture:SetColorTexture(red, green, blue, alpha)
        cache[1], cache[2], cache[3], cache[4] = red, green, blue, alpha
    end
end

local function cellText(key, row, slot, cursor)
    if key == "index" then
        if slot == cursor then
            return tostring(slot)
        end
        return tostring(math.abs(slot - (cursor or slot)))
    elseif key == "name" then
        local favorite = false
        if
            ns.Auction
            and ns.Auction.IsRowFavorite
            and (row.view == "browse" or row.view == "commodity" or row.view == "item" or row.view == "upgrade")
        then
            favorite = ns.Auction:IsRowFavorite(row) and true or false
        end
        local text = shortText(row.name, favorite and 50 or 54)
        if favorite then
            text = "* " .. text
        end
        if row.valueText and row.valueText ~= "" then
            text = text .. " " .. tostring(row.valueText)
        end
        return text
    elseif key == "value" then
        return tostring(row.valueText or "")
    elseif key == "level" then
        return row.level and row.level > 0 and tostring(row.level) or ""
    elseif key == "qty" then
        return tostring(row.qty or row.quantity or "")
    elseif key == "price" then
        if usesBuyoutColumn(row) then
            return ""
        end
        return moneyText(row.bid or row.price)
    elseif key == "buyout" then
        if usesBuyoutColumn(row) then
            return moneyText(commodityPrice(row))
        end
        return moneyText(row.buyout)
    elseif key == "time" then
        return tostring(row.time or "")
    elseif key == "kind" then
        return kindText(row.kind)
    elseif key == "status" then
        return tostring(row.status or "")
    elseif key == "market" then
        return tostring(row.marketLabel or "")
    elseif key == "slot" then
        return tostring(row.slot or "")
    elseif key == "pct" then
        local pct = tonumber(row.pct)
        return pct and string.format("%+.0f%%", pct) or ""
    elseif key == "spec" then
        return shortText(row.specText, 28)
    elseif key == "replaces" then
        return shortText(row.replacesText, 36)
    elseif key == "upgrade" then
        return shortText(row.upgradeText, 14)
    elseif key == "buy" or key == "vendor" or key == "profit" or key == "typical" or key == "net" then
        return moneyText(row[key])
    elseif key == "source" then
        return tostring(row.source or "")
    end
    return tostring(row[key] or "")
end

local function cellColor(key, row, highlighted)
    local selectedText = COLORS.selectedText or COLORS.text
    if key == "index" then
        if highlighted then
            return COLORS.gold[1], COLORS.gold[2], COLORS.gold[3]
        end
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    elseif key == "name" then
        return qualityColor(row.quality or 1)
    elseif key == "price" or key == "buyout" then
        return COLORS.gold[1], COLORS.gold[2], COLORS.gold[3]
    elseif key == "value" then
        local pct = tonumber(row.valuePct)
        if pct and pct < 0 then
            return COLORS.green[1], COLORS.green[2], COLORS.green[3]
        elseif pct and pct > 0 then
            return COLORS.red[1], COLORS.red[2], COLORS.red[3]
        end
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    elseif key == "pct" then
        return COLORS.green[1], COLORS.green[2], COLORS.green[3]
    elseif key == "slot" or key == "replaces" then
        if highlighted then
            return selectedText[1], selectedText[2], selectedText[3]
        end
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    elseif key == "spec" then
        return COLORS.gold[1], COLORS.gold[2], COLORS.gold[3]
    elseif key == "upgrade" then
        if (tonumber(row.gain) or 0) > 0 then
            return COLORS.green[1], COLORS.green[2], COLORS.green[3]
        end
        return COLORS.red[1], COLORS.red[2], COLORS.red[3]
    elseif key == "buy" or key == "vendor" or key == "typical" then
        return COLORS.gold[1], COLORS.gold[2], COLORS.gold[3]
    elseif key == "profit" or key == "net" then
        if (tonumber(row[key]) or 0) > 0 then
            return COLORS.green[1], COLORS.green[2], COLORS.green[3]
        end
        return COLORS.red[1], COLORS.red[2], COLORS.red[3]
    elseif key == "source" then
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    elseif key == "status" then
        local status = row.status
        if status == "sold" or status == "winning" or status == "ready" then
            return COLORS.green[1], COLORS.green[2], COLORS.green[3]
        elseif status == "outbid" or status == "expired" or status == "bound" then
            return COLORS.red[1], COLORS.red[2], COLORS.red[3]
        end
        if highlighted then
            return selectedText[1], selectedText[2], selectedText[3]
        end
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    elseif key == "market" then
        local code = tostring(row.marketCode or "")
        if code == "undercut" then
            return COLORS.red[1], COLORS.red[2], COLORS.red[3]
        elseif code == "competitive" then
            return COLORS.gold[1], COLORS.gold[2], COLORS.gold[3]
        elseif code == "best" then
            return COLORS.green[1], COLORS.green[2], COLORS.green[3]
        end
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    end
    return COLORS.text[1], COLORS.text[2], COLORS.text[3]
end

local function columnPad(column)
    if column.key == "index" then
        return S(-2)
    end
    return S(6)
end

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

local function canUseRowMouse(self)
    local state = self.state
    local ui = ns.UI
    if not state or state.paused or state.keytest then
        return false
    end
    if not ui or not ui.IsShown or not ui:IsShown() then
        return false
    end
    if ui.IsPromptOpen and ui:IsPromptOpen() then
        return false
    end
    return state.mode == "NORMAL" or state.mode == "VISUAL"
end

local function mouseLeftDown()
    local fn = rawget(_G, "IsMouseButtonDown")
    if type(fn) == "function" then
        return fn("LeftButton") and true or false
    end
    return true
end

function List:RefreshMouseSelection()
    self:Refresh()
    if ns.UI and ns.UI.RefreshDetails then
        ns.UI:RefreshDetails()
    end
end

function List:SelectRow(index, focus)
    local state = self.state
    state:StopVisual()
    state:SetCursor(index)
    self:Refresh()
    if ns.UI then
        if ns.UI.RefreshDetails then
            ns.UI:RefreshDetails()
        end
        if focus and ns.UI.FocusKeys then
            ns.UI:FocusKeys()
        end
    end
end

function List:StartMouseDrag(index)
    if self.mouseDrag then
        self.mouseDrag.origin = index
        self.mouseDrag.visual = false
    else
        self.mouseDrag = { origin = index, visual = false }
    end
    if self.frame and self.frame.SetScript then
        self.frame:SetScript("OnUpdate", function()
            self:UpdateMouseDrag()
        end)
    end
end

function List:EndMouseDrag()
    if not self.mouseDrag then
        return
    end
    self.mouseDrag = nil
    if self.frame and self.frame.SetScript then
        self.frame:SetScript("OnUpdate", nil)
    end
end

function List:UpdateMouseDrag()
    if not self.mouseDrag then
        return
    end
    if not canUseRowMouse(self) or not mouseLeftDown() then
        self:EndMouseDrag()
    end
end

function List:ExtendMouseDrag(index)
    local drag = self.mouseDrag
    local state = self.state
    if not drag then
        return
    end
    if not index or not canUseRowMouse(self) or not mouseLeftDown() then
        self:EndMouseDrag()
        return
    end
    if not drag.visual then
        if index == drag.origin then
            return
        end
        drag.visual = true
        state:StartVisualAt(drag.origin, index)
    else
        state:SetCursor(index)
    end
    self:RefreshMouseSelection()
end

function List:HandleRowMouseDown(row, button)
    -- Any new press supersedes a drag whose mouse-up was lost (row refreshed,
    -- cursor moved off the row, or focus changed between down and up).
    self:EndMouseDrag()
    local index = row and row.dataIndex
    if not index or not canUseRowMouse(self) then
        return
    end
    if ns.Keys.IsLeftClick(button) then
        self:SelectRow(index, true)
        self:StartMouseDrag(index)
    elseif ns.Keys.IsRightClick(button) then
        self:HandleRowRightClick(index)
    end
end

function List:HandleRowMouseUp(_, button)
    if ns.Keys.IsLeftClick(button) and self.mouseDrag then
        self:EndMouseDrag()
    end
end

function List:HandleRowDragEnter(row)
    if not self.mouseDrag then
        return
    end
    if not canUseRowMouse(self) or not mouseLeftDown() then
        self:EndMouseDrag()
        return
    end
    if row and row.dataIndex then
        self:ExtendMouseDrag(row.dataIndex)
    end
end

function List:HandleRowRightClick(index)
    local state = self.state
    local tab = state.tab
    local pluginTab = ns.UI and type(ns.UI.GetPluginTab) == "function" and ns.UI:GetPluginTab(tab) or nil
    if tab ~= "buy" and tab ~= "sell" and tab ~= "owned" and not pluginTab then
        return
    end
    if state.mode == "VISUAL" then
        local from, to = state:GetVisualRange()
        if index < from or index > to then
            state:StopVisual()
            state:SetCursor(index)
        end
    else
        state:SetCursor(index)
    end
    self:Refresh()
    if ns.UI then
        if ns.UI.RefreshDetails then
            ns.UI:RefreshDetails()
        end
        if ns.UI.FocusKeys then
            ns.UI:FocusKeys()
        end
        if ns.UI.MouseContextAction then
            ns.UI:MouseContextAction()
        end
    end
end

function List:CancelMouseDrag()
    self:EndMouseDrag()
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
