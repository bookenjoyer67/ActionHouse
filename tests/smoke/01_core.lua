ns.UI:Init()
check("frame created", ns.UI.frame ~= nil)
check("state created", ns.UI.state ~= nil)
ns.UI:ShowDemo("buy")
flushTimers()
check("demo shown", ns.UI:IsShown())
check("demo rows", ns.UI.state:GetRowCount() > 10, ns.UI.state:GetRowCount())
check("focus captured", keyboardFocus == ns.UI.catcher, tostring(keyboardFocus))
check("saved text scale applied", ns.UI.titleBar.title.__font.size == 23, ns.UI.titleBar.title.__font.size)
ns.UI:SetTextScale(100)
check(
    "text scale reset leaves window scale",
    ns.UI.frame:GetScale() == 1 and ns.UI.titleBar.title.__font.size == 21,
    tostring(ns.UI.frame:GetScale()) .. "/" .. tostring(ns.UI.titleBar.title.__font.size)
)
check(
    "100% is the rebased old 130% baseline",
    ns.UI.titleBar.title.__font.size == 21
        and ns.UI.prompt.edit.__font.size == 16
        and ns.UI.list.rowFrames[1].texts[1].__font.size == 13
        and math.abs(ns.UI.list.rowFrames[1]:GetHeight() - (18 * 1.3)) < 0.01
        and math.abs(ns.UI.help.lines[1]:GetHeight() - (16 * 1.3)) < 0.01
        and math.abs(ns.UI.confirm.text:GetHeight() - (48 * 1.3)) < 0.01,
    tostring(ns.UI.titleBar.title.__font.size)
        .. "/"
        .. tostring(ns.UI.list.rowFrames[1]:GetHeight())
        .. "/"
        .. tostring(ns.UI.help.lines[1]:GetHeight())
)
check("rows rendered", #ns.UI.list.rowFrames > 0, #ns.UI.list.rowFrames)

do
    local expectedWidth = ns.Fonts:Scale(56)
    local expectedHeight = ns.Fonts:Scale(18)
    local compact = true
    local detail = ""
    for _, tab in ipairs(ns.UI:GetTabs()) do
        local button = ns.UI.tabButtons[tab]
        if
            not button
            or math.abs(button:GetWidth() - expectedWidth) > 0.01
            or math.abs(button:GetHeight() - expectedHeight) > 0.01
        then
            compact = false
            detail = tostring(tab)
                .. ":"
                .. tostring(button and button:GetWidth())
                .. "x"
                .. tostring(button and button:GetHeight())
            break
        end
    end
    check(
        "main tabs use compact Results/Filters dimensions by default",
        compact
            and ns.UI.tabButtons.buy.text.__font.size == ns.UI.searchBar.resultsTab.text.__font.size,
        detail
    )
end

do
    local renderProbe = {
        row = ns.UI.list.rowFrames[1],
        nameSetCalls = 0,
        colorCalls = 0,
        bgCalls = 0,
        cursorCalls = 0,
    }
    renderProbe.name = renderProbe.row.texts[2]
    renderProbe.bg = renderProbe.row.bg
    renderProbe.cursor = renderProbe.row.cursorBar
    renderProbe.data = ns.UI.state.rows[ns.UI.state.top]
    renderProbe.savedName = renderProbe.data.name
    renderProbe.originalSetText = renderProbe.name.SetText
    renderProbe.originalSetColor = renderProbe.name.SetTextColor
    renderProbe.originalBgColor = renderProbe.bg.SetColorTexture
    renderProbe.originalCursorColor = renderProbe.cursor.SetColorTexture
    renderProbe.name.SetText = function(self, value)
        renderProbe.nameSetCalls = renderProbe.nameSetCalls + 1
        return renderProbe.originalSetText(self, value)
    end
    renderProbe.name.SetTextColor = function(self, r, g, b)
        renderProbe.colorCalls = renderProbe.colorCalls + 1
        return renderProbe.originalSetColor(self, r, g, b)
    end
    renderProbe.bg.SetColorTexture = function(self, r, g, b, a)
        renderProbe.bgCalls = renderProbe.bgCalls + 1
        return renderProbe.originalBgColor(self, r, g, b, a)
    end
    renderProbe.cursor.SetColorTexture = function(self, r, g, b, a)
        renderProbe.cursorCalls = renderProbe.cursorCalls + 1
        return renderProbe.originalCursorColor(self, r, g, b, a)
    end
    ns.UI.list:Refresh()
    check(
        "unchanged row refresh skips text and color calls",
        renderProbe.nameSetCalls == 0
            and renderProbe.colorCalls == 0
            and renderProbe.bgCalls == 0
            and renderProbe.cursorCalls == 0,
        renderProbe.nameSetCalls
            .. "/"
            .. renderProbe.colorCalls
            .. "/"
            .. renderProbe.bgCalls
            .. "/"
            .. renderProbe.cursorCalls
    )
    renderProbe.data.name = "Optimization probe"
    ns.UI.list:Refresh()
    check(
        "changed row data still redraws cached text",
        renderProbe.nameSetCalls == 1 and renderProbe.name:GetText():find("Optimization probe", 1, true) ~= nil,
        renderProbe.nameSetCalls .. "/" .. tostring(renderProbe.name:GetText())
    )
    renderProbe.data.name = renderProbe.savedName
    renderProbe.name.SetText = nil
    renderProbe.name.SetTextColor = nil
    renderProbe.bg.SetColorTexture = nil
    renderProbe.cursor.SetColorTexture = nil
    ns.UI.list:Refresh()

    renderProbe.statusText = ns.UI.statusBar.left
    renderProbe.messageText = ns.UI.message
    renderProbe.detailText = ns.UI.detail
    renderProbe.originalStatusSetText = renderProbe.statusText.SetText
    renderProbe.originalMessageSetText = renderProbe.messageText.SetText
    renderProbe.originalDetailSetText = renderProbe.detailText.SetText
    renderProbe.statusCalls = 0
    renderProbe.messageCalls = 0
    renderProbe.detailCalls = 0
    renderProbe.statusText.SetText = function(self, value)
        renderProbe.statusCalls = renderProbe.statusCalls + 1
        return renderProbe.originalStatusSetText(self, value)
    end
    renderProbe.messageText.SetText = function(self, value)
        renderProbe.messageCalls = renderProbe.messageCalls + 1
        return renderProbe.originalMessageSetText(self, value)
    end
    renderProbe.detailText.SetText = function(self, value)
        renderProbe.detailCalls = renderProbe.detailCalls + 1
        return renderProbe.originalDetailSetText(self, value)
    end
    ns.UI:UpdateStatus()
    ns.UI:RefreshDetails()
    check(
        "unchanged status and detail skip text calls",
        renderProbe.statusCalls == 0 and renderProbe.messageCalls == 0 and renderProbe.detailCalls == 0,
        renderProbe.statusCalls .. "/" .. renderProbe.messageCalls .. "/" .. renderProbe.detailCalls
    )
    renderProbe.savedMessage = ns.UI.messageText
    renderProbe.savedMessageError = ns.UI.messageIsError
    ns.UI.messageText = "Optimization status probe"
    ns.UI:UpdateStatus()
    check(
        "changed status message still redraws",
        renderProbe.messageCalls == 1 and renderProbe.messageText:GetText() == "Optimization status probe",
        renderProbe.messageCalls .. "/" .. tostring(renderProbe.messageText:GetText())
    )
    ns.UI.messageText = renderProbe.savedMessage
    ns.UI.messageIsError = renderProbe.savedMessageError
    renderProbe.statusText.SetText = nil
    renderProbe.messageText.SetText = nil
    renderProbe.detailText.SetText = nil
    ns.UI:UpdateStatus()
end
;(function()
    local targetRow = ns.UI.list.rowFrames[1]
    local savedItemIcon = ns.ItemIcon
    local calls = 0
    local function resetIcons()
        for _, row in ipairs(ns.UI.list.rowFrames) do
            local render = rawget(row, "render")
            if render then
                render.icon = nil
                render.iconID = nil
                render.iconLink = nil
                render.iconProvided = nil
            end
            row.icon:Hide()
        end
    end
    resetIcons()
    ns.ItemIcon = function()
        calls = calls + 1
        if calls == 1 then
            return nil
        end
        return "icon-retry"
    end
    ns.UI.list:Refresh()
    local firstHidden = not targetRow.icon:IsShown()
    ns.UI.list:Refresh()
    local retried = targetRow.icon:IsShown() and targetRow.render.icon == "icon-retry" and calls >= 2
    ns.ItemIcon = savedItemIcon
    resetIcons()
    ns.UI.list:Refresh()
    check("list retries unresolved icons", firstHidden and retried, tostring(calls))
end)()
;(function()
    local savedPrice = ns.Market.Price
    local savedLabel = ns.Market.Label
    local savedRows = ns.UI.state.rows
    local savedCursor = ns.UI.state.cursor
    local savedDemo = ns.UI.state.demo
    local calls = 0
    ns.Market.Price = function()
        calls = calls + 1
        if calls >= 2 then
            return { price = 123, age = 0, source = "Auctionator" }
        end
        return nil
    end
    ns.Market.Label = function()
        return "labelled"
    end
    local probeRow = {
        view = "browse",
        itemID = 424242,
        itemKey = { itemID = 424242 },
        name = "Detail Cache Probe",
    }
    ns.UI.state.rows = { probeRow }
    ns.UI.state.cursor = 1
    ns.UI.state.top = 1
    ns.UI.state.demo = false
    ns.UI.detailText = nil
    ns.UI.detailMemo = nil
    ns.UI:RefreshDetails()
    local firstDetail = ns.UI.detailText or ""
    probeRow.itemLink = "item:424242"
    ns.UI:RefreshDetails()
    local retriedDetail = ns.UI.detailText or ""
    ns.UI.state.rows = {}
    ns.UI:RefreshDetails()
    local noRowsText = ns.UI.detailText or ""
    ns.UI.state.rows = { probeRow }
    ns.UI:RefreshDetails()
    local restoredDetail = ns.UI.detailText or ""
    ns.Market.Price = savedPrice
    ns.Market.Label = savedLabel
    ns.UI.state.rows = savedRows
    ns.UI.state.cursor = savedCursor
    ns.UI.state.demo = savedDemo
    ns.UI.detailText = nil
    ns.UI.detailMemo = nil
    ns.UI:RefreshDetails()
    check(
        "detail auctionator label invalidates when row link resolves",
        calls >= 2 and firstDetail:find("labelled", 1, true) == nil and retriedDetail:find("labelled", 1, true) ~= nil,
        tostring(calls) .. "/" .. retriedDetail
    )
    check(
        "detail memo clears no-rows state on restored selection",
        noRowsText == "No rows." and restoredDetail:find("Detail Cache Probe", 1, true) ~= nil,
        noRowsText .. "/" .. restoredDetail
    )
end)()

check(
    "demo detail shows history summary",
    type(ns.UI.detail:GetText()) == "string" and ns.UI.detail:GetText():find("hist ", 1, true) ~= nil,
    ns.UI.detail:GetText()
)
;(function()
    local auction = ns.Auction
    local saved = {
        favoritesQuery = auction.favoritesQuery,
        category = auction.category,
        exactSearch = auction.exactSearch,
        queryText = auction.queryText,
        queryRaw = auction.queryRaw,
        mode = auction.mode,
        detail = auction.detail,
        rows = auction.rows,
        pending = auction.pending,
        maxQuantity = auction.maxQuantity,
        sortField = auction.sortField,
        sortAsc = auction.sortAsc,
        filters = auction.filters,
    }
    auction.favoritesQuery = false
    auction.category = nil
    auction.exactSearch = false
    auction.queryText = "alpha"
    auction.queryRaw = "alpha"
    auction.mode = "browse"
    auction.detail = nil
    local queryLabel = auction:GetQueryLabel()
    local queryCached = auction:GetQueryLabel()
    auction.queryText = "beta"
    auction.queryRaw = "beta"
    local queryChanged = auction:GetQueryLabel()

    auction.sortField = "price"
    auction.sortAsc = true
    local sortLabel = auction:GetSortLabel()
    auction.sortAsc = false
    local sortChanged = auction:GetSortLabel()

    auction.rows = {}
    auction.pending = nil
    auction.maxQuantity = nil
    local resultLabel = auction:GetResultLabel()
    auction.rows = { {}, {} }
    local resultChanged = auction:GetResultLabel()
    auction.pending = "browse"
    local pendingChanged = auction:GetResultLabel()

    auction.filters = { minLevel = 5 }
    local filterLabel = auction:GetFilterSummary()
    auction.filters = { minLevel = 10 }
    local filterChanged = auction:GetFilterSummary()

    auction.favoritesQuery = saved.favoritesQuery
    auction.category = saved.category
    auction.exactSearch = saved.exactSearch
    auction.queryText = saved.queryText
    auction.queryRaw = saved.queryRaw
    auction.mode = saved.mode
    auction.detail = saved.detail
    auction.rows = saved.rows
    auction.pending = saved.pending
    auction.maxQuantity = saved.maxQuantity
    auction.sortField = saved.sortField
    auction.sortAsc = saved.sortAsc
    auction.filters = saved.filters
    check(
        "auction label caches invalidate on input changes",
        queryLabel == "/alpha"
            and queryCached == queryLabel
            and queryChanged == "/beta"
            and sortLabel == "price asc"
            and sortChanged == "price desc"
            and resultLabel == "0 rows"
            and resultChanged == "2 rows"
            and pendingChanged == "2 rows  loading"
            and filterLabel ~= filterChanged,
        tostring(queryLabel)
            .. "/"
            .. tostring(queryChanged)
            .. "/"
            .. tostring(sortChanged)
            .. "/"
            .. tostring(pendingChanged)
    )
end)()

catcher = ns.UI.catcher
keyDown = catcher.__scripts.OnKeyDown
enterPressed = catcher.__scripts.OnEnterPressed
escapePressed = catcher.__scripts.OnEscapePressed
tabPressed = catcher.__scripts.OnTabPressed


shiftDown = true
keyDown(catcher, "=")
shiftDown = false
check(
    "legacy plus key no longer zooms",
    ns.db.textScale == 100 and ns.UI.messageText == "Unknown key: +  (press ? for help)",
    tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.messageText)
)
keyDown(catcher, "-")
check(
    "legacy minus key no longer zooms",
    ns.db.textScale == 100 and ns.UI.messageText == "Unknown key: -  (press ? for help)",
    tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.messageText)
)
ns.UI:SetTextScale(100)
ctrlDown = true
keyDown(catcher, "=")
check(
    "ctrl equals zooms in and saves setting",
    ns.db.textScale == 105 and ns.UI.messageText == "Text size: 105%" and ns.UI.titleBar.title.__font.size == 22,
    tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.messageText) .. "/" .. tostring(ns.UI.titleBar.title.__font.size)
)
check("text scaling leaves window size alone", ns.UI.frame:GetScale() == 1, ns.UI.frame:GetScale())
shiftDown = true
keyDown(catcher, "=")
shiftDown = false
check("ctrl shift equals zooms in", ns.db.textScale == 110, ns.db.textScale)
keyDown(catcher, "-")
check("ctrl minus zooms out", ns.db.textScale == 105, ns.db.textScale)
shiftDown = true
keyDown(catcher, "-")
shiftDown = false
check("ctrl shift minus zooms out", ns.db.textScale == 100, ns.db.textScale)
do
    local cursorBefore = ns.UI.state.cursor
    ctrlDown = true
    ns.UI.list.frame.__scripts.OnMouseWheel(ns.UI.list.frame, 1)
    check(
        "ctrl wheel zooms in on the main list",
        ns.db.textScale == 105 and ns.UI.state.cursor == cursorBefore,
        tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.state.cursor) .. "/" .. tostring(cursorBefore)
    )
    ns.UI.list.frame.__scripts.OnMouseWheel(ns.UI.list.frame, -1)
    check(
        "ctrl wheel zooms out on the main list",
        ns.db.textScale == 100 and ns.UI.state.cursor == cursorBefore,
        tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.state.cursor)
    )
    ctrlDown = false
    ns.UI.list.frame.__scripts.OnMouseWheel(ns.UI.list.frame, -1)
    check(
        "plain wheel still scrolls the main list",
        ns.db.textScale == 100 and ns.UI.state.cursor ~= cursorBefore,
        tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.state.cursor) .. "/" .. tostring(cursorBefore)
    )
    ns.UI.state:SetCursor(cursorBefore)
    ns.UI:Refresh()
end
ctrlDown = true
ns.UI:SetTextScale(50)
keyDown(catcher, "-")
check("text scale clamps at minimum", ns.db.textScale == 50, ns.db.textScale)
ns.UI:SetTextScale(200)
keyDown(catcher, "=")
check(
    "text scale clamps at maximum with feedback",
    ns.db.textScale == 200 and ns.UI.messageText == "Text size: 200%" and ns.UI.titleBar.title.__font.size == 42,
    tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.messageText) .. "/" .. tostring(ns.UI.titleBar.title.__font.size)
)
ns.UI:SetTextScale(196)
keyDown(catcher, "=")
check("off-step scale clamps up to maximum", ns.db.textScale == 200, ns.db.textScale)
ns.UI:SetTextScale(52)
keyDown(catcher, "-")
check("off-step scale clamps down to minimum", ns.db.textScale == 50, ns.db.textScale)
ctrlDown = false
ns.UI:SetTextScale(100)
do
    ns.UI:SetTextScale(200)
    local scaledWidth = ns.UI.tabButtons.buy:GetWidth()
    local scaledHeight = ns.UI.tabButtons.buy:GetHeight()
    check(
        "main tabs scale compactly with text size",
        math.abs(scaledWidth - ns.Fonts:Scale(56)) < 0.01
            and math.abs(scaledHeight - ns.Fonts:Scale(18)) < 0.01,
        tostring(scaledWidth) .. "x" .. tostring(scaledHeight)
    )
    ns.UI:SetTextScale(100)
    check(
        "main tabs restore compact dimensions at 100% text size",
        math.abs(ns.UI.tabButtons.buy:GetWidth() - ns.Fonts:Scale(56)) < 0.01
            and math.abs(ns.UI.tabButtons.buy:GetHeight() - ns.Fonts:Scale(18)) < 0.01
    )
end
ns.UI:ShowHelp()
ctrlDown = true
keyDown(catcher, "=")
ctrlDown = false
check(
    "ctrl zoom works while help is open",
    ns.UI.state.mode == "HELP" and ns.UI.help:IsShown() and ns.db.textScale == 105,
    tostring(ns.UI.state.mode) .. "/" .. tostring(ns.db.textScale)
)
keyDown(catcher, "q")
check("help closes after zoom", ns.UI.state.mode ~= "HELP" and not ns.UI.help:IsShown(), ns.UI.state.mode)
ns.UI:SetTextScale(100)
ns.Commands:Run("set text=110")
check(
    "set text command",
    ns.db.textScale == 110 and ns.UI.titleBar.title.__font.size == 23 and ns.UI.prompt.edit.__font.size == 17,
    tostring(ns.db.textScale)
        .. "/"
        .. tostring(ns.UI.titleBar.title.__font.size)
        .. "/"
        .. tostring(ns.UI.prompt.edit.__font.size)
)
check(
    "dynamic row fonts scale too",
    ns.UI.list.rowFrames[1].texts[1].__font.size == 14,
    ns.UI.list.rowFrames[1].texts[1].__font.size
)
ns.Commands:Run("set text=200")
check(
    "set text accepts expanded maximum",
    ns.db.textScale == 200 and ns.UI.titleBar.title.__font.size == 42,
    tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.titleBar.title.__font.size)
)
ns.Commands:Run("set text=205")
check(
    "set text rejects above expanded range",
    ns.UI.messageText == "text must be 50-200." and ns.db.textScale == 200,
    ns.UI.messageText .. "/" .. tostring(ns.db.textScale)
)
ns.Commands:Run("set text=50")
check(
    "set text accepts expanded minimum",
    ns.db.textScale == 50,
    tostring(ns.db.textScale)
)
ns.Commands:Run("set text=45")
check(
    "set text rejects below expanded range",
    ns.UI.messageText == "text must be 50-200." and ns.db.textScale == 50,
    ns.UI.messageText .. "/" .. tostring(ns.db.textScale)
)
ns.UI:SetTextScale(100)
check(
    "text scale reset restores base sizes",
    ns.db.textScale == 100
        and ns.UI.titleBar.title.__font.size == 21
        and ns.UI.prompt.edit.__font.size == 16
        and ns.UI.list.rowFrames[1].texts[1].__font.size == 13
)
check(
    "layout resets with text scale",
    math.abs(ns.UI.list.rowFrames[1]:GetHeight() - (18 * 1.3)) < 0.01
        and math.abs(ns.UI.confirm.text:GetHeight() - (48 * 1.3)) < 0.01
        and math.abs(ns.UI.sellForm.progressRows[1]:GetHeight() - (15 * 1.3)) < 0.01
)
do
    local oldWidth, oldHeight = UIParent.__width, UIParent.__height
    UIParent.__width = 760
    UIParent.__height = 520
    ns.UI:SetTextScale(200)
    local maxWidth = 760 - ns.Fonts:Scale(20) + 0.01
    local maxHeight = 520 - ns.Fonts:Scale(20) + 0.01
    check(
        "max zoom panels fit a narrow parent",
        ns.UI.confirm.frame:GetWidth() <= maxWidth
            and ns.UI.sellForm.frame:GetWidth() <= maxWidth
            and ns.UI.sellForm.frame:GetHeight() <= maxHeight
            and ns.UI.themePicker.frame:GetWidth() <= maxWidth
            and ns.UI.themePicker.frame:GetHeight() <= maxHeight
            and ns.UI.historyPanel.frame:GetWidth() <= maxWidth
            and ns.UI.historyPanel.frame:GetHeight() <= maxHeight
            and ns.UI.tutorialPanel.hubFrame:GetWidth() <= maxWidth
            and ns.UI.tutorialPanel.hubFrame:GetHeight() <= maxHeight,
        tostring(ns.UI.sellForm.frame:GetWidth())
            .. "x"
            .. tostring(ns.UI.sellForm.frame:GetHeight())
            .. "/"
            .. tostring(ns.UI.themePicker.frame:GetHeight())
    )
    check(
        "max zoom theme picker reduces visible rows",
        ns.UI.themePicker.visibleRows >= 1 and ns.UI.themePicker.visibleRows < 10,
        ns.UI.themePicker.visibleRows
    )
    check(
        "max zoom sell form enables scrolling",
        (ns.UI.sellForm.maxScroll or 0) > 0,
        ns.UI.sellForm.maxScroll
    )
    UIParent.__width = oldWidth
    UIParent.__height = oldHeight
    ns.UI:SetTextScale(100)
end
do
    local region = {
        SetFont = function(self, path, size, flags)
            self.path = path
            self.size = size
            self.flags = flags
        end,
        GetFontObject = function()
            return {
                GetFont = function()
                    return "Fonts\\FRIZQT__.TTF", 10, ""
                end,
            }
        end,
    }
    ns.Fonts:Attach(region)
    check("font object fallback scales text", region.size == 13, region.size)
end

startCursor = ns.UI.state.cursor
keyDown(catcher, "J")
check("catcher j moves", ns.UI.state.cursor == startCursor + 1, ns.UI.state.cursor)
shiftDown = true
keyDown(catcher, "G")
shiftDown = false
check("catcher G goes to end", ns.UI.state.cursor == ns.UI.state:GetRowCount())

oldTab = ns.UI.state.tab
tabPressed(catcher)
check("catcher tab switches", ns.UI.state.tab ~= oldTab, ns.UI.state.tab)
ns.UI:SetTab("buy")

ns.UI.state:SetCursor(3)
keyDown(catcher, "S")
check("catcher s moves down", ns.UI.state.cursor == 4, ns.UI.state.cursor)
keyDown(catcher, "2")
keyDown(catcher, "S")
check("catcher s supports counts", ns.UI.state.cursor == 6, ns.UI.state.cursor)
keyDown(catcher, "W")
check("catcher w moves up", ns.UI.state.cursor == 5, ns.UI.state.cursor)
keyDown(catcher, "2")
keyDown(catcher, "W")
check("catcher w supports counts", ns.UI.state.cursor == 3, ns.UI.state.cursor)
ns.UI.state:SetCursor(1)

ns.UI:SetTab("buy")
keyDown(catcher, "D")
check("catcher d switches to next tab", ns.UI.state.tab == "sell", ns.UI.state.tab)
keyDown(catcher, "A")
check("catcher a switches to previous tab", ns.UI.state.tab == "buy", ns.UI.state.tab)

ns.UI.state:SetCursor(3)
ns.UI.state:StopVisual()
shiftDown = true
keyDown(catcher, "V")
shiftDown = false
check(
    "V starts visual on current row",
    ns.UI.state.mode == "VISUAL" and ns.UI.state.visualAnchor == 3 and ns.UI.state.cursor == 3,
    tostring(ns.UI.state.visualAnchor) .. "/" .. tostring(ns.UI.state.cursor)
)
keyDown(catcher, "J")
check(
    "V selection extends with movement",
    ns.UI.state.mode == "VISUAL" and ns.UI.state.visualAnchor == 3 and ns.UI.state.cursor == 4,
    tostring(ns.UI.state.visualAnchor) .. "/" .. tostring(ns.UI.state.cursor)
)
visualOnlyRow = rowFrameFor(3)
visualCursorRow = rowFrameFor(4)
check(
    "visual row shows visual bar",
    visualOnlyRow
        and visualOnlyRow.visualBar:IsShown()
        and not visualOnlyRow.cursorBar:IsShown()
        and visualOnlyRow.bg.__color ~= nil,
    visualOnlyRow and visualOnlyRow.visualBar:IsShown()
)
check(
    "visual cursor row shows both bars and outline",
    visualCursorRow
        and visualCursorRow.visualBar:IsShown()
        and visualCursorRow.cursorBar:IsShown()
        and visualCursorRow.cursorTop:IsShown()
        and visualCursorRow.cursorBottom:IsShown()
        and visualCursorRow.bg.__color ~= nil,
    visualCursorRow and visualCursorRow.cursorBar:IsShown()
)
check(
    "cursor row background differs from visual row",
    visualCursorRow
        and visualOnlyRow
        and visualCursorRow.bg.__color ~= nil
        and visualOnlyRow.bg.__color ~= nil
        and visualCursorRow.bg.__color[1] ~= visualOnlyRow.bg.__color[1],
    visualCursorRow and visualCursorRow.bg.__color and visualCursorRow.bg.__color[1]
)
shiftDown = true
keyDown(catcher, "V")
shiftDown = false
check("V toggles visual off", ns.UI.state.mode == "NORMAL" and ns.UI.state.visualAnchor == nil)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
normalCursorRow = rowFrameFor(1)
check(
    "normal cursor shows cursor bar without visual",
    normalCursorRow
        and not normalCursorRow.visualBar:IsShown()
        and normalCursorRow.cursorBar:IsShown()
        and normalCursorRow.bg.__color ~= nil,
    normalCursorRow and normalCursorRow.cursorBar:IsShown()
)
oddCursorColor = normalCursorRow and normalCursorRow.bg.__color
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
evenCursorRow = rowFrameFor(2)
evenCursorColor = evenCursorRow and evenCursorRow.bg.__color
check(
    "cursor background stays identical on alternating rows",
    oddCursorColor ~= nil
        and evenCursorColor ~= nil
        and math.abs(oddCursorColor[1] - evenCursorColor[1]) < 0.001
        and math.abs(oddCursorColor[2] - evenCursorColor[2]) < 0.001
        and math.abs(oddCursorColor[3] - evenCursorColor[3]) < 0.001,
    evenCursorColor and evenCursorColor[1]
)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()


ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
mouseLeftDown = true
rowMouseDown(2, "LeftButton")
check(
    "left click selects a row and clears visual",
    ns.UI.state.cursor == 2 and ns.UI.state.mode == "NORMAL" and ns.UI.state.visualAnchor == nil,
    tostring(ns.UI.state.cursor) .. "/" .. tostring(ns.UI.state.mode)
)
check(
    "left click arms drag release tracking",
    ns.UI.list.mouseDrag ~= nil and ns.UI.list.frame:GetScript("OnUpdate") ~= nil
)
rowMouseEnter(2)
check("drag within the same row stays normal", ns.UI.state.mode == "NORMAL")
mouseLeftDown = false
rowMouseUp(2, "LeftButton")
check(
    "left release without crossing rows stays normal",
    ns.UI.state.mode == "NORMAL"
        and ns.UI.state.visualAnchor == nil
        and ns.UI.list.mouseDrag == nil
        and ns.UI.list.frame:GetScript("OnUpdate") == nil
)

mouseLeftDown = true
rowMouseDown(2, "LeftButton")
rowMouseEnter(4)
check(
    "drag across rows enters visual with anchored range",
    ns.UI.state.mode == "VISUAL" and ns.UI.state.visualAnchor == 2 and ns.UI.state.cursor == 4,
    tostring(ns.UI.state.mode) .. "/" .. tostring(ns.UI.state.visualAnchor) .. "/" .. tostring(ns.UI.state.cursor)
)
dragRow2 = rowFrameFor(2)
dragRow3 = rowFrameFor(3)
dragRow4 = rowFrameFor(4)
check(
    "drag visual highlights the crossed rows",
    dragRow2
        and dragRow2.visualBar:IsShown()
        and dragRow3
        and dragRow3.visualBar:IsShown()
        and dragRow4
        and dragRow4.visualBar:IsShown()
        and dragRow4.cursorBar:IsShown()
)
rowMouseEnter(1)
check(
    "drag upward extends the same visual anchor",
    ns.UI.state.mode == "VISUAL" and ns.UI.state.visualAnchor == 2 and ns.UI.state.cursor == 1,
    tostring(ns.UI.state.visualAnchor) .. "/" .. tostring(ns.UI.state.cursor)
)
check("drag selection contains two rows", #ns.UI.state:GetSelection() == 2, #ns.UI.state:GetSelection())
mouseLeftDown = false
rowMouseUp(1, "LeftButton")
check(
    "drag release keeps visual selection for follow-up actions",
    ns.UI.state.mode == "VISUAL"
        and ns.UI.state.visualAnchor == 2
        and ns.UI.state.cursor == 1
        and ns.UI.list.mouseDrag == nil
        and ns.UI.list.frame:GetScript("OnUpdate") == nil
)

mouseLeftDown = true
rowMouseDown(3, "LeftButton")
rowMouseEnter(5)
mouseLeftDown = false
dragUpdate = ns.UI.list.frame:GetScript("OnUpdate")
if dragUpdate then
    dragUpdate(ns.UI.list.frame)
end
check(
    "left release outside a row ends drag tracking",
    ns.UI.state.mode == "VISUAL"
        and ns.UI.state.visualAnchor == 3
        and ns.UI.state.cursor == 5
        and ns.UI.list.mouseDrag == nil
        and ns.UI.list.frame:GetScript("OnUpdate") == nil
)

ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
rowMouseDown(2, "RightButton")
visualMouseConfirm = ns.UI.confirm:IsShown() and ns.UI.confirm.text:GetText() or ""
check(
    "right click inside visual uses the selected range",
    ns.UI.confirm:IsShown()
        and ns.UI.confirm.meta
        and ns.UI.confirm.meta.visual == true
        and ns.UI.confirm.meta.lots == 3
        and visualMouseConfirm:find("3 selected lots", 1, true) ~= nil,
    visualMouseConfirm
)
ns.UI.confirm:Resolve(false)

ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
rowMouseDown(5, "RightButton")
check(
    "right click outside visual collapses to the clicked row",
    ns.UI.state.visualAnchor == nil and ns.UI.state.cursor == 5,
    tostring(ns.UI.state.visualAnchor) .. "/" .. tostring(ns.UI.state.cursor)
)
check(
    "collapsed right click runs a single-row action",
    ns.UI.confirm:IsShown() and ns.UI.confirm.meta and not ns.UI.confirm.meta.visual,
    ns.UI.confirm.meta and tostring(ns.UI.confirm.meta.visual)
)
ns.UI.confirm:Resolve(false)

ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI.state.mode = "CONFIRM"
rowMouseDown(4, "LeftButton")
check(
    "row mouse input is ignored while a modal is active",
    ns.UI.state.cursor == 1 and ns.UI.list.mouseDrag == nil and ns.UI.state.mode == "CONFIRM"
)
ns.UI.state.mode = "NORMAL"
ns.UI.state:SetCursor(1)
ns.UI:Refresh()

ns.UI:ShowDemo("bids")
flushTimers()
check(
    "Bids title hint omits right-click action",
    ns.UI.titleBar.hint:GetText() == "? help    :q quit",
    ns.UI.titleBar.hint:GetText()
)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
rowMouseDown(2, "RightButton")
check(
    "right click does nothing on Bids",
    ns.UI.state.cursor == 1 and not ns.UI.confirm:IsShown() and ns.UI.state.tab == "bids",
    tostring(ns.UI.state.cursor) .. "/" .. tostring(ns.UI.confirm:IsShown())
)
ns.UI:ShowDemo("buy")
flushTimers()
check(
    "Buy tab hints advertise right click",
    ns.UI.titleBar.hint:GetText():find("right click opens/buys", 1, true) ~= nil
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("right click", 1, true) ~= nil,
    tostring(ns.UI.titleBar.hint:GetText()) .. " / " .. tostring(ns.UI.messageText)
)
check(
    "Demo startup message advertises right click",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("right click rows", 1, true) ~= nil,
    ns.UI.messageText
)
ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
enterPressed(catcher)
check("catcher enter opens confirm", ns.UI.confirm:IsShown())
check("confirm mode", ns.UI.state.mode == "CONFIRM", ns.UI.state.mode)
escapePressed(catcher)
check("catcher escape cancels", not ns.UI.confirm:IsShown())
check("confirm mode reset", ns.UI.state.mode == "NORMAL", ns.UI.state.mode)

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
keyDown(catcher, "SPACE")
check("catcher space opens confirm like enter", ns.UI.confirm:IsShown())
check("catcher space does not page down", ns.UI.state.top == 1, ns.UI.state.top)
escapePressed(catcher)
check(
    "space confirm cancelled by escape",
    not ns.UI.confirm:IsShown() and ns.UI.state.mode == "NORMAL",
    ns.UI.state.mode
)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
keyDown(catcher, "SPACE")
check(
    "space in visual opens confirm like enter",
    ns.UI.confirm:IsShown() and ns.UI.confirm.meta and ns.UI.confirm.meta.visual == true,
    ns.UI.confirm.meta and tostring(ns.UI.confirm.meta.visual)
)
ns.UI.confirm:Resolve(false)
ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()

shiftDown = true
keyDown(catcher, "B")
shiftDown = false
check("B confirm opened", ns.UI.confirm:IsShown())
keyDown(catcher, "Y")
check("B confirm closed", not ns.UI.confirm:IsShown())

do
    local confirmClickYes = 0
    local confirmClickNo = 0
    ns.UI:OpenConfirm("Clickable confirm?", function()
        confirmClickYes = confirmClickYes + 1
    end, function()
        confirmClickNo = confirmClickNo + 1
    end)
    check(
        "confirm dialog shows clickable buttons",
        ns.UI.confirm.confirmButton:IsShown()
            and ns.UI.confirm.cancelButton:IsShown()
            and ns.UI.confirm.confirmButton.label:GetText() == "Confirm"
            and ns.UI.confirm.cancelButton.label:GetText() == "Cancel"
    )
    check(
        "confirm button uses the secure macro overlay above the dialog",
        ns.UI.confirm.confirmButton:GetObjectType() == "Button"
            and ns.UI.confirm.confirmButton.__template == "InsecureActionButtonTemplate"
            and ns.UI.confirm.confirmButton:GetAttribute("useOnKeyDown") == false
            and ns.UI.confirm.confirmButton:GetAttribute("type") == "macro"
            and ns.UI.confirm.confirmButton:GetAttribute("macrotext")
                == '/run ActionHouseVimFrame:ProtectedClick("confirm")'
            and ns.UI.confirm.confirmButton.__clicks
            and ns.UI.confirm.confirmButton.__clicks[1] == "LeftButtonUp"
            and ns.UI.confirm.confirmButton.__scripts.OnClick == nil
            and ns.UI.confirm.confirmButton:GetFrameLevel() > ns.UI.confirm.frame:GetFrameLevel()
    )
    check(
        "cancel button is a normal clickable button above the dialog",
        ns.UI.confirm.cancelButton:GetObjectType() == "Button"
            and rawget(ns.UI.confirm.cancelButton, "__template") == nil
            and ns.UI.confirm.cancelButton.__clicks
            and ns.UI.confirm.cancelButton.__clicks[1] == "LeftButtonUp"
            and type(ns.UI.confirm.cancelButton.__scripts.OnClick) == "function"
            and ns.UI.confirm.cancelButton:GetFrameLevel() > ns.UI.confirm.frame:GetFrameLevel()
    )
    ns.UI.confirm:SetConfirmBusy(true)
    check(
        "confirm busy state disables and relabels the button",
        ns.UI.confirm.confirmButton.label:GetText() == "Waiting..."
            and ns.UI.confirm.confirmButton.bg.__color[1] == ns.Theme:Current().dim[1]
    )
    ns.UI.confirm:SetConfirmBusy(false)
    check(
        "confirm ready state restores the button",
        ns.UI.confirm.confirmButton.label:GetText() == "Confirm"
    )
    check(
        "secure confirm button only registers a left click",
        #ns.UI.confirm.confirmButton.__clicks == 1
            and ns.UI.confirm.confirmButton.__clicks[1] == "LeftButtonUp"
    )
    ns.UI.frame:ProtectedClick("confirm")
    check(
        "confirm button accepts the dialog",
        not ns.UI.confirm:IsShown() and confirmClickYes == 1 and confirmClickNo == 0
    )

    ns.UI:OpenConfirm("Clickable cancel?", function()
        confirmClickYes = confirmClickYes + 1
    end, function()
        confirmClickNo = confirmClickNo + 1
    end)
    ns.UI.confirm.cancelButton.__scripts.OnClick(ns.UI.confirm.cancelButton)
    check(
        "cancel button dismisses the dialog",
        not ns.UI.confirm:IsShown() and confirmClickYes == 1 and confirmClickNo == 1
    )

    local cooldownClickYes = 0
    ns.UI:OpenConfirm("Cooldown click?", function()
        cooldownClickYes = cooldownClickYes + 1
    end, nil, nil, { cooldown = 1 })
    ns.UI.frame:ProtectedClick("confirm")
    check(
        "confirm button accepts a single click without keyboard cooldown",
        not ns.UI.confirm:IsShown() and cooldownClickYes == 1
    )
    ns.UI:OpenConfirm("Cooldown key?", function()
        cooldownClickYes = cooldownClickYes + 1
    end, nil, nil, { cooldown = 1 })
    ns.UI.confirm:Key("y")
    check(
        "keyboard confirm still respects dialog cooldown",
        ns.UI.confirm:IsShown() and cooldownClickYes == 1
    )
    ns.UI.confirm.openedAt = GetTime() - 2
    ns.UI.confirm:Key("y")
    check(
        "keyboard confirm accepts after cooldown",
        not ns.UI.confirm:IsShown() and cooldownClickYes == 2
    )

    local keyConfirmYes = 0
    ns.UI:OpenConfirm("Space key confirm?", function()
        keyConfirmYes = keyConfirmYes + 1
    end)
    check(
        "confirm hint advertises enter and space",
        ns.UI.confirm.hint:GetText():find("Enter / Space", 1, true) ~= nil,
        ns.UI.confirm.hint:GetText()
    )
    ns.UI.confirm:Key("Space")
    check(
        "space accepts confirm dialog",
        not ns.UI.confirm:IsShown() and keyConfirmYes == 1
    )
    ns.UI:OpenConfirm("Enter key confirm?", function()
        keyConfirmYes = keyConfirmYes + 1
    end)
    ns.UI.confirm:Key("Enter")
    check(
        "enter accepts confirm dialog",
        not ns.UI.confirm:IsShown() and keyConfirmYes == 2
    )

    local blockedClickYes = 0
    local blockedClickNotices = 0
    ns.UI:OpenConfirm("Blocked click?", function()
        blockedClickYes = blockedClickYes + 1
    end, nil, nil, {
        canResolve = function()
            return false
        end,
        onBlocked = function()
            blockedClickNotices = blockedClickNotices + 1
        end,
    })
    ns.UI.frame:ProtectedClick("confirm")
    check(
        "blocked confirm button keeps dialog open",
        ns.UI.confirm:IsShown() and blockedClickYes == 0 and blockedClickNotices == 1
    )
    ns.UI.confirm.cancelButton.__scripts.OnClick(ns.UI.confirm.cancelButton)
    check("blocked dialog still cancels by click", not ns.UI.confirm:IsShown())
end

ns.UI:OpenCommand()
check("prompt open", ns.UI:IsPromptOpen())
check("prompt starts empty", ns.UI.prompt.edit:GetText() == "", ns.UI.prompt.edit:GetText())
check("prompt focus deferred", not ns.UI.prompt.edit:HasFocus())
flushTimers()
check("prompt focused after defer", ns.UI.prompt.edit:HasFocus())
ns.UI.prompt.edit:SetText("demo sell")
ns.UI.prompt:Submit()
check("switched to sell", ns.UI.state.tab == "sell", ns.UI.state.tab)
check("prompt closed", not ns.UI:IsPromptOpen())
check("sell rows", ns.UI.state:GetRowCount() > 3, ns.UI.state:GetRowCount())

ns.UI:OpenCommand()
ns.UI.prompt.edit:SetText("demo")
ns.Keymap:OnKey("Space", "SPACE")
check(
    "space in text prompt does not submit",
    ns.UI:IsPromptOpen() and ns.UI.prompt.edit:GetText() == "demo",
    ns.UI.prompt.edit:GetText()
)
ns.UI.prompt:Close()

ns.UI:StartKeytest()
check("keytest on", ns.UI.state.keytest)
ns.Keymap:OnKey("j", "J")
check("keytest stays", ns.UI.state.keytest)
ns.Keymap:OnKey("Esc", "ESCAPE")
check("keytest off", not ns.UI.state.keytest)

ns.UI:OpenSearch()
ns.UI.prompt.edit:SetText("copper")
ns.UI.prompt:Submit()
check("search applied", ns.UI.state.search == "copper")
check("search filters", ns.UI.state:GetRowCount() > 0 and ns.UI.state:GetRowCount() < 10, ns.UI.state:GetRowCount())

ns.UI:OpenSearch()
ns.UI.prompt.edit:SetText("@weapon")
ns.UI.prompt:Submit()
check(
    "category search rejected outside live buy",
    ns.UI.state.search == "copper" and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("live Buy", 1, true) ~= nil,
    ns.UI.messageText
)
check(
    "buy filters rejected outside live buy",
    ns.UI:OpenFilters() == false
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("live Buy", 1, true) ~= nil
        and not ns.UI.filtersPanel:IsShown(),
    ns.UI.messageText
)

ns.UI:OpenSearch()
check("search prompt reopens cleanly", ns.UI.prompt.edit:GetText() == "copper", ns.UI.prompt.edit:GetText())

ns.UI:OpenSearch()
flushTimers()
check("search prompt keeps previous query", ns.UI.prompt.edit:GetText() == "copper", ns.UI.prompt.edit:GetText())
check("search prompt selects previous query", ns.UI.prompt.edit.__highlighted == true)
ns.UI.prompt:Close()

ns.UI:OpenCommand()
ns.UI.prompt.edit:SetText("demo sell")
flushTimers()
check("command prompt does not select existing text", ns.UI.prompt.edit.__highlighted ~= true)
ns.UI.prompt:Close()

ns.UI:Hide()
check("hidden", not ns.UI:IsShown())

ns.UI:Hide()
ns.db.autoShow = true
ns.UI:OnAuctionHouseShow()
check("auto-open live", ns.UI:IsShown() and not ns.UI.state.demo)
check("live tab", ns.UI.state.tab == "buy", ns.UI.state.tab)

ns.UI:SetSearch("copper")
check("browse query sent", calls.browse ~= nil)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("browse rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
check("browse row view", ns.UI.state.rows[1].view == "browse", ns.UI.state.rows[1].view)
check("browse row name", ns.UI.state.rows[1].name == "Copper Ore", ns.UI.state.rows[1].name)

do
    local searchDedupe = {
        queuedBefore = ns.Auction.diagnostics and ns.Auction.diagnostics.queuedSearches or 0,
    }
    calls.browse = nil
    ns.UI:SetSearch("copper")
    check("fresh repeated search does not resend", calls.browse == nil)
    check("fresh repeated search keeps results", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())

    ns.Auction:Refresh()
    check("explicit refresh resends the same query", calls.browse ~= nil)
    calls.browse = nil
    ns.UI:SetSearch("copper")
    check(
        "same search while browse pending does not queue",
        calls.browse == nil
            and ns.Auction.browseQueued == nil
            and (ns.Auction.diagnostics.queuedSearches or 0) == searchDedupe.queuedBefore,
        tostring(ns.Auction.browseQueued)
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("pending duplicate does not send after results", calls.browse == nil)
    check("pending duplicate keeps result rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())

    calls.browse = nil
    ns.UI:SetSearch("copper")
    check("repeated search inside freshness window does not resend", calls.browse == nil)
    advanceTime(3)
    ns.UI:SetSearch("copper")
    check("repeated search after freshness window refreshes", calls.browse ~= nil)
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
end

itemInfoRow = browseResults[1] and ns.UI.state.rows[1]
itemInfoRow.name = "Stale item name"
ns.Auction:RemoveCache("itemMeta", 2770)
changedCount = 0
originalChanged = ns.Auction.Changed
ns.Auction.Changed = function(auction, ...)
    changedCount = changedCount + 1
    return originalChanged(auction, ...)
end
ns.Auction:OnEvent("GET_ITEM_INFO_RECEIVED", 2770)
ns.Auction:OnEvent("GET_ITEM_INFO_RECEIVED", 2770)
check("queued item info waits for batch", changedCount == 0 and itemInfoRow.name == "Stale item name")
flushTimers(0)
check(
    "item info batch changes once",
    changedCount == 1 and itemInfoRow.name == "Copper Ore",
    string.format("changes=%d name=%s", changedCount, tostring(itemInfoRow.name))
)
ns.Auction.Changed = originalChanged
check(
    "normal search has no exact filter",
    calls.browse ~= nil and type(calls.browse.filters) == "table" and #calls.browse.filters == 0,
    calls.browse and calls.browse.filters and #calls.browse.filters
)

claymoreResult = {
    itemKey = { itemID = 2772, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
    minPrice = 2500,
    totalQuantity = 5,
    containsOwnerItem = false,
}
table.insert(browseResults, claymoreResult)

calls.browse = nil
ns.UI:SetSearch('"Copper Ore"')
check(
    "quoted exact search sends exact filter",
    calls.browse ~= nil
        and calls.browse.searchString == "Copper Ore"
        and calls.browse.filters ~= nil
        and calls.browse.filters[1] == 5,
    calls.browse and calls.browse.filters and calls.browse.filters[1]
)
check(
    "quoted exact search includes default quality filters",
    calls.browse ~= nil
        and calls.browse.filters ~= nil
        and #calls.browse.filters == 8
        and calls.browse.filters[2] == 6
        and calls.browse.filters[8] == 12,
    calls.browse and calls.browse.filters and #calls.browse.filters
)
check("exact query label quoted", ns.Auction:GetQueryLabel() == '"Copper Ore"', ns.Auction:GetQueryLabel())
check("exact query raw preserved", ns.Auction:GetQueryText() == '"Copper Ore"', ns.Auction:GetQueryText())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("exact search rows", ns.UI.state:GetRowCount() == 1, ns.UI.state:GetRowCount())
check(
    "exact search excludes partial name",
    ns.UI.state.rows[1] ~= nil and ns.UI.state.rows[1].name == "Copper Ore",
    ns.UI.state.rows[1] and ns.UI.state.rows[1].name
)
calls.browse = nil
ns.UI:SetSearch('"copper ore"')
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("exact search case insensitive", ns.UI.state:GetRowCount() == 1, ns.UI.state:GetRowCount())
calls.browse = nil
ns.UI:SetSearch('"Copper Ore"')
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("exact search reset rows", ns.UI.state:GetRowCount() == 1, ns.UI.state:GetRowCount())
calls.browse = nil
ns.Auction:Refresh()
check(
    "exact refresh keeps exact filter",
    calls.browse ~= nil and calls.browse.filters ~= nil and calls.browse.filters[1] == 5,
    calls.browse and calls.browse.filters and calls.browse.filters[1]
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("exact refresh keeps filtered rows", ns.UI.state:GetRowCount() == 1, ns.UI.state:GetRowCount())

parsedLink = ns.Auction:ParseSearchInput('"|cffffffff|Hitem:2770::::::::::|h[Copper Ore]|h|r"')
check(
    "quoted item link parses item id",
    parsedLink ~= nil and parsedLink.exact == true and parsedLink.itemID == 2770,
    parsedLink and parsedLink.itemID
)
parsedBad, parsedErr = ns.Auction:ParseSearchInput('""')
check("empty quoted search rejected", parsedBad == nil and type(parsedErr) == "string", parsedErr)
parsedOpen, openErr = ns.Auction:ParseSearchInput('"Copper Ore')
check("unclosed quoted search rejected", parsedOpen == nil and type(openErr) == "string", openErr)

ns.Auction.keyInfo = {}
keyInfoDelayedFor = 2772
ns.UI:SetSearch('"Copper Claymore"')
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("delayed item name skipped during exact filter", ns.UI.state:GetRowCount() == 0, ns.UI.state:GetRowCount())
keyInfoDelayedFor = nil
ns.Auction:OnEvent("ITEM_KEY_ITEM_INFO_RECEIVED", 2772)
flushTimers()
check("delayed item name rebuilds exact filter", ns.UI.state:GetRowCount() == 1, ns.UI.state:GetRowCount())
check(
    "delayed item resolves to claymore",
    ns.UI.state.rows[1] ~= nil and ns.UI.state.rows[1].name == "Copper Claymore",
    ns.UI.state.rows[1] and ns.UI.state.rows[1].name
)

table.remove(browseResults)
ns.Auction.keyInfo = {}
calls.browse = nil
ns.UI:SetSearch("copper")
check("normal search restored after exact", calls.browse ~= nil and #calls.browse.filters == 0)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("normal search includes unfiltered results", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())

calls.browse = nil
ns.UI:SetSearch("@weapon")
check(
    "category class search sends native filter and keeps text",
    calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.itemClassFilters ~= nil
        and #calls.browse.itemClassFilters == 1
        and calls.browse.itemClassFilters[1].classID == 2
        and calls.browse.itemClassFilters[1].subClassID == nil,
    calls.browse and calls.browse.searchString
)
check("category class query label", ns.Auction:GetQueryLabel() == "@weapon /copper", ns.Auction:GetQueryLabel())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:SetSearch("iron")
check(
    "text search preserves active category",
    calls.browse ~= nil
        and calls.browse.searchString == "iron"
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].classID == 2
)
check("category text-only query label", ns.Auction:GetQueryLabel() == "@weapon /iron", ns.Auction:GetQueryLabel())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:SetSearch("@weapon/sword copper")
check(
    "category subclass search sends filter and text",
    calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].classID == 2
        and calls.browse.itemClassFilters[1].subClassID == 7,
    calls.browse and calls.browse.itemClassFilters and calls.browse.itemClassFilters[1]
)
check("category subclass query label", ns.Auction:GetQueryLabel() == "@weapon/sword /copper", ns.Auction:GetQueryLabel())
check("category query text excludes qualifier", ns.Auction:GetQueryText() == "copper", ns.Auction:GetQueryText())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.Auction:Refresh()
check(
    "category filter survives refresh",
    calls.browse ~= nil
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].subClassID == 7
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

ns.UI:OpenSearch()
check(
    "search prompt prefill keeps text only",
    ns.UI.prompt.edit:GetText() == "copper",
    ns.UI.prompt.edit:GetText()
)
ns.UI.prompt:Close()

calls.browse = nil
ns.UI:SetSearch("@armor/plate")
check(
    "category change keeps current text",
    calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].classID == 4
        and calls.browse.itemClassFilters[1].subClassID == 4,
    calls.browse and calls.browse.searchString
)
check("category armor query label", ns.Auction:GetQueryLabel() == "@armor/plate /copper", ns.Auction:GetQueryLabel())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

CategoryTestSavedAuctionCategories = rawget(_G, "AuctionCategories")
_G.AuctionCategories = {
    {
        name = "Armor",
        filters = { { classID = 4, subClassID = 3 } },
        subCategories = {
            {
                name = "Mail",
                filters = { { classID = 4, subClassID = 3 } },
                subCategories = {
                    { name = "Feet", filters = { { classID = 4, subClassID = 3, inventoryType = 7 } } },
                },
            },
        },
    },
}
calls.browse = nil
ns.UI:SetSearch("@armor/mail/feet")
check(
    "blizzard category path sends imported filter",
    calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.itemClassFilters ~= nil
        and #calls.browse.itemClassFilters == 1
        and calls.browse.itemClassFilters[1].classID == 4
        and calls.browse.itemClassFilters[1].subClassID == 3
        and calls.browse.itemClassFilters[1].inventoryType == 7,
    calls.browse and calls.browse.itemClassFilters and calls.browse.itemClassFilters[1]
)
check(
    "blizzard category path query label",
    ns.Auction:GetQueryLabel() == "@armor/mail/feet /copper",
    ns.Auction:GetQueryLabel()
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
_G.AuctionCategories = CategoryTestSavedAuctionCategories

calls.browse = nil
ns.UI:SetSearch("@clear")
check(
    "category clear restores text-only query",
    calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.itemClassFilters ~= nil
        and #calls.browse.itemClassFilters == 0
        and ns.Auction.category == nil,
    calls.browse and #calls.browse.itemClassFilters
)
check("category clear query label", ns.Auction:GetQueryLabel() == "/copper", ns.Auction:GetQueryLabel())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:SetSearch('@weapon "Copper Ore"')
check(
    "category combines with exact search",
    calls.browse ~= nil
        and calls.browse.searchString == "Copper Ore"
        and calls.browse.filters ~= nil
        and calls.browse.filters[1] == 5
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].classID == 2,
    calls.browse and calls.browse.searchString
)
check(
    "category exact query label",
    ns.Auction:GetQueryLabel() == '@weapon "Copper Ore"',
    ns.Auction:GetQueryLabel()
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

ns.UI:SetSearch("@weapon/sword ore")
calls.browse = nil
categoryLabelBeforeError = ns.Auction:GetQueryLabel()
ns.UI:SetSearch("@weapon/nope")
check(
    "invalid category leaves search unchanged",
    calls.browse == nil
        and ns.Auction:GetQueryLabel() == categoryLabelBeforeError
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Unknown", 1, true) ~= nil,
    ns.UI.messageText
)
check(
    "category completion suggests class",
    ns.UI:SearchHistoryMatches("@weap")[1] == "@weapon",
    ns.UI:SearchHistoryMatches("@weap")[1]
)
check(
    "category completion suggests subclass",
    ns.UI:SearchHistoryMatches("@weapon/sw")[1] == "@weapon/sword",
    ns.UI:SearchHistoryMatches("@weapon/sw")[1]
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
calls.browse = nil
ns.UI:SetSearch("@clear")
check("category cleanup leaves no filter", ns.Auction.category == nil and #calls.browse.itemClassFilters == 0)
ns.UI:SetSearch("copper")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.Keymap:OnKey("F", "F")
filtersPanel = ns.UI.filtersPanel
check(
    "filter view opens in live buy without query",
    filtersPanel:IsShown()
        and ns.UI.state.mode == "FILTERS"
        and not ns.UI.listArea:IsShown()
        and calls.browse == nil,
    tostring(ns.UI.state.mode)
)
ns.Keymap:OnKey("B", "B")
check("filter view isolates buy actions", not ns.UI.confirm:IsShown())
ns.Keymap:OnKey("j", "j")
ns.Keymap:OnKey("j", "j")
ns.Keymap:OnKey("Enter", "ENTER")
check(
    "filter toggle stages uncollected without query",
    filtersPanel.draft.uncollected == true and calls.browse == nil
)
ns.Keymap:OnKey("A", "A")
check(
    "filter apply sends one browse query",
    not filtersPanel:IsShown()
        and ns.UI.state.mode == "NORMAL"
        and calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.filters ~= nil
        and #calls.browse.filters == 1
        and calls.browse.filters[1] == 1
        and calls.browse.minLevel == nil
        and calls.browse.maxLevel == nil,
    calls.browse and calls.browse.filters and #calls.browse.filters
)
check(
    "filter summary shown in search bar",
    ns.Auction:GetFilterSummary() == "uncollected"
        and type(ns.UI.searchBar.stats:GetText()) == "string"
        and ns.UI.searchBar.stats:GetText():find("filters:", 1, true) ~= nil,
    ns.Auction:GetFilterSummary()
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:OpenFilters()
check("filter draft reflects applied state", filtersPanel.draft.uncollected == true)
ns.Keymap:OnKey("j", "j")
ns.Keymap:OnKey("j", "j")
ns.Keymap:OnKey("j", "j")
ns.Keymap:OnKey("Enter", "ENTER")
check("filter usable toggle staged", filtersPanel.draft.usable == true and calls.browse == nil)

filtersPanel.cursor = 1
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
check(
    "filter level edit opens filter-owned editor",
    filtersPanel:IsEditingText() and not ns.UI.prompt:IsShown() and filtersPanel.editorFrame:IsShown()
)
check(
    "filter level row hides old value while editing",
    filtersPanel.rows[1].value:GetText() == "" and filtersPanel.editorBox:GetText() == ""
)
typeLevel("1")
check("filter level editor mirrors typing", filtersPanel.editorBox:GetText() == "1")
typeLevel("10")
check("filter level editor shows full input", filtersPanel.editorBox:GetText() == "10")
typeLevel("")
check("filter level editor clears input", filtersPanel.editorBox:GetText() == "")
typeLevel("10")
ns.Keymap:OnKey("Enter", "ENTER")
check(
    "filter minimum level staged and displayed",
    filtersPanel.draft.minLevel == 10
        and filtersPanel.rows[1].value:GetText() == "10"
        and not filtersPanel:IsEditingText()
        and not filtersPanel.editorFrame:IsShown()
        and calls.browse == nil
)
filtersPanel.cursor = 1
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
typeLevel("99")
check(
    "filter level preview updates before cancel",
    filtersPanel.editorBox:GetText() == "99" and filtersPanel.rows[1].value:GetText() == ""
)
ns.Keymap:OnKey("Esc", "ESCAPE")
check(
    "filter level cancel restores staged display",
    filtersPanel:IsShown()
        and not filtersPanel:IsEditingText()
        and filtersPanel.rows[1].value:GetText() == "10"
        and filtersPanel.draft.minLevel == 10
)
filtersPanel.cursor = 2
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
typeLevel("20")
check(
    "filter maximum editor mirrors typing",
    filtersPanel.editorBox:GetText() == "20" and filtersPanel.rows[2].value:GetText() == ""
)
ns.Keymap:OnKey("Enter", "ENTER")
check(
    "filter maximum level staged and displayed",
    filtersPanel.draft.maxLevel == 20 and filtersPanel.rows[2].value:GetText() == "20"
)
filtersPanel.cursor = 1
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
typeLevel("abc")
check(
    "filter level editor strips non-digits and keeps value hidden",
    filtersPanel.editorBox:GetText() == "" and filtersPanel.rows[1].value:GetText() == ""
)
ns.Keymap:OnKey("Esc", "ESCAPE")
check(
    "filter rejected characters leave staged level intact",
    filtersPanel.draft.minLevel == 10 and filtersPanel.rows[1].value:GetText() == "10"
)
filtersPanel.cursor = 1
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
typeLevel("30")
ns.Keymap:OnKey("Enter", "ENTER")
check(
    "filter invalid level range rejected",
    filtersPanel.draft.minLevel == 10
        and filtersPanel.rows[1].value:GetText() == "10"
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("cannot be greater", 1, true) ~= nil,
    ns.UI.messageText
)
filtersPanel.cursor = 5
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
check("filter rarity toggle staged", filtersPanel.draft.rarities.poor == false)
ns.Keymap:OnKey("A", "A")
check(
    "filter apply includes levels, flags, and selected rarities",
    calls.browse ~= nil
        and calls.browse.minLevel == 10
        and calls.browse.maxLevel == 20
        and calls.browse.filters ~= nil
        and calls.browse.filters[1] == 7
        and calls.browse.filters[6] == 12
        and calls.browse.filters[7] == 1
        and calls.browse.filters[8] == 2
        and #calls.browse.filters == 8,
    calls.browse and calls.browse.filters and #calls.browse.filters
)
calls.browse = nil
ns.UI:OpenFilters()
check(
    "filter level display persists after reopen",
    filtersPanel.rows[1].value:GetText() == "10" and filtersPanel.rows[2].value:GetText() == "20"
)
ns.Keymap:OnKey("Esc", "ESCAPE")
check("filter reopen cancel leaves query unchanged", not filtersPanel:IsShown() and calls.browse == nil)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:SetSearch("@weapon")
check(
    "category combines with active filters",
    calls.browse ~= nil
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].classID == 2
        and calls.browse.filters ~= nil
        and calls.browse.filters[1] == 7
        and calls.browse.minLevel == 10
        and calls.browse.maxLevel == 20
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:SetSearch('@weapon "Copper Ore"')
check(
    "exact search combines with active filters",
    calls.browse ~= nil
        and calls.browse.searchString == "Copper Ore"
        and calls.browse.filters ~= nil
        and calls.browse.filters[1] == 5
        and calls.browse.filters[2] == 7
        and calls.browse.itemClassFilters[1].classID == 2,
    calls.browse and calls.browse.filters and calls.browse.filters[1]
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

ns.UI:SetSearch("@clear copper")
calls.browse = nil
ns.UI:OpenFilters()
ns.Keymap:OnKey("C", "C")
check(
    "filter clear restores defaults and query",
    not filtersPanel:IsShown()
        and ns.Auction:GetFilterSummary() == nil
        and calls.browse ~= nil
        and #calls.browse.filters == 0
        and calls.browse.minLevel == nil
        and calls.browse.maxLevel == nil
        and ns.Auction.filters.minLevel == nil
        and ns.Auction.filters.rarities.poor == true
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.Commands:Run("filters")
check(
    "filters command opens picker",
    ns.UI.filtersPanel:IsShown() and ns.UI.state.mode == "FILTERS" and calls.browse == nil
)
ns.Keymap:OnKey("Esc", "ESCAPE")
check(
    "filter escape cancels without query",
    not ns.UI.filtersPanel:IsShown() and ns.UI.state.mode == "NORMAL" and calls.browse == nil
)

;(function()
ns.UI:OpenFilters()
calls.browse = nil
filtersPanel.cursor = 1
filtersPanel:Render()
scaleBeforeWheel = ns.db.textScale
minBeforeWheel = filtersPanel.draft.minLevel or 0
InputSim.simulateWheel(filtersPanel.rows[1], 1)
check(
    "filter wheel adjusts minimum level without zooming",
    filtersPanel.draft.minLevel == minBeforeWheel + 1 and ns.db.textScale == scaleBeforeWheel,
    tostring(filtersPanel.draft.minLevel) .. " / " .. tostring(ns.db.textScale)
)
minAfterWheel = filtersPanel.draft.minLevel
filtersPanel.rows[1].plus.__scripts.OnClick(filtersPanel.rows[1].plus)
check("filter plus click adjusts minimum level", filtersPanel.draft.minLevel == minAfterWheel + 1)
filtersPanel.rows[1].minus.__scripts.OnClick(filtersPanel.rows[1].minus)
check("filter minus click adjusts minimum level", filtersPanel.draft.minLevel == minAfterWheel)
uncollectedBefore = filtersPanel.draft.uncollected
filtersPanel.rows[3].__scripts.OnMouseDown(filtersPanel.rows[3], "RightButton")
check(
    "filter right click toggles boolean row",
    filtersPanel.draft.uncollected == not uncollectedBefore and filtersPanel.cursor == 3,
    tostring(filtersPanel.draft.uncollected)
)
filtersPanel.rows[3].__scripts.OnMouseDown(filtersPanel.rows[3], "RightButton")
check("filter second right click toggles boolean back", filtersPanel.draft.uncollected == uncollectedBefore)

filtersPanel.cursor = 1
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
check("filter level editor captures focus", filtersPanel:IsEditingText())
cursorWhileEditing = filtersPanel.cursor
levelBeforeTyping = filtersPanel.draft.minLevel
ns.Keymap:OnKey("j", "j")
check(
    "letters typed in level editor do not trigger filter navigation",
    filtersPanel:IsEditingText()
        and filtersPanel.cursor == cursorWhileEditing
        and filtersPanel.draft.minLevel == levelBeforeTyping
)
ns.Keymap:OnKey("4", "4")
check(
    "digits typed in level editor update preview without staging",
    filtersPanel.editorBox:GetText():find("4", 1, true) ~= nil
        and filtersPanel.draft.minLevel == levelBeforeTyping
)
ns.Keymap:OnKey("Esc", "ESCAPE")
check(
    "escape in level editor cancels edit but keeps filters open",
    filtersPanel:IsShown() and not filtersPanel:IsEditingText() and ns.UI.state.mode == "FILTERS"
)
flushTimers()
check("filter editor cancel restores key catcher focus", keyboardFocus == ns.UI.catcher, tostring(keyboardFocus))
filtersPanel.cursor = 1
filtersPanel:Render()
filterLevelBefore = filtersPanel.draft.minLevel or 0
ns.Keymap:OnKey("=", "=")
check("filter = increases selected level", filtersPanel.draft.minLevel == filterLevelBefore + 1)
ns.Keymap:OnKey("-", "-")
check("filter - decreases selected level", (filtersPanel.draft.minLevel or 0) == filterLevelBefore)
filtersPanel.top = 1
filtersPanel.cursor = 1
filtersPanel:Render()
InputSim.simulatePointer(filtersPanel.rows[1].valueHit)
ns.Keymap:OnKey("i", "i")
check(
    "i over hovered filter level opens editor and hides old value",
    filtersPanel:IsEditingText() and filtersPanel.rows[1].value:GetText() == ""
)
ns.Keymap:OnKey("Esc", "ESCAPE")
flushTimers()
ns.Keymap:OnKey("4", "4")
check(
    "number over hovered filter level defers editor focus",
    filtersPanel:IsEditingText()
        and filtersPanel.editorBox:GetText() == "4"
        and keyboardFocus ~= filtersPanel.editorBox,
    tostring(filtersPanel.editorBox:GetText()) .. " / " .. tostring(keyboardFocus == filtersPanel.editorBox)
)
flushTimers()
check(
    "number over hovered filter level opens editor with one digit",
    filtersPanel:IsEditingText()
        and filtersPanel.editorBox:GetText() == "4"
        and keyboardFocus == filtersPanel.editorBox,
    tostring(filtersPanel.editorBox:GetText()) .. " / " .. tostring(keyboardFocus == filtersPanel.editorBox)
)
ns.Keymap:OnKey("Esc", "ESCAPE")
InputSim.simulatePointer(nil)
filtersPanel.cursor = 2
filtersPanel:Render()
ns.Keymap:OnKey("e", "e")
check(
    "e edits Vim cursor level without mouse hover",
    filtersPanel:IsEditingText() and filtersPanel.editing == "max",
    tostring(filtersPanel.editing)
)
ns.Keymap:OnKey("Esc", "ESCAPE")
filtersPanel.rows[1].__scripts.OnLeave(filtersPanel.rows[1])
filtersPanel.cursor = 2
filtersPanel:Render()
filtersPanel.rows[2].valueHit.__scripts.OnMouseDown(filtersPanel.rows[2].valueHit, "RightButton")
check(
    "right click on filter level opens editor",
    filtersPanel:IsEditingText() and filtersPanel.editing == "max",
    tostring(filtersPanel.editing)
)
ns.Keymap:OnKey("Esc", "ESCAPE")
ns.Keymap:OnKey("Esc", "ESCAPE")
check("filter panel still closes from navigation mode", not filtersPanel:IsShown())
end)();

calls.browse = nil
ns.UI:SetSearch("@weapon")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ns.UI:SetSearch("@clear")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ns.UI:SetSearch("copper")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.Keymap:OnKey("f", "f")
check(
    "f favorite toggles on",
    calls.setFavorite ~= nil and calls.setFavorite.setFavorite == true and calls.setFavorite.itemKey.itemID == 2770,
    calls.setFavorite and calls.setFavorite.itemKey and calls.setFavorite.itemKey.itemID
)
favoriteName = ns.UI.list.rowFrames[1].texts[2]:GetText()
check("favorite marker shown", type(favoriteName) == "string" and favoriteName:find("* ", 1, true) == 1, favoriteName)
calls.setFavorite = nil
ns.Keymap:OnKey("f", "f")
check("f favorite toggles off", calls.setFavorite ~= nil and calls.setFavorite.setFavorite == false)
ns.Keymap:OnKey("f", "f")
check("favorite restored for search test", calls.setFavorite ~= nil and calls.setFavorite.setFavorite == true)
favoriteMaxed = true
ns.Auction.favoriteCache = {}
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
calls.setFavorite = nil
ns.Keymap:OnKey("f", "f")
check(
    "favorite max blocks add",
    calls.setFavorite == nil and type(ns.UI.messageText) == "string" and ns.UI.messageText:find("full", 1, true) ~= nil,
    ns.UI.messageText
)
favoriteMaxed = false
calls.searchFavorites = nil
ns.Commands:Run("favorites")
check("favorites search sent", calls.searchFavorites ~= nil)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("favorites query label", ns.Auction:GetQueryLabel() == "favorites", ns.Auction:GetQueryLabel())
check("favorites rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())

calls.searchFavorites = nil
ns.UI:ShowReal()
check(
    "default open requests favorites",
    calls.searchFavorites ~= nil and ns.Auction.favoritesQuery == true and ns.UI.state.tab == "buy",
    calls.searchFavorites and ns.Auction.favoritesQuery
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("default open stays on favorites", ns.Auction:GetQueryLabel() == "favorites" and ns.UI.state:GetRowCount() == 2)

favoriteItemID = nil
calls.searchFavorites = nil
ns.UI:ShowReal()
check(
    "default open with no favorites stays empty favorites",
    calls.searchFavorites == nil
        and ns.Auction.favoritesQuery == true
        and ns.UI.state:GetRowCount() == 0
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("No favorite items", 1, true) ~= nil,
    ns.UI.messageText
)

favoriteItemID = 2770
favoriteAvailable = false
calls.searchFavorites = nil
ns.UI:ShowReal()
check(
    "unavailable favorites fall back to normal buy",
    calls.searchFavorites == nil
        and ns.Auction.favoritesQuery == false
        and ns.Auction.hasQueried == false
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("not available", 1, true) ~= nil,
    ns.UI.messageText
)
favoriteAvailable = true
calls.searchFavorites = nil
ns.UI:ShowReal()
check("favorites default restored", calls.searchFavorites ~= nil and ns.Auction.favoritesQuery == true)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction()
check("detail search sent", calls.search ~= nil)
ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check("commodity rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
check("commodity view", ns.UI.state.rows[1].view == "commodity", ns.UI.state.rows[1].view)
check("commodity qty", ns.UI.state.rows[1].qty == 20, ns.UI.state.rows[1].qty)
check(
    "commodity detail records price history",
    ns.History:GetRecord(2770, ns.Auction.detail.itemKey) ~= nil
        and #ns.History:GetRecord(2770, ns.Auction.detail.itemKey).samples == 1,
    ns.History:Count()
)
check(
    "detail shows inline price history",
    type(ns.UI.detail:GetText()) == "string" and ns.UI.detail:GetText():find("hist ", 1, true) ~= nil,
    ns.UI.detail:GetText()
)
ns.Commands:Run("history")
check("history panel opens", ns.UI.historyPanel:IsShown())
check("history mode active", ns.UI.state.mode == "HISTORY", ns.UI.state.mode)
check(
    "history panel summary rendered",
    type(ns.UI.historyPanel.summaryLine1:GetText()) == "string"
        and ns.UI.historyPanel.summaryLine1:GetText():find("Samples", 1, true) ~= nil,
    ns.UI.historyPanel.summaryLine1:GetText()
)
ns.UI.historyPanel:Key("Esc")
check("history panel closes", not ns.UI.historyPanel:IsShown() and ns.UI.state.mode == "NORMAL", ns.UI.state.mode)
ns.Commands:Run("history 2770")
check("history by item id opens", ns.UI.historyPanel:IsShown())
ns.UI.historyPanel:Key("Esc")
commodityRowFrame = nil
for _, rowFrame in ipairs(ns.UI.list.rowFrames) do
    if rowFrame.dataIndex == 2 then
        commodityRowFrame = rowFrame
        break
    end
end
check(
    "commodity name uses item quality color",
    commodityRowFrame
        and commodityRowFrame.texts[2].__textColor
        and commodityRowFrame.texts[2].__textColor[2] > 0.99
        and commodityRowFrame.texts[2].__textColor[3] > 0.99,
    commodityRowFrame and commodityRowFrame.texts[2].__textColor and commodityRowFrame.texts[2].__textColor[2]
)
check(
    "commodity row has box around name",
    commodityRowFrame
        and commodityRowFrame.nameBox
        and commodityRowFrame.nameBox:IsShown()
        and rawget(commodityRowFrame, "badge") == nil
)

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction()
flushTimers()
check("qty prompt opened", ns.UI:IsPromptOpen())
check("qty prompt starts at price qty", ns.UI.prompt.edit:GetText() == "20", ns.UI.prompt.edit:GetText())
check("qty prompt selects the price qty", ns.UI.prompt.edit.__highlighted == true)
ns.UI.prompt.edit:SetText("5")
ns.UI.prompt.edit.__scripts.OnKeyDown(ns.UI.prompt.edit, "SPACE")
check(
    "space in qty prompt submits it",
    not ns.UI:IsPromptOpen() and calls.startPurchase ~= nil and calls.startPurchase.quantity == 5,
    tostring(calls.startPurchase and calls.startPurchase.quantity)
)
ns.Auction:CancelCommodityPurchase(true)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction()
flushTimers()
check("qty prompt reopens after space submit", ns.UI:IsPromptOpen())
ns.UI.prompt.edit:SetText("")
ns.UI.prompt:Submit()
check("empty qty falls back to price qty", calls.startPurchase ~= nil and calls.startPurchase.quantity == 20)
ns.Auction:CancelCommodityPurchase(true)

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.Commands:Run("set buyqty=off")
check("set buyqty off", ns.db.buyQuantityAtPrice == false)
ns.UI:PrimaryAction()
flushTimers()
check("qty prompt off starts at 1", ns.UI.prompt.edit:GetText() == "1", ns.UI.prompt.edit:GetText())
ns.UI.prompt.edit:SetText("3")
ns.Keymap:OnKey("Space", "SPACE")
check(
    "space through keymap submits qty prompt",
    not ns.UI:IsPromptOpen() and calls.startPurchase ~= nil and calls.startPurchase.quantity == 3,
    tostring(calls.startPurchase and calls.startPurchase.quantity)
)
ns.Auction:CancelCommodityPurchase(true)
ns.UI:PrimaryAction("buyout", 7)
flushTimers()
check("qty prompt explicit count wins", ns.UI.prompt.edit:GetText() == "7", ns.UI.prompt.edit:GetText())
ns.UI.prompt:Close()
ns.Commands:Run("set buyqty=on")
check("set buyqty on", ns.db.buyQuantityAtPrice == true)

commodityResults[2].unitPrice = 1150
ns.Auction:BuildRows()
check(
    "price qty aggregates same price",
    ns.Auction:GetCommodityPriceQuantity(ns.Auction:GetRows()[1]) == 60,
    ns.Auction:GetCommodityPriceQuantity(ns.Auction:GetRows()[1])
)
commodityResults[2].unitPrice = 1200
ns.Auction:BuildRows()
check(
    "price qty uses selected price",
    ns.Auction:GetCommodityPriceQuantity(ns.Auction:GetRows()[2]) == 40,
    ns.Auction:GetCommodityPriceQuantity(ns.Auction:GetRows()[2])
)

ns.UI:BuySelected(5)
check("purchase started", calls.startPurchase ~= nil and calls.startPurchase.quantity == 5)
ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1150, 5750)
check("quote confirm", ns.UI.confirm:IsShown())
ns.UI.confirm:Resolve(true)
check("purchase confirmed", calls.confirmPurchase ~= nil and calls.confirmPurchase.quantity == 5)
ns.Auction:CancelCommodityPurchase(true)

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
calls.startPurchase = nil
calls.confirmPurchase = nil
ns.Keymap:OnKey("b", "b")
check(
    "visual b starts one total purchase",
    calls.startPurchase ~= nil and calls.startPurchase.quantity == 60,
    calls.startPurchase and calls.startPurchase.quantity
)
check(
    "visual buy purchase context",
    ns.Auction.purchase ~= nil
        and ns.Auction.purchase.source == "selection"
        and ns.Auction.purchase.lotCount == 2
        and ns.Auction.purchase.maxPrice == 1200
        and ns.Auction.purchase.estimatedTotal == 71000,
    ns.Auction.purchase and ns.Auction.purchase.estimatedTotal
)
check("visual buy leaves visual mode", ns.UI.state.mode == "NORMAL", ns.UI.state.mode)
ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1190, 71400)
check("visual buy quote confirm", ns.UI.confirm:IsShown())
check(
    "visual buy quote mentions lots",
    type(ns.UI.confirm.text:GetText()) == "string" and ns.UI.confirm.text:GetText():find("2 price lots", 1, true) ~= nil,
    ns.UI.confirm.text and ns.UI.confirm.text:GetText()
)
ns.UI.confirm:Resolve(true)
check(
    "visual buy confirms total quantity",
    calls.confirmPurchase ~= nil and calls.confirmPurchase.quantity == 60,
    calls.confirmPurchase and calls.confirmPurchase.quantity
)
ns.Auction:CancelCommodityPurchase(true)

