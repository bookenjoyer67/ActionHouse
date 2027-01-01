local _, ns = ...

local Upgrades = ns.CheapUpgrades.Upgrades

local COLUMNS = {
    { key = "rank", label = "#", width = 0.05, align = "RIGHT" },
    { key = "name", label = "ITEM", width = 0.30, align = "LEFT" },
    { key = "slot", label = "SLOT", width = 0.12, align = "LEFT" },
    { key = "spec", label = "SPEC", width = 0.12, align = "LEFT" },
    { key = "replaces", label = "REPLACES", width = 0.18, align = "LEFT" },
    { key = "upgrade", label = "UPGRADE", width = 0.09, align = "RIGHT" },
    { key = "price", label = "PRICE", width = 0.14, align = "RIGHT" },
}
local SORT_KEYS = { "rank", "name", "slot", "spec", "replaces", "upgrade", "price" }
local VISIBLE_ROWS = 14

local Page = {}
Page.__index = Page
ns.CheapUpgrades.Page = Page

local function isRightClick(button)
    return button == "RightButton" or button == 2
end

local function setColor(text, color)
    if not text or not color then
        return
    end
    text:SetTextColor(color[1], color[2], color[3])
end

local function formatMoneyShort(copper)
    copper = math.max(0, math.floor(tonumber(copper) or 0))
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    if gold > 0 then
        if rest > 0 and silver == 0 then
            return gold .. "g " .. rest .. "c"
        end
        if silver > 0 then
            return gold .. "g " .. silver .. "s"
        end
        return gold .. "g"
    end
    if silver > 0 then
        if rest > 0 then
            return silver .. "s " .. rest .. "c"
        end
        return silver .. "s"
    end
    return rest .. "c"
end

local function usableIcon(value)
    if type(value) == "number" then
        return value > 0 and value or nil
    end
    if type(value) == "string" then
        return value ~= "" and value or nil
    end
    return nil
end

local function itemIcon(itemID, itemLink)
    local cItem = rawget(_G, "C_Item")
    if type(itemID) == "number" and cItem and type(cItem.GetItemIconByID) == "function" then
        local ok, icon = pcall(cItem.GetItemIconByID, itemID)
        local value = ok and usableIcon(icon) or nil
        if value then
            return value
        end
    end
    local instant = (cItem and cItem.GetItemInfoInstant) or rawget(_G, "GetItemInfoInstant")
    if type(instant) == "function" and itemID ~= nil then
        local ok, _first, _second, _third, _fourth, icon = pcall(instant, itemID)
        local value = ok and usableIcon(icon) or nil
        if value then
            return value
        end
    end
    local getIcon = rawget(_G, "GetItemIcon")
    if type(getIcon) == "function" then
        local ok, icon = pcall(getIcon, itemLink or itemID)
        if ok then
            return usableIcon(icon)
        end
    end
    return nil
end

local function shiftDown()
    local isShiftKeyDown = rawget(_G, "IsShiftKeyDown")
    if type(isShiftKeyDown) ~= "function" then
        return false
    end
    local ok, down = pcall(isShiftKeyDown)
    return ok and down == true
end

local function setItemComparison(tooltip, compare)
    if compare then
        local show = rawget(_G, "GameTooltip_ShowCompareItem")
        if type(show) == "function" then
            pcall(show, tooltip)
        end
    else
        local hide = rawget(_G, "GameTooltip_HideShoppingTooltips")
        if type(hide) == "function" then
            pcall(hide, tooltip)
        end
    end
end

local function showItemTooltip(row, owner, compare)
    local tooltip = rawget(_G, "GameTooltip")
    if not tooltip or not row or not row.itemLink then
        return
    end
    if compare == nil then
        compare = shiftDown()
    end
    tooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local linked = pcall(tooltip.SetHyperlink, tooltip, row.itemLink)
    if not linked then
        tooltip:AddLine(tostring(row.name or "?"))
    end
    tooltip:Show()
    setItemComparison(tooltip, compare == true)
end

function Page:Scale(value)
    return self.context.scale(value)
end

function Page:Theme()
    return self.context.colors()
end

local function cellValue(row, key)
    if key == "index" or key == "rank" then
        return tostring(row.rank or "")
    elseif key == "price" then
        return formatMoneyShort(tonumber(row.price) or 0)
    elseif key == "upgrade" then
        return tostring(row.upgradeText or "")
    elseif key == "replaces" then
        return tostring(row.replacesText or "")
    elseif key == "spec" then
        return tostring(row.specText or "")
    elseif key == "slot" then
        return tostring(row.slot or "")
    end
    return tostring(row[key] or "")
end

local function compareRows(a, b, field, asc)
    local left, right
    local numeric = field == "rank" or field == "pct" or field == "upgrade" or field == "price"
    if field == "upgrade" then
        left = tonumber(a.pct) or 0
        right = tonumber(b.pct) or 0
    elseif numeric then
        left = tonumber(a[field]) or 0
        right = tonumber(b[field]) or 0
    else
        left = cellValue(a, field):lower()
        right = cellValue(b, field):lower()
    end
    if left == right then
        return (tonumber(a.rank) or 0) < (tonumber(b.rank) or 0)
    end
    if asc then
        return left < right
    end
    return left > right
end

function Page:New(context)
    local self = setmetatable({}, Page)
    self.context = context
    self.frame = context.frame
    self.frame:SetScript("OnMouseWheel", function(_, delta)
        if self.wheelTarget and self.wheelTarget:IsShown() then
            return
        end
        self:HandleWheel(delta)
    end)

    self.note = self.context.createFont(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.note:SetPoint("TOPLEFT", self:Scale(10), -self:Scale(4))
    self.note:SetPoint("TOPRIGHT", -self:Scale(10), -self:Scale(4))
    self.note:SetJustifyH("LEFT")
    self.note:SetWordWrap(false)

    self.detail = self.context.createFont(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.detail:SetPoint("BOTTOMLEFT", self:Scale(10), self:Scale(4))
    self.detail:SetPoint("BOTTOMRIGHT", -self:Scale(10), self:Scale(4))
    self.detail:SetHeight(self:Scale(18))
    self.detail:SetJustifyH("LEFT")
    self.detail:SetWordWrap(false)

    self.empty = self.context.createFont(self.frame, "ARTWORK", "GameFontHighlight")
    self.empty:SetPoint("CENTER", 0, 0)
    self.empty:SetText("No Cheap Upgrades suggestions. Scan or refresh in Cheap Upgrades, then press r.")
    self.empty:Hide()

    self.headerLabels = {}
    self.headerButtons = {}
    for index, column in ipairs(COLUMNS) do
        local button = CreateFrame("Button", nil, self.frame)
        button:SetHeight(self:Scale(20))
        button.text = self.context.createFont(button, "ARTWORK", "GameFontNormalSmall")
        button.text:SetAllPoints()
        button.text:SetJustifyH(column.align)
        button.text:SetText(column.label)
        button:SetScript("OnClick", function()
            self:ToggleSort(column.key)
        end)
        self.headerButtons[index] = button
        self.headerLabels[index] = button.text
    end

    self.rows = {}
    for index = 1, VISIBLE_ROWS do
        local row = CreateFrame("Frame", nil, self.frame)
        row:SetHeight(self:Scale(24))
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
        row.bar = row:CreateTexture(nil, "BORDER")
        row.bar:SetPoint("TOPLEFT")
        row.bar:SetPoint("BOTTOMLEFT")
        row.bar:SetWidth(3)
        row.gutter = self.context.createFont(row, "ARTWORK", "GameFontHighlightSmall")
        row.gutter:SetPoint("LEFT", self:Scale(7), 0)
        row.gutter:SetWidth(self:Scale(24))
        row.gutter:SetJustifyH("RIGHT")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(self:Scale(16), self:Scale(16))
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.icon:Hide()
        row.cells = {}
        for columnIndex = 1, #COLUMNS do
            local cell = self.context.createFont(row, "ARTWORK", "GameFontHighlightSmall")
            cell:SetJustifyH(COLUMNS[columnIndex].align)
            cell:SetJustifyV("MIDDLE")
            cell:SetWordWrap(false)
            row.cells[columnIndex] = cell
        end
        row:SetScript("OnMouseDown", function(_, button)
            if not row.dataIndex then
                return
            end
            self.cursor = row.dataIndex
            self:Render()
            if isRightClick(button) then
                self:SearchSelected()
            end
        end)
        row:SetScript("OnEnter", function()
            self.wheelTarget = row
            if ns.UI then
                ns.UI.wheelHoverTarget = row
            end
            local rowData = row.dataIndex and self.data[row.dataIndex]
            self.hoverData = rowData
            self.hoverFrame = row
            if rowData and not self.shiftCompare then
                self:ShowTooltip(rowData, row, false)
            end
        end)
        row:SetScript("OnLeave", function()
            if self.wheelTarget == row then
                self.wheelTarget = nil
                if ns.UI and ns.UI.wheelHoverTarget == row then
                    ns.UI.wheelHoverTarget = nil
                end
            end
            if self.hoverFrame == row then
                self.hoverData = nil
                self.hoverFrame = nil
            end
            if self.tooltipFrame == row and not self.shiftCompare then
                self:HideTooltip()
            end
            if self.shiftCompare then
                self:UpdateShiftComparison(true)
            end
        end)
        row:Hide()
        self.rows[index] = row
    end

    self.cursor = 1
    self.top = 1
    self.visibleRows = 10
    self.sortField = "rank"
    self.sortAsc = true
    self.pendingG = false
    self.signature = nil
    self.data = {}
    self.allData = {}
    self.filter = ""
    self.hoverData = nil
    self.hoverFrame = nil
    self.tooltipData = nil
    self.tooltipFrame = nil
    self.shiftCompare = false
    self:ApplyTheme()
    return self
end

function Page:ApplyTheme()
    local c = self:Theme()
    setColor(self.note, c.dim)
    setColor(self.detail, c.dim)
    setColor(self.empty, c.dim)
    for _, label in ipairs(self.headerLabels) do
        setColor(label, c.gold)
    end
    for _, row in ipairs(self.rows) do
        row.bg:SetColorTexture(0, 0, 0, 0)
        row.bar:Hide()
        setColor(row.gutter, c.dim)
        for _, cell in ipairs(row.cells) do
            setColor(cell, c.text)
        end
    end
    self:Layout()
    self:Render()
end

function Page:ColumnLayout()
    local width = self.frame:GetWidth() or 0
    if not width or width <= 0 then
        width = self:Scale(640)
    end
    local margin = self:Scale(34)
    local usable = math.max(self:Scale(100), width - margin - self:Scale(8))
    local result = {}
    local x = 0
    for _, column in ipairs(COLUMNS) do
        result[#result + 1] = { x = margin + x, width = usable * column.width }
        x = x + usable * column.width
    end
    return result
end

function Page:Layout()
    local height = self.frame:GetHeight() or 0
    self.visibleRows = math.max(1, math.min(VISIBLE_ROWS, math.floor((height - self:Scale(54)) / self:Scale(24))))
    if self.cursor < self.top then
        self.top = self.cursor
    elseif self.cursor >= self.top + self.visibleRows then
        self.top = self.cursor - self.visibleRows + 1
    end
    local maxTop = math.max(1, #self.data - self.visibleRows + 1)
    if self.top > maxTop then
        self.top = maxTop
    end
    if self.top < 1 then
        self.top = 1
    end
    local columns = self:ColumnLayout()
    for index, button in ipairs(self.headerButtons) do
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", columns[index].x, -self:Scale(26))
        button:SetWidth(columns[index].width)
    end
    for _, row in ipairs(self.rows) do
        row:ClearAllPoints()
        row:SetPoint("LEFT", self:Scale(2), 0)
        row:SetPoint("RIGHT", -self:Scale(2), 0)
        for index, cell in ipairs(row.cells) do
            cell:ClearAllPoints()
            cell:SetPoint("LEFT", columns[index].x - self:Scale(2), 0)
            cell:SetWidth(columns[index].width)
        end
    end
end

function Page:LoadRows()
    Upgrades:EnsureLoaded()
    local signature = Upgrades:Signature()
    if signature == self.signature then
        return
    end
    self.signature = signature
    self:HideTooltip()
    local previous = self.data[self.cursor]
    local previousKey = previous and (tostring(previous.itemLink or "") .. "|" .. tostring(previous.name or "")) or nil
    local source = Upgrades:GetRows()
    local rows = {}
    for index, row in ipairs(source) do
        rows[index] = row
    end
    table.sort(rows, function(a, b)
        return compareRows(a, b, self.sortField, self.sortAsc)
    end)
    self.allData = rows
    self.filterRowsKey = self.filter
    local filtered = self:FilteredRows()
    self.data = filtered
    self.cursor = math.max(1, math.min(#filtered, self.cursor))
    if previousKey then
        for index, row in ipairs(filtered) do
            if (tostring(row.itemLink or "") .. "|" .. tostring(row.name or "")) == previousKey then
                self.cursor = index
                break
            end
        end
    end
end

function Page:FilteredRows()
    local needle = tostring(self.filter or ""):lower()
    if needle == "" then
        local copy = {}
        for index, row in ipairs(self.allData or {}) do
            copy[index] = row
        end
        return copy
    end
    local rows = {}
    for _, row in ipairs(self.allData or {}) do
        local haystack = table
            .concat({
                tostring(row.name or ""),
                tostring(row.specText or ""),
                tostring(row.replacesText or ""),
                tostring(row.slot or ""),
            }, " ")
            :lower()
        if haystack:find(needle, 1, true) then
            rows[#rows + 1] = row
        end
    end
    return rows
end

function Page:HideTooltip()
    local tooltip = rawget(_G, "GameTooltip")
    if tooltip then
        local hide = rawget(_G, "GameTooltip_HideShoppingTooltips")
        if type(hide) == "function" then
            pcall(hide, tooltip)
        end
        tooltip:Hide()
    end
    self.tooltipData = nil
    self.tooltipFrame = nil
end

function Page:ShowTooltip(rowData, rowFrame, compare)
    if not rowData then
        return
    end
    self:HideTooltip()
    showItemTooltip(rowData, rowFrame or self.frame, compare)
    self.tooltipData = rowData
    self.tooltipFrame = rowFrame or self.frame
end

function Page:UpdateShiftComparison(shift)
    shift = shift == true
    if not shift and not self.shiftCompare then
        return
    end
    if shift and self.shiftCompare and self.tooltipData and self.tooltipFrame then
        return
    end
    self.shiftCompare = shift
    self:HideTooltip()
    if not shift then
        if self.hoverData and self.hoverFrame then
            self:ShowTooltip(self.hoverData, self.hoverFrame, false)
        end
        return
    end
    local rowData = self.data[self.cursor]
    local rowFrame = self.frame
    for _, row in ipairs(self.rows) do
        if row.dataIndex == self.cursor then
            rowFrame = row
            break
        end
    end
    if rowData then
        self:ShowTooltip(rowData, rowFrame, true)
    end
end

function Page:ApplyFilter()
    self:HideTooltip()
    self.data = self:FilteredRows()
    self.top = 1
    self.cursor = math.max(1, math.min(#self.data, self.cursor))
    self:Render()
end

function Page:Show()
    self.signature = nil
    self:LoadRows()
    self:Layout()
    self:Render()
end

function Page:Hide()
    self.pendingG = false
    self.shiftCompare = false
    self.hoverData = nil
    self.hoverFrame = nil
    self:HideTooltip()
end

function Page:Render()
    self:LoadRows()
    self:Layout()
    local c = self:Theme()
    local rowHeight = self:Scale(24)
    local filterText = self.filter ~= "" and ("  ·  filter: " .. self.filter) or ""
    self.note:SetText(
        string.format(
            "CU: %d upgrades  ·  sort: %s %s%s  ·  / filter  Enter search  f favorite",
            #self.data,
            self.sortField,
            self.sortAsc and "asc" or "desc",
            filterText
        )
    )
    for index, button in ipairs(self.headerButtons) do
        local marker = self.sortField == COLUMNS[index].key and (self.sortAsc and " ^" or " v") or ""
        button.text:SetText(COLUMNS[index].label .. marker)
    end
    local bodyHeight = math.max(rowHeight, (self.frame:GetHeight() or 0) - self:Scale(78))
    for index, row in ipairs(self.rows) do
        local dataIndex = self.top + index - 1
        local data = self.data[dataIndex]
        if data and (index - 1) * rowHeight < bodyHeight then
            row.dataIndex = dataIndex
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", self:Scale(2), -(self:Scale(48) + (index - 1) * rowHeight))
            row:SetPoint("TOPRIGHT", -self:Scale(2), -(self:Scale(48) + (index - 1) * rowHeight))
            row:SetHeight(rowHeight - self:Scale(2))
            row:Show()
            local distance = dataIndex - self.cursor
            row.gutter:SetText(distance == 0 and tostring(self.cursor) or tostring(math.abs(distance)))
            setColor(row.gutter, dataIndex == self.cursor and c.gold or c.dim)
            local icon = itemIcon(data.itemID, data.itemLink)
            if icon then
                row.icon:SetTexture(icon)
                row.icon:Show()
            else
                row.icon:Hide()
            end
            for columnIndex, cell in ipairs(row.cells) do
                local value = cellValue(data, COLUMNS[columnIndex].key)
                cell:SetText(value)
                if COLUMNS[columnIndex].key == "name" then
                    cell:ClearAllPoints()
                    local columns = self:ColumnLayout()
                    cell:SetPoint("LEFT", columns[columnIndex].x + (icon and self:Scale(20) or 0), 0)
                    cell:SetWidth(columns[columnIndex].width - (icon and self:Scale(20) or 0))
                    if icon then
                        row.icon:ClearAllPoints()
                        row.icon:SetPoint("LEFT", columns[columnIndex].x, 0)
                    end
                end
            end
            if dataIndex == self.cursor then
                row.bg:SetColorTexture(c.cursorFill[1], c.cursorFill[2], c.cursorFill[3], c.cursorFill[4])
                row.bar:SetColorTexture(c.cursorBar[1], c.cursorBar[2], c.cursorBar[3], c.cursorBar[4])
                row.bar:Show()
                for _, cell in ipairs(row.cells) do
                    setColor(cell, c.text)
                end
            else
                row.bg:SetColorTexture(0, 0, 0, 0)
                row.bar:Hide()
                for _, cell in ipairs(row.cells) do
                    setColor(cell, c.text)
                end
            end
        else
            row.dataIndex = nil
            row:Hide()
        end
    end
    local selected = self.data[self.cursor]
    if selected then
        local parts = {}
        if selected.specFullText and selected.specFullText ~= "" then
            parts[#parts + 1] = "SPEC: " .. selected.specFullText
        end
        if selected.replacesText and selected.replacesText ~= "" then
            parts[#parts + 1] = "REPLACES: " .. selected.replacesText
        end
        if selected.upgradeText and selected.upgradeText ~= "" then
            parts[#parts + 1] = "UPGRADE: " .. selected.upgradeText
        end
        if selected.reqLevel then
            parts[#parts + 1] = "REQ: " .. tostring(selected.reqLevel)
        end
        if selected.cost then
            parts[#parts + 1] = "COST: " .. formatMoneyShort(tonumber(selected.cost) or 0)
        end
        if selected.sell then
            parts[#parts + 1] = "SELL: " .. formatMoneyShort(tonumber(selected.sell) or 0)
        end
        if selected.itemID then
            parts[#parts + 1] = "ITEM: " .. tostring(selected.itemID)
        end
        self.detail:SetText("DETAIL  " .. table.concat(parts, "  ·  "))
    else
        self.detail:SetText("")
    end
    self.empty:SetShown(#self.data == 0)
end

function Page:HandleWheel(delta)
    self:Move(delta > 0 and -3 or 3)
end

function Page:Move(delta)
    if #self.data == 0 then
        return
    end
    self:HideTooltip()
    self.cursor = math.max(1, math.min(#self.data, self.cursor + delta))
    self:Render()
end

function Page:ToggleSort(field)
    self:HideTooltip()
    if self.sortField == field then
        self.sortAsc = not self.sortAsc
    else
        self.sortField = field
        self.sortAsc = field ~= "rank" and field ~= "price"
    end
    local source = Upgrades:GetRows()
    local rows = {}
    for index, row in ipairs(source) do
        rows[index] = row
    end
    table.sort(rows, function(a, b)
        return compareRows(a, b, self.sortField, self.sortAsc)
    end)
    self.allData = rows
    self.data = self:FilteredRows()
    self.top = 1
    self.cursor = 1
    self:Render()
end

function Page:SearchSelected()
    local row = self.data[self.cursor]
    if not row then
        self.context.setMessage("No upgrade selected.", true)
        return
    end
    self.context.searchBuy(row.name)
end

function Page:Key(token, isRepeat)
    if self.pendingG then
        self.pendingG = false
        if token == "g" then
            self.cursor = 1
            self:Render()
        end
        return true
    end
    if token == "/" then
        self.context.openPrompt({
            prefix = "/",
            text = self.filter,
            historyKey = "search",
            selectAll = true,
        }, function(text)
            self.filter = string.gsub(tostring(text or ""), "^%s+", ""):gsub("%s+$", "")
            self:ApplyFilter()
        end)
    elseif token == "j" or token == "s" or token == "Down" then
        self:Move(1)
    elseif token == "k" or token == "w" or token == "Up" then
        self:Move(-1)
    elseif token == "C-d" or token == "PageDown" then
        self:Move(self.visibleRows or 5)
    elseif token == "C-u" or token == "PageUp" then
        self:Move(-(self.visibleRows or 5))
    elseif token == "g" then
        self.pendingG = true
    elseif token == "Enter" or token == "o" or token == "Space" then
        if not isRepeat then
            self:SearchSelected()
        end
    elseif token == "f" then
        local row = self.data[self.cursor]
        if row and not isRepeat then
            local ok = self.context.toggleFavorite({
                name = row.name,
                itemID = row.itemID,
                itemLink = row.itemLink,
                kind = "item",
                level = row.reqLevel,
            })
            if ok then
                self.context.setMessage("Toggled favorite: " .. tostring(row.name or "item"))
            end
        end
    elseif token == "r" or token == "R" then
        self.signature = nil
        self:LoadRows()
        self:Render()
        self.context.setMessage(Upgrades:StatusLabel())
    elseif token == ">" then
        local index = 1
        for position, key in ipairs(SORT_KEYS) do
            if key == self.sortField then
                index = position
                break
            end
        end
        index = index + 1
        if index > #SORT_KEYS then
            index = 1
        end
        self:ToggleSort(SORT_KEYS[index])
    elseif token == "<" then
        self:ToggleSort(self.sortField)
    end
    return true
end
