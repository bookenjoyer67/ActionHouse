function RunDealFinderTests()
    local function contains(list, value)
        for _, item in ipairs(list or {}) do
            if item == value then
                return true
            end
        end
        return false
    end

    local function columnKeys(spec)
        local keys = {}
        for _, column in ipairs(spec or {}) do
            keys[column.key] = true
        end
        return keys
    end

    local function mainTabsCompact()
        local expectedWidth = ns.Fonts:Scale(56)
        local expectedHeight = ns.Fonts:Scale(18)
        for _, tab in ipairs(ns.UI:GetTabs()) do
            local button = ns.UI.tabButtons[tab]
            if
                not button
                or math.abs(button:GetWidth() - expectedWidth) > 0.01
                or math.abs(button:GetHeight() - expectedHeight) > 0.01
            then
                return false,
                    tostring(tab)
                        .. ":"
                        .. tostring(button and button:GetWidth())
                        .. "x"
                        .. tostring(button and button:GetHeight())
            end
        end
        return true
    end

    local savedBrowse = browseResults
    local savedGetItemInfo = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(itemID)
        if itemID == 2770 or itemID == 2771 then
            local name, link, quality, itemLevel, requiredLevel, itemType, itemSubType, maxStack, equipLoc, icon =
                savedGetItemInfo(itemID)
            return name, link, quality, itemLevel, requiredLevel, itemType, itemSubType, maxStack, equipLoc, icon,
                itemID == 2770 and 700 or 1500
        elseif itemID == 99001 then
            return "Glowing Armor", nil, 3, 35, 30, "Armor", "Mail", 1, "INVTYPE_CHEST", nil, 5000, 4, 3
        elseif itemID == 11137 then
            return "Vision Dust", nil, 1, 1, 1, "Trade Goods", "Reagent", 20, "", nil, 0, 7, 0
        elseif itemID == 11134 then
            return "Lesser Mystic Essence", nil, 1, 1, 1, "Trade Goods", "Reagent", 20, "", nil, 0, 7, 0
        end
        return savedGetItemInfo(itemID)
    end
    ns.Auction:ClearCache("itemMeta")
    local savedDB = _G.ActionHouseDealFinderDB
    local savedDisabled = ns.db.disabledPlugins and ns.db.disabledPlugins["actionhouse.deal-finder"]
    local savedRows = ns.UI.state.rows
    local savedCursor = ns.UI.state.cursor
    local savedTop = ns.UI.state.top
    local savedTab = ns.UI.state.tab
    _G.ActionHouseDealFinderDB = nil

    ns.UI:Hide()
    ns.Actions:OnUIHidden()
    ns.db.autoShow = false
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")

    local now = ns.History:Now()
    local itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    ns.History:ClearKey(ns.History:KeyFor(2770, itemKey))
    for index = 3, 0, -1 do
        ns.History:Record(2770, {
            min = 1000,
            market = 1000,
            qty = 30,
            t = now - index * 86400,
            src = "scan",
        }, { coalesce = 0, itemKey = itemKey, name = "Copper Ore" })
    end
    ns.Value:ClearCache()

    browseResults = {
        {
            itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 500,
            totalQuantity = 30,
            containsOwnerItem = false,
        },
        {
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 1200,
            totalQuantity = 10,
            containsOwnerItem = false,
        },
    }
    local rowsRevisionBefore = ns.Auction:RowsRevision()
    local originalGetItemMeta = ns.Auction.GetItemMeta
    local recordedMetaCalls = 0
    ns.Auction.GetItemMeta = function(self, itemID)
        recordedMetaCalls = recordedMetaCalls + 1
        return originalGetItemMeta(self, itemID)
    end
    ns.UI:SetSearch("copper")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("auction rows revision advances on new Buy results", ns.Auction:RowsRevision() > rowsRevisionBefore)
    local snapshotCopy = ns.UI:GetBuyRowsSnapshot()
    local metaCallsAfterBuy = recordedMetaCalls
    local repeatedBuySnapshot = ns.UI:GetBuyRowsSnapshot()
    check(
        "plugin Buy snapshot cache reuses metadata for unchanged revisions",
        recordedMetaCalls == metaCallsAfterBuy
            and #repeatedBuySnapshot == #snapshotCopy
            and repeatedBuySnapshot[1].name == "Copper Ore"
    )
    snapshotCopy[1].name = "Mutated Snapshot"
    snapshotCopy[1].itemKey.itemID = 999
    check(
        "plugin Buy snapshot is isolated from live rows",
        ns.Auction:GetRows()[1].name == "Copper Ore" and ns.Auction:GetRows()[1].itemKey.itemID == 2770
    )
    local universeSnapshot = ns.UI:GetDealUniverseSnapshot()
    local metaCallsAfterUniverse = recordedMetaCalls
    local universeSample
    for _, entry in ipairs(universeSnapshot) do
        if entry.itemID == 2770 then
            universeSample = entry
            break
        end
    end
    universeSample.quote.price = 1
    universeSample.itemKey.itemID = 1
    if universeSample.history and universeSample.history.recent then
        universeSample.history.recent.median = 1
    end
    local freshUniverse = ns.UI:GetDealUniverseSnapshot()
    check(
        "plugin deal universe snapshot cache reuses metadata for unchanged revisions",
        recordedMetaCalls == metaCallsAfterUniverse
    )
    local universeView = ns.UI:GetDealUniverseView()
    local repeatedUniverseView = ns.UI:GetDealUniverseView()
    local copiedUniverse = ns.UI:GetDealUniverseSnapshot()
    check(
        "plugin deal universe read-only view reuses one canonical table",
        universeView == repeatedUniverseView and copiedUniverse ~= universeView
    )
    local freshSample
    for _, entry in ipairs(freshUniverse) do
        if entry.itemID == 2770 then
            freshSample = entry
            break
        end
    end
    check(
        "plugin deal universe snapshot is isolated",
        freshSample
            and freshSample.quote.price == 500
            and freshSample.itemKey.itemID == 2770
            and (not freshSample.history or not freshSample.history.recent or freshSample.history.recent.median == 1000)
    )
    local currentGetItemInfo = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(itemID, ...)
        if itemID == 2771 then
            local name, link, quality, itemLevel, requiredLevel, itemType, itemSubType, maxStack, equipLoc, icon =
                currentGetItemInfo(itemID, ...)
            return "Renamed Test Item", link, quality, itemLevel, requiredLevel, itemType, itemSubType, maxStack,
                equipLoc, icon, 2500
        end
        return currentGetItemInfo(itemID, ...)
    end
    local metaRevisionBefore = ns.Auction:ItemMetaRevision()
    ns.Auction:OnEvent("GET_ITEM_INFO_RECEIVED", 2771)
    local updatedUniverse = ns.UI:GetDealUniverseSnapshot()
    local updatedSample
    for _, entry in ipairs(updatedUniverse) do
        if entry.itemID == 2771 then
            updatedSample = entry
            break
        end
    end
    check(
        "plugin deal universe refresh picks up item metadata arrival",
        ns.Auction:ItemMetaRevision() > metaRevisionBefore
            and updatedSample ~= nil
            and updatedSample.name == "Renamed Test Item"
            and updatedSample.vendorPrice == 2500
    )
    C_Item.GetItemInfo = currentGetItemInfo
    ns.Auction:OnEvent("GET_ITEM_INFO_RECEIVED", 2771)
    flushTimers()
    ns.Auction.GetItemMeta = originalGetItemMeta

    local pluginNamespace = {}
    local dealsChunk = assert(loadfile("ActionHouse_DealFinder/Deals.lua"))
    dealsChunk("ActionHouse_DealFinder", pluginNamespace)
    local disenchantChunk = assert(loadfile("ActionHouse_DealFinder/Disenchant.lua"))
    disenchantChunk("ActionHouse_DealFinder", pluginNamespace)
    local mainChunk = assert(loadfile("ActionHouse_DealFinder/ActionHouse_DealFinder.lua"))
    mainChunk("ActionHouse_DealFinder", pluginNamespace)
    check(
        "deal finder plugin registers Flip/Vendor/Disenchant tabs to the right of core tabs",
        ns.Plugins:Get("actionhouse.deal-finder") ~= nil
            and table.concat(ns.UI:GetTabs(), ",") == "buy,sell,owned,bids,flip,vendor,disenchant",
        table.concat(ns.UI:GetTabs(), ",")
    )
    local compactOk, compactDetail = mainTabsCompact()
    check(
        "deal finder tabs keep compact main-tab dimensions",
        compactOk,
        compactDetail
    )
    check(
        "deal finder commands appear in completion and open tabs",
        contains(ns.Commands:Complete("fl"), "flip")
            and contains(ns.Commands:Complete("ven"), "vendor")
            and contains(ns.Commands:Complete("dis"), "disenchant")
            and contains(ns.Commands:Complete("tab "), "tab flip")
            and contains(ns.Commands:Complete("tab "), "tab vendor")
            and contains(ns.Commands:Complete("tab "), "tab disenchant")
    )

    ns.Commands:Run("flip")
    flushTimers()
    check(
        "flip command opens Flip tab with conservative recent candidate",
        ns.UI.state.tab == "flip"
            and #ns.UI.state.rows == 1
            and ns.UI.state.rows[1].name == "Copper Ore"
            and ns.UI.state.rows[1].buy == 500
            and ns.UI.state.rows[1].typical == 1000
            and ns.UI.state.rows[1].net == 449
            and ns.UI.state.rows[1].profit == 8980
            and ns.UI.state.rows[1].qty == 30
            and ns.UI.state.rows[1].estimateQty == 20
            and ns.UI.state.rows[1].pct == -50
            and ns.UI.state.rows[1].source == "Buy",
        tostring(#ns.UI.state.rows)
    )
    local flipColumns = columnKeys(ns.UI.list.columns)
    check(
        "flip tab uses source and conservative deal columns",
        flipColumns.index
            and flipColumns.name
            and flipColumns.buy
            and flipColumns.typical
            and flipColumns.pct
            and flipColumns.net
            and flipColumns.profit
            and flipColumns.source
    )
    check(
        "flip row detail explains undercut and post-cut profit",
        tostring(ns.UI.detail:GetText()):find("after 1c undercut + 5% cut", 1, true) ~= nil,
        tostring(ns.UI.detail:GetText())
    )
    check(
        "deal finder settings tab is registered",
        ns.UI.settingsPanel:FindTab("plugin-settings:actionhouse.deal-finder") ~= nil
    )

    ns.Commands:Run("set flipdiscount=60")
    check(
        "flipdiscount setting raises threshold and empties Flip tab once",
        _G.ActionHouseDealFinderDB.flipdiscount == 60
            and #ns.UI.state.rows == 0
            and tostring(ns.UI.detail:GetText()):find("No Flip candidates", 1, true) ~= nil
            and tostring(ns.UI.messageText):find("No Flip candidates", 1, true) == nil,
        tostring(#ns.UI.state.rows) .. " / " .. tostring(ns.UI.detail:GetText()) .. " / " .. tostring(ns.UI.messageText)
    )
    ns.Commands:Run("set flipdiscount=30")
    check("flipdiscount setting restores Flip candidates", #ns.UI.state.rows == 1)
    ns.Commands:Run("set flipqty=5")
    check(
        "flipqty setting caps Flip estimated quantity",
        _G.ActionHouseDealFinderDB.flipqty == 5
            and ns.UI.state.rows[1].estimateQty == 5
            and ns.UI.state.rows[1].profit == 2245
    )
    ns.Commands:Run("set flipqty=20")
    ns.Commands:Run("set flipmaxage=1")
    check("flipmaxage setting stores the freshness limit", _G.ActionHouseDealFinderDB.flipmaxage == 1)
    ns.Commands:Run("set flipmaxage=7")

    ns.Commands:Run("vendor")
    check(
        "vendor command opens Vendor tab with vendor candidates sorted by profit",
        ns.UI.state.tab == "vendor"
            and #ns.UI.state.rows == 2
            and ns.UI.state.rows[1].name == "Copper Ore"
            and ns.UI.state.rows[1].vendor == 700
            and ns.UI.state.rows[1].profit == 6000
            and ns.UI.state.rows[1].source == "Buy"
            and ns.UI.state.rows[2].name == "Test Item"
            and ns.UI.state.rows[2].buy == 1200
            and ns.UI.state.rows[2].vendor == 1500
            and ns.UI.state.rows[2].profit == 3000,
        tostring(#ns.UI.state.rows)
    )
    local vendorColumns = columnKeys(ns.UI.list.columns)
    check(
        "vendor tab uses vendor profit and source columns",
        vendorColumns.index
            and vendorColumns.name
            and vendorColumns.buy
            and vendorColumns.vendor
            and vendorColumns.profit
            and vendorColumns.source
    )
    check(
        "vendor row detail explains vendor profit",
        tostring(ns.UI.detail:GetText()):find("est vendor profit", 1, true) ~= nil,
        tostring(ns.UI.detail:GetText())
    )

    local filtersPanel = ns.UI.filtersPanel
    shiftDown = true
    InputSim.pressKey("F")
    shiftDown = false
    flushTimers()
    check(
        "F opens the full Vendor Filters panel and stages changes",
        filtersPanel:IsShown()
            and ns.UI.state.mode == "FILTERS"
            and filtersPanel.title:GetText() == "Vendor Filters"
            and not ns.UI.prompt:IsShown()
    )
    local function filterIndex(predicate)
        for index, item in ipairs(filtersPanel.items or {}) do
            if predicate(item) then
                return index
            end
        end
        return nil
    end
    local materialsIndex = filterIndex(function(item)
        return item.kind == "multi" and item.group == "categories" and item.key == "materials"
    end)
    filtersPanel.cursor = materialsIndex
    filtersPanel:Render()
    InputSim.pressKey("Enter")
    filtersPanel:Render()
    check(
        "filter panel toggle is staged until Apply",
        pluginNamespace.Deals:GetFilter("vendor").categories.materials == true
            and filtersPanel:IsShown()
            and ns.UI.state.mode == "FILTERS"
    )
    shiftDown = true
    InputSim.pressKey("A")
    shiftDown = false
    flushTimers()
    check(
        "A applies staged category filter and refreshes Vendor tab",
        not filtersPanel:IsShown()
            and pluginNamespace.Deals:GetFilter("vendor").categories.materials == false
            and #ns.UI.state.rows == 0
    )

    shiftDown = true
    InputSim.pressKey("F")
    shiftDown = false
    flushTimers()
    materialsIndex = filterIndex(function(item)
        return item.kind == "multi" and item.group == "categories" and item.key == "materials"
    end)
    filtersPanel.cursor = materialsIndex
    filtersPanel:Render()
    InputSim.pressKey("Enter")
    filtersPanel:Render()
    local profitIndex = filterIndex(function(item)
        return item.field == "minProfit"
    end)
    filtersPanel.cursor = profitIndex
    filtersPanel:Render()
    InputSim.pressKey("Enter")
    flushTimers()
    check("numeric filter opens the panel editor", filtersPanel:IsEditingText())
    filtersPanel.editorBox:SetText("50s")
    InputSim.pressKey("Enter")
    flushTimers()
    shiftDown = true
    InputSim.pressKey("A")
    shiftDown = false
    flushTimers()
    local appliedVendorFilter = pluginNamespace.Deals:GetFilter("vendor")
    check(
        "panel money filter applies through the shared editor",
        appliedVendorFilter.categories.materials == true
            and appliedVendorFilter.minProfit == 5000
            and #ns.UI.state.rows == 1
            and ns.UI.state.rows[1].name == "Copper Ore",
        tostring(appliedVendorFilter.minProfit) .. " / " .. tostring(#ns.UI.state.rows)
    )

    shiftDown = true
    InputSim.pressKey("F")
    shiftDown = false
    flushTimers()
    materialsIndex = filterIndex(function(item)
        return item.kind == "multi" and item.group == "categories" and item.key == "materials"
    end)
    filtersPanel.cursor = materialsIndex
    filtersPanel:Render()
    InputSim.pressKey("Enter")
    InputSim.pressKey("Esc")
    flushTimers()
    check(
        "Esc discards staged panel changes without applying",
        not filtersPanel:IsShown()
            and pluginNamespace.Deals:GetFilter("vendor").categories.materials == true
            and pluginNamespace.Deals:GetFilter("vendor").minProfit == 5000
            and #ns.UI.state.rows == 1
    )

    shiftDown = true
    InputSim.pressKey("F")
    shiftDown = false
    flushTimers()
    shiftDown = true
    InputSim.pressKey("C")
    shiftDown = false
    flushTimers()
    local clearedVendorFilter = pluginNamespace.Deals:GetFilter("vendor")
    check(
        "C clears the panel filter and restores rows",
        not filtersPanel:IsShown()
            and clearedVendorFilter.minProfit == 0
            and clearedVendorFilter.categories.materials == true
            and #ns.UI.state.rows == 2
    )

    ns.Commands:Run("filter cat=armor")
    check(
        "filter command uses the active plugin tab structured filter",
        #ns.UI.state.rows == 0 and pluginNamespace.Deals:GetFilter("vendor").categories.armor == true
    )
    ns.Commands:Run("filter cat=materials")
    check("filter command replaces previous expression filter", #ns.UI.state.rows == 2)
    ns.Commands:Run("filter")
    check(
        "empty filter command clears the active tab filter",
        #ns.UI.state.rows == 2 and pluginNamespace.Deals:DescribeFilter(pluginNamespace.Deals:GetFilter("vendor")) == "all candidates"
    )

    ns.UI.state.cursor = 1
    InputSim.pressKey("j")
    check("plugin main tab j moves down", ns.UI.state.cursor == 2, tostring(ns.UI.state.cursor))
    InputSim.pressKey("k")
    check("plugin main tab k moves up", ns.UI.state.cursor == 1)
    InputSim.pressKey("s")
    check("plugin main tab s moves down through the panel alias", ns.UI.state.cursor == 2)
    InputSim.pressKey("w")
    check("plugin main tab w moves up through the panel alias", ns.UI.state.cursor == 1)
    InputSim.pressKey("Down")
    check("plugin main tab Down moves down", ns.UI.state.cursor == 2)
    InputSim.pressKey("Up")
    check("plugin main tab Up moves up", ns.UI.state.cursor == 1)
    shiftDown = true
    InputSim.pressKey("G")
    shiftDown = false
    check("plugin main tab G jumps to the last row", ns.UI.state.cursor == 2)
    InputSim.pressKey("g")
    InputSim.pressKey("g")
    check("plugin main tab gg jumps to the first row", ns.UI.state.cursor == 1)
    local firstVendorFrame
    for _, frame in ipairs(ns.UI.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex == 2 then
            firstVendorFrame = frame
            break
        end
    end
    InputSim.simulateClick(firstVendorFrame, 1)
    check("left click selects a plugin main-tab row", ns.UI.state.cursor == 2)

    ns.UI:SetTab("bids")
    flushTimers()
    InputSim.pressKey("l")
    check("main tab cycle moves from core Bids into plugin tabs", ns.UI.state.tab == "flip")
    InputSim.pressKey("l")
    check("main tab cycle moves from Flip to Vendor", ns.UI.state.tab == "vendor")
    InputSim.pressKey("l")
    check("main tab cycle moves from Vendor to Disenchant", ns.UI.state.tab == "disenchant")
    InputSim.pressKey("l")
    check("main tab cycle wraps from last plugin tab to Buy", ns.UI.state.tab == "buy")
    ns.UI:SetTab("vendor")
    flushTimers()
    InputSim.pressKey("h")
    check("main tab cycle moves from Vendor back to Flip", ns.UI.state.tab == "flip")

    calls.browse = nil
    ns.Auction:ResetBrowseRequests()
    InputSim.pressKey("Enter")
    flushTimers()
    check(
        "Enter on Flip row hands off to Buy search",
        ns.UI.state.tab == "buy"
            and calls.browse ~= nil
            and calls.browse.searchString == "Copper Ore",
        tostring(calls.browse and calls.browse.searchString)
    )
    ns.Auction:ClearPending()
    ns.Auction:ResetBrowseRequests()
    ns.UI:SetTab("buy")
    ns.UI:SetSearch("copper")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

    ns.Commands:Run("vendor")
    flushTimers()
    calls.browse = nil
    local vendorRowFrame
    for _, frame in ipairs(ns.UI.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex == 1 then
            vendorRowFrame = frame
            break
        end
    end
    check("vendor row frame is visible for right click", vendorRowFrame ~= nil)
    InputSim.simulateClick(vendorRowFrame, "RightButton")
    flushTimers()
    check(
        "right click on Vendor row hands off to Buy search",
        ns.UI.state.tab == "buy" and calls.browse ~= nil and calls.browse.searchString == "Copper Ore",
        tostring(calls.browse and calls.browse.searchString)
    )
    ns.Auction:ClearPending()
    ns.Auction:ResetBrowseRequests()
    ns.UI:SetTab("buy")
    ns.UI:SetSearch("copper")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

    ns.Commands:Run("vendor")
    flushTimers()
    InputSim.pressKey("r")
    check("r refreshes the plugin tab in place", ns.UI.state.tab == "vendor" and #ns.UI.state.rows == 2)

    browseResults = {
        {
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 1000,
            totalQuantity = 10,
            containsOwnerItem = false,
        },
    }
    ns.UI:SetTab("buy")
    ns.Auction:Search("copper", true)
    ns.UI:SetTab("vendor")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check(
        "Vendor tab refreshes when Buy results change",
        #ns.UI.state.rows == 1
            and ns.UI.state.rows[1].name == "Test Item"
            and ns.UI.state.rows[1].profit == 5000,
        tostring(#ns.UI.state.rows)
    )
    ns.UI:SetTab("buy")
    browseResults = {}
    ns.Auction:SetBrowseResults({}, false)
    ns.Auction:Changed(true)
    ns.History:ClearKey(ns.History:KeyFor(2770, itemKey))
    local historySamples = {
        { days = 6, price = 1000 },
        { days = 4, price = 1000 },
        { days = 2, price = 1000 },
        { days = 1, price = 1000 },
        { days = 0, price = 600 },
    }
    for _, sample in ipairs(historySamples) do
        ns.History:Record(2770, {
            min = sample.price,
            market = sample.price,
            qty = sample.days == 0 and 25 or 100,
            t = now - sample.days * 86400,
            src = "scan",
        }, { coalesce = 0, itemKey = itemKey, name = "Copper Ore" })
    end
    ns.Value:ClearCache()
    ns.Commands:Run("set flipfalling=on")
    ns.Commands:Run("flip")
    check(
        "Flip discovers history candidate without live Buy results",
        ns.UI.state.tab == "flip"
            and #ns.UI.state.rows == 1
            and ns.UI.state.rows[1].name == "Copper Ore"
            and ns.UI.state.rows[1].buy == 600
            and ns.UI.state.rows[1].typical == 1000
            and ns.UI.state.rows[1].net == 349
            and ns.UI.state.rows[1].qty == 25
            and ns.UI.state.rows[1].estimateQty == 20
            and ns.UI.state.rows[1].profit == 6980
            and ns.UI.state.rows[1].source == "History now",
        tostring(#ns.UI.state.rows)
            .. " / "
            .. tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].source)
            .. " / "
            .. tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].profit)
    )
    ns.Commands:Run("vendor")
    local broadVendorRow
    for _, row in ipairs(ns.UI.state.rows) do
        if row.name == "Copper Ore" then
            broadVendorRow = row
            break
        end
    end
    check(
        "Vendor discovers history candidate without live Buy results",
        ns.UI.state.tab == "vendor"
            and #ns.UI.state.rows >= 1
            and broadVendorRow ~= nil
            and broadVendorRow.buy == 600
            and broadVendorRow.vendor == 700
            and broadVendorRow.qty == 1
            and broadVendorRow.profit == 100
            and broadVendorRow.source == "History now",
        tostring(#ns.UI.state.rows)
            .. " / "
            .. tostring(broadVendorRow and broadVendorRow.source)
    )
    ns.Commands:Run("set flipfalling=off")

    browseResults = {
        {
            itemKey = { itemID = 99001, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 300,
            totalQuantity = 5,
            containsOwnerItem = false,
        },
    }
    ns.UI:SetTab("buy")
    ns.Auction:SetBrowseResults(browseResults, false)
    ns.Auction:Changed(true)
    ns.History:ClearKey(ns.History:KeyFor(11137, nil))
    ns.History:ClearKey(ns.History:KeyFor(11134, nil))
    ns.History:Record(11137, {
        min = 100,
        market = 100,
        qty = 100,
        t = now,
        src = "scan",
    }, { coalesce = 0, name = "Vision Dust" })
    ns.History:Record(11134, {
        min = 200,
        market = 200,
        qty = 100,
        t = now,
        src = "scan",
    }, { coalesce = 0, name = "Lesser Mystic Essence" })
    ns.Commands:Run("disenchant")
    check(
        "Disenchant tab finds eligible armor using material history prices",
        ns.UI.state.tab == "disenchant"
            and #ns.UI.state.rows == 1
            and ns.UI.state.rows[1].name == "Glowing Armor"
            and ns.UI.state.rows[1].buy == 300
            and ns.UI.state.rows[1].typical == 380
            and ns.UI.state.rows[1].net == 80
            and ns.UI.state.rows[1].profit == 400
            and ns.UI.state.rows[1].source == "Buy"
            and ns.UI.state.rows[1].category == "armor",
        string.format(
            "%d / %s / buy=%s typical=%s net=%s profit=%s source=%s cat=%s",
            #ns.UI.state.rows,
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].name),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].buy),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].typical),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].net),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].profit),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].source),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].category)
        )
    )
    local disenchantColumns = columnKeys(ns.UI.list.columns)
    check(
        "Disenchant tab uses value, level, profit, and source columns",
        disenchantColumns.level
            and disenchantColumns.buy
            and disenchantColumns.typical
            and disenchantColumns.profit
            and disenchantColumns.source
    )
    check(
        "Disenchant detail includes material breakdown",
        tostring(ns.UI.detail:GetText()):find("Vision Dust", 1, true) ~= nil
            and tostring(ns.UI.detail:GetText()):find("Glowing Armor", 1, true) ~= nil,
        tostring(ns.UI.detail:GetText())
    )
    ns.Commands:Run("filter cat=armor")
    check("Disenchant category filter keeps armor candidates", #ns.UI.state.rows == 1)
    ns.Commands:Run("filter cat=weapons")
    check("Disenchant category filter hides armor candidates", #ns.UI.state.rows == 0)
    ns.Commands:Run("filter")

    ns.Commands:Run("journal")
    check(
        "unknown journal command stays removed after revert",
        ns.UI.messageText:find("Unknown command", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )

    local originalGetDealUniverseSnapshot = ns.UI.GetDealUniverseSnapshot
    local originalGetDealUniverseView = ns.UI.GetDealUniverseView
    local universeSnapshotCalls = 0
    local universeViewCalls = 0
    ns.UI.GetDealUniverseSnapshot = function(self)
        universeSnapshotCalls = universeSnapshotCalls + 1
        return originalGetDealUniverseSnapshot(self)
    end
    ns.UI.GetDealUniverseView = function(self)
        universeViewCalls = universeViewCalls + 1
        return originalGetDealUniverseView(self)
    end
    ns.Commands:Run("flip")
    ns.UI:SetTab("vendor")
    ns.UI:SetTab("disenchant")
    ns.UI:SetTab("flip")
    local cachedCycleStart = universeViewCalls
    local cachedSnapshotStart = universeSnapshotCalls
    ns.UI:SetTab("vendor")
    ns.UI:SetTab("disenchant")
    ns.UI:SetTab("flip")
    check(
        "revisiting cached Deal Finder tabs reuses the read-only universe view",
        universeViewCalls == cachedCycleStart and universeSnapshotCalls == cachedSnapshotStart
    )

    ns.Commands:Run("plugins disable actionhouse.deal-finder")
    local disabledCompactOk, disabledCompactDetail = mainTabsCompact()
    check(
        "disabling Deal Finder removes its main tabs and falls back to Buy",
        not contains(ns.UI:GetTabs(), "flip")
            and not contains(ns.UI:GetTabs(), "vendor")
            and not contains(ns.UI:GetTabs(), "disenchant")
            and ns.UI.state.tab == "buy"
            and ns.UI.settingsPanel:FindTab("plugin-settings:actionhouse.deal-finder") == nil
            and disabledCompactOk,
        disabledCompactDetail
    )
    check(
        "disabled Deal Finder removes command completion",
        not contains(ns.Commands:Complete("fl"), "flip")
            and not contains(ns.Commands:Complete("ven"), "vendor")
            and not contains(ns.Commands:Complete("dis"), "disenchant")
    )
    local openOk, openMessage = _G.ActionHouseAPI.OpenMainTab("flip")
    check(
        "disabled Deal Finder cannot open a main tab through the API",
        openOk == false and tostring(openMessage):find("disabled", 1, true) ~= nil,
        tostring(openMessage)
    )
    ns.Commands:Run("flip")
    check(
        "disabled Deal Finder command reports disabled state",
        tostring(ns.UI.messageText):find("Plugin Deal Finder is disabled.", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    ns.Commands:Run("plugins enable actionhouse.deal-finder")
    local restoredCompactOk, restoredCompactDetail = mainTabsCompact()
    check(
        "re-enabling Deal Finder restores compact main tabs",
        contains(ns.UI:GetTabs(), "flip")
            and contains(ns.UI:GetTabs(), "vendor")
            and contains(ns.UI:GetTabs(), "disenchant")
            and restoredCompactOk,
        restoredCompactDetail
    )
    local beforeReenableRefresh = universeViewCalls
    local beforeReenableSnapshots = universeSnapshotCalls
    ns.Commands:Run("flip")
    check(
        "re-enabling Deal Finder rebuilds rows through read-only universe view",
        universeViewCalls == beforeReenableRefresh + 1
            and universeSnapshotCalls == beforeReenableSnapshots
            and ns.UI.state.tab == "flip",
        string.format(
            "views=%d->%d snapshots=%d->%d tab=%s rows=%d",
            beforeReenableRefresh,
            universeViewCalls,
            beforeReenableSnapshots,
            universeSnapshotCalls,
            tostring(ns.UI.state.tab),
            #ns.UI.state.rows
        )
    )
    ns.UI:SetTab("buy")
    ns.UI.GetDealUniverseSnapshot = originalGetDealUniverseSnapshot
    ns.UI.GetDealUniverseView = originalGetDealUniverseView

    local tempHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.main-tab-validation",
        name = "Main Tab Validation",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
    })
    local reservedOk = tempHandle:AddMainTab({
        id = "buy",
        name = "Bad",
        columns = { { key = "name", label = "Item", width = 1, align = "LEFT" } },
        getRows = function()
            return {}
        end,
    })
    local duplicateOk = tempHandle:AddMainTab({
        id = "flip",
        name = "Bad Duplicate",
        columns = { { key = "name", label = "Item", width = 1, align = "LEFT" } },
        getRows = function()
            return {}
        end,
    })
    check(
        "plugin main tabs reject reserved and duplicate ids",
        reservedOk == false and duplicateOk == false
    )
    tempHandle.Unregister()

    local status = table.concat(_G.ActionHouseAPI.GetStatusLines(), "\n")
    check(
        "deal finder contributes probe status lines",
        status:find("flip threshold: 30%", 1, true) ~= nil
            and status:find("vendor rows:", 1, true) ~= nil,
        status
    )

    do
        local savedInfo = C_Item.GetItemInfo
        local savedRequestLoad = C_Item.RequestLoadItemDataByID
        local requested = {}
        C_Item.GetItemInfo = function(itemID, ...)
            if itemID == 2772 then
                return nil
            end
            return savedInfo(itemID, ...)
        end
        C_Item.RequestLoadItemDataByID = function(itemID)
            requested[itemID] = (requested[itemID] or 0) + 1
        end
        local historyKey = ns.History:KeyFor(2772, nil)
        ns.History:ClearKey(historyKey)
        local metaNow = ns.History:Now()
        for index = 4, 0, -1 do
            ns.History:Record(2772, {
                min = index == 0 and 500 or 1000,
                market = index == 0 and 500 or 1000,
                qty = 10,
                t = metaNow - index * 86400,
                src = "scan",
            }, { coalesce = 0 })
        end
        ns.Auction:RemoveCache("itemMeta", 2772)
        ns.Commands:Run("set flipfalling=on")
        ns.UI:SetTab("flip")
        local placeholderRow
        for _, row in ipairs(ns.UI.state.rows) do
            if row.itemID == 2772 then
                placeholderRow = row
                break
            end
        end
        check(
            "deal finder shows placeholder item until metadata arrives",
            placeholderRow ~= nil
                and placeholderRow.name == "Item 2772"
                and (requested[2772] or 0) >= 1,
            tostring(placeholderRow and placeholderRow.name) .. "/" .. tostring(requested[2772])
        )
        local beforeRetry = requested[2772] or 0
        flushTimers(0.5)
        check(
            "missing item data requests retry while pending",
            (requested[2772] or 0) > beforeRetry,
            tostring(beforeRetry) .. "->" .. tostring(requested[2772])
        )
        local beforeFailedEvent = requested[2772] or 0
        ns.Auction:OnEvent("ITEM_DATA_LOAD_RESULT", 2772, false)
        flushTimers(1.0)
        local failedRow
        for _, row in ipairs(ns.UI.state.rows) do
            if row.itemID == 2772 then
                failedRow = row
                break
            end
        end
        check(
            "failed item data load stops retries and leaves the placeholder unchanged",
            failedRow ~= nil
                and failedRow.name == "Item 2772"
                and (requested[2772] or 0) == beforeFailedEvent,
            tostring(failedRow and failedRow.name) .. "/" .. tostring(requested[2772])
        )
        C_Item.GetItemInfo = function(itemID, ...)
            if itemID == 2772 then
                return "Copper Claymore", nil, 2, 30, 20, "Weapon", "Sword", 1, "INVTYPE_WEAPON", nil, 1500, 2, 8
            end
            return savedInfo(itemID, ...)
        end
        ns.Auction:OnEvent("ITEM_DATA_LOAD_RESULT", 2772, true)
        local stillPlaceholder = true
        for _, row in ipairs(ns.UI.state.rows) do
            if row.itemID == 2772 and row.name ~= "Item 2772" then
                stillPlaceholder = false
                break
            end
        end
        flushTimers(0)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.itemID == 2772 and row.name ~= "Item 2772" then
                stillPlaceholder = false
                break
            end
        end
        check(
            "deal finder waits briefly before refreshing arrived metadata",
            stillPlaceholder
        )
        flushTimers(0.25)
        local refreshedRow
        for _, row in ipairs(ns.UI.state.rows) do
            if row.itemID == 2772 then
                refreshedRow = row
                break
            end
        end
        check(
            "deal finder refreshes item metadata on active plugin tab",
            refreshedRow ~= nil
                and refreshedRow.name == "Copper Claymore"
                and refreshedRow.quality == 2
                and refreshedRow.level == 30,
            tostring(refreshedRow and refreshedRow.name)
                .. "/"
                .. tostring(refreshedRow and refreshedRow.quality)
                .. "/"
                .. tostring(refreshedRow and refreshedRow.level)
        )
        C_Item.GetItemInfo = savedInfo
        C_Item.RequestLoadItemDataByID = savedRequestLoad
        ns.History:ClearKey(historyKey)
        ns.Commands:Run("set flipfalling=off")
        ns.UI:SetTab("buy")
    end

    _G.ActionHouseAPI.UnregisterPlugin("actionhouse.deal-finder")
    C_Item.GetItemInfo = savedGetItemInfo
    ns.Auction:ClearCache("itemMeta")
    _G.ActionHouseDealFinderDB = savedDB
    if savedDisabled ~= nil then
        ns.db.disabledPlugins = ns.db.disabledPlugins or {}
        ns.db.disabledPlugins["actionhouse.deal-finder"] = savedDisabled
    elseif ns.db.disabledPlugins then
        ns.db.disabledPlugins["actionhouse.deal-finder"] = nil
    end
    browseResults = savedBrowse
    ns.UI.state.rows = savedRows
    ns.UI.state.cursor = savedCursor
    ns.UI.state.top = savedTop
    ns.UI.state.tab = savedTab
    ns.Auction:ClearPending()
    ns.Auction:ResetBrowseRequests()
    ns.UI:Hide()
end
RunDealFinderTests()

-- Plugin visual bulk buying -------------------------------------------------
;(function()
    local function copyRow(row)
        local copy = {}
        for key, value in pairs(row) do
            copy[key] = value
        end
        return copy
    end

    local savedBrowse = browseResults
    local savedCommodity = commodityResults
    local savedItemResults = {}
    for index, row in ipairs(itemResults) do
        savedItemResults[index] = row
    end
    local savedRows = ns.UI.state.rows
    local savedCursor = ns.UI.state.cursor
    local savedTop = ns.UI.state.top
    local savedTab = ns.UI.state.tab
    local savedMode = ns.UI.state.mode
    local savedConfirm = ns.db.confirm
    ns.db.confirm = "always"

    ns.UI:Hide()
    ns.Actions:OnUIHidden()
    ns.db.autoShow = false
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")

    local probeRows = {}
    local probeHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.plugin-buy-queue",
        name = "Queue Probe",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
    })
    probeHandle:AddMainTab({
        id = "queueprobe",
        name = "Queue Probe",
        defaultSort = { field = "buy", asc = true },
        columns = {
            { key = "index", label = "#", width = 0.1, align = "RIGHT" },
            { key = "name", label = "ITEM", width = 0.45, align = "LEFT" },
            { key = "qty", label = "QTY", width = 0.15, align = "RIGHT" },
            { key = "buy", label = "BUY", width = 0.3, align = "RIGHT" },
        },
        getRows = function()
            return probeRows
        end,
    })

    local key1 = { itemID = 2771, itemLevel = 32, itemSuffix = 0, battlePetSpeciesID = 0 }
    local key2 = { itemID = 2772, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    local key0 = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    local function probeRow(name, itemID, itemKey, buy)
        return {
            view = "plugin",
            name = name,
            itemID = itemID,
            itemKey = itemKey,
            buy = buy,
            qty = 1,
            source = "Buy",
            sourceType = "buy",
        }
    end
    local function resetCalls()
        calls.browse = nil
        calls.search = nil
        calls.placeBid = nil
        calls.placeBids = {}
        calls.startPurchase = nil
        calls.confirmPurchase = nil
        calls.cancelPurchase = nil
    end
    local function selectAllProbeRows()
        ns.UI:SetTab("queueprobe")
        ns.UI.state:SetCursor(1)
        ns.UI.state:StartVisual()
        ns.UI.state:SetCursor(#ns.UI.state.rows)
        ns.UI:Refresh()
    end
    local function itemResult(auctionID, itemKey, buyoutAmount)
        return {
            auctionID = auctionID,
            itemKey = itemKey,
            itemLink = "item:" .. tostring(itemKey.itemID),
            quantity = 1,
            bidAmount = math.max(1, buyoutAmount - 1000),
            buyoutAmount = buyoutAmount,
            timeLeft = 2,
            owners = { "Seller" },
            containsOwnerItem = false,
        }
    end

    probeRows = {
        probeRow("Test Item", 2771, key1, 300000),
        probeRow("Copper Claymore", 2772, key2, 150000),
    }
    selectAllProbeRows()
    resetCalls()
    InputSim.pressKey("B")
    check(
        "plugin visual B opens bulk buy summary without purchasing",
        ns.UI.confirm:IsShown()
            and ns.UI.state.mode == "CONFIRM"
            and tostring(ns.UI.confirm.text:GetText()):find("Buy 2 selected items", 1, true) ~= nil
            and #(calls.placeBids or {}) == 0
            and not ns.Actions.buyQueue,
        tostring(ns.UI.confirm.text and ns.UI.confirm.text:GetText())
    )
    InputSim.pressKey("n")
    check(
        "plugin bulk buy summary cancel starts nothing",
        not ns.UI.confirm:IsShown() and not ns.Actions.buyQueue and #(calls.placeBids or {}) == 0
    )
    selectAllProbeRows()
    InputSim.pressKey("Enter")
    check(
        "plugin visual Enter opens bulk buy summary",
        ns.UI.confirm:IsShown()
            and tostring(ns.UI.confirm.text:GetText()):find("Buy 2 selected items", 1, true) ~= nil
    )
    InputSim.pressKey("n")
    probeRows = {
        probeRow("Test Item", 2771, key1, 300000),
        probeRow("Copper Claymore", 2772, key2, 150000),
    }
    selectAllProbeRows()
    local probeFrame = rowFrameFor(2)
    InputSim.simulateClick(probeFrame, 2)
    check(
        "plugin visual right click opens bulk buy summary",
        probeFrame ~= nil
            and ns.UI.confirm:IsShown()
            and tostring(ns.UI.confirm.text:GetText()):find("Buy 2 selected items", 1, true) ~= nil
    )
    InputSim.pressKey("n")

    -- Buy the first selected item, then cancel the second Blizzard popup.
    probeRows = {
        probeRow("Copper Claymore", 2772, key2, 150000),
        probeRow("Test Item", 2771, key1, 300000),
    }
    selectAllProbeRows()
    resetCalls()
    InputSim.pressKey("B")
    InputSim.pressKey("y")
    check(
        "plugin bulk buy starts with the first selected search",
        ns.UI.state.tab == "buy"
            and calls.browse ~= nil
            and calls.browse.searchString == "Copper Claymore"
            and not ns.UI.confirm:IsShown(),
        tostring(calls.browse and calls.browse.searchString)
    )
    browseResults = {
        {
            itemKey = key2,
            minPrice = 100000,
            totalQuantity = 1,
            containsOwnerItem = false,
        },
    }
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check(
        "plugin bulk buy opens the matched item detail",
        ns.Auction.mode == "detail" and calls.search ~= nil and calls.search.itemKey.itemID == 2772
    )
    setItemResults({ itemResult(602, key2, 100000) })
    ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key2)
    check(
        "plugin bulk buy goes straight to Blizzard popup without addon confirmation",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 602
            and __securePopups.BUYOUT_AUCTION.data.buyout == 100000
            and #(calls.placeBids or {}) == 0,
        tostring(ns.UI.confirm:IsShown())
            .. "/"
            .. tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    check(
        "plugin bulk buy Blizzard popup places the first buyout",
        #(calls.placeBids or {}) == 1
            and calls.placeBids[1].auctionID == 602
            and calls.placeBids[1].amount == 100000,
        calls.placeBids and calls.placeBids[1] and calls.placeBids[1].amount
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 602)
    check(
        "plugin bulk buy advances after first purchase settles",
        calls.browse ~= nil
            and calls.browse.searchString == "Test Item"
            and #(calls.placeBids or {}) == 1
            and not ns.UI.confirm:IsShown()
            and ns.Actions.buyQueue ~= nil,
        tostring(calls.browse and calls.browse.searchString)
    )
    browseResults = {
        {
            itemKey = key1,
            minPrice = 200000,
            totalQuantity = 1,
            containsOwnerItem = false,
        },
    }
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    setItemResults({ itemResult(601, key1, 250000) })
    ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key1)
    check(
        "plugin bulk buy opens Blizzard popup for the second item without addon confirmation",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 601
            and __securePopups.BUYOUT_AUCTION.data.buyout == 250000
            and #(calls.placeBids or {}) == 1,
        tostring(ns.UI.confirm:IsShown())
            .. "/"
            .. tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    InputSim.pressKey("n")
    check(
        "plugin bulk buy cancel stops remaining purchases",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION == nil
            and not ns.Actions.buyQueue
            and #(calls.placeBids or {}) == 1
            and tostring(ns.UI.messageText):find("cancelled", 1, true) ~= nil
            and tostring(ns.UI.messageText):find("Bought 1 of 2", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )

    -- Price-cap and missing-listing failures skip rows without buying.
    probeRows = {
        probeRow("Test Item", 2771, key1, 100000),
        probeRow("Copper Claymore", 2772, key2, 150000),
    }
    selectAllProbeRows()
    resetCalls()
    InputSim.pressKey("B")
    InputSim.pressKey("y")
    browseResults = {
        {
            itemKey = key1,
            minPrice = 250000,
            totalQuantity = 1,
            containsOwnerItem = false,
        },
    }
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    setItemResults({ itemResult(611, key1, 250000) })
    ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key1)
    flushTimers(0)
    check(
        "plugin bulk buy skips rows above the listed price cap",
        calls.browse ~= nil
            and calls.browse.searchString == "Copper Claymore"
            and #(calls.placeBids or {}) == 0
            and not ns.UI.confirm:IsShown(),
        tostring(calls.browse and calls.browse.searchString)
    )
    browseResults = {
        {
            itemKey = key1,
            minPrice = 250000,
            totalQuantity = 1,
            containsOwnerItem = false,
        },
    }
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers(0)
    check(
        "plugin bulk buy skips missing live listings and finishes",
        not ns.Actions.buyQueue
            and #(calls.placeBids or {}) == 0
            and tostring(ns.UI.messageText):find("skipped 2", 1, true) ~= nil
            and tostring(ns.UI.messageText):find("bought 0", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )

    -- Commodity rows use the existing quote and hardware-confirm flow.
    commodityResults = {
        {
            auctionID = 101,
            quantity = 20,
            unitPrice = 1150,
            timeLeftSeconds = 3600,
            owners = { "Seller A" },
            containsOwnerItem = false,
        },
        {
            auctionID = 102,
            quantity = 40,
            unitPrice = 1200,
            timeLeftSeconds = 7200,
            owners = { "Seller B" },
            containsOwnerItem = false,
        },
    }
    probeRows = { probeRow("Copper Ore", 2770, key0, 1200) }
    ns.UI:SetTab("queueprobe")
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    resetCalls()
    InputSim.pressKey("B")
    InputSim.pressKey("y")
    browseResults = {
        {
            itemKey = key0,
            minPrice = 1150,
            totalQuantity = 60,
            containsOwnerItem = false,
        },
    }
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check(
        "plugin bulk buy confirms commodity rows before requesting a quote",
        ns.UI.confirm:IsShown()
            and tostring(ns.UI.confirm.text:GetText()):find("Copper Ore", 1, true) ~= nil
            and calls.startPurchase == nil
            and #(calls.placeBids or {}) == 0,
        tostring(ns.UI.confirm.text and ns.UI.confirm.text:GetText())
    )
    InputSim.pressKey("y")
    check(
        "plugin bulk buy hardware confirm starts commodity purchase",
        calls.startPurchase ~= nil and calls.startPurchase.itemID == 2770 and calls.startPurchase.quantity == 1
    )
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1150, 1150)
    check(
        "plugin bulk buy shows commodity quote confirmation",
        ns.UI.confirm:IsShown()
            and tostring(ns.UI.confirm.text:GetText()):find("Copper Ore", 1, true) ~= nil
            and calls.confirmPurchase == nil,
        tostring(ns.UI.confirm.text and ns.UI.confirm.text:GetText())
    )
    InputSim.pressKey("y")
    check(
        "plugin bulk buy hardware confirm confirms commodity quote",
        calls.confirmPurchase ~= nil
            and calls.confirmPurchase.itemID == 2770
            and calls.confirmPurchase.quantity == 1
    )
    ns.Auction:OnEvent("COMMODITY_PURCHASE_SUCCEEDED")
    check(
        "plugin bulk buy completes after commodity purchase",
        not ns.Actions.buyQueue
            and tostring(ns.UI.messageText):find("Bulk buy complete: bought 1 item", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    flushTimers(1)

    -- A quote above the cap skips the item instead of confirming it.
    commodityResults = {
        {
            auctionID = 101,
            quantity = 20,
            unitPrice = 1000,
            timeLeftSeconds = 3600,
            owners = { "Seller A" },
            containsOwnerItem = false,
        },
    }
    probeRows = { probeRow("Copper Ore", 2770, key0, 1100) }
    ns.UI:SetTab("queueprobe")
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    resetCalls()
    InputSim.pressKey("B")
    InputSim.pressKey("y")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    InputSim.pressKey("y")
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1500, 1500)
    flushTimers(0)
    check(
        "plugin bulk buy rejects an over-cap commodity quote without confirming",
        calls.confirmPurchase == nil
            and calls.cancelPurchase == true
            and not ns.UI.confirm:IsShown()
            and not ns.Actions.buyQueue
            and tostring(ns.UI.messageText):find("skipped 1", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )

    -- Esc aborts a pending plugin bulk search without placing any bid.
    probeRows = { probeRow("Test Item", 2771, key1, 300000) }
    ns.UI:SetTab("queueprobe")
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    resetCalls()
    InputSim.pressKey("B")
    InputSim.pressKey("y")
    InputSim.pressKey("Esc")
    check(
        "plugin bulk buy Esc cancels a pending search",
        not ns.Actions.buyQueue
            and #(calls.placeBids or {}) == 0
            and tostring(ns.UI.messageText):find("Bulk buy cancelled", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )

    probeHandle:Unregister()
    browseResults = savedBrowse
    commodityResults = savedCommodity
    setItemResults(savedItemResults)
    ns.db.confirm = savedConfirm
    if ns.Actions.buyQueue then
        ns.Actions:AbortPluginBuyQueue("test cleanup", false, true)
    end
    if ns.Actions and ns.Actions.OnUIHidden then
        ns.Actions:OnUIHidden()
    end
    ns.UI.state.rows = savedRows
    ns.UI.state.cursor = savedCursor
    ns.UI.state.top = savedTop
    ns.UI.state.tab = savedTab
    ns.UI.state.mode = savedMode
    ns.UI.confirm:Close()
    ns.Auction:ClearPending()
    ns.Auction:ResetBrowseRequests()
    flushTimers()
    ns.UI:Hide()
end)()

