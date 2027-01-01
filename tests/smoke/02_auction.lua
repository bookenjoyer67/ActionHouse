-- Bulk selection including own commodity listings.
commodityResults[1].containsOwnerItem = true
ns.Auction:BuildRows()
ns.UI:LoadRows(true)
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
calls.startPurchase = nil
calls.cancelAuctions = {}
ns.UI:PrimaryAction("buy")
check(
    "own-lot bulk selection uses Blizzard cancel popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.CANCEL_AUCTION ~= nil
        and __securePopups.CANCEL_AUCTION.data.auctionID == 101
        and calls.startPurchase == nil
        and #(calls.cancelAuctions or {}) == 0,
    ns.UI.messageText
)
SimulatePopupCancel()
check(
    "declining own-lot cancel makes no calls",
    ns.Auction.ownCancel == nil
        and __securePopups.CANCEL_AUCTION == nil
        and calls.startPurchase == nil
        and #(calls.cancelAuctions or {}) == 0
)

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("buy")
SimulateSecurePopupClick()
check(
    "accepting cancels own lot before buying",
    ns.Auction.ownCancel ~= nil
        and calls.cancelAuctions ~= nil
        and #calls.cancelAuctions == 1
        and calls.cancelAuctions[1] == 101
        and calls.startPurchase == nil,
    calls.cancelAuctions and #calls.cancelAuctions
)
ns.Auction:OnEvent("AUCTION_CANCELED", 101)
check(
    "bulk buy continues with other sellers after cancel",
    ns.Auction.ownCancel == nil
        and calls.startPurchase ~= nil
        and calls.startPurchase.quantity == 40
        and ns.Auction.purchase ~= nil
        and ns.Auction.purchase.lotCount == 1,
    calls.startPurchase and calls.startPurchase.quantity
)
ns.Auction:CancelCommodityPurchase(true)

commodityResults[1].containsOwnerItem = true
commodityResults[2].containsOwnerItem = true
ns.Auction:BuildRows()
ns.UI:LoadRows(true)
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
calls.startPurchase = nil
calls.cancelAuctions = {}
ns.UI:PrimaryAction("buy")
check(
    "own-only bulk selection opens Blizzard cancel popup with key hint",
    not ns.UI.confirm:IsShown()
        and __securePopups.CANCEL_AUCTION ~= nil
        and __securePopups.CANCEL_AUCTION.data.auctionID == 101
        and __securePopups.CANCEL_AUCTION.Text:GetText():find("Cancel this auction?", 1, true) ~= nil
        and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cff7cfc00y / Enter / Space|r confirm", 1, true) ~= nil
        and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cffff6060n / Esc|r cancel", 1, true) ~= nil,
    tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.Text:GetText())
)
ns.Keymap:OnKey("y", "Y")
check(
    "own-only selection sends first cancellation from keyboard y",
    calls.cancelAuctions ~= nil
        and #calls.cancelAuctions == 1
        and calls.cancelAuctions[1] == 101
        and ns.Auction.ownCancel ~= nil
        and __securePopups.CANCEL_AUCTION == nil,
    calls.cancelAuctions and #calls.cancelAuctions
)
check(
    "own-lot next popup waits for previous cancel event",
    __securePopups.CANCEL_AUCTION == nil and not ns.UI.confirm:IsShown()
)
ns.Auction:OnEvent("AUCTION_CANCELED", 101)
check(
    "own-only selection reopens Blizzard popup for next cancellation",
    calls.cancelAuctions ~= nil
        and #calls.cancelAuctions == 1
        and __securePopups.CANCEL_AUCTION ~= nil
        and __securePopups.CANCEL_AUCTION.data.auctionID == 102
        and ns.Auction.ownCancel ~= nil
        and calls.startPurchase == nil,
    tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
)
SimulateSecurePopupClick()
check(
    "own-only selection sends second cancellation from popup",
    calls.cancelAuctions ~= nil
        and #calls.cancelAuctions == 2
        and calls.cancelAuctions[2] == 102
        and ns.Auction.ownCancel ~= nil,
    calls.cancelAuctions and #calls.cancelAuctions
)
ns.Auction:OnEvent("AUCTION_CANCELED", 102)
check("own-only selection does not purchase", calls.startPurchase == nil and ns.Auction.ownCancel == nil)
ns.Auction:ClearPending()
ns.Auction:ResetBrowseRequests()

commodityResults[1].containsOwnerItem = true
commodityResults[2].containsOwnerItem = false
ns.Auction:BuildRows()
ns.UI:LoadRows(true)
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
calls.startPurchase = nil
calls.cancelAuctions = {}
ns.UI:PrimaryAction("buy")
SimulateSecurePopupClick()
ns.Auction:OnEvent("UI_ERROR_MESSAGE", "Auction cancel failed.")
check(
    "cancel error aborts bulk continuation",
    ns.Auction.ownCancel == nil and calls.startPurchase == nil and #(calls.cancelAuctions or {}) == 1
)
ns.Auction:OnEvent("AUCTION_CANCELED", 101)
check(
    "late cancel event cannot resume aborted bulk purchase",
    calls.startPurchase == nil and ns.Auction.ownCancel == nil
)

commodityResults[1].containsOwnerItem = false
ns.Auction:BuildRows()
ns.UI:LoadRows(true)

ns.UI:Back()
check("back to browse", ns.Auction.mode == "browse" and #ns.UI.state.rows == 2, ns.Auction.mode)
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
ns.Auction:OnEvent(
    "ITEM_SEARCH_RESULTS_UPDATED",
    { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
)
check("item rows", #ns.UI.state.rows == 1 and ns.UI.state.rows[1].view == "item", #ns.UI.state.rows)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.Commands:Run("bid")
check(
    "bid confirm uses Blizzard bid popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.BID_AUCTION ~= nil
        and __securePopups.BID_AUCTION.data.auctionID == 201
        and __securePopups.BID_AUCTION.data.bid == 100000
        and calls.placeBid == nil,
    tostring(__securePopups.BID_AUCTION and __securePopups.BID_AUCTION.data.bid)
)
SimulateSecurePopupClick("BID_AUCTION")
check("bid sent", calls.placeBid ~= nil and calls.placeBid.amount == 100000)
ns.Auction:OnEvent("BIDS_UPDATED")

calls.search = nil
calls.browse = nil
ns.UI:SetSearch('"2770"')
check(
    "quoted item id routes to detail search",
    calls.browse == nil and calls.search ~= nil and calls.search.itemKey.itemID == 2770,
    calls.search and calls.search.itemKey and calls.search.itemKey.itemID
)
check("quoted item id enters detail", ns.Auction.mode == "detail", ns.Auction.mode)
ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check(
    "quoted item id detail keeps query",
    ns.Auction:GetQueryLabel() == '"2770" > Copper Ore',
    ns.Auction:GetQueryLabel()
)
check("quoted item id row count", #ns.UI.state.rows == 2, #ns.UI.state.rows)
check("quoted item id raw prompt text", ns.Auction:GetQueryText() == '"2770"', ns.Auction:GetQueryText())

for _, handler in ipairs((ns.UI.blocker.__hooks and ns.UI.blocker.__hooks.OnMouseDown) or {}) do
    handler(ns.UI.blocker, "MiddleButton")
end
check("middle click on blocker does not go back", ns.Auction.mode == "detail", ns.Auction.mode)
for _, handler in ipairs(
    (ns.UI.list.rowFrames[1] and ns.UI.list.rowFrames[1].__hooks and ns.UI.list.rowFrames[1].__hooks.OnMouseDown) or {}
) do
    handler(ns.UI.list.rowFrames[1], "MiddleButton")
end
check("middle click on list row goes back from item detail", ns.Auction.mode == "browse", ns.Auction.mode)

ns.UI:SetTab("sell")
check("sell tab", ns.UI.state.tab == "sell", ns.UI.state.tab)
check("sell rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
check("sell row view", ns.UI.state.rows[1].view == "sell", ns.UI.state.rows[1].view)
ns.UI:SetSearch("")
check("empty sell search stays on sell", ns.UI.state.tab == "sell", ns.UI.state.tab)
calls.browse = nil
ns.UI:SetSearch("no-such-bag-item")
check(
    "zero-result sell search switches to buy",
    ns.UI.state.tab == "buy"
        and calls.browse ~= nil
        and calls.browse.searchString == "no-such-bag-item"
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("No matches on Sell", 1, true) ~= nil,
    ns.UI.state.tab .. " / " .. tostring(calls.browse and calls.browse.searchString)
)
ns.Auction:ClearPending()
ns.Auction:ResetBrowseRequests()
ns.UI:SetTab("sell")
check("sell restored after fallback search", ns.UI.state.tab == "sell" and ns.UI.state:GetRowCount() == 2)
;(function()
    local refreshCount = 0
    local originalRefreshBags = ns.Sell.RefreshBags
    ns.Sell.RefreshBags = function(sell, ...)
        refreshCount = refreshCount + 1
        return originalRefreshBags(sell, ...)
    end
    ns.Sell:ScheduleBagRefresh()
    flushTimers(0.2)
    local onSell = refreshCount
    ns.UI:SetTab("buy")
    ns.Sell:ScheduleBagRefresh()
    ns.Sell:OnEvent("BAG_UPDATE_DELAYED")
    ns.Sell:OnEvent("ITEM_LOCK_CHANGED")
    flushTimers(0.2)
    local onBuy = refreshCount
    ns.Sell.RefreshBags = originalRefreshBags
    ns.UI:SetTab("sell")
    check("bag refresh runs on sell tab", onSell == 1, onSell)
    check("bag refresh is suppressed outside sell tab", onBuy == onSell, onBuy)
end)()
check(
    "Sell tab hints advertise right click",
    ns.UI.titleBar.hint:GetText():find("right click posts", 1, true) ~= nil
        and ns.UI.messageText:find("right click posts", 1, true) ~= nil,
    tostring(ns.UI.titleBar.hint:GetText()) .. " / " .. tostring(ns.UI.messageText)
)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
check("sell form shown", ns.UI.sellForm:IsShown())
check("sell form mode", ns.UI.state.mode == "SELLFORM", ns.UI.state.mode)
sellForm = ns.Sell:GetForm()
check("sell form item", sellForm ~= nil and sellForm.itemID == 2770)
do
    local scaleBefore = ns.db.textScale
    ctrlDown = true
    keyDown(catcher, "=")
    ctrlDown = false
    check(
        "ctrl equals zooms while sell form is open",
        ns.db.textScale == scaleBefore + 5 and ns.UI.state.mode == "SELLFORM",
        tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.state.mode)
    )
    ns.UI:SetTextScale(scaleBefore)
    do
        local priceBefore = ns.Sell:GetField(sellForm, "unitPrice").value
        ctrlDown = true
        ns.UI.sellForm.priceParts[3][2].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][2], 1)
        ctrlDown = false
        check(
            "ctrl wheel over sell price zooms without changing the price",
            ns.db.textScale == scaleBefore + 5 and ns.Sell:GetField(sellForm, "unitPrice").value == priceBefore,
            tostring(ns.db.textScale) .. "/" .. tostring(ns.Sell:GetField(sellForm, "unitPrice").value)
        )
        ns.UI:SetTextScale(scaleBefore)
    end

    local oldWidth, oldHeight = UIParent.__width, UIParent.__height
    local initialSelected = sellForm.selected
    UIParent.__width = 760
    UIParent.__height = 520
    ns.UI:SetTextScale(200)
    check(
        "sell form fits and scrolls at max zoom",
        ns.UI.sellForm.frame:GetWidth() <= 760 - ns.Fonts:Scale(20) + 0.01
            and ns.UI.sellForm.frame:GetHeight() <= 520 - ns.Fonts:Scale(20) + 0.01
            and (ns.UI.sellForm.maxScroll or 0) > 0,
        tostring(ns.UI.sellForm.frame:GetWidth())
            .. "x"
            .. tostring(ns.UI.sellForm.frame:GetHeight())
            .. "/"
            .. tostring(ns.UI.sellForm.maxScroll)
    )
    sellForm.selected = 1
    ns.UI.sellForm.ensureSelected = true
    ns.UI.sellForm:Render()
    local fieldCount = #sellForm.fields
    check("sell form starts scrolled to top", ns.UI.sellForm.scroll == 0, ns.UI.sellForm.scroll)
    ns.UI.sellForm:Select(fieldCount - 1)
    check(
        "sell form scrolls to keep the selected field visible",
        ns.UI.sellForm.scroll > 0 and ns.UI.sellForm.scroll <= ns.UI.sellForm.maxScroll,
        ns.UI.sellForm.scroll
    )
    local selectedScroll = ns.UI.sellForm.scroll
    ns.UI.sellForm:ScrollViewport(-ns.Fonts:Scale(20))
    check(
        "sell form manual scroll is not snapped back",
        ns.UI.sellForm.scroll < selectedScroll,
        tostring(ns.UI.sellForm.scroll) .. "/" .. tostring(selectedScroll)
    )
    ns.UI.sellForm:Render()
    check(
        "sell form render keeps manual scroll position",
        ns.UI.sellForm.scroll < selectedScroll,
        ns.UI.sellForm.scroll
    )
    ns.UI.sellForm:ScrollViewport(ns.UI.sellForm.maxScroll)
    check(
        "sell form scroll clamps to content bottom",
        ns.UI.sellForm.scroll == ns.UI.sellForm.maxScroll,
        ns.UI.sellForm.scroll
    )
    UIParent.__width = oldWidth
    UIParent.__height = oldHeight
    ns.UI:SetTextScale(100)
    sellForm.selected = initialSelected
    ns.UI.sellForm.ensureSelected = true
    ns.UI.sellForm:Render()
end
check("auto price starts at vendor", sellForm and sellForm.priceSource == "vendor")
check(
    "vendor default is silver rounded",
    ns.Sell:GetField(sellForm, "unitPrice").value == 100,
    ns.Sell:GetField(sellForm, "unitPrice").value
)
check(
    "auto commodity query sent",
    calls.search and calls.search.itemKey and calls.search.itemKey.itemID == 2770,
    calls.search and calls.search.itemKey and calls.search.itemKey.itemID
)
check("sell price lookup allows other queries", ns.Auction:CanQuery())
throttleReady = false
ns.Throttle:RefreshReady()
check("throttle false does not block queries", ns.Auction:CanQuery())
check("throttle wait label", ns.Throttle:GetLabel() == "thr: WAIT", ns.Throttle:GetLabel())
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED")
check("throttle queued label", ns.Throttle:GetLabel() == "thr: QUEUED 1", ns.Throttle:GetLabel())
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_SENT")
check("throttle sent label", ns.Throttle:GetLabel() == "thr: SENT", ns.Throttle:GetLabel())
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED")
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
throttleReady = true
ns.Throttle:RefreshReady()
check("throttle ready label", ns.Throttle:GetLabel() == "thr: OK", ns.Throttle:GetLabel())
;(function()
    local originalReady = C_AuctionHouse.IsThrottledMessageSystemReady
    local readyCalls = 0
    C_AuctionHouse.IsThrottledMessageSystemReady = function()
        readyCalls = readyCalls + 1
        return throttleReady
    end
    ns.UI:UpdateStatus()
    C_AuctionHouse.IsThrottledMessageSystemReady = originalReady
    check("status update refreshes throttle readiness once", readyCalls == 1, readyCalls)
end)()
ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check(
    "auto commodity undercuts lowest",
    ns.Sell:GetField(sellForm, "unitPrice").value == 1149,
    ns.Sell:GetField(sellForm, "unitPrice").value
)
ns.Sell:SetField(sellForm, "unitPrice", 1200)
ns.Sell:ApplyMarketPrice(sellForm, 500, nil, nil, false)
check(
    "manual price is not overwritten",
    ns.Sell:GetField(sellForm, "unitPrice").value == 1200,
    ns.Sell:GetField(sellForm, "unitPrice").value
)
ns.Sell:SetField(sellForm, "duration", 3)
ns.UI.sellForm:Render()
do
    local durationOptions = ns.UI.sellForm.durationOptions
    check(
        "sell form exposes clickable quantity duration and unit price rows",
        ns.UI.sellForm.fields[1]:GetObjectType() == "Frame"
            and ns.UI.sellForm.fields[1].label:GetText():find("Quantity", 1, true) ~= nil
            and ns.UI.sellForm.fields[2].label:GetText():find("Duration", 1, true) ~= nil
            and ns.UI.sellForm.fields[3].label:GetText():find("Unit price", 1, true) ~= nil
            and rawget(ns.UI.sellForm.fields[1], "__ahKeyFocusBound") == true
            and rawget(ns.UI.sellForm.fields[2], "__ahKeyFocusBound") == true
            and rawget(ns.UI.sellForm.fields[3], "__ahKeyFocusBound") == true
    )
    check(
        "sell form exposes three inline mouse and keyboard duration options",
        #durationOptions == 3
            and durationOptions[1].label:GetText() == "2h"
            and durationOptions[2].label:GetText() == "8h"
            and durationOptions[3].label:GetText() == "24h"
            and durationOptions[1].selected == false
            and durationOptions[2].selected == false
            and durationOptions[3].selected == true
            and rawget(durationOptions[1], "__ahKeyFocusBound") == true
            and rawget(durationOptions[2], "__ahKeyFocusBound") == true
            and rawget(durationOptions[3], "__ahKeyFocusBound") == true
    )
    durationOptions[2].__scripts.OnMouseDown(durationOptions[2], "RightButton")
    check(
        "right click on a duration option is ignored",
        not ns.UI:IsPromptOpen() and sellForm.selected == 1 and ns.Sell:GetField(sellForm, "duration").value == 3
    )
    durationOptions[2].__scripts.OnMouseDown(durationOptions[2], "LeftButton")
    check(
        "clicking a duration option selects it without opening a prompt",
        not ns.UI:IsPromptOpen()
            and sellForm.selected == 2
            and ns.Sell:GetField(sellForm, "duration").value == 2
            and durationOptions[2].selected == true
            and durationOptions[3].selected == false
    )
    durationOptions[1].__scripts.OnMouseDown(durationOptions[1], "LeftButton")
    check("clicking 2h updates the form", ns.Sell:GetField(sellForm, "duration").value == 1)
    do
        local scaleBefore = ns.db.textScale
        keyDown(catcher, "-")
        check(
            "minus adjusts sell duration without zooming",
            ns.Sell:GetField(sellForm, "duration").value == 1 and ns.db.textScale == scaleBefore,
            tostring(ns.Sell:GetField(sellForm, "duration").value) .. "/" .. tostring(ns.db.textScale)
        )
    end
    ns.UI.sellForm:Key("+")
    check(
        "plus moves to 8h and keeps duration selected",
        ns.Sell:GetField(sellForm, "duration").value == 2 and sellForm.selected == 2
    )
    ns.UI.sellForm:Key("+")
    check("plus moves to 24h", ns.Sell:GetField(sellForm, "duration").value == 3)
    ns.UI.sellForm:Key("+")
    check("plus stops at the last duration option", ns.Sell:GetField(sellForm, "duration").value == 3)
    ns.UI.sellForm:Key("-")
    check("minus moves back to 8h", ns.Sell:GetField(sellForm, "duration").value == 2)
    ns.UI.sellForm:Key("h")
    check("h moves duration back to 2h", ns.Sell:GetField(sellForm, "duration").value == 1)
    ns.UI.sellForm:Key("l")
    check("l moves duration to 8h", ns.Sell:GetField(sellForm, "duration").value == 2)
    ns.UI.sellForm:Key("d")
    check("d moves duration to 24h", ns.Sell:GetField(sellForm, "duration").value == 3)
    ns.UI.sellForm:Key("a")
    check("a moves duration back to 8h", ns.Sell:GetField(sellForm, "duration").value == 2)
    ns.UI.sellForm:Key("h")
    check("h stops at 2h", ns.Sell:GetField(sellForm, "duration").value == 1)
    ns.UI.sellForm:Key("l")
    ns.UI.sellForm:Key("l")
    check("l stops at 24h", ns.Sell:GetField(sellForm, "duration").value == 3)
    ns.UI.sellForm:Key("i")
    check("i does not open a duration prompt", not ns.UI:IsPromptOpen())
    ns.UI.sellForm:Key("e")
    check("e does not open a duration prompt", not ns.UI:IsPromptOpen())
    durationOptions[3].__scripts.OnMouseDown(durationOptions[3], "LeftButton")
    check("clicking 24h restores the duration", ns.Sell:GetField(sellForm, "duration").value == 3)
end
ns.UI.sellForm.fields[1].__scripts.OnMouseDown(ns.UI.sellForm.fields[1], "LeftButton")
check(
    "clicking quantity opens its prefilled editor",
    ns.UI:IsPromptOpen()
        and sellForm.selected == 1
        and ns.UI.prompt.edit:GetText() == tostring(sellForm.fields[1].value)
)
ns.UI.prompt.edit:SetText("10")
ns.UI.prompt:Submit()
check("clicking quantity updates the form", ns.Sell:GetField(sellForm, "quantity").value == 10)
ns.Sell:SetField(sellForm, "quantity", sellForm.available)
ns.Sell:SetField(sellForm, "unitPrice", 1300)
ns.UI.sellForm.input = nil
sellForm.selected = 1
ns.UI.sellForm.priceFocusManual = false
ns.UI.sellForm:Render()
ns.UI.sellForm.fields[3].__scripts.OnMouseDown(ns.UI.sellForm.fields[3], "LeftButton")
check(
    "clicking unit price starts inline input at first non-zero value",
    not ns.UI:IsPromptOpen()
        and sellForm.selected == 3
        and ns.UI.sellForm.input ~= nil
        and ns.UI.sellForm.input.part == "silver"
        and ns.UI.sellForm.input.text == "13"
        and ns.UI.sellForm.input.replace == true
        and ns.UI.sellForm.priceParts[3][1].label:GetText() == ""
        and ns.UI.sellForm.priceParts[3][2].label:GetText() == "13"
        and ns.UI.sellForm.priceParts[3][3].label:GetText() == ""
        and ns.UI.sellForm.priceParts[3][2].selection:IsShown()
        and ns.UI.sellForm.priceParts[3][2].selection:GetWidth() > 0
        and ns.UI.sellForm.priceHint:IsShown()
        and ns.UI.sellForm.priceHint:GetText() == "Type a value, then press Tab to go to the next box."
)
ns.UI.sellForm:Key("4")
check(
    "first digit overwrites the selected value",
    ns.UI.sellForm.input.text == "4"
        and ns.UI.sellForm.input.replace == false
        and ns.UI.sellForm.priceParts[3][2].label:GetText() == "4_"
        and not ns.UI.sellForm.priceParts[3][2].selection:IsShown()
)
ns.UI.sellForm:Key("5")
ns.UI.sellForm:Key("6")
check(
    "typing replaces and limits silver to two digits",
    ns.UI.sellForm.input.text == "45"
        and ns.UI.sellForm.priceParts[3][2].label:GetText() == "45_"
        and not ns.UI.sellForm.priceParts[3][2].selection:IsShown()
)
ns.UI.sellForm:Key("Tab")
check(
    "tab saves silver and moves to copper",
    ns.Sell:GetField(sellForm, "unitPrice").value == 4500
        and ns.UI.sellForm.input ~= nil
        and ns.UI.sellForm.input.part == "copper"
        and ns.UI.sellForm.input.text == "0"
        and ns.UI.sellForm.input.replace == true
        and ns.UI.sellForm.priceParts[3][3].label:GetText() == "0"
        and ns.UI.sellForm.priceParts[3][3].selection:IsShown()
        and not ns.UI.sellForm.priceParts[3][2].selection:IsShown()
)
ns.UI.sellForm:Key("7")
ns.UI.sellForm:Key("Tab")
check(
    "tab saves copper and wraps to gold",
    ns.Sell:GetField(sellForm, "unitPrice").value == 4507
        and ns.UI.sellForm.input.part == "gold"
)
ns.UI.sellForm:Key("2")
ns.UI.sellForm:Key("Enter")
check(
    "enter saves the typed gold value and exits input",
    ns.Sell:GetField(sellForm, "unitPrice").value == 24507
        and ns.UI.sellForm.input == nil
        and sellForm.priceTouched == true
        and sellForm.priceSource == "manual"
        and ns.UI.sellForm.priceParts[3][1].label:GetText() == "2"
        and ns.UI.sellForm.priceParts[3][2].label:GetText() == "45"
        and ns.UI.sellForm.priceParts[3][3].label:GetText() == "7"
        and ns.UI.sellForm.priceParts[3][1].icon.__texture == "Interface\\MoneyFrame\\UI-GoldIcon"
        and ns.UI.sellForm.priceParts[3][2].icon.__texture == "Interface\\MoneyFrame\\UI-SilverIcon"
        and ns.UI.sellForm.priceParts[3][3].icon.__texture == "Interface\\MoneyFrame\\UI-CopperIcon"
        and ns.UI.sellForm.priceParts[3][1].icon:IsShown()
        and ns.UI.sellForm.priceParts[3][2].icon:IsShown()
        and ns.UI.sellForm.priceParts[3][3].icon:IsShown()
        and not ns.UI.sellForm.priceParts[3][1].selection:IsShown()
        and not ns.UI.sellForm.priceHint:IsShown()
)

ns.Sell:SetField(sellForm, "unitPrice", 12345)
ns.UI.sellForm:BeginInput(3, "gold")
ns.UI.sellForm:Key("S-Tab")
check(
    "shift-tab saves and wraps gold to copper",
    ns.UI.sellForm.input ~= nil and ns.UI.sellForm.input.part == "copper"
)
ns.UI.sellForm:Key("9")
ns.UI.sellForm:Key("Esc")
check(
    "escape discards the pending value and exits input",
    ns.UI.sellForm.input == nil and ns.Sell:GetField(sellForm, "unitPrice").value == 12345
)
ns.UI.sellForm:BeginInput(3, "silver")
ns.UI.sellForm:Key("+")
check(
    "plus adjusts selected input by one unit and clears selection",
    ns.UI.sellForm.input ~= nil
        and ns.UI.sellForm.input.text == "24"
        and ns.UI.sellForm.input.replace == false
        and ns.UI.sellForm.priceParts[3][2].label:GetText() == "24_"
        and not ns.UI.sellForm.priceParts[3][2].selection:IsShown()
)
ns.UI.sellForm:Key("-")
check("minus adjusts pending input by one unit", ns.UI.sellForm.input.text == "23")
ns.UI.sellForm:Key("Esc")
check(
    "escape discards plus/minus input adjustments",
    ns.Sell:GetField(sellForm, "unitPrice").value == 12345
)
ns.UI.sellForm:BeginInput(3, "silver")
ns.UI.sellForm:Key("=")
check("equals adjusts selected input like plus", ns.UI.sellForm.input.text == "24")
ns.UI.sellForm:Key("Esc")
ns.Sell:SetField(sellForm, "unitPrice", 9999)
ns.UI.sellForm:BeginInput(3, "silver")
ns.UI.sellForm:Key("+")
check("input plus clamps silver at 99", ns.UI.sellForm.input.text == "99")
ns.UI.sellForm:Key("Esc")
ns.Sell:SetField(sellForm, "unitPrice", 9900)
ns.UI.sellForm:BeginInput(3, "copper")
ns.UI.sellForm:Key("-")
check("input minus clamps copper at zero", ns.UI.sellForm.input.text == "0")
ns.UI.sellForm:Key("Esc")
ns.Sell:SetField(sellForm, "unitPrice", 12345)
ns.UI.sellForm:BeginInput(3, "gold")
ns.UI.sellForm:Key("Backspace")
ns.UI.sellForm:Key("Enter")
check("empty typed value saves as zero", ns.Sell:GetField(sellForm, "unitPrice").value == 2345)
ns.Sell:SetField(sellForm, "unitPrice", 12345)
ns.UI.sellForm:BeginInput(3, "copper")
ns.UI.sellForm:Key("9")
ns.UI.sellForm:Render()
ns.UI.sellForm.priceParts[3][2].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][2], 1)
check(
    "wheel commits pending input then adjusts hovered value",
    ns.UI.sellForm.input == nil and ns.Sell:GetField(sellForm, "unitPrice").value == 12409
)

ns.UI.sellForm.priceParts[3][1].__scripts.OnEnter(ns.UI.sellForm.priceParts[3][1])
sellForm.selected = 1
ns.UI.sellForm:Key("i")
check(
    "entering input starts at the hovered component",
    ns.UI.sellForm.input ~= nil
        and ns.UI.sellForm.input.row == 3
        and ns.UI.sellForm.input.part == "gold"
)
ns.UI.sellForm:Key("Esc")
ns.UI.sellForm.priceParts[3][1].__scripts.OnLeave(ns.UI.sellForm.priceParts[3][1])
ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseDown(ns.UI.sellForm.priceParts[3][3], "LeftButton")
check(
    "clicking a price component starts input at that component",
    ns.UI.sellForm.input ~= nil
        and ns.UI.sellForm.input.row == 3
        and ns.UI.sellForm.input.part == "copper"
        and not ns.UI:IsPromptOpen()
)
ns.UI.sellForm:Key("Esc")

ns.Sell:SetField(sellForm, "unitPrice", 230)
sellForm.selected = 1
ns.UI.sellForm:Key("Tab")
check("tab moves from quantity to duration", sellForm.selected == 2, sellForm.selected)
ns.UI.sellForm:Key("Tab")
check(
    "tab enters the price row at its first non-zero value",
    sellForm.selected == 3 and ns.UI.sellForm.priceFocus == "silver",
    tostring(sellForm.selected) .. "/" .. tostring(ns.UI.sellForm.priceFocus)
)
ns.UI.sellForm:Key("Tab")
check("tab wraps outside input to quantity", sellForm.selected == 1, sellForm.selected)
ns.Sell:SetField(sellForm, "unitPrice", 0)
ns.UI.sellForm:Key("S-Tab")
check(
    "all-zero price starts at gold",
    sellForm.selected == 3 and ns.UI.sellForm.priceFocus == "gold",
    tostring(sellForm.selected) .. "/" .. tostring(ns.UI.sellForm.priceFocus)
)
ns.Sell:SetField(sellForm, "unitPrice", 1)
sellForm.selected = 1
ns.UI.sellForm:Key("S-Tab")
check(
    "copper-only price starts at copper",
    sellForm.selected == 3 and ns.UI.sellForm.priceFocus == "copper",
    tostring(sellForm.selected) .. "/" .. tostring(ns.UI.sellForm.priceFocus)
)

ns.Sell:SetField(sellForm, "unitPrice", 0)
sellForm.selected = 3
ns.UI.sellForm.priceFocusManual = false
ns.UI.sellForm:Render()
check("zero price focus starts at gold", ns.UI.sellForm.priceFocus == "gold")
ns.UI.sellForm:Key("l")
check("l moves focus right to silver", ns.UI.sellForm.priceFocus == "silver")
ns.UI.sellForm:Key("d")
check("d moves focus right to copper", ns.UI.sellForm.priceFocus == "copper")
ns.UI.sellForm:Key("l")
check("l stops at copper", ns.UI.sellForm.priceFocus == "copper")
ns.UI.sellForm:Key("h")
check("h moves focus left to silver", ns.UI.sellForm.priceFocus == "silver")
ns.UI.sellForm:Key("a")
check("a moves focus left to gold", ns.UI.sellForm.priceFocus == "gold")
ns.UI.sellForm:Key("h")
check("h stops at gold", ns.UI.sellForm.priceFocus == "gold")
ns.UI.sellForm:Key("+")
check("plus raises focused gold by 1g", ns.Sell:GetField(sellForm, "unitPrice").value == 10000)
ns.UI.sellForm:Key("-")
check("minus lowers focused gold by 1g", ns.Sell:GetField(sellForm, "unitPrice").value == 0)
ns.UI.sellForm:Key("l")
ns.UI.sellForm:Key("+")
check("plus raises focused silver by 1s", ns.Sell:GetField(sellForm, "unitPrice").value == 100)
ns.UI.sellForm:Key("l")
ns.UI.sellForm:Key("+")
check("plus raises focused copper by 1c", ns.Sell:GetField(sellForm, "unitPrice").value == 101)

ns.Sell:SetField(sellForm, "unitPrice", 0)
sellForm.selected = 1
ns.UI.sellForm:Render()
ns.UI.sellForm.priceParts[3][1].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][1], 1)
check(
    "wheel over gold raises by 1g without selecting it",
    ns.Sell:GetField(sellForm, "unitPrice").value == 10000 and sellForm.selected == 1
)
ns.UI.sellForm.priceParts[3][2].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][2], 1)
check("wheel over silver raises by 1s", ns.Sell:GetField(sellForm, "unitPrice").value == 10100)
ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][3], 1)
check("wheel over copper raises by 1c", ns.Sell:GetField(sellForm, "unitPrice").value == 10101)
ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][3], -1)
check("wheel down over copper lowers by 1c", ns.Sell:GetField(sellForm, "unitPrice").value == 10100)
ns.Sell:SetField(sellForm, "unitPrice", 99)
ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][3], 1)
check("copper wheel carries into silver", ns.Sell:GetField(sellForm, "unitPrice").value == 100)
ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][3], -1)
check("copper wheel borrows from silver", ns.Sell:GetField(sellForm, "unitPrice").value == 99)
ns.UI.sellForm.priceParts[3][1].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][1], -1)
check("gold wheel stops at zero", ns.Sell:GetField(sellForm, "unitPrice").value == 0)

ns.UI.sellForm:Render()
do
    local fields = ns.UI.sellForm.fields
    local durationOptions = ns.UI.sellForm.durationOptions
    check(
        "sell form rows and duration options enable mouse wheel",
        fields[1].__mouseWheel == true
            and fields[2].__mouseWheel == true
            and fields[3].__mouseWheel == true
            and durationOptions[1].__mouseWheel == true
            and durationOptions[2].__mouseWheel == true
            and durationOptions[3].__mouseWheel == true
            and ns.UI.sellForm.priceParts[3][1].__mouseWheel == true
            and ns.UI.sellForm.priceParts[3][2].__mouseWheel == true
            and ns.UI.sellForm.priceParts[3][3].__mouseWheel == true
    )

    ns.Sell:SetField(sellForm, "quantity", 5)
    ns.Sell:SetField(sellForm, "duration", 1)
    ns.Sell:SetField(sellForm, "unitPrice", 5)
    sellForm.selected = 1
    ns.UI.sellForm:Render()
    ns.UI.sellForm:Key("+")
    check("plus raises selected quantity", ns.Sell:GetField(sellForm, "quantity").value == 6)
    ns.UI.sellForm:Key("=")
    check("equals raises selected quantity", ns.Sell:GetField(sellForm, "quantity").value == 7)
    ns.UI.sellForm:Key("-")
    check("minus lowers selected quantity", ns.Sell:GetField(sellForm, "quantity").value == 6)
    ns.UI.sellForm:Key("l")
    ns.UI.sellForm:Key("h")
    check("h and l do not adjust quantity", ns.Sell:GetField(sellForm, "quantity").value == 6)
    ns.Sell:SetField(sellForm, "quantity", 1)
    ns.UI.sellForm:Key("-")
    check("quantity stops at one", ns.Sell:GetField(sellForm, "quantity").value == 1)
    local maximumQuantity = ns.Sell:GetField(sellForm, "quantity").max
    ns.Sell:SetField(sellForm, "quantity", maximumQuantity)
    ns.UI.sellForm:Key("+")
    check("quantity stops at the available amount", ns.Sell:GetField(sellForm, "quantity").value == maximumQuantity)

    sellForm.selected = 1
    ns.Sell:SetField(sellForm, "quantity", 5)
    ns.UI.sellForm:Render()
    fields[1].__scripts.OnMouseWheel(fields[1], 1)
    check(
        "wheel over quantity adjusts the hovered row without selecting it",
        ns.Sell:GetField(sellForm, "quantity").value == 6 and sellForm.selected == 1
    )
    fields[1].__scripts.OnMouseWheel(fields[1], -1)
    check("wheel down over quantity lowers by one", ns.Sell:GetField(sellForm, "quantity").value == 5)
    ns.Sell:SetField(sellForm, "quantity", 1)
    fields[1].__scripts.OnMouseWheel(fields[1], -1)
    check("wheel quantity stops at one", ns.Sell:GetField(sellForm, "quantity").value == 1)
    ns.Sell:SetField(sellForm, "quantity", maximumQuantity)
    fields[1].__scripts.OnMouseWheel(fields[1], 1)
    check("wheel quantity stops at available", ns.Sell:GetField(sellForm, "quantity").value == maximumQuantity)

    sellForm.selected = 1
    ns.Sell:SetField(sellForm, "duration", 1)
    ns.UI.sellForm:Render()
    fields[2].__scripts.OnMouseWheel(fields[2], 1)
    check(
        "wheel over duration steps up without selecting it",
        ns.Sell:GetField(sellForm, "duration").value == 2 and sellForm.selected == 1
    )
    durationOptions[2].__scripts.OnMouseWheel(durationOptions[2], 1)
    check("wheel over duration option steps to 24h", ns.Sell:GetField(sellForm, "duration").value == 3)
    durationOptions[3].__scripts.OnMouseWheel(durationOptions[3], 1)
    check("wheel duration stops at 24h", ns.Sell:GetField(sellForm, "duration").value == 3)
    durationOptions[1].__scripts.OnMouseWheel(durationOptions[1], -1)
    durationOptions[1].__scripts.OnMouseWheel(durationOptions[1], -1)
    check("wheel duration steps down to 2h", ns.Sell:GetField(sellForm, "duration").value == 1)
    durationOptions[1].__scripts.OnMouseWheel(durationOptions[1], -1)
    check("wheel duration stops at 2h", ns.Sell:GetField(sellForm, "duration").value == 1)

    ns.Sell:SetField(sellForm, "unitPrice", 5)
    sellForm.priceTouched = false
    sellForm.priceSource = "vendor"
    ns.UI.sellForm:Render()
    fields[3].__scripts.OnMouseWheel(fields[3], 1)
    check(
        "wheel over price raises by 1c and marks it manual without selecting it",
        ns.Sell:GetField(sellForm, "unitPrice").value == 6
            and sellForm.priceTouched == true
            and sellForm.priceSource == "manual"
            and sellForm.selected == 1
    )
    fields[3].__scripts.OnMouseWheel(fields[3], -1)
    check("wheel down over price lowers by 1c", ns.Sell:GetField(sellForm, "unitPrice").value == 5)
    ns.Sell:SetField(sellForm, "unitPrice", 0)
    fields[3].__scripts.OnMouseWheel(fields[3], -1)
    check("wheel price stops at zero", ns.Sell:GetField(sellForm, "unitPrice").value == 0)
    fields[3].__scripts.OnMouseWheel(fields[3], 1)
    check("wheel raises zero price by 1c", ns.Sell:GetField(sellForm, "unitPrice").value == 1)

    sellForm.selected = 1
    ns.UI.sellForm:Key("s")
    check("s selects the next sell field", sellForm.selected == 2, sellForm.selected)
    ns.UI.sellForm:Key("w")
    check("w selects the previous sell field", sellForm.selected == 1, sellForm.selected)

    ns.Sell:SetField(sellForm, "quantity", 5)
    ns.Sell:SetField(sellForm, "duration", 2)
    ns.Sell:SetField(sellForm, "unitPrice", 5)
    local savedPosting = ns.Sell.posting
    ns.Sell.posting = true
    fields[1].__scripts.OnMouseWheel(fields[1], 1)
    fields[2].__scripts.OnMouseWheel(fields[2], 1)
    fields[3].__scripts.OnMouseWheel(fields[3], 1)
    ns.UI.sellForm.priceParts[3][1].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][1], 1)
    ns.UI.sellForm.priceParts[3][2].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][2], 1)
    ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][3], 1)
    check(
        "wheel adjustments are ignored while posting",
        ns.Sell:GetField(sellForm, "quantity").value == 5
            and ns.Sell:GetField(sellForm, "duration").value == 2
            and ns.Sell:GetField(sellForm, "unitPrice").value == 5
    )
    ns.Sell.posting = savedPosting
    ns.Sell:SetField(sellForm, "quantity", maximumQuantity)
    ns.Sell:SetField(sellForm, "duration", 3)
end
ns.Sell:SetField(sellForm, "unitPrice", 1200)
sellForm.selected = 3
ns.UI.sellForm.priceFocusManual = false
ns.UI.sellForm:Render()
ns.UI.sellForm:Key("i")
check("i enters inline price input", ns.UI.sellForm.input ~= nil and not ns.UI:IsPromptOpen())
ns.UI.sellForm:Key("Esc")
ns.UI.sellForm:Key("e")
check("e enters inline price input", ns.UI.sellForm.input ~= nil and not ns.UI:IsPromptOpen())
ns.UI.sellForm:Key("Esc")
check(
    "sell form exposes enabled post and close buttons",
    ns.UI.sellForm.postButton.label:GetText() == "Post Auction"
        and ns.UI.sellForm.cancelButton.label:GetText() == "Close"
        and not ns.UI.sellForm.postButton.disabled
        and not ns.UI.sellForm.cancelButton.disabled
)
calls.postCommodity = nil
ns.UI.frame:ProtectedClick("post")
check("post button posts without confirmation", not ns.UI.confirm:IsShown() and calls.postCommodity ~= nil)
check("commodity post sent", calls.postCommodity ~= nil)
check(
    "commodity post duration",
    calls.postCommodity and calls.postCommodity.duration == 3,
    calls.postCommodity and calls.postCommodity.duration
)
check(
    "commodity post price",
    calls.postCommodity and calls.postCommodity.unitPrice == 1200,
    calls.postCommodity and calls.postCommodity.unitPrice
)
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("sell form closed after post", not ns.UI.sellForm:IsShown())

rowMouseDown(1, "RightButton")
check(
    "right click in Sell opens the posting form",
    ns.UI.sellForm:IsShown() and ns.UI.state.mode == "SELLFORM" and ns.Sell:GetForm() ~= nil,
    ns.UI.state.mode
)
check("right click in Sell selects the clicked bag row", ns.UI.state.cursor == 1, ns.UI.state.cursor)
check(
    "sell post button uses the secure macro overlay",
    ns.UI.sellForm.postButton:GetObjectType() == "Button"
        and ns.UI.sellForm.postButton.__template == "InsecureActionButtonTemplate"
        and ns.UI.sellForm.postButton:GetAttribute("type") == "macro"
        and ns.UI.sellForm.postButton:GetAttribute("useOnKeyDown") == false
        and ns.UI.sellForm.postButton:GetAttribute("macrotext")
            == '/run ActionHouseVimFrame:ProtectedClick("post")'
        and ns.UI.sellForm.postButton.__clicks
        and ns.UI.sellForm.postButton.__clicks[1] == "LeftButtonUp"
        and ns.UI.sellForm.postButton.__scripts.OnClick == nil
        and ns.UI.sellForm.postButton:GetFrameLevel() > ns.UI.sellForm.frame:GetFrameLevel()
)
check(
    "sell cancel button is a normal clickable button",
    ns.UI.sellForm.cancelButton:GetObjectType() == "Button"
        and rawget(ns.UI.sellForm.cancelButton, "__template") == nil
        and ns.UI.sellForm.cancelButton.__clicks
        and ns.UI.sellForm.cancelButton.__clicks[1] == "LeftButtonUp"
        and type(ns.UI.sellForm.cancelButton.__scripts.OnClick) == "function"
        and ns.UI.sellForm.cancelButton:GetFrameLevel() > ns.UI.sellForm.frame:GetFrameLevel()
)
ns.UI.sellForm.cancelButton.__scripts.OnClick(ns.UI.sellForm.cancelButton, "RightButton")
check("right click sell close button is ignored", ns.UI.sellForm:IsShown())
ns.UI.sellForm.cancelButton.__scripts.OnClick(ns.UI.sellForm.cancelButton, "LeftButton")
check("sell close button closes the form", not ns.UI.sellForm:IsShown() and ns.UI.state.mode == "NORMAL")

rowMouseDown(1, "RightButton")
check("right click reopens sell form for middle click", ns.UI.sellForm:IsShown())
for _, handler in ipairs((ns.UI.sellForm.frame.__hooks and ns.UI.sellForm.frame.__hooks.OnMouseDown) or {}) do
    handler(ns.UI.sellForm.frame, "MiddleButton")
end
check(
    "middle click closes sell form",
    not ns.UI.sellForm:IsShown() and ns.UI.state.mode == "NORMAL",
    ns.UI.state.mode
)

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
ownSellForm = ns.Sell:GetForm()
commodityResults[1].containsOwnerItem = true
ns.Manage:BuildOwnedRows()
ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check(
    "own listing is not undercut",
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value == 1150,
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value
)
table.insert(ownedResults, {
    auctionID = 399,
    itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
    itemLink = "item:2770",
    quantity = 10,
    bidAmount = 0,
    buyoutAmount = 1150,
    timeLeftSeconds = 3600,
    status = 0,
    bidder = nil,
})
commodityResults[1].quantity = 30
ns.Manage:BuildOwnedRows()
ns.Sell:RequestPrice(ownSellForm)
ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check(
    "competitive own listing undercuts by one copper",
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value == 1149,
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value
)
check(
    "competitive own listing has distinct price label",
    ownSellForm and ns.Sell:GetPriceLabel(ownSellForm) == "competitive own listing - 1c",
    ownSellForm and ns.Sell:GetPriceLabel(ownSellForm)
)
table.remove(ownedResults)
commodityResults[1].quantity = 20

table.insert(ownedResults, {
    auctionID = 398,
    itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
    itemLink = "item:2770",
    quantity = 30,
    bidAmount = 0,
    buyoutAmount = 1150,
    timeLeftSeconds = 3600,
    status = 0,
    bidder = nil,
})
commodityResults[1].quantity = 30
ns.Manage:BuildOwnedRows()
ns.Sell:RequestPrice(ownSellForm)
ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check(
    "own bucket with no other seller does not undercut",
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value == 1150,
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value
)
check(
    "uncontested own listing keeps own listing label",
    ownSellForm and ns.Sell:GetPriceLabel(ownSellForm) == "own listing",
    ownSellForm and ns.Sell:GetPriceLabel(ownSellForm)
)
table.remove(ownedResults)
commodityResults[1].quantity = 20
commodityResults[1].containsOwnerItem = false
ns.Manage:BuildOwnedRows()
ns.UI.sellForm:Hide()

ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
itemSellForm = ns.Sell:GetForm()
check("item sell form", itemSellForm ~= nil and itemSellForm.commodity == false)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
check("auto item bid", ns.Sell:GetField(itemSellForm, "bid").value == 100000)
check(
    "auto item buyout undercuts",
    ns.Sell:GetField(itemSellForm, "buyout").value == 299999,
    ns.Sell:GetField(itemSellForm, "buyout").value
)
table.insert(ownedResults, {
    auctionID = 397,
    itemKey = { itemID = 2771, itemLevel = 32, itemSuffix = 0, battlePetSpeciesID = 0 },
    itemLink = "item:2771",
    quantity = 1,
    bidAmount = 100000,
    buyoutAmount = 300000,
    timeLeftSeconds = 3600,
    status = 0,
    bidder = nil,
})
itemResults[1].containsOwnerItem = true
itemResults[1].quantity = 2
ns.Manage:BuildOwnedRows()
ns.Sell:RequestPrice(itemSellForm)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
check(
    "competitive own item stack undercuts by one copper",
    ns.Sell:GetField(itemSellForm, "buyout").value == 299999,
    ns.Sell:GetField(itemSellForm, "buyout").value
)
itemResults[1].quantity = 1
ns.Sell:RequestPrice(itemSellForm)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
check(
    "uncontested own item stack matches own price",
    ns.Sell:GetField(itemSellForm, "buyout").value == 300000,
    ns.Sell:GetField(itemSellForm, "buyout").value
)
table.remove(ownedResults)
itemResults[1].containsOwnerItem = false
ns.Manage:BuildOwnedRows()
ns.Sell:RequestPrice(itemSellForm)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
itemSellForm.selected = 3
ns.UI.sellForm.priceFocusManual = false
ns.UI.sellForm:Render()
check("starting bid starts at first non-zero gold", ns.UI.sellForm.priceFocus == "gold")
ns.UI.sellForm:Key("+")
check("plus raises focused bid gold by 1g", ns.Sell:GetField(itemSellForm, "bid").value == 110000)
ns.UI.sellForm:Key("-")
check("minus lowers focused bid gold by 1g", ns.Sell:GetField(itemSellForm, "bid").value == 100000)
ns.UI.sellForm:Key("l")
ns.UI.sellForm:Key("l")
ns.UI.sellForm:Key("-")
check("minus lowers focused bid copper by 1c", ns.Sell:GetField(itemSellForm, "bid").value == 99999)
ns.UI.sellForm:Key("+")
check("plus raises focused bid copper by 1c", ns.Sell:GetField(itemSellForm, "bid").value == 100000)
itemSellForm.selected = 4
ns.UI.sellForm.priceFocus = "copper"
ns.UI.sellForm.priceFocusManual = true
ns.UI.sellForm:Render()
ns.UI.sellForm:Key("-")
check("minus lowers buyout copper by 1c", ns.Sell:GetField(itemSellForm, "buyout").value == 299998)
ns.UI.sellForm:Key("+")
check("plus raises buyout copper by 1c", ns.Sell:GetField(itemSellForm, "buyout").value == 299999)
itemSellForm.selected = 1
ns.Sell:SetField(itemSellForm, "buyout", 300000)
postItemNeedsConfirmation = true
ns.UI.sellForm:Key("Enter")
postItemNeedsConfirmation = false
check("item post sent", calls.postItem ~= nil)
check("item post not confirmed by addon", calls.confirmPostItem == nil)
check("item post handed to confirmation frame", calls.cachePendingPost ~= nil)
check("item post no confirmation overlay", not ns.UI.confirm:IsShown())
check(
    "item post cache duration matches",
    calls.cachePendingPost and calls.postItem and calls.cachePendingPost.duration == calls.postItem.duration,
    calls.cachePendingPost and calls.cachePendingPost.duration
)
check(
    "item post cache quantity matches",
    calls.cachePendingPost and calls.postItem and calls.cachePendingPost.quantity == calls.postItem.quantity,
    calls.cachePendingPost and calls.cachePendingPost.quantity
)
check(
    "item post cache bid matches",
    calls.cachePendingPost and calls.postItem and calls.cachePendingPost.bid == calls.postItem.bid,
    calls.cachePendingPost and calls.cachePendingPost.bid
)
check(
    "item post cache buyout matches",
    calls.cachePendingPost and calls.postItem and calls.cachePendingPost.buyout == calls.postItem.buyout,
    calls.cachePendingPost and calls.cachePendingPost.buyout
)
check("item post duration", calls.postItem and calls.postItem.duration == 3, calls.postItem and calls.postItem.duration)
check("item post buyout", calls.postItem and calls.postItem.buyout == 300000, calls.postItem and calls.postItem.buyout)
check("item sell form waiting on client", ns.UI.sellForm:IsShown())
check(
    "item post confirm notify",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Confirm", 1, true) ~= nil,
    ns.UI.messageText
)
singleProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "single post progress shows confirming row",
    #singleProgress == 1
        and singleProgress[1].index == 1
        and singleProgress[1].total == 1
        and singleProgress[1].status == "posting"
        and singleProgress[1].confirmationRequired == true
        and singleProgress[1].label == "confirming",
    singleProgress[1] and singleProgress[1].label
)
check(
    "single post progress footer",
    type(ns.UI.sellForm.footer:GetText()) == "string"
        and ns.UI.sellForm.footer:GetText():find("Confirm posting in Blizzard's dialog", 1, true) ~= nil,
    ns.UI.sellForm.footer:GetText()
)
check(
    "single post progress title is singular",
    type((ns.UI.sellForm.progressState or {}).title) == "string"
        and (ns.UI.sellForm.progressState or {}).title:find("1 stack, 1 item", 1, true) ~= nil,
    (ns.UI.sellForm.progressState or {}).title
)
check(
    "indeterminate post has no progress bar or animation",
    not ns.UI.sellForm.progressBar:IsShown()
        and (ns.UI.sellForm.progressState or {}).fraction == 0
        and not (ns.UI.sellForm.progressState or {}).hasProgress
        and ns.UI.sellForm.frame:GetScript("OnUpdate") == nil
)
do
    local progressBeforeTheme = ns.UI.sellForm.progressState
    ns.UI.sellForm:ApplyTheme()
    check("apply theme refreshes active post progress", ns.UI.sellForm.progressState ~= progressBeforeTheme)
end
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("item sell form closed", not ns.UI.sellForm:IsShown())
check("single progress clears on close", #(ns.UI.sellForm.progressSnapshot or {}) == 0)

-- Item click flow: edit fields by click, click Post, then confirm with Enter.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
itemSellForm = ns.Sell:GetForm()
check("item click flow form", itemSellForm ~= nil and itemSellForm.commodity == false)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
ns.UI.sellForm.fields[3].__scripts.OnMouseDown(ns.UI.sellForm.fields[3], "LeftButton")
check(
    "clicking item starting bid starts inline input",
    ns.UI.sellForm.input ~= nil and not ns.UI:IsPromptOpen() and itemSellForm.selected == 3
)
ns.UI.sellForm:Key("2")
ns.UI.sellForm:Key("Enter")
check(
    "item field inline input saves and keeps catcher focus",
    ns.Sell:GetField(itemSellForm, "bid").value == 20000
        and ns.UI.sellForm.input == nil
        and keyboardFocus == ns.UI.catcher,
    tostring(keyboardFocus)
)
ns.UI.sellForm.fields[4].__scripts.OnMouseDown(ns.UI.sellForm.fields[4], "LeftButton")
ns.UI.sellForm:Key("3")
ns.UI.sellForm:Key("0")
ns.UI.sellForm:Key("Tab")
ns.UI.sellForm:Key("0")
ns.UI.sellForm:Key("Tab")
ns.UI.sellForm:Key("0")
ns.UI.sellForm:Key("Enter")
check(
    "buyout inline input saves all three typed values",
    not ns.UI:IsPromptOpen()
        and ns.UI.sellForm.input == nil
        and ns.Sell:GetField(itemSellForm, "buyout").value == 300000
        and keyboardFocus == ns.UI.catcher,
    tostring(keyboardFocus)
)
calls.postItem = nil
postItemNeedsConfirmation = true
ns.UI.frame:ProtectedClick("post")
postItemNeedsConfirmation = false
check("item click flow Post posts item", calls.postItem ~= nil, calls.postItem and calls.postItem.buyout)
check("item click flow buyout value", calls.postItem and calls.postItem.buyout == 300000, calls.postItem and calls.postItem.buyout)
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("item click flow closes form", not ns.UI.sellForm:IsShown())

-- Hiding the form also clears any open field prompt.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
ns.UI.sellForm.fields[4].__scripts.OnMouseDown(ns.UI.sellForm.fields[4], "LeftButton")
check("sell form hide setup input open", ns.UI.sellForm.input ~= nil)
ns.UI.sellForm:Hide()
check("sell form hide clears field input", ns.UI.sellForm.input == nil and not ns.UI.sellForm:IsShown())

autoPopulatePrice = false
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
offSellForm = ns.Sell:GetForm()
check("auto price off leaves price empty", offSellForm and ns.Sell:GetField(offSellForm, "unitPrice").value == 0)
check("auto price off has no query", offSellForm and offSellForm.priceQueryToken == nil)
ns.UI.sellForm:Hide()
autoPopulatePrice = true

savedGetMoney = GetMoney

ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
depositSellForm = ns.Sell:GetForm()
check("deposit test item form", depositSellForm ~= nil and depositSellForm.commodity == false)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
calls.postItem = nil
GetMoney = function()
    return 500
end
ns.UI.sellForm:Key("Enter")
check("deposit shortfall refuses item post", calls.postItem == nil)
check(
    "deposit shortfall message names deposit",
    type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Not enough gold", 1, true) ~= nil
        and ns.UI.messageText:find("deposit", 1, true) ~= nil,
    ns.UI.messageText
)
GetMoney = savedGetMoney
ns.UI.sellForm:Key("Space")
check("affordable deposit posts item from Space", calls.postItem ~= nil)
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("affordable deposit form closed", not ns.UI.sellForm:IsShown())

ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
noMoneySellForm = ns.Sell:GetForm()
check("missing money item form", noMoneySellForm ~= nil and noMoneySellForm.commodity == false)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
calls.postItem = nil
GetMoney = nil
ns.UI.sellForm:Key("Enter")
check("missing money still posts item", calls.postItem ~= nil)
GetMoney = savedGetMoney
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("missing money form closed", not ns.UI.sellForm:IsShown())

savedItemInfo = C_Item.GetItemInfo
vendorPrice = 400000
C_Item.GetItemInfo = function(value)
    if value == "|cff0070dd|Hitem:2771::::::::::|h[Test Item]|h|r" then
        return "Test Item", nil, 1, 1, 1, "Trade Goods", "Metal & Stone", 20, "", nil, vendorPrice, vendorPrice
    end
    return savedItemInfo(value)
end

vendorPostCount = 0
savedPostItem = C_AuctionHouse.PostItem
C_AuctionHouse.PostItem = function(...)
    vendorPostCount = vendorPostCount + 1
    return savedPostItem(...)
end


vendorForm = openVendorWarningItemForm()
check("vendor warning item form", vendorForm ~= nil and vendorForm.commodity == false)
ns.Sell:SetField(vendorForm, "buyout", 300000)
vendorPostCount = 0
ns.UI.sellForm:Key("Enter")
warningText = ns.UI.confirm.text:GetText()
check("vendor warning confirm shown", ns.UI.confirm:IsShown())
check("vendor warning blocks item post", vendorPostCount == 0, vendorPostCount)
check(
    "vendor warning text says vendor pays",
    type(warningText) == "string" and warningText:find("Vendor pays", 1, true) ~= nil,
    warningText
)
check(
    "vendor warning text says cut",
    type(warningText) == "string" and warningText:find("cut", 1, true) ~= nil,
    warningText
)
check("vendor warning keeps form open", ns.UI.sellForm:IsShown())
ns.UI.confirm:Resolve(true)
check("vendor warning accepted posts once", vendorPostCount == 1, vendorPostCount)
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")

vendorForm = openVendorWarningItemForm()
check("vendor warning refused item form", vendorForm ~= nil and vendorForm.commodity == false)
ns.Sell:SetField(vendorForm, "buyout", 300000)
vendorPostCount = 0
ns.UI.sellForm:Key("Enter")
check("vendor warning second confirm shown", ns.UI.confirm:IsShown())
ns.UI.confirm:Resolve(false)
check("vendor warning refused posts nothing", vendorPostCount == 0, vendorPostCount)
check("vendor warning refused keeps form open", ns.UI.sellForm:IsShown())

vendorPrice = 1000
ns.UI.sellForm:Key("Enter")
check(
    "vendor below auction net posts without confirm",
    vendorPostCount == 1 and not ns.UI.confirm:IsShown(),
    vendorPostCount
)
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")

C_Item.GetItemInfo = savedItemInfo
C_AuctionHouse.PostItem = savedPostItem

sellBatchEnabled = true
ns.UI:SetTab("sell")
check("batch sell rows", ns.UI.state:GetRowCount() == 4, ns.UI.state:GetRowCount())
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(4)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
check("mixed batch rejected", not ns.UI.sellForm:IsShown() and ns.Sell:GetForm() == nil)
check(
    "mixed batch message",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("same item", 1, true) ~= nil,
    ns.UI.messageText
)

ns.UI.state:SetSearch("Copper Ore")
check("filtered copper rows", ns.UI.state:GetRowCount() == 3, ns.UI.state:GetRowCount())
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
ns.Keymap:OnKey("Enter", "ENTER")
check("batch form shown from Enter", ns.UI.sellForm:IsShown())
batchForm = ns.Sell:GetForm()
check("batch stacks", batchForm ~= nil and #batchForm.stacks == 3, batchForm and #batchForm.stacks)
check("batch total qty", ns.Sell:GetFormQuantity(batchForm) == 47, ns.Sell:GetFormQuantity(batchForm))
batchQuantityField = ns.Sell:GetField(batchForm, "quantity")
check(
    "batch quantity field defaults to total",
    batchQuantityField ~= nil and batchQuantityField.value == 47 and batchQuantityField.max == 47,
    batchQuantityField and batchQuantityField.value
)
check("batch deposit sum", ns.Sell:GetDeposit(batchForm) == 1500, ns.Sell:GetDeposit(batchForm))
batchHeader = ns.UI.sellForm.itemLine:GetText()
check(
    "batch header shows stacks",
    type(batchHeader) == "string" and batchHeader:find("3 stacks", 1, true) ~= nil,
    batchHeader
)
ns.Sell:SetField(batchForm, "unitPrice", 1200)
check("batch total expected", ns.Sell:GetTotal(batchForm) == 56400, ns.Sell:GetTotal(batchForm))
batchForm.selected = 2
ns.UI.sellForm:Render()

calls.postCommodities = {}
ns.UI.sellForm:Key("Enter")
check("batch single post sent", #(calls.postCommodities or {}) == 1, calls.postCommodities and #calls.postCommodities)
check(
    "batch post passes total quantity",
    calls.postCommodities
        and calls.postCommodities[1].quantity == 47
        and calls.postCommodities[1].duration == 3
        and calls.postCommodities[1].unitPrice == 1200
        and calls.postCommodities[1].location.slot == 1,
    calls.postCommodities and calls.postCommodities[1].quantity
)
check("batch form stays open", ns.UI.sellForm:IsShown() and ns.Sell:IsPosting())
check(
    "sell buttons lock and offer cancel while batch posting",
    ns.UI.sellForm.postButton.disabled
        and ns.UI.sellForm.postButton.label:GetText() == "Posting..."
        and not ns.UI.sellForm.cancelButton.disabled
        and ns.UI.sellForm.cancelButton.label:GetText() == "Cancel Remaining"
)
ns.UI.sellForm.fields[1].__scripts.OnMouseDown(ns.UI.sellForm.fields[1], "LeftButton")
check("clicking a sell field is ignored while posting", not ns.UI:IsPromptOpen())
ns.UI.sellForm.durationOptions[1].__scripts.OnMouseDown(ns.UI.sellForm.durationOptions[1], "LeftButton")
check(
    "clicking a duration option is ignored while posting",
    ns.Sell:GetField(batchForm, "duration").value == 3
        and ns.Sell:GetField(batchForm, "unitPrice").value == 1200
)
ns.UI.sellForm:Key("h")
ns.UI.sellForm:Key("l")
check(
    "h and l are ignored while posting",
    ns.Sell:GetField(batchForm, "duration").value == 3
        and ns.Sell:GetField(batchForm, "unitPrice").value == 1200
)
check(
    "batch progress message",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("stack 1 of 3", 1, true) ~= nil,
    ns.UI.messageText
)
check("batch progress panel shown", ns.UI.sellForm.progress:IsShown())
firstBatchProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "batch progress shows active and pending stacks",
    #firstBatchProgress == 3
        and firstBatchProgress[1].status == "posting"
        and firstBatchProgress[2].status == "pending"
        and firstBatchProgress[3].status == "pending",
    firstBatchProgress[2] and firstBatchProgress[2].status
)
check(
    "batch progress footer has cancel hint",
    type(ns.UI.sellForm.footer:GetText()) == "string"
        and ns.UI.sellForm.footer:GetText():find("Sending to auction house", 1, true) ~= nil
        and ns.UI.sellForm.footer:GetText():find("Esc cancel remaining", 1, true) ~= nil,
    ns.UI.sellForm.footer:GetText()
)
check(
    "sending batch shows no fake progress bar",
    not ns.UI.sellForm.progressBar:IsShown()
        and (ns.UI.sellForm.progressState or {}).fraction == 0
        and ns.UI.sellForm.frame:GetScript("OnUpdate") == nil
)
progressMessageBefore = ns.UI.messageText
batchSelectedBefore = batchForm.selected
ns.UI.sellForm:Key("Enter")
ns.UI.sellForm:Key("p")
ns.UI.frame:ProtectedClick("post")
check(
    "disabled post macro does not send extra stack",
    #(calls.postCommodities or {}) == 1,
    #calls.postCommodities
)
check("repeat enter does not send extra stack", #(calls.postCommodities or {}) == 1, #calls.postCommodities)
check("repeat enter keeps progress message", ns.UI.messageText == progressMessageBefore, ns.UI.messageText)
ns.UI.sellForm:Key("i")
check("edit blocked while posting", not ns.UI:IsPromptOpen())
ns.UI.sellForm:Key("-")
check(
    "adjust blocked while posting",
    ns.Sell:GetField(batchForm, "quantity").value == 47,
    ns.Sell:GetField(batchForm, "quantity").value
)
ns.UI.sellForm:Key("j")
check("navigation blocked while posting", batchForm.selected == batchSelectedBefore, batchForm.selected)
ns.UI.sellForm:Key("q")
check("q blocked while posting", ns.UI.sellForm:IsShown())

ns.Sell:OnEvent("AUCTION_MULTISELL_START")
check("multisell start sends no extra post", #(calls.postCommodities or {}) == 1, #calls.postCommodities)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 20, 47)
check("multisell progress sends no extra post", #(calls.postCommodities or {}) == 1, #calls.postCommodities)
secondBatchProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "multisell progress marks first posted and second active",
    #secondBatchProgress == 3
        and secondBatchProgress[1].status == "posted"
        and secondBatchProgress[2].status == "posting"
        and secondBatchProgress[3].status == "pending",
    secondBatchProgress[2] and secondBatchProgress[2].status
)
multisellProgressState = (ns.UI.sellForm.progressState or {})
check(
    "multisell bar reflects reported progress",
    ns.UI.sellForm.progressBar:IsShown()
        and multisellProgressState.hasProgress
        and math.abs(multisellProgressState.fraction - (20 / 47)) < 0.0001
        and math.abs(
            ns.UI.sellForm.progressBarFill:GetWidth()
                - math.floor(ns.UI.sellForm.progressBar:GetWidth() * (20 / 47))
        ) < 0.01,
    tostring(multisellProgressState.fraction) .. "/" .. tostring(ns.UI.sellForm.progressBarFill:GetWidth())
)
check(
    "batch footer advances to second stack",
    type(ns.UI.sellForm.footer:GetText()) == "string"
        and ns.UI.sellForm.footer:GetText():find("Posting stack 2 of 3", 1, true) ~= nil,
    ns.UI.sellForm.footer:GetText()
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 40, 47)
thirdBatchProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "multisell progress marks first two posted",
    #thirdBatchProgress == 3
        and thirdBatchProgress[1].status == "posted"
        and thirdBatchProgress[2].status == "posted"
        and thirdBatchProgress[3].status == "posting",
    thirdBatchProgress[3] and thirdBatchProgress[3].status
)
check("batch still posting before last event", ns.Sell:IsPosting() and ns.UI.sellForm:IsShown())
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 47, 47)
check("batch complete closes form", not ns.Sell:IsPosting() and not ns.UI.sellForm:IsShown())
check("batch progress hides on close", not ns.UI.sellForm.progress:IsShown())
check(
    "batch complete message",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("3 stacks posted", 1, true) ~= nil,
    ns.UI.messageText
)
check(
    "batch complete sends only one post",
    #(calls.postCommodities or {}) == 1,
    calls.postCommodities and #calls.postCommodities
)

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
reducedForm = ns.Sell:GetForm()
check(
    "batch rejects quantity over max",
    not ns.Sell:SetField(reducedForm, "quantity", 48),
    ns.Sell:GetField(reducedForm, "quantity").value
)
check(
    "batch rejects zero quantity",
    not ns.Sell:SetField(reducedForm, "quantity", 0),
    ns.Sell:GetField(reducedForm, "quantity").value
)
check("batch accepts reduced quantity", ns.Sell:SetField(reducedForm, "quantity", 25) == true)
reducedStacks = ns.Sell:GetFormStacks(reducedForm)
check(
    "batch allocates reduced quantity across stacks",
    #reducedStacks == 2 and reducedStacks[1].quantity == 20 and reducedStacks[2].quantity == 5,
    reducedStacks[1] and reducedStacks[1].quantity .. "/" .. tostring(reducedStacks[2] and reducedStacks[2].quantity)
)
check("reduced batch deposit sum", ns.Sell:GetDeposit(reducedForm) == 1000, ns.Sell:GetDeposit(reducedForm))
ns.Sell:SetField(reducedForm, "unitPrice", 1200)
ns.UI.sellForm:Render()
check("reduced batch total expected", ns.Sell:GetTotal(reducedForm) == 30000, ns.Sell:GetTotal(reducedForm))
reducedHeader = ns.UI.sellForm.itemLine:GetText()
check(
    "reduced batch header shows effective stacks",
    type(reducedHeader) == "string"
        and reducedHeader:find("2 stacks", 1, true) ~= nil
        and reducedHeader:find("25 items", 1, true) ~= nil,
    reducedHeader
)
calls.postCommodities = {}
ns.UI.sellForm:Key("Enter")
check(
    "reduced batch sends one post with reduced total",
    #(calls.postCommodities or {}) == 1 and calls.postCommodities[1].quantity == 25,
    calls.postCommodities and calls.postCommodities[1] and calls.postCommodities[1].quantity
)
check(
    "reduced batch progress uses effective count",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("stack 1 of 2", 1, true) ~= nil,
    ns.UI.messageText
)
reducedProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "reduced batch progress shows only effective stacks",
    #reducedProgress == 2 and reducedProgress[1].quantity == 20 and reducedProgress[2].quantity == 5,
    reducedProgress[1] and reducedProgress[1].quantity
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 20, 25)
reducedMidProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "reduced multisell progress marks first stack posted",
    #reducedMidProgress == 2 and reducedMidProgress[1].status == "posted" and reducedMidProgress[2].status == "posting",
    reducedMidProgress[2] and reducedMidProgress[2].status
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 25, 25)
check("reduced batch closes form", not ns.Sell:IsPosting() and not ns.UI.sellForm:IsShown())
check(
    "reduced batch complete message",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("2 stacks posted", 1, true) ~= nil,
    ns.UI.messageText
)
check(
    "reduced batch sends no extra post",
    #(calls.postCommodities or {}) == 1,
    calls.postCommodities and #calls.postCommodities
)

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
cancelForm = ns.Sell:GetForm()
ns.Sell:SetField(cancelForm, "unitPrice", 1200)
calls.postCommodities = {}
calls.cancelSell = nil
ns.UI.sellForm:Key("Enter")
check("cancel batch sends one post", #(calls.postCommodities or {}) == 1, #calls.postCommodities)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 20, 47)
check("cancel batch progress one posted", #(ns.UI.sellForm.progressSnapshot or {}) == 3)
ns.UI.sellForm:Key("Esc")
check("esc calls CancelSell", calls.cancelSell == true)
check("esc closes cancelled batch", not ns.Sell:IsPosting() and not ns.UI.sellForm:IsShown())
check(
    "cancel reports partial post",
    type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Posted 1 of 3 stacks; remaining cancelled.", 1, true) ~= nil,
    ns.UI.messageText
)
ns.UI.sellForm:Key("Enter")
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("cancel sends no remaining stacks", #(calls.postCommodities or {}) == 1, #calls.postCommodities)

do
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    ns.UI.state:SetCursor(3)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("post")
    local clickCancelForm = ns.Sell:GetForm()
    ns.Sell:SetField(clickCancelForm, "unitPrice", 1200)
    calls.postCommodities = {}
    calls.cancelSell = nil
    ns.UI.frame:ProtectedClick("post")
    check(
        "post button starts a batch post",
        #(calls.postCommodities or {}) == 1 and ns.Sell:IsPosting(),
        calls.postCommodities and #calls.postCommodities
    )
    check(
        "cancel remaining button is enabled after batch post",
        not ns.UI.sellForm.cancelButton.disabled
            and ns.UI.sellForm.cancelButton.label:GetText() == "Cancel Remaining"
    )
    ns.UI.sellForm.cancelButton.__scripts.OnClick(ns.UI.sellForm.cancelButton, "LeftButton")
    check("cancel remaining button calls CancelSell", calls.cancelSell == true)
    check(
        "cancel remaining button closes cancelled batch",
        not ns.Sell:IsPosting() and not ns.UI.sellForm:IsShown()
    )
end

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
partialForm = ns.Sell:GetForm()
ns.Sell:SetField(partialForm, "unitPrice", 1200)
calls.postCommodities = {}
ns.UI.sellForm:Key("Enter")
check(
    "partial failure one post sent",
    #(calls.postCommodities or {}) == 1,
    calls.postCommodities and #calls.postCommodities
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 20, 47)
ns.Sell:OnEvent("UI_ERROR_MESSAGE", "Test failure")
check("partial failure stops posting", not ns.Sell:IsPosting(), tostring(ns.Sell:IsPosting()))
check("partial failure closes form", not ns.UI.sellForm:IsShown())
check(
    "partial failure message",
    type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Test failure", 1, true) ~= nil
        and ns.UI.messageText:find("1 of 3 stacks posted", 1, true) ~= nil,
    ns.UI.messageText
)
check(
    "no more posts after failure",
    #(calls.postCommodities or {}) == 1,
    calls.postCommodities and #calls.postCommodities
)

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
queuedForm = ns.Sell:GetForm()
ns.Sell:SetField(queuedForm, "unitPrice", 1200)
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED")
calls.postCommodities = {}
ns.UI.sellForm:Key("Enter")
check("queued post sends one call", #(calls.postCommodities or {}) == 1, #calls.postCommodities)
queuedState = (ns.UI.sellForm.progressState or {})
check("queued post phase", queuedState.phase == "queued", queuedState.phase)
check(
    "queued post title",
    type(queuedState.title) == "string" and queuedState.title:find("Queued for auction house", 1, true) ~= nil,
    queuedState.title
)
check(
    "queued post footer",
    type(queuedState.footer) == "string" and queuedState.footer:find("Queued for auction house", 1, true) ~= nil,
    queuedState.footer
)
check(
    "queued post has no fake progress bar",
    not ns.UI.sellForm.progressBar:IsShown() and not queuedState.hasProgress and queuedState.fraction == 0
)
queuedRows = (ns.UI.sellForm.progressSnapshot or {})
check("queued post row label", queuedRows[1] and queuedRows[1].label == "queued", queuedRows[1] and queuedRows[1].label)
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_SENT")
sendingState = (ns.UI.sellForm.progressState or {})
check("sent post phase", sendingState.phase == "sending", sendingState.phase)
check(
    "sent post footer",
    type(sendingState.footer) == "string" and sendingState.footer:find("Sending to auction house", 1, true) ~= nil,
    sendingState.footer
)
check(
    "sent post has no fake progress bar",
    not ns.UI.sellForm.progressBar:IsShown() and not sendingState.hasProgress and sendingState.fraction == 0
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 20, 47)
multiState = (ns.UI.sellForm.progressState or {})
check(
    "multisell progress state",
    multiState.phase == "multisell" and multiState.posted == 20 and multiState.totalReported == 47,
    multiState.phase .. " " .. tostring(multiState.posted) .. "/" .. tostring(multiState.totalReported)
)
check(
    "multisell progress title",
    type(multiState.title) == "string" and multiState.title:find("20 / 47", 1, true) ~= nil,
    multiState.title
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 47, 47)
check("queued flow completes", not ns.Sell:IsPosting() and not ns.UI.sellForm:IsShown())
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
ns.Throttle:RefreshReady()

sellBatchEnabled = false
ns.UI.state:SetSearch("")
ns.UI:SetTab("owned")
check(
    "Owned tab hint advertises right click",
    ns.UI.titleBar.hint:GetText():find("right click cancels", 1, true) ~= nil,
    ns.UI.titleBar.hint:GetText()
)
check("owned query sent", calls.queryOwned ~= nil)
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers()
check("owned rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
activeOwned = nil
for index, row in ipairs(ns.UI.state.rows) do
    if row.status == "active" then
        activeOwned = index
    end
end
check("owned active row", activeOwned ~= nil)

-- Owned market status compares live price buckets and removes own listings.
do
    local savedCommodityResults = commodityResults
    local function checkMarket(buckets)
        commodityResults = buckets
        ns.Manage.marketResults = {}
        ns.Manage.marketProbe = nil
        ns.Manage.marketCheckScheduled = false
        ns.UI.state.tab = "owned"
        for _, ownedRow in ipairs(ns.Manage:GetOwnedRows()) do
            if ownedRow.auctionID == 301 then
                ns.Manage:StartMarketProbe(ownedRow)
                break
            end
        end
        ns.Manage:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
        for _, row in ipairs(ns.Manage:GetOwnedRows()) do
            if row.auctionID == 301 then
                return row
            end
        end
    end

    local row = checkMarket({
        { unitPrice = 2000, quantity = 30, containsOwnerItem = true, containsAccountItem = false },
    })
    check(
        "owned row is competitive when another seller matches the price",
        row and row.marketCode == "competitive" and row.marketLabel == "competitive",
        row and row.marketCode
    )
    check(
        "owned details name other quantity at same price",
        row and tostring(row.marketDetail):find("another seller has 10", 1, true) ~= nil,
        row and row.marketDetail
    )
    local cacheKey
    for key, cached in pairs(ns.Manage.marketResults or {}) do
        if cached.buckets then
            cacheKey = key
            break
        end
    end
    local savedCheckedAt = cacheKey and ns.Manage.marketResults[cacheKey].checkedAt
    if cacheKey then
        ns.Manage.marketResults[cacheKey].checkedAt = (GetTime and GetTime() or time()) - 60
    end
    ns.Manage:ApplyOwnedMarket(ns.Manage:GetOwnedRows())
    check(
        "stale market result keeps previous competitive label",
        row and row.marketCode == "competitive",
        row and row.marketCode
    )
    ns.Manage:ResetOwnedMarket()
    check(
        "leaving Owned keeps previous market label",
        row and row.marketCode == "competitive",
        row and row.marketCode
    )
    if cacheKey then
        ns.Manage.marketResults[cacheKey].checkedAt = savedCheckedAt
    end
    ns.Manage:ApplyOwnedMarket(ns.Manage:GetOwnedRows())
    ns.UI:LoadRows(true)
    ns.UI:Refresh()
    local marketIndex
    for index, data in ipairs(ns.UI.state.rows) do
        if data.auctionID == 301 then
            marketIndex = index
        end
    end
    local marketFrame = marketIndex and rowFrameFor(marketIndex)
    check(
        "owned MARKET column shows competitive",
        marketFrame and marketFrame.texts[8]:GetText() == "competitive",
        marketFrame and marketFrame.texts[8]:GetText()
    )

    row = checkMarket({
        { unitPrice = 2000, quantity = 20, containsOwnerItem = true, containsAccountItem = false },
    })
    check("owned row is best deal when bucket is only yours", row and row.marketCode == "best", row and row.marketCode)

    row = checkMarket({
        { unitPrice = 1500, quantity = 5, containsOwnerItem = false, containsAccountItem = false },
        { unitPrice = 2000, quantity = 20, containsOwnerItem = true, containsAccountItem = false },
    })
    check("owned row is undercut by a cheaper other seller", row and row.marketCode == "undercut", row and row.marketCode)
    check("owned undercut names lower price", row and row.marketDetail and row.marketDetail:find("15s", 1, true) ~= nil)

    commodityResults = savedCommodityResults
    ns.Manage.marketResults = {}
    ns.Manage:BuildOwnedRows()
    ns.Manage.marketScan = { active = true, completed = 1, total = 3, paused = true }
    ns.UI:LoadRows(true)
    ns.UI:Refresh()
    check(
        "market scan progress strip shows progress and pause",
        ns.UI.statusBar.left:GetText():find("market scan 1/3", 1, true) ~= nil
            and ns.UI.statusBar.left:GetText():find("paused", 1, true) ~= nil,
        ns.UI.statusBar.left:GetText()
    )
    ns.Manage.marketScan = nil
    ns.UI:Refresh()
    check("market scan strip clears when stopped", ns.UI.statusBar.left:GetText():find("market scan", 1, true) == nil)
end

cancelBeforeRightClick = calls.cancelAuction
rowMouseDown(activeOwned or 1, "RightButton")
check(
    "right click in Owned opens Blizzard cancel popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.CANCEL_AUCTION ~= nil
        and __securePopups.CANCEL_AUCTION.data.auctionID == (ns.UI.state.rows[activeOwned or 1] and ns.UI.state.rows[activeOwned or 1].auctionID)
        and calls.cancelAuction == cancelBeforeRightClick,
    tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
)
SimulatePopupCancel()
check("cancelling Blizzard popup closes it without addon cancel", __securePopups.CANCEL_AUCTION == nil)
do
    local expectedID = ns.UI.state.rows[activeOwned or 1] and ns.UI.state.rows[activeOwned or 1].auctionID
    ns.Keymap:OnKey("Enter", "ENTER")
    check(
        "Enter in Owned opens Blizzard cancel popup",
        __securePopups.CANCEL_AUCTION ~= nil and __securePopups.CANCEL_AUCTION.data.auctionID == expectedID,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulatePopupCancel()
    ns.Keymap:OnKey("Space", "SPACE")
    check(
        "Space in Owned opens Blizzard cancel popup",
        __securePopups.CANCEL_AUCTION ~= nil and __securePopups.CANCEL_AUCTION.data.auctionID == expectedID,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulatePopupCancel()
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    ns.Keymap:OnKey("Enter", "ENTER")
    check(
        "Enter cancels a visual Owned selection through the popup",
        __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == expectedID
            and ns.UI.state.visualAnchor == nil,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulatePopupCancel()
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    ns.Keymap:OnKey("Space", "SPACE")
    check(
        "Space cancels a visual Owned selection through the popup",
        __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == expectedID
            and ns.UI.state.visualAnchor == nil,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulatePopupCancel()
end
ns.UI.state:SetCursor(activeOwned or 1)
ns.UI:Refresh()
ns.UI:PrimaryAction("cancel")
check(
    "owned cancel opens Blizzard popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.CANCEL_AUCTION ~= nil
        and __securePopups.CANCEL_AUCTION.data.auctionID == (ns.UI.state.rows[activeOwned or 1] and ns.UI.state.rows[activeOwned or 1].auctionID)
)
SimulateSecurePopupClick()
check("owned cancel sent", calls.cancelAuction == (ns.UI.state.rows[activeOwned or 1] and ns.UI.state.rows[activeOwned or 1].auctionID), calls.cancelAuction)
ns.Manage:OnEvent("AUCTION_CANCELED", (ns.UI.state.rows[activeOwned or 1] and ns.UI.state.rows[activeOwned or 1].auctionID) or 301)

calls.queryBids = nil
calls.queryBidIDs = nil
ns.UI:SetTab("bids")
check("bids query sent", calls.queryBids ~= nil)
check(
    "bids query sends tracked auction ids",
    calls.queryBidIDs ~= nil and #calls.queryBidIDs == 2 and calls.queryBidIDs[1] == 401 and calls.queryBidIDs[2] == 402,
    calls.queryBidIDs and #calls.queryBidIDs
)
check(
    "bids query has no error message",
    ns.Manage.lastError == nil and type(ns.UI.messageText) == "string" and not ns.UI.messageText:find("failed", 1, true),
    tostring(ns.UI.messageText)
)
ns.Manage:OnEvent("BIDS_UPDATED")
flushTimers()
check("bid rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
outbidIndex = nil
for index, row in ipairs(ns.UI.state.rows) do
    if row.status == "outbid" then
        outbidIndex = index
    end
end
check("outbid row", outbidIndex ~= nil)
ns.UI.state:SetCursor(outbidIndex or 1)
ns.UI:Refresh()
calls.placeBid = nil
ns.UI:PrimaryAction("bid")
check(
    "bid raise confirm uses Blizzard bid popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.BID_AUCTION ~= nil
        and __securePopups.BID_AUCTION.data.auctionID == 402
        and __securePopups.BID_AUCTION.data.bid == 1300
        and calls.placeBid == nil,
    tostring(__securePopups.BID_AUCTION and __securePopups.BID_AUCTION.data.bid)
)
SimulateSecurePopupClick("BID_AUCTION")
check("bid raised", calls.placeBid ~= nil and calls.placeBid.amount == 1300, calls.placeBid and calls.placeBid.amount)
ns.Manage:OnEvent("BIDS_UPDATED")

ns.UI:OnAuctionHouseClosed()
check("closed hides live", not ns.UI:IsShown())

ns.UI:ShowDemo("buy")
check("demo works after live", ns.UI:IsShown() and ns.UI.state.demo)
ns.Commands:Run("b")
check(":b hides ActionHouse", not ns.UI:IsShown())

probeLines = ns.Compat:Probe(false)
check("probe lines", type(probeLines) == "table" and #probeLines > 10, type(probeLines))
check("probe saved", ns.db.probe ~= nil and ns.db.probe.lines ~= nil)

gameTooltip.__shown = false
gameTooltip.__owner = nil
gameTooltip.__link = nil
gameTooltip.__lines = 0

ns.db.autoShow = true
ns.UI:OnAuctionHouseShow()
check("shift setup live", ns.UI:IsShown() and not ns.UI.state.demo)
check("shift setup buy", ns.UI.state.tab == "buy", ns.UI.state.tab)

ns.UI:SetSearch("copper")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("shift buy browse rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
ns.Auction:OnEvent(
    "ITEM_SEARCH_RESULTS_UPDATED",
    { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
)
detailTimeRow = ns.Auction:GetRows()[1]
itemResults[1].timeLeftSeconds = 9000
ns.Auction:BuildRows()
check(
    "item result prefers exact remaining seconds",
    detailTimeRow and ns.Auction:GetRows()[1] and ns.Auction:GetRows()[1].time == "2h",
    ns.Auction:GetRows()[1] and ns.Auction:GetRows()[1].time
)
itemResults[1].timeLeftSeconds = nil
_G.AUCTION_TIME_LEFT3 = "Long"
ns.Auction:BuildRows()
check(
    "item result band maps to 1-based global string",
    ns.Auction:GetRows()[1] and ns.Auction:GetRows()[1].time == "Long",
    ns.Auction:GetRows()[1] and ns.Auction:GetRows()[1].time
)
_G.AUCTION_TIME_LEFT3 = nil
ns.Auction:BuildRows()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
buyShiftRow = ns.UI.state:GetSelected()
check("shift buy row link", buyShiftRow and buyShiftRow.itemLink ~= nil, buyShiftRow and buyShiftRow.itemLink)
buyShiftFrame = ns.UI.list.rowFrames[ns.UI.state.cursor - ns.UI.state.top + 1]
gameTooltip.__shown = false
gameTooltip.__owner = nil
gameTooltip.__link = nil
gameTooltip.__lines = 0
shiftDown = true
ns.UI:UpdateShiftComparison()
check("shift buy tooltip shown", gameTooltip.__shown == true)
check("shift buy tooltip link", gameTooltip.__link == buyShiftRow.itemLink, gameTooltip.__link)
check("shift buy tooltip owner", buyShiftFrame ~= nil and gameTooltip.__owner == buyShiftFrame)
shiftDown = false
ns.UI:UpdateShiftComparison()
check("shift buy tooltip hidden", gameTooltip.__shown == false)
shiftDown = true
ns.UI:OnUpdate(0)
check("shift buy tooltip reshown via update", gameTooltip.__shown == true)
ns.Auction:Back()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
buyUnlinkedRow = ns.UI.state:GetSelected()
check("shift buy unlinked row", buyUnlinkedRow and not buyUnlinkedRow.itemLink)
ns.UI:UpdateShiftComparison()
check("shift buy unlinked no tooltip", gameTooltip.__shown == false and ns.UI.shiftTooltipRow == nil)
check("shift comparison owns update driver", type(ns.UI.frame:GetScript("OnUpdate")) == "function")
shiftDown = false
ns.UI:OnUpdate(0)
check("idle UI releases update driver", ns.UI.frame:GetScript("OnUpdate") == nil)

