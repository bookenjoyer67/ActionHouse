-- Auctionator integration: navigation, lists, price fallback, and autoscan ----
do
    local mock = {
        calls = {},
        price = 2500,
        age = 2,
        listNames = { "Ore" },
        days = {
            { rawDay = 1, minSeen = 2000, maxSeen = 2200, available = 10 },
            { rawDay = 2, minSeen = 1800, maxSeen = 2000, available = 12 },
        },
        incrementalCalls = 0,
    }
    local v1 = {}
    v1.GetAuctionPriceByItemID = function(callerID, itemID)
        if callerID == "ActionHouse" and (itemID == 2770 or itemID == 2771) then
            return mock.price
        end
        return nil
    end
    v1.GetAuctionAgeByItemID = function(callerID)
        if callerID == "ActionHouse" then
            return mock.age
        end
        return nil
    end
    v1.GetShoppingListItems = function(callerID, name)
        if callerID == "ActionHouse" and name == "Ore" then
            return { '"Copper Ore";;;;;;;;;;;2;;2' }
        end
        return nil
    end
    v1.ConvertFromSearchString = function(callerID, text)
        if callerID == "ActionHouse" then
            return { searchString = "Copper Ore", quantity = 2, maxPrice = 1500 }
        end
        return nil
    end
    v1.ConvertToSearchString = function(callerID, term)
        if callerID == "ActionHouse" then
            return string.format('"%s"|q=%d|max=%s', term.searchString, term.quantity or 1, tostring(term.maxPrice or 0))
        end
        return nil
    end
    v1.CreateShoppingList = function(callerID, name, items)
        mock.calls.created = mock.calls.created or {}
        mock.calls.created[#mock.calls.created + 1] = { callerID = callerID, name = name, items = items }
        local found = false
        for _, existing in ipairs(mock.listNames) do
            if existing == name then
                found = true
            end
        end
        if not found then
            mock.listNames[#mock.listNames + 1] = name
        end
    end
    v1.MultiSearchExact = function(callerID, terms)
        mock.calls.search = { callerID = callerID, terms = terms }
    end
    v1.RegisterForDBUpdate = function(callerID, callback)
        mock.calls.listenerCaller = callerID
        mock.dbListener = callback
    end
    local manager = {}
    function manager:GetCount()
        return #mock.listNames
    end
    function manager:GetByIndex(index)
        local name = mock.listNames[index]
        if not name then
            return nil
        end
        local list = { name = name, isTemporary = false }
        list.GetName = function()
            return list.name
        end
        list.IsTemporary = function()
            return list.isTemporary
        end
        return list
    end
    local database = {
        db = {
            ["2770"] = { l = { ["1"] = 2000 }, h = { ["1"] = 2200 }, a = { ["1"] = 10 }, m = 2000 },
        },
    }
    function database:GetPriceHistory(historyKey)
        if historyKey == "2770" then
            return mock.days
        end
        return {}
    end
    local scanFrame = {
        doingFullScan = false,
        InitiateScan = function(self)
            mock.incrementalCalls = mock.incrementalCalls + 1
            self.doingFullScan = true
        end,
    }
    local replicateFrame = {
        inProgress = false,
        CanInitiate = function()
            return true
        end,
        InitiateScan = function(self)
            self.inProgress = true
        end,
    }
    local scanListener
    _G.Auctionator = {
        API = { v1 = v1 },
        Shopping = { ListManager = manager },
        Database = database,
        Constants = { SCAN_DAY_0 = time() - 6 * 86400 },
        State = {
            IncrementalScanFrameRef = scanFrame,
            FullScanFrameRef = replicateFrame,
        },
        Config = {
            Options = { REPLICATE_SCAN = "replicate" },
            Get = function()
                return false
            end,
        },
        EventBus = {
            Register = function(_, listener)
                scanListener = listener
            end,
        },
    }
    ns.Market:Provider().listenerRegistered = false
    ns.Market:Invalidate()
    ns.Market:Init()
    check("auctionator init uses caller id", mock.calls.listenerCaller == "ActionHouse", mock.calls.listenerCaller)
    _G.ActionHouseAuctionatorDB.auctionatorPrices = true
    _G.ActionHouseAuctionatorDB.auctionatorAutoScan = false
    ns.db.confirm = "always"
    ns.db.autoShow = true
    ns.Compat.ahOpen = true
    ns.Kits:Delete("AuctionatorImport")
    ns.Kits:Delete("SmokeAuctionatorKit")

    -- A opens the selected row in Auctionator and hides ActionHouse.
    favoriteItemID = nil
    ns.UI:Hide()
    ns.UI:ShowReal({ favorites = false })
    ns.UI:SetSearch("copper")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    local selectedRow = ns.UI.state:GetSelected()
    check("auctionator nav selected row", selectedRow ~= nil and selectedRow.name ~= nil)
    ns.Keymap:OnKey("A", "A")
    check(
        "A opens exact search in Auctionator",
        mock.calls.search
            and mock.calls.search.callerID == "ActionHouse"
            and mock.calls.search.terms
            and mock.calls.search.terms[1] == selectedRow.name,
        mock.calls.search and mock.calls.search.terms and mock.calls.search.terms[1]
    )
    check("A hides ActionHouse", not ns.UI:IsShown())
    check("A keeps auction house open", ns.Compat.ahOpen == true)

    -- Board A key sends a target's item to Auctionator.
    mock.calls.search = nil
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Targets:ClearAll()
    ns.Targets:Add(2770, "Copper Ore", 3000)
    ns.UI:OpenBoard("targets")
    ns.UI.board:Key("A")
    check(
        "board A opens target in Auctionator",
        mock.calls.search and mock.calls.search.terms and mock.calls.search.terms[1] == "Copper Ore",
        mock.calls.search and mock.calls.search.terms and mock.calls.search.terms[1]
    )
    check("board A hides ActionHouse", not ns.UI:IsShown())

    -- Sell price falls back to Auctionator when the live query has no listing.
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.UI:SetTab("sell")
    ns.Auction:ClearPending()
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("post")
    local form = ns.Sell:GetForm()
    check("sell fallback form open", form ~= nil and form.itemID == 2770)
    local savedCommodity = {}
    for index, row in ipairs(commodityResults) do
        savedCommodity[index] = row
    end
    for index = #commodityResults, 1, -1 do
        commodityResults[index] = nil
    end
    ns.Sell:HandleCommodityPrice(2770)
    check(
        "sell fallback uses Auctionator price",
        form and form.priceSource == "auctionator" and ns.Sell:GetField(form, "unitPrice").value == 2499,
        form and form.priceSource .. " / " .. tostring(ns.Sell:GetField(form, "unitPrice").value)
    )
    local priceLabel = ns.Sell:GetPriceLabel(form)
    check(
        "sell fallback label names Auctionator and age",
        type(priceLabel) == "string"
            and priceLabel:find("Auctionator", 1, true) ~= nil
            and priceLabel:find("2d ago", 1, true) ~= nil,
        priceLabel
    )
    ns.Sell:SetField(form, "unitPrice", 1234)
    check("sell manual price blocks fallback", ns.Sell:ApplyAuctionatorFallback(form) == false)
    check("sell manual price preserved", ns.Sell:GetField(form, "unitPrice").value == 1234)
    for index = #commodityResults, 1, -1 do
        commodityResults[index] = nil
    end
    for index, row in ipairs(savedCommodity) do
        commodityResults[index] = row
    end
    ns.Sell:CloseForm()
    ns.UI.sellForm:Hide()
    ns.Auction:ClearPending()

    -- Import an Auctionator list into a kit, then export the kit to Auctionator.
    ns.UI:SetTab("buy")
    ns.Commands:Run("auctionator import Ore as AuctionatorImport")
    check(
        "auctionator import starts market job",
        ns.Actions.job ~= nil and ns.Actions.job.kind == "kitimport",
        ns.Actions.job and ns.Actions.job.kind
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    local importedKit = ns.Kits:Get("AuctionatorImport")
    check(
        "auctionator import creates kit component",
        importedKit ~= nil
            and #importedKit.components == 1
            and importedKit.components[1].itemID == 2770
            and importedKit.components[1].quantity == 2,
        importedKit and #importedKit.components
    )
    check(
        "auctionator import uses list ceiling",
        importedKit and importedKit.components[1].maxPrice == 1500,
        importedKit and importedKit.components[1].maxPrice
    )
    check("auctionator import finishes job", ns.Actions.job == nil)
    mock.calls.created = nil
    ns.Commands:Run("auctionator export AuctionatorImport")
    check(
        "auctionator export creates list",
        mock.calls.created
            and #mock.calls.created == 1
            and mock.calls.created[1].name == "ActionHouse - AuctionatorImport"
            and mock.calls.created[1].callerID == "ActionHouse",
        mock.calls.created and mock.calls.created[1] and mock.calls.created[1].name
    )
    check(
        "auctionator export includes quantity and ceiling",
        mock.calls.created
            and mock.calls.created[1].items
            and mock.calls.created[1].items[1] == '"Copper Ore"|q=2|max=1500',
        mock.calls.created and mock.calls.created[1] and mock.calls.created[1].items and mock.calls.created[1].items[1]
    )
    ns.Commands:Run("auctionator export AuctionatorImport")
    check("auctionator export asks before replacing list", ns.UI.confirm:IsShown() and ns.UI.state.mode == "CONFIRM")
    ns.UI.confirm:Resolve(true)
    check("auctionator export replaces after confirm", mock.calls.created and #mock.calls.created == 2, mock.calls.created and #mock.calls.created)

    local statusBefore = ns.UI.messageText
    ns.Commands:Run("auctionator status")
    check("auctionator status command reports", type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Auctionator", 1, true) ~= nil)
    check("auctionator status prints to chat", statusBefore ~= nil)

    -- History import from the bridge feeds the existing history command/panel.
    ns.History:ClearAll()
    ns.History.clock = function()
        return time()
    end
    ns.Commands:Run("auctionator history 2770")
    check("auctionator history imports samples", ns.History:Count() > 0, ns.History:Count())
    check("auctionator history opens panel", ns.UI.historyPanel:IsShown())
    check(
        "auctionator history panel labels source",
        ns.History:GetRecord(2770, nil) ~= nil
            and ns.History:GetRecord(2770, nil).samples[1].src == "auctionator"
    )
    ns.UI.historyPanel:Key("Esc")

    -- Settings and autoscan.
    ns.Commands:Run("set ator=off")
    check("set ator off", _G.ActionHouseAuctionatorDB.auctionatorPrices == false)
    check("ator off disables fallback", ns.Market:Price(2770) == nil)
    ns.Commands:Run("set ator=on")
    check("set ator on", _G.ActionHouseAuctionatorDB.auctionatorPrices == true)
    ns.Commands:Run("set autoscan=off")
    check("set autoscan off", _G.ActionHouseAuctionatorDB.auctionatorAutoScan == false)
    check("autoscan off does not schedule", ns.Scan:ScheduleAutoStart() == false)
    ns.Commands:Run("set autoscan=on")
    check("set autoscan on", _G.ActionHouseAuctionatorDB.auctionatorAutoScan == true)
    ns.Actions:OnUIHidden()
    ns.Scan:OnAuctionHouseShow()
    check("autoscan schedules when enabled", ns.Scan:ScheduleAutoStart() == true)
    flushTimers(1.1)
    check("autoscan starts incremental scan", mock.incrementalCalls == 1, mock.incrementalCalls)
    check("autoscan reports scan running", (ns.Scan:IsScanning()) == true)
    scanFrame.doingFullScan = false
    if scanListener then
        scanListener:ReceiveEvent("full_incremental_scan_complete")
    end
    ns.Scan:Poll()
    check("autoscan cleanup clears running state", (ns.Scan:IsScanning()) == false)
    check("completed scan records timestamp", (tonumber(_G.ActionHouseAuctionatorDB.auctionatorLastScanAt) or 0) > 0)

    _G.ActionHouseAuctionatorDB.auctionatorAutoScan = false
    _G.ActionHouseAuctionatorDB.auctionatorScanAfterAction = true
    mock.incrementalCalls = 0
    check("action autoscan schedules when enabled", ns.Scan:NotifyAuctionAction() == true)
    flushTimers(2.1)
    check("action autoscan starts incremental scan", mock.incrementalCalls == 1, mock.incrementalCalls)
    scanFrame.doingFullScan = false
    if scanListener then
        scanListener:ReceiveEvent("full_incremental_scan_complete")
    end
    ns.Scan:Poll()
    _G.ActionHouseAuctionatorDB.auctionatorScanAfterAction = false

    _G.ActionHouseAuctionatorDB.auctionatorPeriodicScan = true
    _G.ActionHouseAuctionatorDB.auctionatorScanInterval = 5
    _G.ActionHouseAuctionatorDB.auctionatorLastScanAt = 0
    mock.incrementalCalls = 0
    check("periodic scan becomes due when stale", ns.Scan:CheckPeriodic() == true)
    flushTimers(1.1)
    check("periodic autoscan starts incremental scan", mock.incrementalCalls == 1, mock.incrementalCalls)
    scanFrame.doingFullScan = false
    if scanListener then
        scanListener:ReceiveEvent("full_incremental_scan_complete")
    end
    ns.Scan:Poll()
    _G.ActionHouseAuctionatorDB.auctionatorLastScanAt = time()
    check("recent scan suppresses periodic reschedule", ns.Scan:CheckPeriodic() == false)
    _G.ActionHouseAuctionatorDB.auctionatorPeriodicScan = false
    _G.ActionHouseAuctionatorDB.auctionatorScanInterval = 60

    ns.UI.settingsPanel:RefreshTabs()
    check(
        "auctionator plugin contributes settings tab",
        ns.UI.settingsPanel:FindTab("plugin-settings:actionhouse.auctionator") ~= nil
    )
    ns.Commands:Run("plugins disable actionhouse.auctionator")
    ns.UI.settingsPanel:RefreshTabs()
    check(
        "disabling auctionator plugin hides settings tab and disables provider",
        ns.UI.settingsPanel:FindTab("plugin-settings:actionhouse.auctionator") == nil
            and ns.Market:Available() == false
    )
    ns.Commands:Run("auctionator status")
    check(
        "auctionator command reports disabled plugin addon",
        tostring(ns.UI.messageText):find("plugin addon is not enabled", 1, true) ~= nil,
        ns.UI.messageText
    )
    check(
        "scan status reports disabled auctionator plugin addon",
        ns.Scan:Status():find("not enabled", 1, true) ~= nil,
        ns.Scan:Status()
    )
    ns.Commands:Run("plugins enable actionhouse.auctionator")
    check("re-enabling auctionator plugin restores provider", ns.Market:Available() == true)

    _G.ActionHouseAuctionatorDB.auctionatorAutoScan = false
    ns.db.auctionatorOwnedScan = true
    ns.History.clock = nil
    ns.Kits:Delete("AuctionatorImport")
    ns.Targets:ClearAll()
    _G.Auctionator = nil
    ns.Market:Provider().listenerRegistered = false
    ns.Market:Invalidate()
    ns.UI:Hide()
end

function RunCategorySheetTests()
    ns.UI:ShowDemo("buy")
    flushTimers()
    local savedAuctionCategory = ns.Auction.category
    local savedDemo = ns.UI.state.demo
    local savedLive = ns.UI.state.live
    local savedTab = ns.UI.state.tab
    local savedQueryText = ns.Auction.queryText
    local savedQueryRaw = ns.Auction.queryRaw
    ns.UI.state.demo = false
    ns.UI.state.live = true
    ns.UI.state.tab = "buy"
    ns.Auction.category = nil
    ns.Auction.queryText = ""
    ns.Auction.queryRaw = ""
    local savedCategories = rawget(_G, "AuctionCategories")
    local mailChildren = {
        { name = "Feet", filters = { { classID = 4, subClassID = 3, inventoryType = 7 } } },
    }
    for index = 1, 40 do
        mailChildren[#mailChildren + 1] = {
            name = string.format("Slot %02d", index),
            filters = { { classID = 4, subClassID = 3, inventoryType = 100 + index } },
        }
    end
    _G.AuctionCategories = {
        {
            name = "Armor",
            filters = { { classID = 4 } },
            subCategories = {
                {
                    name = "Mail",
                    filters = { { classID = 4, subClassID = 3 } },
                    subCategories = mailChildren,
                },
            },
        },
    }
    local sheet = ns.UI.categorySheet
    check("search hint hidden initially", not sheet.searchFrame:IsShown())

    ns.UI:OpenSearch()
    check("search hint opens with search prompt", ns.UI:IsPromptOpen() and sheet.searchFrame:IsShown())
    check(
        "search hint starts at top categories",
        sheet.searchPool[1]:GetText() == "Categories"
            and sheet.searchPool[2]:GetText() == "@"
            and sheet.searchPool[3]:GetText() == "Armor",
        sheet.searchPool[3]:GetText()
    )
    local searchEdit = ns.UI.prompt.edit
    local function setSearchHintText(text)
        searchEdit:SetText(text)
        searchEdit.__scripts.OnTextChanged(searchEdit, true)
    end
    setSearchHintText("@armor")
    check(
        "search hint shows armor children",
        sheet.searchPool[1]:GetText() == "Armor"
            and sheet.searchPool[2]:GetText() == "@armor"
            and sheet.searchPool[3]:GetText() == "Mail",
        sheet.searchPool[3]:GetText()
    )
    setSearchHintText("@armor/mail")
    check(
        "search hint expands down to mail slots",
        sheet.searchPool[1]:GetText() == "Armor > Mail"
            and sheet.searchPool[2]:GetText() == "@armor/mail",
        sheet.searchPool[1]:GetText()
    )
    local mailChildrenText = {}
    for index = 3, #sheet.searchPool do
        local line = sheet.searchPool[index]
        if line:IsShown() then
            mailChildrenText[#mailChildrenText + 1] = line:GetText()
        end
    end
    check(
        "search hint lists mail slot names",
        table.concat(mailChildrenText, " "):find("Feet", 1, true) ~= nil,
        table.concat(mailChildrenText, " ")
    )
    setSearchHintText("@armor/mail/f")
    check(
        "search hint filters partial slot",
        sheet.searchPool[2]:GetText() == "@armor/mail/f" and sheet.searchPool[3]:GetText() == "Feet",
        sheet.searchPool[3]:GetText()
    )
    setSearchHintText("@armor/mail/b")
    check(
        "search hint filters partial boots alias",
        sheet.searchPool[3]:GetText() == "Feet",
        sheet.searchPool[3]:GetText()
    )
    setSearchHintText("@armor/mail/feet")
    check(
        "search hint shows selected leaf path",
        sheet.searchPool[1]:GetText() == "Armor > Mail > Feet"
            and sheet.searchPool[2]:GetText() == "@armor/mail/feet"
            and sheet.searchPool[3]:GetText() == "(leaf category)",
        sheet.searchPool[2]:GetText()
    )
    setSearchHintText("@armor/mail/feet boots")
    local remainderShown = false
    for _, line in ipairs(sheet.searchPool) do
        if line:IsShown() and line:GetText():find('text: "boots"', 1, true) then
            remainderShown = true
            break
        end
    end
    check("search hint shows trailing search text", remainderShown)
    setSearchHintText("@armor/nope/x")
    local errorShown = false
    for _, line in ipairs(sheet.searchPool) do
        if line:IsShown() and line:GetText():find("Unknown category 'nope'", 1, true) then
            errorShown = true
            break
        end
    end
    check("search hint shows invalid path error", errorShown)
    ns.UI.prompt:Close(false)
    flushTimers()
    check("search hint hides when prompt closes", not sheet.searchFrame:IsShown())

    ns.ItemIndex:Observe(424242, "Zirconium Widget")
    ns.Auction.category = nil
    ns.UI:OpenSearch()
    local itemEdit = ns.UI.prompt.edit
    itemEdit:SetText("zirc")
    itemEdit.__scripts.OnTextChanged(itemEdit, true)
    check(
        "search hint switches to matching items",
        sheet.searchFrame:IsShown() and sheet.searchPool[1]:GetText() == "Items (1 match)",
        sheet.searchPool[1]:GetText()
    )
    check(
        "search hint lists matching item name",
        sheet.searchPool[2]:GetText() == "Zirconium Widget",
        sheet.searchPool[2]:GetText()
    )
    check(
        "item autocomplete ghost suggestion",
        ns.UI.prompt.suggestionCandidate == "Zirconium Widget",
        ns.UI.prompt.suggestionCandidate
    )
    ns.UI.prompt:Complete(1)
    check(
        "item autocomplete Tab accepts suggestion",
        itemEdit:GetText() == "Zirconium Widget",
        itemEdit:GetText()
    )
    itemEdit:SetText('"zirc')
    itemEdit.__scripts.OnTextChanged(itemEdit, true)
    check(
        "quoted item autocomplete ghost suggestion",
        ns.UI.prompt.suggestionCandidate == '"Zirconium Widget"',
        ns.UI.prompt.suggestionCandidate
    )
    ns.UI.prompt:Complete(1)
    check(
        "quoted item autocomplete Tab accepts quoted suggestion",
        itemEdit:GetText() == '"Zirconium Widget"',
        itemEdit:GetText()
    )
    itemEdit:SetText("@armor/mail/f")
    itemEdit.__scripts.OnTextChanged(itemEdit, true)
    check(
        "tree autocomplete ghost suggestion",
        ns.UI.prompt.suggestionCandidate == "@armor/mail/feet",
        ns.UI.prompt.suggestionCandidate
    )
    ns.UI.prompt:Close(false)
    flushTimers()
    check("search hint hides after item prompt", not sheet.searchFrame:IsShown())

    ns.Auction.category = ns.Categories.Resolve("@armor/mail")
    ns.UI:OpenSearch()
    check(
        "search hint starts at active category",
        sheet.searchFrame:IsShown()
            and sheet.searchPool[1]:GetText() == "Armor > Mail"
            and sheet.searchPool[2]:GetText() == "@armor/mail",
        sheet.searchPool[1]:GetText()
    )
    ns.UI.prompt:Close(false)
    flushTimers()
    check("search hint hides after active category prompt", not sheet.searchFrame:IsShown())

    ns.UI.state.demo = savedDemo
    ns.UI.state.live = savedLive
    ns.UI.state.tab = savedTab
    ns.Auction.queryText = savedQueryText
    ns.Auction.queryRaw = savedQueryRaw
    ns.Auction.category = savedAuctionCategory
    _G.AuctionCategories = savedCategories
    ns.UI:Hide()
end


RunSettingsAndPluginsTests = function()
    ns.UI:ShowDemo("buy")
    flushTimers()
    local primaryTabs = ns.UI:GetTabs()
    local hasToolsTab = false
    for _, tab in ipairs(primaryTabs) do
        if tab == "settings" or tab == "plugins" or tab == "upgrades" then
            hasToolsTab = true
        end
    end
    check("settings and plugins stay out of primary tabs", #primaryTabs == 4 and not hasToolsTab)
    ns.UI:SetTab("buy")
    for _ = 1, 8 do
        ns.UI:NextTab(1)
        check(
            "primary cycling never reaches settings or plugins",
            ns.UI.state.tab == "buy"
                or ns.UI.state.tab == "sell"
                or ns.UI.state.tab == "owned"
                or ns.UI.state.tab == "bids",
            ns.UI.state.tab
        )
    end
    ns.UI:SetTab("buy")
    check(
        "settings and plugins have separate buttons",
        ns.UI.settingsButton ~= nil
            and ns.UI.pluginsButton ~= nil
            and ns.UI.settingsButton ~= ns.UI.pluginsButton
            and ns.UI.settingsButton.text:GetText() == "Settings"
            and ns.UI.pluginsButton.text:GetText() == "Plugins",
        tostring(ns.UI.settingsButton and ns.UI.settingsButton.text:GetText())
    )

    local function press(key)
        catcher.__heldKeys = {}
        keyDown(catcher, key)
    end
    local function itemIndexFor(page, id)
        for index, item in ipairs(page.items) do
            if type(item.definition) == "table" and item.definition.id == id then
                return index
            end
        end
        return nil
    end

    ns.UI:OpenSettings()
    local settingsPanel = ns.UI.settingsPanel
    local corePage = settingsPanel.settingsPages.actionhouse
    check(
        "settings panel opens without changing primary tab",
        settingsPanel:IsShown()
            and not ns.UI.pluginsPanel:IsShown()
            and settingsPanel.activeId == "actionhouse"
            and corePage ~= nil
            and corePage:IsShown()
            and ns.UI.state.mode == "SETTINGS"
            and ns.UI.state.tab == "buy",
        tostring(settingsPanel.activeId) .. " / " .. tostring(ns.UI.state.mode) .. " / " .. tostring(ns.UI.state.tab)
    )
    press("l")
    press("h")
    check(
        "h and l do not leave settings or switch primary tabs",
        settingsPanel:IsShown() and ns.UI.state.mode == "SETTINGS" and ns.UI.state.tab == "buy",
        ns.UI.state.mode .. " / " .. ns.UI.state.tab
    )

    local autoIndex = itemIndexFor(corePage, "auto")
    corePage.cursor = autoIndex
    corePage:Render()
    local autoBefore = ns.db.autoShow
    press("Enter")
    check("settings switch toggles with Enter", ns.db.autoShow == not autoBefore, tostring(ns.db.autoShow))
    press("Enter")
    check("settings switch toggles back", ns.db.autoShow == autoBefore)

    ns.Settings:Set("confirm", "always")
    corePage.cursor = itemIndexFor(corePage, "confirm")
    corePage:Render()
    press("Right")
    check("settings choice steps with Right", ns.db.confirm == "off", tostring(ns.db.confirm))
    press("Left")
    check("settings choice steps with Left", ns.db.confirm == "always", tostring(ns.db.confirm))

    ns.Settings:Set("scrolloff", "3")
    corePage.cursor = itemIndexFor(corePage, "scrolloff")
    corePage:Render()
    press("Right")
    check("settings number increments", ns.db.scrolloff == 4 and ns.UI.state.scrolloff == 4, tostring(ns.db.scrolloff))
    press("Left")
    check("settings number decrements", ns.db.scrolloff == 3 and ns.UI.state.scrolloff == 3, tostring(ns.db.scrolloff))
    local scrollRow
    for _, row in ipairs(corePage.rows) do
        if type(row.definition) == "table" and row.definition.id == "scrolloff" then
            scrollRow = row
            break
        end
    end
    check(
        "settings numeric row renders mouse controls",
        scrollRow ~= nil and scrollRow.plus:IsShown() and scrollRow.minus:IsShown()
    )
    scrollRow.plus.__scripts.OnClick(scrollRow.plus)
    check("settings numeric plus click increments", ns.db.scrolloff == 4, tostring(ns.db.scrolloff))
    scrollRow.minus.__scripts.OnClick(scrollRow.minus)
    check("settings numeric minus click decrements", ns.db.scrolloff == 3, tostring(ns.db.scrolloff))
    local scaleBeforeSettingsWheel = ns.db.textScale
    local scrollCalls = 0
    local originalScroll = corePage.Scroll
    corePage.Scroll = function(pageSelf, delta)
        scrollCalls = scrollCalls + 1
        return originalScroll(pageSelf, delta)
    end
    InputSim.simulateWheel(scrollRow, 1)
    check(
        "settings wheel over numeric row scrolls once instead of adjusting",
        ns.db.scrolloff == 3
            and ns.db.textScale == scaleBeforeSettingsWheel
            and scrollCalls == 1,
        tostring(ns.db.scrolloff) .. " / " .. tostring(scrollCalls)
    )
    scrollCalls = 0
    InputSim.simulateWheel(scrollRow.valueHit, 1)
    check(
        "settings wheel over value box adjusts numeric row without scrolling",
        ns.db.scrolloff == 4 and ns.db.textScale == scaleBeforeSettingsWheel and scrollCalls == 0,
        tostring(ns.db.scrolloff) .. " / " .. tostring(scrollCalls)
    )
    InputSim.simulateWheel(scrollRow.valueHit, -1)
    check(
        "settings wheel over value box reverses numeric row",
        ns.db.scrolloff == 3 and scrollCalls == 0,
        tostring(ns.db.scrolloff) .. " / " .. tostring(scrollCalls)
    )
    corePage.Scroll = originalScroll
    corePage.cursor = itemIndexFor(corePage, "scrolloff")
    corePage:Render()
    press("=")
    check("settings = increases numeric row", ns.db.scrolloff == 4)
    press("-")
    check("settings - decreases numeric row", ns.db.scrolloff == 3)

    corePage.cursor = itemIndexFor(corePage, "auto")
    corePage:Render()
    local autoRow
    for _, row in ipairs(corePage.rows) do
        if type(row.definition) == "table" and row.definition.id == "auto" then
            autoRow = row
            break
        end
    end
    local autoBeforeLeft = ns.db.autoShow
    InputSim.simulateClick(autoRow, 1)
    check(
        "settings left click selects without toggling",
        ns.db.autoShow == autoBeforeLeft and corePage.cursor == itemIndexFor(corePage, "auto")
    )
    InputSim.simulateClick(autoRow, "RightButton")
    check("settings right click on row toggles switch once", ns.db.autoShow == not autoBeforeLeft)
    InputSim.simulatePointer(autoRow.valueHit)
    InputSim.simulateClick(autoRow.valueHit, 2)
    check("settings right click on value box toggles switch once", ns.db.autoShow == autoBeforeLeft)
    InputSim.simulateClick(autoRow.valueHit, "RightButton")
    check(
        "settings right click bubbling from value box does not toggle twice",
        ns.db.autoShow == not autoBeforeLeft
    )

    InputSim.simulatePointer(scrollRow.valueHit)
    press("i")
    check("i over hovered settings value opens numeric editor", corePage:IsEditingText())
    press("Esc")
    flushTimers()
    InputSim.pressKey("6")
    check(
        "number over hovered settings value defers editor focus",
        corePage:IsEditingText()
            and corePage.editorBox:GetText() == "6"
            and keyboardFocus ~= corePage.editorBox,
        tostring(corePage.editorBox:GetText()) .. " / " .. tostring(keyboardFocus == corePage.editorBox)
    )
    flushTimers()
    check(
        "number over hovered settings value opens editor with one digit",
        corePage:IsEditingText()
            and corePage.editorBox:GetText() == "6"
            and keyboardFocus == corePage.editorBox,
        tostring(corePage.editorBox:GetText()) .. " / " .. tostring(keyboardFocus == corePage.editorBox)
    )
    press("Esc")
    flushTimers()
    InputSim.simulateClick(scrollRow.valueHit, "RightButton")
    check("right click on settings number opens editor", corePage:IsEditingText())
    press("Esc")
    InputSim.simulatePointer(nil)
    corePage.hoveredValueRow = nil
    corePage.cursor = itemIndexFor(corePage, "scrolloff")
    corePage:Render()
    press("e")
    check("e edits Vim cursor numeric setting without hover", corePage:IsEditingText())
    press("Esc")
    check(
        "settings uses sidebar navigation",
        settingsPanel.sidebar ~= nil
            and settingsPanel.tabButtons.actionhouse ~= nil
            and settingsPanel.tabButtons.actionhouse:IsShown()
    )
    check("settings find selects matching row", settingsPanel:FindSetting("Text size") == true)
    check(
        "settings find selected Text size",
        corePage.cursor == itemIndexFor(corePage, "text")
            and settingsPanel.activeId == "actionhouse"
    )
    corePage.cursor = itemIndexFor(corePage, "auto")
    corePage:Render()
    corePage:JumpSection(1)
    check(
        "settings section jump moves to next section setting",
        corePage.items[corePage.cursor].definition ~= nil
            and corePage.items[corePage.cursor].definition.group ~= "General"
    )

    corePage.cursor = itemIndexFor(corePage, "scrolloff")
    corePage:Render()
    press("Enter")
    check(
        "settings number opens filter-style exact editor",
        corePage:IsEditingText()
            and not ns.UI.prompt:IsShown()
            and settingsPanel:IsShown()
            and ns.UI.state.mode == "SETTINGS",
        tostring(corePage:IsEditingText()) .. " / " .. tostring(ns.UI.state.mode)
    )
    press("l")
    check(
        "letters in settings numeric editor do not switch tabs",
        settingsPanel:IsShown()
            and settingsPanel.activeId == "actionhouse"
            and corePage:IsEditingText()
    )
    corePage.editorBox:SetText("7")
    press("Enter")
    flushTimers()
    check(
        "settings exact number entry applies and returns to settings",
        ns.db.scrolloff == 7
            and not corePage:IsEditingText()
            and not ns.UI.prompt:IsShown()
            and settingsPanel:IsShown()
            and ns.UI.state.mode == "SETTINGS"
            and corePage.cursor == itemIndexFor(corePage, "scrolloff"),
        tostring(ns.db.scrolloff) .. " / " .. tostring(ns.UI.state.mode)
    )
    ns.Settings:Set("scrolloff", "10")

    corePage.cursor = itemIndexFor(corePage, "theme")
    corePage:Render()
    press("Enter")
    check(
        "settings theme row opens existing theme picker",
        ns.UI.themePicker:IsShown() and ns.UI.state.mode == "THEME",
        tostring(ns.UI.state.mode)
    )
    ns.UI.themePicker:Hide()
    check(
        "theme picker returns to settings",
        settingsPanel:IsShown()
            and corePage:IsShown()
            and ns.UI.state.mode == "SETTINGS"
            and corePage.cursor == itemIndexFor(corePage, "theme"),
        tostring(ns.UI.state.mode) .. " / " .. tostring(corePage.cursor)
    )

    press("Esc")
    check(
        "closing settings restores primary tab and normal mode",
        not settingsPanel:IsShown()
            and ns.UI.state.mode == "NORMAL"
            and ns.UI.state.tab == "buy",
        tostring(ns.UI.state.mode) .. " / " .. tostring(ns.UI.state.tab)
    )

    ns.UI:OpenPlugins()
    check(
        "plugins panel opens separately with empty state",
        ns.UI.pluginsPanel:IsShown()
            and not settingsPanel:IsShown()
            and ns.UI.pluginsPanel.activeId == nil
            and ns.UI.state.mode == "PLUGINS"
            and ns.UI.pluginsPanel.footer:GetText() == "No enabled plugin pages are currently available.",
        tostring(ns.UI.pluginsPanel.activeId) .. " / " .. tostring(ns.UI.pluginsPanel.footer:GetText())
    )
    press("Esc")

    local pluginStore = { enabled = true, mode = "a", level = 4, getCalls = 0 }
    local enabledCallbacks = {}
    local settingsOnly = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.settings-only",
        name = "Settings Only",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        onEnabledChanged = function(enabled)
            enabledCallbacks[#enabledCallbacks + 1] = enabled
        end,
        settings = {
            title = "Settings Only",
            items = {
                {
                    id = "enabled",
                    label = "Enabled",
                    description = "Test switch from a plugin.",
                    kind = "switch",
                    get = function()
                        pluginStore.getCalls = pluginStore.getCalls + 1
                        return pluginStore.enabled
                    end,
                    set = function(value)
                        pluginStore.enabled = value
                    end,
                },
                {
                    id = "mode",
                    label = "Mode",
                    description = "Test choice from a plugin.",
                    kind = "choice",
                    choices = {
                        { value = "a", label = "Alpha" },
                        { value = "b", label = "Beta" },
                    },
                    get = function()
                        return pluginStore.mode
                    end,
                    set = function(value)
                        pluginStore.mode = value
                    end,
                },
                {
                    id = "level",
                    label = "Level",
                    description = "Test number from a plugin.",
                    kind = "number",
                    min = 1,
                    max = 9,
                    step = 1,
                    suffix = " pts",
                    get = function()
                        return pluginStore.level
                    end,
                    set = function(value)
                        pluginStore.level = value
                    end,
                },
                {
                    id = "rejected",
                    label = "Rejected",
                    kind = "switch",
                    get = function()
                        return false
                    end,
                    set = function()
                        return false, "blocked by test"
                    end,
                },
                {
                    id = "broken",
                    label = "Broken",
                    kind = "switch",
                    get = function()
                        error("read failed")
                    end,
                    set = function() end,
                },
            },
        },
    })
    check("settings-only plugin registers without a page", settingsOnly ~= nil)

    ns.UI:OpenPlugins()
    check("settings-only plugin has no plugins page tab", ns.UI.pluginsPanel:FindTab("test.settings-only") == nil)
    ns.UI:OpenSettings()
    local pluginTabId = "plugin-settings:test.settings-only"
    check(
        "plugin settings appear as their own settings tab",
        settingsPanel:FindTab(pluginTabId) ~= nil and settingsPanel.activeId == "actionhouse",
        tostring(settingsPanel:FindTab(pluginTabId) and settingsPanel:FindTab(pluginTabId).name)
    )
    check(
        "settings includes plugin management tab",
        settingsPanel:FindTab("plugin-manager") ~= nil
            and settingsPanel:FindTab("plugin-manager").name == "Plugins"
    )
    press("l")
    check(
        "l reaches the Plugins management page in Settings",
        settingsPanel.activeId == "plugin-manager",
        tostring(settingsPanel.activeId)
    )
    press("h")
    check(
        "h returns to ActionHouse settings",
        settingsPanel.activeId == "actionhouse",
        tostring(settingsPanel.activeId)
    )
    press("l")
    local managerPage = settingsPanel:GetManagerPage()
    local managerIndex
    for index, entry in ipairs(managerPage.entries) do
        if entry.id == "test.settings-only" then
            managerIndex = index
            break
        end
    end
    check(
        "plugin manager lists available plugins with enabled state",
        settingsPanel.activeId == "plugin-manager"
            and managerPage:IsShown()
            and managerIndex ~= nil
            and ns.Plugins:IsEnabled("test.settings-only")
            and _G.ActionHouseAPI.IsPluginEnabled("test.settings-only") == true,
        tostring(managerIndex)
    )
    managerPage.cursor = managerIndex
    managerPage:Render()
    press("Enter")
    check(
        "disabling plugin from manager removes settings tab and notifies plugin",
        ns.db.disabledPlugins["test.settings-only"] == true
            and settingsPanel:FindTab(pluginTabId) == nil
            and settingsPanel:IsShown()
            and settingsPanel.activeId == "plugin-manager"
            and enabledCallbacks[1] == false
            and _G.ActionHouseAPI.IsPluginEnabled("test.settings-only") == false,
        tostring(settingsPanel.activeId) .. " / " .. tostring(enabledCallbacks[1])
    )
    local disabledGetCalls = pluginStore.getCalls
    ns.UI:Refresh()
    ns.UI.themePicker:ApplyTheme()
    check(
        "disabled plugin settings receive no getter callbacks",
        pluginStore.getCalls == disabledGetCalls,
        tostring(pluginStore.getCalls) .. " / " .. tostring(disabledGetCalls)
    )
    press("Enter")
    check(
        "re-enabling plugin restores settings tab and notifies plugin",
        ns.db.disabledPlugins["test.settings-only"] == nil
            and settingsPanel:FindTab(pluginTabId) ~= nil
            and enabledCallbacks[2] == true
            and settingsPanel.activeId == "plugin-manager",
        tostring(settingsPanel.activeId) .. " / " .. tostring(enabledCallbacks[2])
    )
    press("]")
    local pluginPage = settingsPanel.settingsPages[pluginTabId]
    check(
        "secondary tabs reach plugin settings without changing main tab",
        settingsPanel.activeId == pluginTabId
            and pluginPage ~= nil
            and pluginPage:IsShown()
            and settingsPanel:IsShown()
            and ns.UI.state.mode == "SETTINGS"
            and ns.UI.state.tab == "buy",
        tostring(settingsPanel.activeId) .. " / " .. tostring(ns.UI.state.tab)
    )

    pluginPage.cursor = itemIndexFor(pluginPage, "enabled")
    pluginPage:Render()
    press("Enter")
    check("plugin switch writes through plugin setter", pluginStore.enabled == false, tostring(pluginStore.enabled))
    press("Enter")
    check("plugin switch restores through plugin setter", pluginStore.enabled == true, tostring(pluginStore.enabled))

    pluginPage.cursor = itemIndexFor(pluginPage, "mode")
    pluginPage:Render()
    press("Right")
    check("plugin choice writes through plugin setter", pluginStore.mode == "b", tostring(pluginStore.mode))

    pluginPage.cursor = itemIndexFor(pluginPage, "level")
    pluginPage:Render()
    press("Right")
    check("plugin number writes through plugin setter", pluginStore.level == 5, tostring(pluginStore.level))
    press("Left")
    check("plugin number decrements through plugin setter", pluginStore.level == 4, tostring(pluginStore.level))

    pluginPage.cursor = itemIndexFor(pluginPage, "rejected")
    pluginPage:Render()
    press("Enter")
    check(
        "plugin set rejection is contained and shown",
        settingsPanel:IsShown()
            and settingsPanel.messageIsError
            and settingsPanel.messageText:find("Plugin rejected Rejected", 1, true) ~= nil,
        tostring(settingsPanel.messageText)
    )
    pluginPage.cursor = itemIndexFor(pluginPage, "broken")
    pluginPage:Render()
    local brokenRow
    for _, row in ipairs(pluginPage.rows) do
        if type(row.definition) == "table" and row.definition.id == "broken" then
            brokenRow = row
            break
        end
    end
    check(
        "plugin read errors are contained and shown",
        pluginPage.provider:ErrorFor("broken") ~= nil
            and pluginPage.provider:Display("broken") == "Error"
            and brokenRow ~= nil
            and brokenRow.value:GetText() == "Error",
        tostring(pluginPage.provider:ErrorFor("broken")) .. " / " .. tostring(brokenRow and brokenRow.value:GetText())
    )

    local pluginStore2 = { enabled = false }
    local settingsOnly2 = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.settings-two",
        name = "Second Settings",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        settings = {
            items = {
                {
                    id = "enabled",
                    label = "Enabled",
                    kind = "switch",
                    get = function()
                        return pluginStore2.enabled
                    end,
                    set = function(value)
                        pluginStore2.enabled = value
                    end,
                },
            },
        },
    })
    check("second settings plugin registers", settingsOnly2 ~= nil)
    settingsPanel:RefreshTabs()
    check(
        "plugin settings share local ids without colliding",
        settingsPanel:FindTab("plugin-settings:test.settings-two") ~= nil
            and settingsPanel:FindTab(pluginTabId) ~= nil
    )

    local pageKeys = 0
    local pageShown = 0
    local pageHidden = 0
    local pageHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.page-only",
        name = "Page Only",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        create = function()
            return {
                Show = function()
                    pageShown = pageShown + 1
                end,
                Hide = function()
                    pageHidden = pageHidden + 1
                end,
                Key = function(_, token)
                    pageKeys = pageKeys + 1
                    if token == "x" then
                        error("plugin key failed")
                    end
                end,
                Render = function() end,
                Layout = function() end,
            }
        end,
    })
    check("page-only plugin registers", pageHandle ~= nil)
    ns.UI:OpenPlugins("test.page-only")
    local pluginsPanel = ns.UI.pluginsPanel
    local pluginPageData = pluginsPanel.pluginPages["test.page-only"]
    check(
        "plugins panel opens plugin page and closes settings",
        pluginsPanel:IsShown()
            and not settingsPanel:IsShown()
            and pluginsPanel.activeId == "test.page-only"
            and pluginPageData ~= nil
            and pluginPageData.page ~= nil
            and ns.UI.state.mode == "PLUGINS"
            and ns.UI.state.tab == "buy"
            and pageShown == 1,
        tostring(pluginsPanel.activeId) .. " / " .. tostring(ns.UI.state.mode) .. " / " .. tostring(pageShown)
    )
    check("page-only plugin has no settings tab", settingsPanel:FindTab("plugin-settings:test.page-only") == nil)
    press("m")
    check(
        "plugin receives non-reserved key without switching primary tabs",
        pageKeys == 1 and ns.UI.state.tab == "buy" and ns.UI.state.mode == "PLUGINS",
        tostring(pageKeys) .. " / " .. tostring(ns.UI.state.tab)
    )
    press("x")
    check(
        "plugin key errors are contained",
        pluginsPanel:IsShown()
            and ns.UI.state.mode == "PLUGINS"
            and ns.UI.messageText:find("plugin key failed", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    local hiddenBeforeDisable = pageHidden
    local keysBeforeDisable = pageKeys
    ns.Commands:Run("plugins disable test.page-only")
    check(
        "disabling active plugin page hides it and removes its tab",
        ns.db.disabledPlugins["test.page-only"] == true
            and pluginsPanel:FindTab("test.page-only") == nil
            and pluginsPanel.activeId == nil
            and pageHidden == hiddenBeforeDisable + 1,
        tostring(pluginsPanel.activeId) .. " / " .. tostring(pageHidden - hiddenBeforeDisable)
    )
    press("l")
    press("x")
    check(
        "disabled plugin receives no key callbacks",
        pageKeys == keysBeforeDisable and pluginsPanel:IsShown(),
        tostring(pageKeys) .. " / " .. tostring(keysBeforeDisable)
    )
    ns.Commands:Run("plugins test.page-only")
    check(
        "direct page command reports disabled plugin",
        pluginsPanel.messageText:find("is disabled", 1, true) ~= nil and pluginsPanel.activeId == nil,
        tostring(pluginsPanel.messageText)
    )
    ns.Commands:Run("plugins enable test.page-only")
    check(
        "enabling plugin restores its page tab without reload",
        ns.db.disabledPlugins["test.page-only"] == nil
            and pluginsPanel:FindTab("test.page-only") ~= nil
            and pluginsPanel.activeId == "test.page-only"
            and pageShown == 2,
        tostring(pluginsPanel.activeId) .. " / " .. tostring(pageShown)
    )

    local combinedHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.combined",
        name = "Combined",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        create = function()
            return {}
        end,
        settings = {
            title = "Combined Settings",
            items = {
                {
                    id = "value",
                    label = "Value",
                    kind = "switch",
                    get = function()
                        return true
                    end,
                    set = function() end,
                },
            },
        },
    })
    settingsPanel:RefreshTabs()
    pluginsPanel:RefreshTabs()
    check(
        "combined plugin appears in both panels separately",
        combinedHandle ~= nil
            and settingsPanel:FindTab("plugin-settings:test.combined") ~= nil
            and pluginsPanel:FindTab("test.combined") ~= nil
    )

    pageHandle.Unregister()
    check(
        "unregistering active plugin page removes its tab and hides page",
        pluginsPanel:FindTab("test.page-only") == nil
            and pluginsPanel.pluginPages["test.page-only"] == nil
            and pageHidden >= 1,
        tostring(pageHidden)
    )
    pluginStore2 = { enabled = false }
    settingsOnly2.Unregister()
    combinedHandle.Unregister()
    settingsOnly.Unregister()
    check(
        "unregistering settings plugin removes its settings tab",
        settingsPanel:FindTab(pluginTabId) == nil and settingsPanel:FindTab("plugin-settings:test.combined") == nil
    )

    ns.UI:OpenSettings()
    ns.Commands:Run("set scrolloff=5")
    check(
        "set command updates settings footer and applies while open",
        ns.db.scrolloff == 5 and settingsPanel.messageText == "scrolloff = 5",
        tostring(ns.db.scrolloff) .. " / " .. tostring(settingsPanel.messageText)
    )
    ns.Settings:Set("scrolloff", "10")
    settingsPanel:RefreshTabs()
    check("core settings remain after plugins unregister", settingsPanel.activeId == "actionhouse")
    press("Esc")
    ns.UI:OpenPlugins()
    ns.Commands:Run("plugins disable actionhouse.cheap-upgrades")
    check(
        "separate Cheap Upgrades plugin can be disabled in ActionHouse",
        ns.db.disabledPlugins["actionhouse.cheap-upgrades"] == true
            and not ns.Plugins:IsEnabled("actionhouse.cheap-upgrades")
    )
    ns.Commands:Run("upgrades")
    check(
        "upgrades command reports disabled Cheap Upgrades plugin",
        ns.UI.pluginsPanel.messageText:find("is disabled", 1, true) ~= nil,
        tostring(ns.UI.pluginsPanel.messageText)
    )
    ns.Commands:Run("plugins enable actionhouse.cheap-upgrades")
    check(
        "separate Cheap Upgrades plugin can be re-enabled",
        ns.db.disabledPlugins["actionhouse.cheap-upgrades"] == nil
            and ns.Plugins:IsEnabled("actionhouse.cheap-upgrades")
    )
    ns.Commands:Run("plugins missing")
    check(
        "unknown plugin command reports error in plugins panel",
        pluginsPanel:IsShown()
            and pluginsPanel.messageIsError
            and pluginsPanel.messageText:find("Unknown plugin", 1, true) ~= nil,
        tostring(pluginsPanel.messageText)
    )
    press("Esc")
    ns.UI:SetTab("buy")
    ns.UI:Hide()

    do
        local commandCalls = {}
        local tabEvents = {}
        local contextRef
        local apiHandle, apiErr = _G.ActionHouseAPI.RegisterPlugin({
            id = "test.api-page",
            name = "API Page",
            version = "2.0.0",
            apiVersion = _G.ActionHouseAPI.APIVersion,
            create = function(context)
                contextRef = context
                return {
                    ApplyTheme = function() end,
                    Layout = function() end,
                    Render = function() end,
                    Show = function() end,
                    Hide = function() end,
                    Key = function() end,
                }
            end,
        })
        check("v2 plugin registers handle with page", apiHandle ~= nil and apiErr == nil and apiHandle.apiVersion == 2)
        local commandOk, commandErr = apiHandle:AddCommand({
            name = "apiprobe",
            aliases = { "ap" },
            usage = "apiprobe <value>",
            desc = "API probe command",
            complete = function()
                return { "alpha", "beta" }
            end,
            run = function(rest)
                commandCalls[#commandCalls + 1] = rest
            end,
        })
        check("v2 plugin command registers", commandOk == true and commandErr == nil)
        check(
            "plugin command is offered in command completion",
            table.concat(ns.Commands:Complete("apip"), "|"):find("apiprobe", 1, true) ~= nil,
            table.concat(ns.Commands:Complete("apip"), "|")
        )
        check(
            "plugin command argument completion runs",
            table.concat(ns.Commands:Complete("apiprobe a"), "|"):find("apiprobe alpha", 1, true) ~= nil,
            table.concat(ns.Commands:Complete("apiprobe a"), "|")
        )
        local coreConflict = apiHandle:AddCommand({
            name = "help",
            run = function() end,
        })
        check("plugin command cannot override a core command", coreConflict == false)
        ns.Commands:Run("apiprobe one")
        check("plugin command runs through ActionHouse", #commandCalls == 1 and commandCalls[1] == "one")
        apiHandle:AddCommand({
            name = "apifail",
            run = function()
                error("probe failure")
            end,
        })
        ns.Commands:Run("apifail")
        check(
            "plugin command errors are attributed to the plugin",
            tostring(ns.UI.messageText):find("Plugin API Page command failed", 1, true) ~= nil
                and tostring(ns.UI.messageText):find("probe failure", 1, true) ~= nil,
            tostring(ns.UI.messageText)
        )
        apiHandle:On("tab_changed", function(payload)
            tabEvents[#tabEvents + 1] = payload.tab
        end)
        ns.UI:ShowDemo("buy")
        flushTimers()
        ns.UI.state:SetCursor(1)
        ns.UI:OpenPlugins("test.api-page")
        flushTimers()
        local context = contextRef
        check(
            "plugin page receives read-only context snapshots",
            context ~= nil
                and context.apiVersion == 2
                and context.getTab() == "buy"
                and context.getMode() == "PLUGINS"
                and type(context.getAuctionHouseState()) == "table"
                and context.getAuctionHouseState().demo == true
                and context.formatMoney(12345) == "1g 23s"
                and context.isPluginEnabled("test.api-page") == true
                and context.isPluginEnabled("test.missing") == false,
            tostring(context and context.getTab()) .. "/" .. tostring(context and context.getMode())
        )
        local selected = context.getSelection()
        local liveSelected = ns.UI.state:GetSelected()
        check(
            "plugin selection snapshot copies the selected row",
            selected ~= nil and liveSelected ~= nil and selected.name == liveSelected.name and selected ~= liveSelected
        )
        if selected then
            selected.name = "Mutated copy"
            check("plugin selection mutation does not change ActionHouse row", liveSelected.name ~= "Mutated copy")
        end
        ns.UI.pluginsPanel:Hide()
        ns.UI:SetTab("sell")
        check(
            "plugin receives tab_changed events while enabled",
            #tabEvents == 1 and tabEvents[1] == "sell",
            tostring(#tabEvents) .. "/" .. tostring(tabEvents[1])
        )
        ns.UI:SetTab("buy")
        ns.Plugins:SetEnabled("test.api-page", false)
        ns.Commands:Run("apiprobe blocked")
        check(
            "disabled plugin command reports disabled state",
            #commandCalls == 1 and tostring(ns.UI.messageText):find("Plugin API Page is disabled", 1, true) ~= nil,
            tostring(ns.UI.messageText)
        )
        check(
            "disabled plugin is removed from command completion",
            table.concat(ns.Commands:Complete("apip"), "|"):find("apiprobe", 1, true) == nil
        )
        ns.Plugins:SetEnabled("test.api-page", true)
        ns.UI:SetTab("sell")
        ns.UI:SetTab("buy")
        check("re-enabled plugin receives events again", #tabEvents == 4 and tabEvents[3] == "sell")
        check("plugin receives tab events for buy changes", tabEvents[2] == "buy" and tabEvents[4] == "buy")
        apiHandle.Unregister()
        ns.UI:SetTab("sell")
        check("unregistered plugin receives no events", #tabEvents == 4)
        ns.UI:SetTab("buy")
        check("unregistered plugin removes its command", ns.Plugins:FindCommand("apiprobe") == nil)
    end
end
RunSettingsAndPluginsTests()

RunCategorySheetTests()

RunPromptKeyboardPropagationTests = function()
    local ui = ns.UI
    local prompt = ui.prompt
    local promptEdit = prompt.edit
    local sheet = ui.categorySheet
    local filtersPanel = ui.filtersPanel
    local filtersEdit = filtersPanel.editorBox

    ui:ShowDemo("buy")
    flushTimers()
    local savedDemo = ui.state.demo
    local savedLive = ui.state.live
    local savedTab = ui.state.tab
    local savedAuctionCategory = ns.Auction.category
    local savedQueryText = ns.Auction.queryText
    local savedQueryRaw = ns.Auction.queryRaw
    ui.state.demo = false
    ui.state.live = true
    ui.state.tab = "buy"
    ns.Auction.category = nil
    ns.Auction.queryText = ""
    ns.Auction.queryRaw = ""

    local function checkConsumed(edit, label)
        local calls = edit.__propagateKeyboardInputCalls or {}
        check(
            label,
            #calls > 0 and calls[#calls] == false and edit.__propagateKeyboardInput == false,
            tostring(#calls) .. "/" .. tostring(calls[#calls]) .. "/" .. tostring(edit.__propagateKeyboardInput)
        )
    end

    local function keyForChar(char)
        if char == "/" then
            return "SLASH"
        elseif char == "@" then
            return "2"
        end
        return char:upper()
    end

    local function typeText(edit, text)
        local allConsumed = true
        for index = 1, #text do
            local char = text:sub(index, index)
            local key = keyForChar(char)
            edit.__propagateKeyboardInputCalls = {}
            InputSim.fire(edit, "OnKeyDown", key)
            local calls = edit.__propagateKeyboardInputCalls or {}
            if #calls == 0 or calls[#calls] ~= false or edit.__propagateKeyboardInput ~= false then
                allConsumed = false
            end
            InputSim.fire(edit, "OnChar", char)
            edit:SetText(edit:GetText() .. char)
            InputSim.fire(edit, "OnTextChanged", true)
        end
        return allConsumed
    end

    ui:OpenSearch()
    flushTimers()
    check("prompt propagation: search prompt open and focused", prompt:IsShown() and promptEdit:HasFocus())

    for _, key in ipairs({ "SLASH", "/" }) do
        promptEdit.__propagateKeyboardInputCalls = {}
        InputSim.fire(promptEdit, "OnKeyDown", key)
        checkConsumed(promptEdit, "prompt propagation: " .. key .. " key is consumed")
        check(
            "prompt propagation: " .. key .. " keeps prompt shown and focused",
            ui:IsPromptOpen() and promptEdit:HasFocus() and keyboardFocus == promptEdit,
            tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == promptEdit)
        )
    end

    local pathText = "@container/ammopouch"
    local pathConsumed = typeText(promptEdit, pathText)
    check("prompt propagation: every typed path key is consumed", pathConsumed)
    check(
        "prompt propagation: full category path goes into prompt",
        ui:IsPromptOpen()
            and promptEdit:GetText() == pathText
            and promptEdit:HasFocus()
            and keyboardFocus == promptEdit,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(promptEdit:GetText())
            .. "/"
            .. tostring(keyboardFocus == promptEdit)
    )
    check(
        "prompt propagation: category hint keeps path parsing and stays open",
        sheet.searchFrame:IsShown()
            and sheet.searchHintText == pathText
            and sheet.searchPool[2]:GetText() == pathText,
        tostring(sheet.searchFrame:IsShown()) .. "/" .. tostring(sheet.searchPool[2]:GetText())
    )

    keyboardFocus = nil
    sheet:UpdateSearchHint(promptEdit:GetText())
    flushTimers()
    check(
        "prompt propagation: category hint update re-asserts prompt focus",
        ui:IsPromptOpen() and promptEdit:HasFocus() and keyboardFocus == promptEdit,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == promptEdit)
    )
    keyboardFocus = nil
    InputSim.fire(promptEdit, "OnTextChanged", true)
    flushTimers()
    check(
        "prompt propagation: typing re-asserts prompt focus",
        ui:IsPromptOpen() and promptEdit:HasFocus() and keyboardFocus == promptEdit,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == promptEdit)
    )

    local submittedText = nil
    prompt.onSubmit = function(text)
        submittedText = text
    end
    promptEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(promptEdit, "OnEnterPressed")
    local enterCalls = promptEdit.__propagateKeyboardInputCalls or {}
    flushTimers()
    check(
        "prompt propagation: Enter consumes, submits path, and restores catcher focus",
        enterCalls[1] == false
            and submittedText == pathText
            and not ui:IsPromptOpen()
            and promptEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(enterCalls[1])
            .. "/"
            .. tostring(submittedText)
            .. "/"
            .. tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(promptEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )

    ui:OpenSearch()
    flushTimers()
    promptEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(promptEdit, "OnEscapePressed")
    local escapeCalls = promptEdit.__propagateKeyboardInputCalls or {}
    flushTimers()
    check(
        "prompt propagation: Escape consumes, closes, and restores catcher focus",
        escapeCalls[1] == false
            and not ui:IsPromptOpen()
            and promptEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(escapeCalls[1])
            .. "/"
            .. tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(promptEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )

    filtersPanel:Show()
    filtersPanel.cursor = 1
    filtersPanel:Render()
    ns.Keymap:OnKey("Enter", "ENTER")
    flushTimers()
    check("filters propagation: editor open", filtersPanel:IsEditingText(), tostring(filtersPanel:IsEditingText()))
    for _, key in ipairs({ "SLASH", "/" }) do
        filtersEdit.__propagateKeyboardInputCalls = {}
        InputSim.fire(filtersEdit, "OnKeyDown", key)
        checkConsumed(filtersEdit, "filters propagation: " .. key .. " key is consumed")
    end
    filtersEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(filtersEdit, "OnEscapePressed")
    flushTimers()
    check(
        "filters propagation: Escape consumes, cancels, and restores catcher focus",
        filtersEdit.__propagateKeyboardInputCalls[1] == false
            and not filtersPanel:IsEditingText()
            and filtersEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(filtersEdit.__propagateKeyboardInputCalls[1])
            .. "/"
            .. tostring(filtersPanel:IsEditingText())
            .. "/"
            .. tostring(filtersEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    filtersPanel.cursor = 1
    filtersPanel:Render()
    ns.Keymap:OnKey("Enter", "ENTER")
    flushTimers()
    filtersEdit:SetText("12")
    filtersEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(filtersEdit, "OnEnterPressed")
    flushTimers()
    check(
        "filters propagation: Enter consumes, commits, and restores catcher focus",
        filtersEdit.__propagateKeyboardInputCalls[1] == false
            and not filtersPanel:IsEditingText()
            and filtersPanel.draft.minLevel == 12
            and filtersEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(filtersEdit.__propagateKeyboardInputCalls[1])
            .. "/"
            .. tostring(filtersPanel:IsEditingText())
            .. "/"
            .. tostring(filtersPanel.draft.minLevel)
            .. "/"
            .. tostring(filtersEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    filtersPanel:Hide()
    flushTimers()

    ui:OpenSettings("actionhouse")
    flushTimers()
    local settingsPanel = ui.settingsPanel
    local corePage = settingsPanel.settingsPages.actionhouse
    local settingsEdit = corePage.editorBox
    local editIndex
    for index, item in ipairs(corePage.items) do
        if type(item.definition) == "table" and item.definition.id == "scrolloff" then
            editIndex = index
            break
        end
    end
    corePage.cursor = editIndex
    corePage:Render()
    InputSim.pressKey("Enter")
    flushTimers()
    check("settings propagation: editor open", corePage:IsEditingText(), tostring(corePage:IsEditingText()))
    for _, key in ipairs({ "SLASH", "/" }) do
        settingsEdit.__propagateKeyboardInputCalls = {}
        InputSim.fire(settingsEdit, "OnKeyDown", key)
        checkConsumed(settingsEdit, "settings propagation: " .. key .. " key is consumed")
    end
    settingsEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(settingsEdit, "OnEscapePressed")
    flushTimers()
    check(
        "settings propagation: Escape consumes, cancels, and restores catcher focus",
        settingsEdit.__propagateKeyboardInputCalls[1] == false
            and not corePage:IsEditingText()
            and settingsEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(settingsEdit.__propagateKeyboardInputCalls[1])
            .. "/"
            .. tostring(corePage:IsEditingText())
            .. "/"
            .. tostring(settingsEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    local scrolloffBefore = ns.db.scrolloff
    corePage.cursor = editIndex
    corePage:Render()
    InputSim.pressKey("Enter")
    flushTimers()
    settingsEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(settingsEdit, "OnEnterPressed")
    flushTimers()
    check(
        "settings propagation: Enter consumes, commits, and restores catcher focus",
        settingsEdit.__propagateKeyboardInputCalls[1] == false
            and not corePage:IsEditingText()
            and ns.db.scrolloff == scrolloffBefore
            and settingsEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(settingsEdit.__propagateKeyboardInputCalls[1])
            .. "/"
            .. tostring(corePage:IsEditingText())
            .. "/"
            .. tostring(ns.db.scrolloff)
            .. "/"
            .. tostring(settingsEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    settingsPanel:Hide()
    flushTimers()

    ui.state.demo = savedDemo
    ui.state.live = savedLive
    ui.state.tab = savedTab
    ns.Auction.category = savedAuctionCategory
    ns.Auction.queryText = savedQueryText
    ns.Auction.queryRaw = savedQueryRaw
    ui:Hide()
    flushTimers()
end
RunPromptKeyboardPropagationTests()

