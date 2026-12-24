local ADDON_NAME, ns = ...

local Journal = ns.Journal

local PLUGIN_ID = "actionhouse.deal-journal"
local VISIBLE_ROWS = 14

local COLUMNS = {
    { key = "name", width = 0.42, align = "LEFT" },
    { key = "qty", width = 0.10, align = "RIGHT" },
    { key = "price", width = 0.17, align = "RIGHT" },
    { key = "note", width = 0.31, align = "LEFT" },
}

local Page = {}
Page.__index = Page

local pageInstance
local trackedAuctionHouse = { open = false }

local function trim(value)
    if type(value) ~= "string" then
        return ""
    end
    return value:match("^%s*(.-)%s*$") or ""
end

local function usableString(value)
    if type(value) ~= "string" then
        return nil
    end
    value = trim(value)
    return value ~= "" and value or nil
end

local function setColor(text, color)
    if not text or not color then
        return
    end
    text:SetTextColor(color[1], color[2], color[3])
end

local function isLeftClick(button)
    return button == "LeftButton" or button == 1
end

local function isRightClick(button)
    return button == "RightButton" or button == 2
end

local function clamp(value, minimum, maximum)
    if value < minimum then
        return minimum
    end
    if value > maximum then
        return maximum
    end
    return value
end

local function itemIDFromLink(link)
    if type(link) ~= "string" then
        return nil
    end
    return tonumber(link:match("item:(%d+)"))
end

local function formatTimestamp(timestamp, short)
    timestamp = tonumber(timestamp) or 0
    local date = rawget(_G, "date")
    if type(date) == "function" then
        local ok, text = pcall(date, short and "%m-%d %H:%M" or "%Y-%m-%d %H:%M", timestamp)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(timestamp)
end

local function selectionSnapshot(context)
    if type(context) ~= "table" or type(context.getSelection) ~= "function" then
        return nil
    end
    local selection = context.getSelection()
    if type(selection) ~= "table" then
        return nil
    end
    local info
    if type(context.getItemInfo) == "function" then
        info = context.getItemInfo(selection.itemLink or selection.itemID)
        if not info and selection.itemLink and selection.itemID then
            info = context.getItemInfo(selection.itemID)
        end
    end
    local link = selection.itemLink or (info and info.link)
    local itemID = tonumber(selection.itemID) or itemIDFromLink(link)
    local name = usableString(selection.name) or (info and usableString(info.name))
    if not name and link then
        name = link:match("%[(.-)%]")
    end
    if not name then
        return nil
    end
    local icon = usableString(selection.icon) or (info and usableString(info.icon))
    if not icon and type(context.itemIcon) == "function" then
        icon = context.itemIcon(itemID, link)
    end
    local price = tonumber(selection.price)
        or tonumber(selection.buyout)
        or tonumber(selection.minBid)
        or tonumber(selection.bid)
        or 0
    local quantity = tonumber(selection.qty) or tonumber(selection.quantity) or 1
    return {
        name = name,
        itemLink = link,
        itemID = itemID,
        quality = tonumber(selection.quality) or tonumber(info and info.quality) or 1,
        icon = icon,
        unitPrice = math.max(0, price),
        quantity = math.max(1, math.floor(quantity)),
    }
end

local function refreshPage()
    if pageInstance then
        pageInstance:Render()
    end
end

function Page:Scale(value)
    return self.context.scale(value)
end

function Page:Theme()
    return self.context.colors()
end

function Page:New(context)
    local self = setmetatable({}, Page)
    self.context = context
    self.frame = context.frame
    self.cursor = 1
    self.top = 1
    self.filter = ""
    self.pendingClear = false
    self.data = {}
    self.all = {}
    self.visibleRows = VISIBLE_ROWS

    self.frame:EnableMouse(true)
    self.frame:EnableMouseWheel(true)
    self.frame:SetScript("OnMouseWheel", function(_, delta)
        if delta == 0 then
            return
        end
        self:Scroll(delta > 0 and -3 or 3)
    end)

    self.header = self.context.createFont(self.frame, "ARTWORK", "GameFontNormalSmall")
    self.header:SetPoint("TOPLEFT", self:Scale(8), -self:Scale(4))
    self.header:SetPoint("TOPRIGHT", -self:Scale(8), -self:Scale(4))
    self.header:SetHeight(self:Scale(18))
    self.header:SetJustifyH("LEFT")
    self.header:SetText("DEAL JOURNAL")

    self.columnLabels = {}
    for index, column in ipairs(COLUMNS) do
        local label = self.context.createFont(self.frame, "ARTWORK", "GameFontNormalSmall")
        label:SetHeight(self:Scale(18))
        label:SetJustifyH(column.align)
        label:SetJustifyV("MIDDLE")
        label:SetText(
            column.key == "name" and "ITEM"
                or (column.key == "qty" and "QTY" or (column.key == "price" and "PRICE" or "NOTE"))
        )
        self.columnLabels[index] = label
    end

    self.detail = self.context.createFont(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.detail:SetPoint("BOTTOMLEFT", self:Scale(8), self:Scale(24))
    self.detail:SetPoint("BOTTOMRIGHT", -self:Scale(8), self:Scale(24))
    self.detail:SetHeight(self:Scale(34))
    self.detail:SetJustifyH("LEFT")
    self.detail:SetJustifyV("BOTTOM")
    self.detail:SetWordWrap(true)

    self.footer = self.context.createFont(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", self:Scale(8), self:Scale(4))
    self.footer:SetPoint("BOTTOMRIGHT", -self:Scale(8), self:Scale(4))
    self.footer:SetHeight(self:Scale(18))
    self.footer:SetJustifyH("LEFT")
    self.footer:SetWordWrap(false)

    self.empty = self.context.createFont(self.frame, "ARTWORK", "GameFontHighlight")
    self.empty:SetPoint("CENTER", 0, 0)
    self.empty:SetText("No deals logged. Select an item and press n.")
    self.empty:Hide()

    self.rows = {}
    for index = 1, VISIBLE_ROWS do
        local row = CreateFrame("Frame", nil, self.frame)
        row:SetHeight(self:Scale(24))
        row:EnableMouse(true)
        row:EnableMouseWheel(true)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bar = row:CreateTexture(nil, "BORDER")
        row.bar:SetPoint("TOPLEFT")
        row.bar:SetPoint("BOTTOMLEFT")
        row.bar:SetWidth(3)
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
            if not isLeftClick(button) and not isRightClick(button) then
                return
            end
            self.cursor = row.dataIndex
            self.pendingClear = false
            self:Render()
            if isRightClick(button) then
                self:SearchSelected()
            end
        end)
        row:Hide()
        self.rows[index] = row
    end

    self:ApplyTheme()
    return self
end

function Page:ApplyTheme()
    local c = self:Theme()
    setColor(self.header, c.gold)
    setColor(self.detail, c.dim)
    setColor(self.footer, c.dim)
    setColor(self.empty, c.dim)
    for _, label in ipairs(self.columnLabels) do
        setColor(label, c.gold)
    end
    for _, row in ipairs(self.rows) do
        row.bg:SetColorTexture(0, 0, 0, 0)
        row.bar:Hide()
        for _, cell in ipairs(row.cells) do
            setColor(cell, c.text)
        end
    end
    self:Layout()
    self:Render()
end

function Page:Columns()
    local width = self.frame:GetWidth() or 0
    if width <= 0 then
        width = self:Scale(640)
    end
    local margin = self:Scale(8)
    local usable = math.max(self:Scale(100), width - margin * 2)
    local columns = {}
    local x = margin
    for _, column in ipairs(COLUMNS) do
        local columnWidth = usable * column.width
        columns[#columns + 1] = { x = x, width = columnWidth, align = column.align }
        x = x + columnWidth
    end
    return columns
end

function Page:Layout()
    local height = self.frame:GetHeight() or 0
    if height <= 0 then
        height = self:Scale(460)
    end
    self.visibleRows = math.max(1, math.min(VISIBLE_ROWS, math.floor((height - self:Scale(108)) / self:Scale(24))))
    self.visibleRows = math.max(1, self.visibleRows)
    local columns = self:Columns()
    for index, label in ipairs(self.columnLabels) do
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", columns[index].x, -self:Scale(24))
        label:SetWidth(columns[index].width)
    end
end

function Page:LoadData()
    self.all = Journal:Entries()
    self.data = Journal:Filtered(self.filter)
    if #self.data == 0 then
        self.cursor = 1
        self.top = 1
    else
        self.cursor = clamp(self.cursor, 1, #self.data)
        local maxTop = math.max(1, #self.data - self.visibleRows + 1)
        self.top = clamp(self.top, 1, maxTop)
    end
end

function Page:EnsureCursorVisible()
    if #self.data == 0 then
        self.top = 1
        return
    end
    if self.cursor < self.top then
        self.top = self.cursor
    elseif self.cursor >= self.top + self.visibleRows then
        self.top = self.cursor - self.visibleRows + 1
    end
    local maxTop = math.max(1, #self.data - self.visibleRows + 1)
    self.top = clamp(self.top, 1, maxTop)
end

function Page:AuctionHouseLabel()
    local state = type(self.context.getAuctionHouseState) == "function" and self.context.getAuctionHouseState() or nil
    if type(state) ~= "table" then
        state = { open = trackedAuctionHouse.open }
    end
    if state.scanLocked then
        return "AH scan locked"
    elseif state.demo then
        return "AH demo"
    elseif state.open then
        return "AH open"
    end
    return "AH closed"
end

function Page:Render()
    self:Layout()
    self:LoadData()
    local c = self:Theme()
    local rowHeight = self:Scale(24)
    local columns = self:Columns()
    local total = #self.all
    local shown = #self.data
    local filterText = self.filter ~= "" and ("  ·  filter: " .. self.filter) or ""
    local countText
    if self.filter ~= "" then
        countText = string.format("%d/%d entries", shown, total)
    elseif total == 1 then
        countText = "1 entry"
    else
        countText = string.format("%d entries", total)
    end
    self.footer:SetText(
        string.format(
            "%s%s  ·  %s  ·  n log  / filter  Enter search  f favorite",
            countText,
            filterText,
            self:AuctionHouseLabel()
        )
    )
    self.empty:SetText(
        total == 0 and "No deals logged. Select an item and press n."
            or "No deals match this filter. Press / to change it."
    )
    self.empty:SetShown(shown == 0)

    for index, row in ipairs(self.rows) do
        local dataIndex = self.top + index - 1
        local item = self.data[dataIndex]
        if item and dataIndex <= self.top + self.visibleRows - 1 then
            local entry = item.entry
            row.dataIndex = dataIndex
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", self:Scale(2), -(self:Scale(44) + (index - 1) * rowHeight))
            row:SetPoint("TOPRIGHT", -self:Scale(2), -(self:Scale(44) + (index - 1) * rowHeight))
            row:SetHeight(rowHeight - self:Scale(2))
            row:Show()
            local icon
            if type(self.context.itemIcon) == "function" then
                icon = self.context.itemIcon(entry.itemID, entry.itemLink)
            end
            if not icon then
                icon = entry.icon
            end
            if icon then
                row.icon:SetTexture(icon)
                row.icon:ClearAllPoints()
                row.icon:SetPoint("LEFT", columns[1].x + self:Scale(2), 0)
                row.icon:Show()
            else
                row.icon:Hide()
            end
            local nameOffset = icon and self:Scale(21) or 0
            local nameCell = row.cells[1]
            nameCell:ClearAllPoints()
            nameCell:SetPoint("LEFT", columns[1].x + nameOffset, 0)
            nameCell:SetWidth(math.max(self:Scale(20), columns[1].width - nameOffset))
            nameCell:SetText(tostring(entry.name or "?"))
            row.cells[2]:SetText("x" .. tostring(entry.quantity or 1))
            local money = type(self.context.formatMoney) == "function"
                    and self.context.formatMoney(entry.unitPrice or 0)
                or tostring(entry.unitPrice or 0)
            row.cells[3]:SetText(money)
            local showNotes = Journal:GetShowNotes()
            row.cells[4]:SetText(showNotes and tostring(entry.note or "") or "")
            for columnIndex, cell in ipairs(row.cells) do
                if columnIndex > 1 then
                    cell:ClearAllPoints()
                    cell:SetPoint("LEFT", columns[columnIndex].x, 0)
                    cell:SetWidth(columns[columnIndex].width)
                end
            end
            if dataIndex == self.cursor then
                row.bg:SetColorTexture(c.cursorFill[1], c.cursorFill[2], c.cursorFill[3], c.cursorFill[4])
                row.bar:SetColorTexture(c.cursorBar[1], c.cursorBar[2], c.cursorBar[3], c.cursorBar[4])
                row.bar:Show()
            else
                row.bg:SetColorTexture(0, 0, 0, 0)
                row.bar:Hide()
            end
        else
            row.dataIndex = nil
            row:Hide()
        end
    end

    if self.pendingClear then
        self.detail:SetText("Press c again to clear the journal.")
    else
        local selected = self.data[self.cursor]
        if selected then
            local entry = selected.entry
            local parts = {
                tostring(entry.name or "?"),
                "qty " .. tostring(entry.quantity or 1),
                "unit " .. (type(self.context.formatMoney) == "function" and self.context.formatMoney(
                    entry.unitPrice or 0
                ) or tostring(entry.unitPrice or 0)),
                formatTimestamp(entry.timestamp),
            }
            if Journal:GetShowNotes() then
                parts[#parts + 1] = "note: " .. (entry.note or "none")
            end
            self.detail:SetText(table.concat(parts, "  ·  "))
        else
            self.detail:SetText("")
        end
    end
end

function Page:Show()
    self.pendingClear = false
    self:LoadData()
    self:EnsureCursorVisible()
    self:Render()
end

function Page:Hide()
    self.pendingClear = false
end

function Page:Move(delta)
    if #self.data == 0 then
        return
    end
    self.pendingClear = false
    self.cursor = clamp(self.cursor + delta, 1, #self.data)
    self:EnsureCursorVisible()
    self:Render()
end

function Page:Scroll(delta)
    if #self.data == 0 then
        return
    end
    local maxTop = math.max(1, #self.data - self.visibleRows + 1)
    self.top = clamp(self.top + delta, 1, maxTop)
    self:Render()
end

function Page:SearchSelected()
    local selected = self.data[self.cursor]
    if not selected then
        self.context.setMessage("No journal entry selected.", true)
        return
    end
    self.context.searchBuy(selected.entry.name)
end

function Page:LogSelection()
    local snapshot = selectionSnapshot(self.context)
    if not snapshot then
        self.context.setMessage("No item selected in the main window.", true)
        return
    end
    local function add(note)
        local entry = Journal:Add(snapshot, note)
        if not entry then
            self.context.setMessage("Could not log that item.", true)
            return
        end
        self.cursor = 1
        self.top = 1
        self.pendingClear = false
        self:Render()
        self.context.setMessage("Logged " .. tostring(entry.name) .. ".")
    end
    local opened = self.context.openPrompt({
        prefix = "Note: ",
        historyKey = "journal-note",
    }, function(text)
        add(text)
    end)
    if not opened then
        add("")
    end
end

function Page:EditNote()
    local selected = self.data[self.cursor]
    if not selected then
        self.context.setMessage("No journal entry selected.", true)
        return
    end
    local entry = selected.entry
    local opened = self.context.openPrompt({
        prefix = "Note: ",
        text = entry.note or "",
        historyKey = "journal-note",
        selectAll = true,
    }, function(text)
        Journal:SetNote(entry, text)
        self.pendingClear = false
        self:Render()
        self.context.setMessage("Updated note for " .. tostring(entry.name) .. ".")
    end)
    if not opened then
        self.context.setMessage("Could not open the note editor.", true)
    end
end

function Page:DeleteSelected()
    local selected = self.data[self.cursor]
    if not selected then
        self.context.setMessage("No journal entry selected.", true)
        return
    end
    local name = selected.entry.name
    Journal:Delete(selected.entry)
    self.pendingClear = false
    self:LoadData()
    if self.cursor > #self.data then
        self.cursor = math.max(1, #self.data)
    end
    self:EnsureCursorVisible()
    self:Render()
    self.context.setMessage("Deleted " .. tostring(name) .. ".")
end

function Page:StartClear()
    if Journal:Count() == 0 then
        self.pendingClear = false
        self:Render()
        self.context.setMessage("No journal entries to clear.")
        return
    end
    self.pendingClear = true
    self:Render()
end

function Page:ClearJournal()
    local count = Journal:Clear()
    self.pendingClear = false
    self.filter = ""
    self.cursor = 1
    self.top = 1
    self:Render()
    self.context.setMessage("Cleared " .. tostring(count) .. " journal entries.")
end

function Page:StartFilter()
    local opened = self.context.openPrompt({
        prefix = "/",
        text = self.filter,
        historyKey = "search",
        selectAll = true,
    }, function(text)
        self.filter = trim(text)
        self.pendingClear = false
        self.cursor = 1
        self.top = 1
        self:Render()
        self.context.setMessage(self.filter ~= "" and ("Journal filter: " .. self.filter) or "Journal filter cleared.")
    end)
    if not opened then
        self.context.setMessage("Could not open the filter prompt.", true)
    end
end

function Page:ToggleFavorite()
    local selected = self.data[self.cursor]
    if not selected then
        self.context.setMessage("No journal entry selected.", true)
        return
    end
    local entry = selected.entry
    local ok = self.context.toggleFavorite({
        name = entry.name,
        itemID = entry.itemID,
        itemLink = entry.itemLink,
        kind = "item",
    })
    if ok then
        self.context.setMessage("Toggled favorite: " .. tostring(entry.name or "item"))
    end
end

function Page:Refresh()
    Journal:Normalize()
    self.pendingClear = false
    self:LoadData()
    if self.cursor > #self.data then
        self.cursor = math.max(1, #self.data)
    end
    self:EnsureCursorVisible()
    self:Render()
    self.context.setMessage(string.format("Deal Journal refreshed: %d entries.", Journal:Count()))
end

function Page:Key(token, isRepeat)
    if self.pendingClear then
        if token == "c" then
            if not isRepeat then
                self:ClearJournal()
            end
            return true
        end
        self.pendingClear = false
    end
    if token == "j" or token == "Down" then
        self:Move(1)
    elseif token == "k" or token == "Up" then
        self:Move(-1)
    elseif token == "g" then
        if #self.data > 0 then
            self.cursor = 1
            self.top = 1
            self.pendingClear = false
            self:Render()
        end
    elseif token == "G" then
        if #self.data > 0 then
            self.cursor = #self.data
            self.pendingClear = false
            self:EnsureCursorVisible()
            self:Render()
        end
    elseif token == "n" then
        if not isRepeat then
            self:LogSelection()
        end
    elseif token == "e" then
        if not isRepeat then
            self:EditNote()
        end
    elseif token == "Enter" or token == "Space" then
        if not isRepeat then
            self:SearchSelected()
        end
    elseif token == "f" then
        if not isRepeat then
            self:ToggleFavorite()
        end
    elseif token == "/" then
        self:StartFilter()
    elseif token == "x" then
        if not isRepeat then
            self:DeleteSelected()
        end
    elseif token == "c" then
        if not isRepeat then
            self:StartClear()
        end
    elseif token == "r" or token == "R" then
        if not isRepeat then
            self:Refresh()
        end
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

local function lastEntryText()
    local entry = Journal:Last()
    if not entry then
        return "none"
    end
    return string.format("%s (%s)", tostring(entry.name), formatTimestamp(entry.timestamp, true))
end

local function registerPlugin()
    local api = rawget(_G, "ActionHouseAPI")
    if
        type(api) ~= "table"
        or type(api.APIVersion) ~= "number"
        or api.APIVersion < 1
        or type(api.RegisterPlugin) ~= "function"
    then
        return
    end

    local handle = api.RegisterPlugin({
        id = PLUGIN_ID,
        name = "Deal Journal",
        version = addonVersion(),
        apiVersion = api.APIVersion,
        description = "Log selected auction items and notes in a local deal journal.",
        onEnabledChanged = function(enabled)
            if pageInstance then
                pageInstance.pendingClear = false
                if enabled then
                    refreshPage()
                end
            end
        end,
        settings = {
            title = "Deal Journal",
            items = {
                {
                    id = "maxentries",
                    aliases = { "max", "cap" },
                    label = "Maximum entries",
                    description = "Oldest journal entries are trimmed when the journal grows past this limit.",
                    kind = "number",
                    min = Journal.MIN_ENTRIES,
                    max = Journal.MAX_ENTRIES,
                    step = 25,
                    suffix = " entries",
                    get = function()
                        return Journal:GetMaxEntries()
                    end,
                    set = function(value)
                        local ok, err = Journal:SetMaxEntries(value)
                        if not ok then
                            return false, err
                        end
                        refreshPage()
                    end,
                },
                {
                    id = "shownotes",
                    aliases = { "notes" },
                    label = "Show notes",
                    description = "Show journal notes in the list and selected-entry details.",
                    kind = "switch",
                    get = function()
                        return Journal:GetShowNotes()
                    end,
                    set = function(value)
                        Journal:SetShowNotes(value == true)
                        refreshPage()
                    end,
                },
            },
        },
        create = function(context)
            pageInstance = Page:New(context)
            return pageInstance
        end,
    })
    if not handle then
        return
    end

    handle:AddCommand({
        name = "journal",
        aliases = { "deals" },
        usage = "journal [status]",
        desc = "Open the Deal Journal, or report its entry count and last item.",
        complete = function()
            return { "status" }
        end,
        run = function(rest)
            local text = trim(rest):lower()
            if text == "status" then
                api.Notify(string.format("Deal Journal: %d entries; last: %s", Journal:Count(), lastEntryText()), false)
            elseif text == "" then
                local openPage = api.OpenPluginPage
                local ok, err = false, nil
                if type(openPage) == "function" then
                    ok, err = openPage(PLUGIN_ID)
                end
                if not ok and type(api.Notify) == "function" then
                    api.Notify(err or "Could not open the Deal Journal page.", true)
                end
            else
                if type(api.Notify) == "function" then
                    api.Notify("Usage: journal [status]", true)
                end
            end
        end,
    })

    handle:On("auction_house_show", function(payload)
        trackedAuctionHouse.open = type(payload) ~= "table" or payload.open ~= false
        refreshPage()
    end)
    handle:On("auction_house_closed", function(payload)
        trackedAuctionHouse.open = type(payload) == "table" and payload.open == true or false
        refreshPage()
    end)

    handle:AddStatusLines(function()
        local count = Journal:Count()
        local filter = pageInstance and pageInstance.filter or ""
        return {
            string.format("entries: %d", count),
            "last: " .. lastEntryText(),
            "filter: " .. (filter ~= "" and filter or "none"),
        }
    end)
end

Journal:Init()
registerPlugin()
