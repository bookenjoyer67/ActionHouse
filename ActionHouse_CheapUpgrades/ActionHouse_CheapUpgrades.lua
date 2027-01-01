local ADDON_NAME = ...

local Upgrades = {}

local function isRightClick(button)
    return button == "RightButton" or button == 2
end

local function getCheapUpgrades()
    return rawget(_G, "CheapUpgrades")
end

local function itemIDFromLink(link)
    if type(link) ~= "string" then
        return nil
    end
    return tonumber(link:match("item:(%d+)"))
end

local function itemName(cu, link)
    if type(link) ~= "string" then
        return nil
    end
    local engine = cu.Engine
    local getInfo = engine and engine.GetItemInfo
    if type(getInfo) == "function" then
        local ok, name = pcall(getInfo, link)
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    return link:match("%[(.-)%]")
end

local function classToken(cu)
    if type(cu.GetClass) == "function" then
        local ok, class = pcall(cu.GetClass, cu)
        if ok and class then
            return class
        end
    end
    local unitClass = rawget(_G, "UnitClass")
    if type(unitClass) == "function" then
        local ok, _, class = pcall(unitClass, "player")
        if ok and class then
            return class
        end
    end
    return nil
end

local function shortSpecName(cu, spec)
    if not spec then
        return "?"
    end
    local scoring = cu.Scoring
    local class = classToken(cu)
    local short = scoring and scoring.SPEC_SHORT
    local label = class and spec.key and short and short[class .. "." .. spec.key]
    return label or spec.name or spec.key or "?"
end

local function currentSpec(cu)
    if type(cu.GetSpec) == "function" then
        local ok, spec = pcall(cu.GetSpec, cu)
        if ok then
            return spec
        end
    end
    return nil
end

local function pctText(gain, old)
    gain = tonumber(gain) or 0
    old = tonumber(old) or 0
    if old <= 0 then
        return gain > 0 and "NEW" or ""
    end
    local pct = gain / old * 100
    if pct >= 999 then
        return ">999%"
    end
    return string.format("%+.0f%%", pct)
end

local function upgradeStrength(info)
    if not info then
        return 0
    end
    local best = tonumber(info.pct) or 0
    for _, entry in ipairs(info.perSlot or {}) do
        local pct = 0
        if entry.old and entry.old > 0 then
            pct = (tonumber(entry.gain) or 0) / entry.old * 100
        elseif (tonumber(entry.gain) or 0) > 0 then
            pct = 999
        end
        if pct > best then
            best = pct
        end
    end
    return best
end

local function slotLabel(cu, info, result)
    if info then
        if info.slotName then
            return info.slotName
        end
        local scoring = cu.Scoring
        local names = scoring and scoring.SLOT_NAMES
        if names and info.slot and names[info.slot] then
            return names[info.slot]
        end
    end
    local scoring = cu.Scoring
    local names = scoring and scoring.SLOT_NAMES
    if result and names and result.slot and names[result.slot] then
        return names[result.slot]
    end
    return result and tostring(result.equipLoc or "") or ""
end

local function replacesText(cu, info)
    local parts = {}
    for _, link in ipairs(info and info.replaced or {}) do
        local name = itemName(cu, link)
        if name then
            parts[#parts + 1] = name
        end
    end
    if #parts > 0 then
        return table.concat(parts, " + ")
    end
    if info and (tonumber(info.gain) or 0) > 0 and (not info.old or (tonumber(info.old) or 0) <= 0) then
        return "NEW"
    end
    return ""
end

function Upgrades:Available()
    return type(getCheapUpgrades()) == "table"
end

function Upgrades:EnsureLoaded()
    local cu = getCheapUpgrades()
    if not cu then
        return
    end
    if type(cu.results) == "table" and #cu.results > 0 then
        return
    end
    if cu.Engine and cu.Engine.preparing then
        return
    end
    if type(cu.LoadSaved) == "function" then
        pcall(cu.LoadSaved, cu)
    end
end

function Upgrades:ItemInfos(link)
    local cu = getCheapUpgrades()
    if not cu or type(link) ~= "string" then
        return {}
    end

    local list = {}
    local seen = {}
    local function add(ctx, info)
        if not ctx or not info then
            return
        end
        local key = (ctx.spec and ctx.spec.key) or tostring(ctx)
        if seen[key] then
            return
        end
        seen[key] = true
        list[#list + 1] = { ctx = ctx, info = info }
    end

    local spec = currentSpec(cu)
    local watched = {}
    if type(cu.WatchedInfo) == "function" then
        local ok, entries = pcall(cu.WatchedInfo, cu, link)
        if ok and type(entries) == "table" then
            watched = entries
        end
    end

    local currentKey = spec and spec.key
    local hasCurrent = false
    for _, entry in ipairs(watched) do
        if currentKey and entry.ctx and entry.ctx.spec and entry.ctx.spec.key == currentKey then
            hasCurrent = true
            break
        end
    end

    if not hasCurrent then
        local ctx
        if spec and type(cu.SpecContext) == "function" then
            local ok, value = pcall(cu.SpecContext, cu, spec)
            if ok then
                ctx = value
            end
        end
        if not ctx then
            ctx = cu.ctx
        end
        if ctx and type(cu.UpgradeInfo) == "function" then
            local ok, info = pcall(cu.UpgradeInfo, cu, link, ctx)
            if ok then
                add(ctx, info)
            end
        end
    end

    for _, entry in ipairs(watched) do
        if type(entry) == "table" then
            add(entry.ctx, entry.info)
        end
    end
    return list
end

function Upgrades:BuildComparison(cu, result, infos)
    local spec = currentSpec(cu)
    local currentKey = spec and spec.key

    local currentEntry, bestUpgrade
    local upgradeEntries = {}
    for _, entry in ipairs(infos or {}) do
        local info = entry.info
        if currentKey and entry.ctx and entry.ctx.spec and entry.ctx.spec.key == currentKey then
            currentEntry = entry
        end
        if info and info.state == "upgrade" then
            upgradeEntries[#upgradeEntries + 1] = entry
            if not bestUpgrade or upgradeStrength(info) > upgradeStrength(bestUpgrade.info) then
                bestUpgrade = entry
            end
        end
    end

    local primary
    local currentIsUpgrade = currentEntry and currentEntry.info and currentEntry.info.state == "upgrade"
    if currentIsUpgrade or (currentEntry and not bestUpgrade) then
        primary = currentEntry
    else
        primary = bestUpgrade or (infos or {})[1]
    end
    local primaryInfo = primary and primary.info or nil

    local specSource = #upgradeEntries > 0 and upgradeEntries or (primary and { primary } or {})
    local shortParts, fullParts, seenSpec = {}, {}, {}
    for _, entry in ipairs(specSource) do
        local entrySpec = entry.ctx and entry.ctx.spec
        local key = entrySpec and entrySpec.key or "?"
        if not seenSpec[key] then
            seenSpec[key] = true
            shortParts[#shortParts + 1] = shortSpecName(cu, entrySpec)
            fullParts[#fullParts + 1] = entrySpec and entrySpec.name or key
        end
    end
    if #shortParts == 0 and spec then
        shortParts[1] = shortSpecName(cu, spec)
        fullParts[1] = spec.name or spec.key or "?"
    end

    local infoSlot = primaryInfo and slotLabel(cu, primaryInfo, result) or slotLabel(cu, nil, result)
    local infoGain = primaryInfo and tonumber(primaryInfo.gain) or tonumber(result.gain)
    local infoOld = primaryInfo and tonumber(primaryInfo.old) or tonumber(result.old)
    local infoPct = primaryInfo and tonumber(primaryInfo.pct)
    if not infoPct and infoGain and infoOld and infoOld > 0 then
        infoPct = infoGain / infoOld * 100
    end
    if not infoPct then
        infoPct = tonumber(result.pct) or 0
    end

    local replacement = replacesText(cu, primaryInfo)
    if replacement == "" and (not infoOld or infoOld <= 0) and (infoGain or 0) > 0 then
        replacement = "NEW"
    end
    local upgrade = primaryInfo and pctText(infoGain, infoOld) or pctText(result.gain, result.old)
    if upgrade == "" then
        upgrade = pctText(result.gain, result.old)
    end

    return {
        infos = infos,
        primary = primary,
        primaryInfo = primaryInfo,
        specText = table.concat(shortParts, ", "),
        specFullText = table.concat(fullParts, ", "),
        specSort = table.concat(shortParts, ", "):lower(),
        slot = infoSlot,
        pct = infoPct,
        gain = infoGain,
        old = infoOld,
        upgradeText = upgrade,
        replacesText = replacement,
        reqLevel = primaryInfo and tonumber(primaryInfo.reqLevel) or tonumber(result.reqLevel),
    }
end

function Upgrades:GetRows()
    local cu = getCheapUpgrades()
    if not cu or type(cu.results) ~= "table" then
        return {}
    end

    local spec = currentSpec(cu)
    local watchedKeys = {}
    if type(cu.GetWatchedSpecs) == "function" then
        local ok, specs = pcall(cu.GetWatchedSpecs, cu)
        if ok and type(specs) == "table" then
            for _, watched in ipairs(specs) do
                if watched and watched.key then
                    watchedKeys[#watchedKeys + 1] = watched.key
                end
            end
        end
    end
    local cacheKey = string.format(
        "%s|%s|%s|%s|%s",
        tostring(cu.results),
        tostring(cu.lastFullEval),
        tostring(spec and spec.key),
        tostring(#cu.results),
        table.concat(watchedKeys, ",")
    )
    if self.cacheKey == cacheKey and self.cacheRows then
        return self.cacheRows
    end

    local rows = {}
    for index, result in ipairs(cu.results) do
        if type(result) == "table" then
            local infos = self:ItemInfos(result.link)
            local comparison = self:BuildComparison(cu, result, infos)
            rows[#rows + 1] = {
                view = "upgrade",
                rank = index,
                name = result.name or "?",
                quality = result.quality or 1,
                icon = result.icon,
                itemID = itemIDFromLink(result.link),
                itemLink = result.link,
                slot = comparison.slot,
                spec = comparison.specSort,
                specText = comparison.specText,
                specFullText = comparison.specFullText,
                specSort = comparison.specSort,
                replaces = comparison.replacesText,
                pct = comparison.pct,
                gain = comparison.gain,
                old = comparison.old,
                upgradeText = comparison.upgradeText,
                replacesText = comparison.replacesText,
                price = tonumber(result.price) or 0,
                cost = tonumber(result.cost),
                sell = tonumber(result.sell),
                reqLevel = comparison.reqLevel,
            }
        end
    end
    self.cacheKey = cacheKey
    self.cacheRows = rows
    return rows
end

function Upgrades:Signature()
    local cu = getCheapUpgrades()
    if not cu then
        return "none"
    end
    local spec = currentSpec(cu)
    local count = type(cu.results) == "table" and #cu.results or 0
    return string.format(
        "%d:%s:%s:%s:%s",
        count,
        tostring(cu.lastFullEval),
        tostring(cu.Engine and cu.Engine.preparing),
        tostring(spec and spec.key),
        tostring(cu.status)
    )
end

function Upgrades:StatusLabel()
    local cu = getCheapUpgrades()
    if not cu then
        return "CU: off"
    end
    if cu.Engine and cu.Engine.preparing then
        return "CU: loading"
    end
    local count = type(cu.results) == "table" and #cu.results or 0
    if count == 0 then
        return "CU: no scan"
    end
    return string.format("CU: %d upgrades", count)
end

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

local function addonVersion()
    local cAddons = rawget(_G, "C_AddOns")
    local get = cAddons and cAddons.GetAddOnMetadata or rawget(_G, "GetAddOnMetadata")
    if type(get) == "function" then
        local ok, value = pcall(get, ADDON_NAME, "Version")
        if ok and type(value) == "string" and value ~= "" then
            return value
        end
    end
    return "1"
end

local function registerPlugin()
    local api = rawget(_G, "ActionHouseAPI")
    if type(api) ~= "table" or type(api.APIVersion) ~= "number" or api.APIVersion < 1 or type(api.RegisterPlugin) ~= "function" then
        return
    end
    api.RegisterPlugin({
        id = "actionhouse.cheap-upgrades",
        name = "Cheap Upgrades",
        version = addonVersion(),
        apiVersion = api.APIVersion,
        description = "Cheap Upgrades suggestions and comparisons.",
        available = function()
            return type(getCheapUpgrades()) == "table"
        end,
        create = function(context)
            return Page:New(context)
        end,
    })
end

registerPlugin()
