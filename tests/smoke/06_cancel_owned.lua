-- Command posting, rules, and repeat -----------------------------------------
do
    local oldBrowse = browseResults
    local oldCommodity = commodityResults
    ns.UI:Hide()
    ns.Actions:OnUIHidden()
    ns.Actions.last = nil
    ns.Actions:ClearRules()
    ns.db.autoShow = true
    ns.db.postRulesEnabled = true
    ns.db.confirm = "always"
    favoriteItemID = nil
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")
    ns.Sell:RefreshBags()
    commodityResults = {
        { auctionID = 601, quantity = 10, unitPrice = 1200, timeLeftSeconds = 3600, owners = { "Seller A" } },
        { auctionID = 602, quantity = 20, unitPrice = 1300, timeLeftSeconds = 7200, owners = { "Seller B" } },
    }
    calls.postItem = nil

    ns.Commands:Run('post 5 "Copper Ore" under 1c 24h')
    local form = ns.Sell:GetForm()
    check("post command opened form", ns.UI.sellForm:IsShown() and form ~= nil)
    check(
        "post command quantity",
        form and ns.Sell:GetField(form, "quantity").value == 5,
        form and ns.Sell:GetField(form, "quantity").value
    )
    check("post command duration", form and ns.Sell:GetField(form, "duration").value == 3)
    check(
        "forever duration label 24h",
        form and ns.Sell:FieldDisplay(ns.Sell:GetField(form, "duration")) == "24h",
        form and ns.Sell:FieldDisplay(ns.Sell:GetField(form, "duration"))
    )
    check("post command did not submit", calls.postItem == nil)
    ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check(
        "post rule undercuts lowest",
        form and ns.Sell:GetField(form, "unitPrice").value == 1199,
        form and ns.Sell:GetField(form, "unitPrice").value
    )
    check(
        "post rule source shown",
        form and ns.Sell:GetPriceLabel(form) == "lowest -1c",
        form and ns.Sell:GetPriceLabel(form)
    )
    check("ruled post submits through sell form", ns.Sell:PostForm(form, true) == true)
    ns.Sell:HandlePostSuccess()
    local rule = ns.Actions:GetRule(2770)
    check("successful ruled post saved rule", rule and rule.pricing.mode == "under" and rule.pricing.amount == 1)
    check("successful ruled post remembered", ns.Actions.last and ns.Actions.last.kind == "post")
    ns.UI:HideSellForm()
    check("post form closed after test", ns.Sell:GetForm() == nil)

    -- A ruled post without an explicit duration remembers the duration actually used.
    ns.Actions:ClearRules()
    ns.charDB.sellDuration = 3
    ns.Commands:Run('post 5 "Copper Ore" under 1c')
    form = ns.Sell:GetForm()
    check(
        "post command uses saved 24h default",
        form and ns.Sell:GetField(form, "duration").value == 3,
        form and ns.Sell:GetField(form, "duration").value
    )
    ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check("ruled post without duration submits", ns.Sell:PostForm(form, true) == true)
    ns.Sell:HandlePostSuccess()
    rule = ns.Actions:GetRule(2770)
    check("rule remembers actual form duration", rule and rule.duration == 3, rule and rule.duration)
    ns.UI:HideSellForm()
    ns.charDB.sellDuration = nil

    check(
        "forever duration labels and indices",
        ns.Sell:DurationLabel(1) == "2h"
            and ns.Sell:DurationLabel(2) == "8h"
            and ns.Sell:DurationLabel(3) == "24h"
            and ns.Sell:DurationIndexFromHours(2) == 1
            and ns.Sell:DurationIndexFromHours(8) == 2
            and ns.Sell:DurationIndexFromHours(24) == 3
            and ns.Sell:DurationIndexFromHours(12) == nil
            and ns.Sell:DurationIndexFromHours(48) == nil
    )
    check(
        "forever duration normalization",
        ns.Sell:NormalizeDuration(2) == 2
            and ns.Sell:NormalizeDuration(8) == 2
            and ns.Sell:NormalizeDuration(24) == 3
            and ns.Sell:NormalizeDuration(7) == 3
    )
    check("invalid duration displays normalized label", ns.Sell:DurationLabel(7) == "24h", ns.Sell:DurationLabel(7))
    ns.Commands:Run('post 5 "Copper Ore" under 1c 2h')
    form = ns.Sell:GetForm()
    check(
        "post command maps 2h to index 1",
        form and ns.Sell:GetField(form, "duration").value == 1,
        form and ns.Sell:GetField(form, "duration").value
    )
    check("duration text parser maps forever hours", form and ns.Sell:SetFieldFromText(form, "duration", "8h") == true)
    check(
        "sell field parser maps 8h to index 2",
        form and ns.Sell:GetField(form, "duration").value == 2,
        form and ns.Sell:GetField(form, "duration").value
    )
    ns.UI:HideSellForm()
    ns.Commands:Run('post 5 "Copper Ore" under 1c 8h')
    form = ns.Sell:GetForm()
    check(
        "post command maps 8h to index 2",
        form and ns.Sell:GetField(form, "duration").value == 2,
        form and ns.Sell:GetField(form, "duration").value
    )
    ns.UI:HideSellForm()

    -- Dot repeats the relative posting rule on the current Sell row.
    ns.UI:SetTab("sell")
    ns.UI:LoadRows(true)
    local sellIndex
    for index, row in ipairs(ns.UI.state.rows) do
        if row.itemID == 2770 and row.kind == "commodity" then
            sellIndex = index
            break
        end
    end
    check("sell bag row available for repeat", sellIndex ~= nil)
    ns.UI.state:SetCursor(sellIndex or 1)
    ns.Keymap:OnKey(".", ".")
    form = ns.Sell:GetForm()
    check(
        "dot repeats post quantity",
        form ~= nil and ns.Sell:GetField(form, "quantity").value == 5,
        form and ns.Sell:GetField(form, "quantity").value
    )
    check("dot reuses relative rule", form and form.pricingRule and form.pricingRule.mode == "under")
    ns.UI:HideSellForm()

    ns.Actions.last = nil
    ns.Actions:ClearRules()
    browseResults = oldBrowse
    commodityResults = oldCommodity
    ns.UI:Hide()
end

-- Owned cancel reconciliation, optimistic suppression, cursor stability -------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ns.UI:SetTab("owned")
    ownedResults = {
        {
            auctionID = 701,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 702,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 2000,
            buyoutAmount = 4000,
            timeLeftSeconds = 2000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 703,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 3000,
            buyoutAmount = 6000,
            timeLeftSeconds = 1000,
            status = 0,
            bidder = nil,
        },
    }
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check("reconciliation fixture rows", ns.UI.state:GetRowCount() == 3, ns.UI.state:GetRowCount())
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    local recRow = ns.UI.state:GetSelected()
    check("reconciliation selected row", recRow and recRow.auctionID == 702, recRow and recRow.auctionID)
    local recCursor = ns.UI.state.cursor
    check("reconciliation cancel accepted", ns.Manage:CancelOwned(recRow) == true)
    SimulateSecurePopupClick()
    calls.queryOwned = nil
    calls.ownedInfoCalls = 0
    ns.Manage:OnEvent("AUCTION_CANCELED", 702)
    flushTimers()
    check(
        "canceled row hidden optimistically despite stale api data",
        ns.UI.state:GetRowCount() == 2 and (ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[702] == true) == true,
        ns.UI.state:GetRowCount()
    )
    check("optimistic cancel keeps cursor", ns.UI.state.cursor == recCursor, ns.UI.state.cursor)
    check("optimistic cancel avoids owned rescan", calls.ownedInfoCalls == 0, calls.ownedInfoCalls)
    check("cancel schedules owned auction resync", calls.queryOwned ~= nil)

    calls.ownedInfoCalls = 0
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "stale owned update does not restore canceled row",
        ns.UI.state:GetRowCount() == 2 and (ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[702] == true) == true,
        ns.UI.state:GetRowCount()
    )
    check("stale owned update keeps cursor", ns.UI.state.cursor == recCursor, ns.UI.state.cursor)

    for index, info in ipairs(ownedResults) do
        if info.auctionID == 702 then
            table.remove(ownedResults, index)
            break
        end
    end
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "fresh owned response clears optimistic cancellation",
        (ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[702] == true) == false and ns.UI.state:GetRowCount() == 2,
        ns.UI.state:GetRowCount()
    )
    check("fresh owned response keeps cursor", ns.UI.state.cursor == recCursor, ns.UI.state.cursor)
    ns.UI:Hide()
end

-- Bulk cancel selection, sequential queue, and skipped rows -------------------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ns.UI:SetTab("owned")
    ownedResults = {
        {
            auctionID = 811,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 4000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 812,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 2000,
            buyoutAmount = 4000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 813,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 3000,
            buyoutAmount = 6000,
            timeLeftSeconds = 0,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 814,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 4000,
            buyoutAmount = 8000,
            timeLeftSeconds = 2000,
            status = 0,
            bidder = nil,
        },
    }
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check("bulk fixture rows", ns.UI.state:GetRowCount() == 4, ns.UI.state:GetRowCount())
    calls.cancelAuctions = {}
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    ns.UI.state:SetCursor(4)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("cancel")
    check(
        "bulk cancel opens Blizzard popup for first eligible listing with key hint",
        not ns.UI.confirm:IsShown()
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 814
            and calls.cancelAuctions ~= nil
            and #calls.cancelAuctions == 0
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Confirm cancelling 3 auctions", 1, true) ~= nil
            and ns.UI.messageText:find("1 skipped", 1, true) ~= nil
            and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cff7cfc00y / Enter / Space|r confirm", 1, true) ~= nil
            and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cffff6060n / Esc|r cancel", 1, true) ~= nil,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.Text:GetText())
    )
    check(
        "bulk cancel waits for keyboard or Blizzard confirmation",
        #(calls.cancelAuctions or {}) == 0 and ns.Manage:IsCancelJobActive() == true
    )
    ns.Keymap:OnKey("y", "Y")
    check(
        "keyboard y confirms the Blizzard cancel popup",
        #(calls.cancelAuctions or {}) == 1
            and calls.cancelAuctions[1] == 814
            and __securePopups.CANCEL_AUCTION == nil
            and not ns.UI.confirm:IsShown()
            and ns.Manage:IsCancelJobActive() == true,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    check(
        "bulk progress message",
        type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Cancelling 1 of 3", 1, true) ~= nil,
        ns.UI.messageText
    )
    local bulkCursor = ns.UI.state.cursor
    ns.Manage:OnEvent("AUCTION_CANCELED", 814)
    check(
        "bulk cancel opens next Blizzard popup after previous cancel event",
        #(calls.cancelAuctions or {}) == 1
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 812
            and ns.Manage:IsCancelJobActive() == true,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    local seen814 = false
    for _, row in ipairs(ns.UI.state.rows) do
        if row.auctionID == 814 then
            seen814 = true
        end
    end
    check("bulk cancel removes first row optimistically", not seen814 and ns.UI.state:GetRowCount() == 3)
    check(
        "bulk cancel preserves cursor within new length",
        ns.UI.state.cursor == math.min(bulkCursor, ns.UI.state:GetRowCount()),
        ns.UI.state.cursor
    )
    ns.ProtectedActions:HandleCancelKey("y", true)
    check(
        "held y repeat does not confirm bulk cancel popup",
        #(calls.cancelAuctions or {}) == 1 and __securePopups.CANCEL_AUCTION ~= nil
    )
    SimulateSecurePopupClick()
    check(
        "mouse click on Blizzard accept sends second cancellation",
        #(calls.cancelAuctions or {}) == 2
            and calls.cancelAuctions[2] == 812
            and __securePopups.CANCEL_AUCTION == nil,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    check(
        "bulk cancel waits for event before opening third popup",
        __securePopups.CANCEL_AUCTION == nil
    )
    ns.Manage:OnEvent("AUCTION_CANCELED", 812)
    check(
        "bulk cancel opens popup for third listing",
        #(calls.cancelAuctions or {}) == 2
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 811
            and ns.Manage:IsCancelJobActive() == true,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulateSecurePopupClick()
    check(
        "third bulk confirmation sends final cancellation from one click",
        #(calls.cancelAuctions or {}) == 3 and calls.cancelAuctions[3] == 811,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    check(
        "bulk cancel closes Blizzard popup after final confirmation",
        __securePopups.CANCEL_AUCTION == nil and not ns.UI.confirm:IsShown()
    )
    calls.queryOwned = nil
    ns.Manage:OnEvent("AUCTION_CANCELED", 811)
    flushTimers()
    check("bulk cancel job completes", ns.Manage:IsCancelJobActive() == false)
    check(
        "bulk cancel summary message",
        type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Cancelled 3 of 3 auctions", 1, true) ~= nil,
        ns.UI.messageText
    )
    check("bulk cancel leaves skipped expired row", ns.UI.state:GetRowCount() == 1 and ns.UI.state.rows[1].auctionID == 813)
    check("bulk cancel requests one final owned resync", calls.queryOwned ~= nil)

    -- Count prefix selects rows from the cursor.
    ns.Manage.optimisticCancelled = {}
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ownedResults = {
        {
            auctionID = 821,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 822,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 2000,
            buyoutAmount = 4000,
            timeLeftSeconds = 2000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 823,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 3000,
            buyoutAmount = 6000,
            timeLeftSeconds = 1000,
            status = 0,
            bidder = nil,
        },
    }
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("cancel", 2)
    check(
        "count prefix opens Blizzard cancel popup",
        not ns.UI.confirm:IsShown()
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 823,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    ns.Keymap:OnKey("Esc", "ESCAPE")
    check(
        "keyboard Esc cancels bulk cancel popup and stops job",
        __securePopups.CANCEL_AUCTION == nil
            and ns.Manage:IsCancelJobActive() == false
            and #(calls.cancelAuctions or {}) == 3
            and ns.UI.state:GetRowCount() == 3
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("stopped", 1, true) ~= nil,
        ns.UI.messageText
    )

    -- Cancelling the follow-up popup stops the remaining queue.
    ns.UI:PrimaryAction("cancel", 2)
    check(
        "count prefix bulk reopens Blizzard popup",
        __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 823
    )
    ns.Keymap:OnKey("y", "Y")
    check(
        "count prefix bulk starts first cancel via y",
        #(calls.cancelAuctions or {}) == 4 and calls.cancelAuctions[4] == 823,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    ns.Manage:OnEvent("AUCTION_CANCELED", 823)
    check(
        "follow-up popup opens for final cancel",
        #(calls.cancelAuctions or {}) == 4
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 822
    )
    SimulatePopupCancel()
    check(
        "declining follow-up stops bulk cancel",
        ns.Manage:IsCancelJobActive() == false
            and #(calls.cancelAuctions or {}) == 4
            and __securePopups.CANCEL_AUCTION == nil
            and ns.UI.state:GetRowCount() == 2
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Cancelled 1 of 2 auctions; stopped.", 1, true) ~= nil,
        ns.UI.messageText
    )
    ns.UI:Hide()
end

-- Owned sale notifications update rows locally and survive stale refreshes -----
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ownedResults = {
        {
            auctionID = 901,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 902,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 2000,
            buyoutAmount = 4000,
            timeLeftSeconds = 2000,
            status = 0,
            bidder = nil,
        },
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    local notifyCursor = ns.UI.state.cursor
    local function ownedRowByID(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end

    calls.queryOwned = nil
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        902
    )
    ns.Manage:OnEvent("AUCTION_HOUSE_SHOW_NOTIFICATION", Enum.AuctionHouseNotification.AuctionSold)
    local immediateSold = ownedRowByID(902)
    check(
        "sale notification marks row sold before refresh",
        immediateSold and immediateSold.status == "sold",
        immediateSold and immediateSold.status
    )
    check("sale notification does not wait for query", calls.queryOwnedCalls == 0, calls.queryOwnedCalls)
    check("immediate sale notification keeps cursor", ns.UI.state.cursor == notifyCursor, ns.UI.state.cursor)
    flushTimers()
    check("sale notification sends one owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    check("sale notification waits for owned response", ns.Manage.pendingKind == "owned", ns.Manage.pendingKind)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    local staleSold = ownedRowByID(902)
    check(
        "stale active refresh keeps row sold",
        staleSold and staleSold.status == "sold",
        staleSold and staleSold.status
    )
    check("sale notification keeps cursor", ns.UI.state.cursor == notifyCursor, ns.UI.state.cursor)

    table.remove(ownedResults, 2)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    local retainedSold = ownedRowByID(902)
    check(
        "dropped sold row stays visible",
        retainedSold and retainedSold.status == "sold" and ns.UI.state:GetRowCount() == 2,
        retainedSold and retainedSold.status
    )
    check("dropped sold row keeps cursor", ns.UI.state.cursor == notifyCursor, ns.UI.state.cursor)
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- Owned status notices defer behind pending queries and cover expiry ------------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ownedResults = {
        {
            auctionID = 911,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 912,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 2000,
            buyoutAmount = 4000,
            timeLeftSeconds = 2000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 913,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 3000,
            buyoutAmount = 6000,
            timeLeftSeconds = 1500,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 914,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 4000,
            buyoutAmount = 8000,
            timeLeftSeconds = 1200,
            status = 0,
            bidder = nil,
        },
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    local pendingCursor = ns.UI.state.cursor
    local function ownedRowByID(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end

    -- A status notice during another owned query updates locally and defers the follow-up query.
    calls.queryOwnedCalls = 0
    ns.Manage:RefreshOwned(true)
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        911
    )
    local pendingRow = ownedRowByID(911)
    check(
        "pending query sale still updates row immediately",
        pendingRow and pendingRow.status == "sold",
        pendingRow and pendingRow.status
    )
    flushTimers(0.5)
    check("pending owned query still pending during notice", ns.Manage.pendingKind == "owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers(0)
    check("deferred status refresh waits for response", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    flushTimers()
    check("deferred status refresh sends owned query after response", calls.queryOwnedCalls == 2, calls.queryOwnedCalls)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()

    -- Notices while another tab is open skip queries but apply when returning to Owned.
    ns.UI:SetTab("sell")
    flushTimers()
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        912
    )
    flushTimers()
    check("off-tab sale notification skips owned query", calls.queryOwnedCalls == 0, calls.queryOwnedCalls)
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    local offTabSold = ownedRowByID(912)
    check(
        "off-tab sale notification applied on return",
        offTabSold and offTabSold.status == "sold",
        offTabSold and offTabSold.status
    )
    check("pending sale keeps cursor", ns.UI.state.cursor == pendingCursor, ns.UI.state.cursor)

    -- Expiry notification without an auction id falls back to the owned refresh.
    ownedResults[3].timeLeftSeconds = 0
    ownedResults[3].bidder = nil
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent("AUCTION_HOUSE_SHOW_NOTIFICATION", Enum.AuctionHouseNotification.AuctionExpired)
    flushTimers()
    check("expiry notification sends owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    local expiredRow = ownedRowByID(913)
    check(
        "expiry notification marks row expired",
        expiredRow and expiredRow.status == "expired",
        expiredRow and expiredRow.status
    )

    -- Expiry event with an auction id updates the row immediately and refreshes.
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent("AUCTION_HOUSE_AUCTIONS_EXPIRED", 914)
    local expiryEventRow = ownedRowByID(914)
    check(
        "expiry event marks row expired before refresh",
        expiryEventRow and expiryEventRow.status == "expired",
        expiryEventRow and expiryEventRow.status
    )
    flushTimers()
    check("expiry event sends owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- Click focus retention and single cancel via confirmation button -------------
do
    ns.UI:ShowDemo("buy")
    flushTimers()
    local function fireHook(frame, script, ...)
        local hooks = frame and frame.__hooks and frame.__hooks[script]
        if hooks then
            for _, handler in ipairs(hooks) do
                handler(frame, ...)
            end
        end
    end

    check(
        "focus binding covers root and panels",
        rawget(ns.UI.blocker, "__ahKeyFocusBound") == true
            and rawget(ns.UI.scanShield, "__ahKeyFocusBound") == true
            and rawget(ns.UI.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.confirm.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.sellForm.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.prompt.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.help.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.themePicker.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.historyPanel.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.board.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.filtersPanel.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.tutorialPanel.coachFrame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.tutorialPanel.hubFrame, "__ahKeyFocusBound") == true
    )
    check(
        "focus binding covers buttons and dynamic list rows",
        rawget(ns.UI.confirm.confirmButton, "__ahKeyFocusBound") == true
            and rawget(ns.UI.confirm.cancelButton, "__ahKeyFocusBound") == true
            and rawget(ns.UI.sellForm.postButton, "__ahKeyFocusBound") == true
            and rawget(ns.UI.sellForm.cancelButton, "__ahKeyFocusBound") == true
            and rawget(ns.UI.help.tourButton, "__ahKeyFocusBound") == true
            and rowFrameFor(1)
            and rawget(rowFrameFor(1), "__ahKeyFocusBound") == true
    )
    check(
        "bound controls hook mouse and click events",
        ns.UI.confirm.confirmButton.__hooks
            and ns.UI.confirm.confirmButton.__hooks.OnMouseDown
            and #ns.UI.confirm.confirmButton.__hooks.OnMouseDown > 0
            and ns.UI.confirm.confirmButton.__hooks.OnMouseUp
            and #ns.UI.confirm.confirmButton.__hooks.OnMouseUp > 0
            and ns.UI.confirm.confirmButton.__hooks.OnClick
            and #ns.UI.confirm.confirmButton.__hooks.OnClick > 0,
        tostring(ns.UI.confirm.confirmButton.__hooks and ns.UI.confirm.confirmButton.__hooks.OnMouseDown)
            .. "/"
            .. tostring(ns.UI.confirm.confirmButton.__hooks and ns.UI.confirm.confirmButton.__hooks.OnMouseUp)
            .. "/"
            .. tostring(ns.UI.confirm.confirmButton.__hooks and ns.UI.confirm.confirmButton.__hooks.OnClick)
    )

    keyboardFocus = nil
    fireHook(rowFrameFor(1), "OnMouseDown", "LeftButton")
    check("clicking a list row restores catcher focus", keyboardFocus == ns.UI.catcher, tostring(keyboardFocus))

    ns.UI:OpenConfirm("Focus test?", function() end, function() end)
    keyboardFocus = nil
    fireHook(ns.UI.confirm.confirmButton, "OnMouseDown", "LeftButton")
    check("clicking confirm keeps catcher focus", keyboardFocus == ns.UI.catcher, tostring(keyboardFocus))
    fireHook(ns.UI.confirm.confirmButton, "OnMouseDown", "MiddleButton")
    check(
        "middle click does not dismiss confirm dialog",
        ns.UI.confirm:IsShown() and ns.UI.state.mode == "CONFIRM",
        ns.UI.state.mode
    )
    ns.UI.confirm:Resolve(false)

    keyboardFocus = nil
    ns.UI:OpenConfirm("Blocked focus?", function() end, nil, nil, {
        canResolve = function()
            return false
        end,
    })
    fireHook(ns.UI.confirm.confirmButton, "OnMouseDown", "LeftButton")
    ns.UI.frame:ProtectedClick("confirm")
    check(
        "blocked confirm click still keeps catcher focus",
        ns.UI.confirm:IsShown() and keyboardFocus == ns.UI.catcher,
        tostring(keyboardFocus)
    )
    ns.UI.confirm.cancelButton.__scripts.OnClick(ns.UI.confirm.cancelButton, "LeftButton")

    ns.UI:OpenCommand()
    flushTimers()
    check("command prompt initially focused", ns.UI.prompt.edit:HasFocus())
    keyboardFocus = nil
    fireHook(ns.UI.prompt.frame, "OnMouseDown", "LeftButton")
    flushTimers(0)
    check("clicking with prompt open restores prompt focus", ns.UI.prompt.edit:HasFocus(), tostring(keyboardFocus))
    fireHook(ns.UI.prompt.frame, "OnMouseDown", "MiddleButton")
    check(
        "middle click with prompt open closes prompt and restores catcher focus",
        not ns.UI:IsPromptOpen() and keyboardFocus == ns.UI.catcher,
        tostring(keyboardFocus)
    )
    flushTimers()
    check("closing prompt restores catcher focus", keyboardFocus == ns.UI.catcher, tostring(keyboardFocus))

    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ownedResults = {
        {
            auctionID = 951,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    calls.cancelAuctions = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    rowMouseDown(1, "RightButton")
    check(
        "right click owned opens Blizzard cancel popup with key hint",
        not ns.UI.confirm:IsShown()
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 951
            and ns.Manage:IsCancelJobActive() == true
            and #(calls.cancelAuctions or {}) == 0
            and __securePopups.CANCEL_AUCTION.Text:GetText():find("Cancel this auction?", 1, true) ~= nil
            and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cff7cfc00y / Enter / Space|r confirm", 1, true) ~= nil
            and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cffff6060n / Esc|r cancel", 1, true) ~= nil,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.Text:GetText())
    )
    check("opening the cancel popup keeps catcher focus", ns.UI.state.mode == "CONFIRM")
    __testCancelPopup = __securePopups.CANCEL_AUCTION
    check(
        "cancel popup is raised above the ActionHouse frame",
        __testCancelPopup.__strata == "FULLSCREEN_DIALOG"
            and __testCancelPopup.__level > ns.UI.frame:GetFrameLevel()
            and __testCancelPopup.__level > ns.UI.blocker:GetFrameLevel(),
        tostring(__testCancelPopup.__strata) .. "/" .. tostring(__testCancelPopup.__level)
    )
    check(
        "cancel popup resizes after adding the key hint",
        __testCancelPopup.__resizeCalls == 2,
        __testCancelPopup.__resizeCalls
    )
    ns.Keymap:OnKey("n", "N")
    check(
        "keyboard n dismisses Blizzard cancel popup and clears job",
        __securePopups.CANCEL_AUCTION == nil
            and ns.Manage.cancelJob == nil
            and not ns.Manage:IsCancelJobActive()
            and #(calls.cancelAuctions or {}) == 0
            and ns.UI.state.mode == "NORMAL",
        ns.UI.state.mode
    )
    check(
        "declined cancel popup restores Blizzard frame settings",
        __testCancelPopup.__strata == "DIALOG" and __testCancelPopup.__level == 20,
        tostring(__testCancelPopup.__strata) .. "/" .. tostring(__testCancelPopup.__level)
    )
    rowMouseDown(1, "RightButton")
    check("cancel popup opens before external hide", __securePopups.CANCEL_AUCTION ~= nil)
    __testCancelPopup = __securePopups.CANCEL_AUCTION
    StaticPopup_Hide("CANCEL_AUCTION")
    flushTimers()
    check(
        "externally hidden Blizzard cancel popup clears job",
        __securePopups.CANCEL_AUCTION == nil
            and ns.Manage.cancelJob == nil
            and not ns.Manage:IsCancelJobActive()
            and #(calls.cancelAuctions or {}) == 0
            and ns.UI.state.mode == "NORMAL",
        ns.UI.state.mode
    )
    check(
        "externally hidden cancel popup restores Blizzard frame settings",
        __testCancelPopup.__strata == "DIALOG" and __testCancelPopup.__level == 20,
        tostring(__testCancelPopup.__strata) .. "/" .. tostring(__testCancelPopup.__level)
    )
    rowMouseDown(1, "RightButton")
    check("cancel popup reopens after decline", __securePopups.CANCEL_AUCTION ~= nil)
    __testCancelPopup = __securePopups.CANCEL_AUCTION
    ns.Keymap:OnKey("y", "Y")
    check(
        "keyboard y confirms single owned cancel from key event",
        #(calls.cancelAuctions or {}) == 1
            and calls.cancelAuctions[1] == 951
            and __securePopups.CANCEL_AUCTION == nil
            and ns.Manage.cancelJob ~= nil
            and ns.UI.state.mode == "NORMAL",
        calls.cancelAuctions and #calls.cancelAuctions
    )
    check(
        "confirmed cancel popup restores Blizzard frame settings",
        __testCancelPopup.__strata == "DIALOG" and __testCancelPopup.__level == 20,
        tostring(__testCancelPopup.__strata) .. "/" .. tostring(__testCancelPopup.__level)
    )
    ns.Manage:OnEvent("AUCTION_CANCELED", 951)
    flushTimers()
    check("single keyboard cancel completes job", ns.Manage.cancelJob == nil)

    ownedResults = {
        {
            auctionID = 952,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
    }
    ns.Manage.optimisticCancelled = {}
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    calls.cancelAuctions = {}
    local savedPopupShow = StaticPopup_Show
    StaticPopup_Show = function()
        return nil
    end
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    rowMouseDown(1, "RightButton")
    check(
        "unavailable Blizzard cancel popup aborts cleanly",
        ns.Manage.cancelJob == nil
            and not ns.Manage:IsCancelJobActive()
            and not ns.UI.confirm:IsShown()
            and __securePopups.CANCEL_AUCTION == nil
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Cancel failed", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    StaticPopup_Show = savedPopupShow
    rowMouseDown(1, "RightButton")
    check(
        "cancel can be retried after missing popup",
        __securePopups.CANCEL_AUCTION ~= nil and __securePopups.CANCEL_AUCTION.data.auctionID == 952
    )
    ns.Keymap:OnKey("Space", "SPACE")
    check(
        "retry after failed cancel sends normally from Space",
        #(calls.cancelAuctions or {}) == 1 and calls.cancelAuctions[1] == 952,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    ns.Manage:OnEvent("ADDON_ACTION_BLOCKED", "ActionHouse", "CancelAuction")
    check(
        "blocked action event aborts the active cancel job and closes prompt",
        ns.Manage.cancelJob == nil
            and not ns.Manage:IsCancelJobActive()
            and __securePopups.CANCEL_AUCTION == nil
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Protected auction action was blocked", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    rowMouseDown(1, "RightButton")
    check(
        "cancel can be retried after a blocked event",
        __securePopups.CANCEL_AUCTION ~= nil and __securePopups.CANCEL_AUCTION.data.auctionID == 952
    )
    ns.Keymap:OnKey("Enter", "ENTER")
    check(
        "retry after blocked event sends normally from Enter",
        #(calls.cancelAuctions or {}) == 2 and calls.cancelAuctions[2] == 952,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    ns.Manage:OnEvent("AUCTION_CANCELED", 952)
    flushTimers()
    ns.UI:Hide()
end

-- Partially sold commodity listings stay active and cancellable -------------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local function commodityInfo(auctionID, quantity, status)
        return {
            auctionID = auctionID,
            itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2770",
            quantity = quantity,
            bidAmount = 7800,
            buyoutAmount = 7800,
            timeLeftSeconds = 3600,
            status = status,
            bidder = nil,
        }
    end
    local function ownedRow(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end
    ownedResults = {
        commodityInfo(3001, 500, 0),
        commodityInfo(3002, 100, 0),
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "partial sale fixture commodity row",
        ownedRow(3001) and ownedRow(3001).kind == "commodity" and ownedRow(3001).status == "active",
        ownedRow(3001) and ownedRow(3001).status
    )
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Copper Ore",
        3001
    )
    check(
        "partial commodity sale notice keeps row active",
        ownedRow(3001) and ownedRow(3001).status == "active"
            and ns.Manage.ownedTerminal["a:3001"] ~= nil
            and ns.Manage.ownedTerminal["a:3001"].status == "sold",
        ownedRow(3001) and ownedRow(3001).status
    )
    flushTimers()
    check("partial commodity notice sends owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    ownedResults[1].quantity = 208
    ownedResults[1].timeLeftSeconds = 3000
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "refreshed partial commodity row stays active with remaining quantity",
        ownedRow(3001) and ownedRow(3001).status == "active" and ownedRow(3001).qty == 208,
        tostring(ownedRow(3001) and ownedRow(3001).status) .. "/" .. tostring(ownedRow(3001) and ownedRow(3001).qty)
    )
    local partialRow = ownedRow(3001)
    check(
        "partially sold commodity can be cancelled",
        partialRow and ns.Manage:CancelOwned(partialRow) == true
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 3001,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulateSecurePopupClick()
    table.remove(ownedResults, 1)
    ns.Manage:OnEvent("AUCTION_CANCELED", 3001)
    flushTimers()
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "cancelled partial commodity clears terminal state and stays gone",
        ownedRow(3001) == nil
            and ns.Manage.ownedTerminal["a:3001"] == nil
            and ns.Manage.ownedSnapshots["a:3001"] == nil,
        tostring(ownedRow(3001) and ownedRow(3001).status)
    )

    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Copper Ore",
        3002
    )
    check(
        "full commodity sale notice waits for refresh",
        ownedRow(3002) and ownedRow(3002).status == "active",
        ownedRow(3002) and ownedRow(3002).status
    )
    ownedResults[1].status = 1
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "server-confirmed full commodity sale shows sold",
        ownedRow(3002) and ownedRow(3002).status == "sold",
        ownedRow(3002) and ownedRow(3002).status
    )
    table.remove(ownedResults, 1)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "dropped full commodity sale remains visible as sold",
        ownedRow(3002) and ownedRow(3002).status == "sold",
        ownedRow(3002) and ownedRow(3002).status
    )
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- Sold and active rows sharing an auction ID reconcile independently ---------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local function sharedInfo(auctionID, quantity, buyout, status, timeLeftSeconds)
        return {
            auctionID = auctionID,
            itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2770",
            quantity = quantity,
            bidAmount = buyout,
            buyoutAmount = buyout,
            timeLeftSeconds = timeLeftSeconds or 3000,
            status = status,
            bidder = nil,
        }
    end
    local function visibleRow(predicate)
        for _, row in ipairs(ns.UI.state.rows) do
            if predicate(row) then
                return row
            end
        end
        return nil
    end
    ownedResults = {
        sharedInfo(4001, 12, 936, 1),
        sharedInfo(4001, 31, 2294, 1),
        sharedInfo(4001, 208, 78, 0, 60),
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "owned sold rows pin above sooner active rows",
        ns.UI.state.rows[1]
            and ns.UI.state.rows[1].status == "sold"
            and ns.UI.state.rows[2]
            and ns.UI.state.rows[2].status == "sold"
            and ns.UI.state.rows[3]
            and ns.UI.state.rows[3].qty == 208,
        tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].status)
            .. "/"
            .. tostring(ns.UI.state.rows[3] and ns.UI.state.rows[3].qty)
    )
    check(
        "shared auction id renders sold and active rows separately",
        ns.UI.state:GetRowCount() == 3
            and visibleRow(function(row)
                return row.qty == 12 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 31 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 208 and row.status == "active"
            end) ~= nil,
        tostring(ns.UI.state:GetRowCount())
    )
    local activeRow = visibleRow(function(row)
        return row.qty == 208 and row.status == "active"
    end)
    check("shared auction id active row can cancel", activeRow and ns.Manage:CancelOwned(activeRow) == true)
    SimulateSecurePopupClick()
    ns.Manage:OnEvent("AUCTION_CANCELED", 4001)
    flushTimers()
    check(
        "cancelling active row keeps sold rows sharing its id",
        ns.UI.state:GetRowCount() == 2
            and visibleRow(function(row)
                return row.qty == 12 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 31 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 208
            end) == nil,
        tostring(ns.UI.state:GetRowCount())
    )
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "stale active row stays hidden while sold rows remain",
        ns.UI.state:GetRowCount() == 2
            and (ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[4001] == true) == true
            and visibleRow(function(row)
                return row.qty == 12 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 31 and row.status == "sold"
            end) ~= nil,
        tostring(ns.UI.state:GetRowCount())
    )
    table.remove(ownedResults, 3)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "fresh response leaves sold rows intact and clears optimistic cancel",
        ns.UI.state:GetRowCount() == 2
            and (ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[4001] == true) == false
            and visibleRow(function(row)
                return row.qty == 12 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 31 and row.status == "sold"
            end) ~= nil,
        tostring(ns.UI.state:GetRowCount()) .. "/" .. tostring((ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[4001] == true))
    )
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- API-reported terminal owned rows survive refreshes that drop them ----------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local function ownedInfo(auctionID, status, timeLeftSeconds)
        return {
            auctionID = auctionID,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 10,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = timeLeftSeconds,
            status = status,
            bidder = nil,
        }
    end
    local function removeOwned(auctionID)
        for index, info in ipairs(ownedResults) do
            if info.auctionID == auctionID then
                table.remove(ownedResults, index)
                return
            end
        end
    end
    local function ownedRow(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end
    ownedResults = {
        ownedInfo(291, 0, 3000),
        ownedInfo(292, 0, 2000),
        ownedInfo(293, 0, 0),
        ownedInfo(294, 1, 0),
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "server terminal rows report expired and sold",
        ns.UI.state:GetRowCount() == 4
            and ownedRow(293)
            and ownedRow(293).status == "expired"
            and ownedRow(294)
            and ownedRow(294).status == "sold",
        tostring(ownedRow(293) and ownedRow(293).status) .. "/" .. tostring(ownedRow(294) and ownedRow(294).status)
    )
    removeOwned(293)
    removeOwned(294)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "dropped server terminal rows remain visible after refresh",
        ns.UI.state:GetRowCount() == 4
            and ownedRow(293)
            and ownedRow(293).status == "expired"
            and ownedRow(294)
            and ownedRow(294).status == "sold",
        tostring(ns.UI.state:GetRowCount())
            .. "/"
            .. tostring(ownedRow(293) and ownedRow(293).status)
            .. "/"
            .. tostring(ownedRow(294) and ownedRow(294).status)
    )
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- Pending name-only owned notices expire instead of leaking to new rows ------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local function ownedInfo(auctionID)
        return {
            auctionID = auctionID,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        }
    end
    local function ownedRow(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end
    ownedResults = { ownedInfo(971), ownedInfo(972) }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionExpired,
        "Test Item",
        nil
    )
    check(
        "ambiguous name notice queues pending resolution",
        ns.Manage.ownedPendingByName["test item"] ~= nil
            and ownedRow(971).status == "active"
            and ownedRow(972).status == "active",
        tostring(ns.Manage.ownedPendingByName["test item"])
    )
    advanceTime(20)
    table.remove(ownedResults, 2)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "stale pending name notice expires before marking rows",
        ns.Manage.ownedPendingByName["test item"] == nil
            and ns.UI.state:GetRowCount() == 1
            and ownedRow(971)
            and ownedRow(971).status == "active",
        tostring(ns.UI.state:GetRowCount()) .. "/" .. tostring(ownedRow(971) and ownedRow(971).status)
    )
    ownedResults[#ownedResults + 1] = ownedInfo(973)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "new listing is not marked by expired pending notice",
        ownedRow(973) and ownedRow(973).status == "active",
        ownedRow(973) and ownedRow(973).status
    )
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- Owned notices normalize links, capture hidden notices, and use chat fallback -
do
    local function run()
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local function ownedFixture(auctionID)
        return {
            auctionID = auctionID,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        }
    end
    local function openOwned(ids)
        ns.Manage.ownedTerminal = {}
        ns.Manage.ownedSnapshots = {}
        ns.Manage.ownedPendingByName = {}
        ns.Manage.ownedNotices = {}
        ownedResults = {}
        for _, id in ipairs(ids) do
            ownedResults[#ownedResults + 1] = ownedFixture(id)
        end
        ns.UI:SetTab("owned")
        ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
        flushTimers()
    end
    local function liveOwnedRow(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end
    local function removeOwned(auctionID)
        for index, info in ipairs(ownedResults) do
            if info.auctionID == auctionID then
                table.remove(ownedResults, index)
                return
            end
        end
    end
    local linkText = "|cff1eff00|Hitem:2771::::::::32:::::::|h[Test Item]|h|r"

    openOwned({ 961, 962, 963, 964, 965 })
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        linkText,
        nil
    )
    local linkRow = liveOwnedRow(961)
    local sameNameRow = liveOwnedRow(962)
    check(
        "formatted link notice defers ambiguous same-name row",
        linkRow and linkRow.status == "active" and sameNameRow and sameNameRow.status == "active",
        tostring(linkRow and linkRow.status) .. "/" .. tostring(sameNameRow and sameNameRow.status)
    )
    flushTimers()
    check("link notice sends owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    removeOwned(961)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "link notice resolves against dropped row",
        liveOwnedRow(961) and liveOwnedRow(961).status == "sold" and liveOwnedRow(962).status == "active",
        tostring(liveOwnedRow(961) and liveOwnedRow(961).status) .. "/" .. tostring(liveOwnedRow(962).status)
    )

    advanceTime(3)
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        "0"
    )
    check(
        "zero auction id defers ambiguous name match",
        liveOwnedRow(962).status == "active" and liveOwnedRow(963).status == "active",
        tostring(liveOwnedRow(962).status) .. "/" .. tostring(liveOwnedRow(963).status)
    )
    flushTimers()
    removeOwned(962)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "zero auction id resolves against dropped row",
        liveOwnedRow(962).status == "sold" and liveOwnedRow(963).status == "active",
        tostring(liveOwnedRow(962).status) .. "/" .. tostring(liveOwnedRow(963).status)
    )

    advanceTime(3)
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        nil,
        "964"
    )
    check(
        "string auction id matches exact row",
        liveOwnedRow(964).status == "sold" and liveOwnedRow(963).status == "active",
        tostring(liveOwnedRow(964).status) .. "/" .. tostring(liveOwnedRow(963).status)
    )
    flushTimers()
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()

    -- Notice arrives while ActionHouse is hidden; retained snapshot survives reopen.
    advanceTime(3)
    local queriesBeforeHidden = calls.queryOwnedCalls
    ns.UI:Hide()
    flushTimers()
    removeOwned(965)
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        965
    )
    check("hidden-window sale records terminal status", ns.Manage.ownedTerminal["a:965"] ~= nil)
    check(
        "hidden-window sale skips queries",
        calls.queryOwnedCalls == queriesBeforeHidden,
        tostring(calls.queryOwnedCalls) .. "/" .. tostring(queriesBeforeHidden)
    )
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    local hiddenRow = liveOwnedRow(965)
    check(
        "hidden-window sale appears after reopen despite dropped API row",
        hiddenRow and hiddenRow.status == "sold",
        hiddenRow and hiddenRow.status
    )

    -- Name-only notice before the owned list loads is applied on first build.
    advanceTime(3)
    ns.UI:Hide()
    flushTimers()
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ownedResults = { ownedFixture(966) }
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        nil
    )
    check(
        "unloaded name notice is queued",
        ns.Manage.ownedPendingByName["test item"] ~= nil,
        tostring(ns.Manage.ownedPendingByName["test item"])
    )
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "queued name notice marks first built row sold",
        liveOwnedRow(966) and liveOwnedRow(966).status == "sold",
        liveOwnedRow(966) and liveOwnedRow(966).status
    )

    -- Chat fallback catches notices without CHAT_MSG_SYSTEM and dedupes notifications.
    advanceTime(3)
    ns.UI:Hide()
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local oldSoldFormat = rawget(_G, "ERR_AUCTION_SOLD_S")
    local oldExpiredFormat = rawget(_G, "ERR_AUCTION_EXPIRED_S")
    _G.ERR_AUCTION_SOLD_S = "A buyer has been found for your auction of %s."
    _G.ERR_AUCTION_EXPIRED_S = "Your auction of %s has expired."
    openOwned({ 967, 968, 969 })
    local chatStatus, chatName = ns.Manage:MatchChatNotice(
        "|cffffffffA buyer has been found for your auction of " .. linkText .. ".|r"
    )
    check(
        "chat notice parser extracts linked item",
        chatStatus == "sold" and chatName == "Test Item",
        tostring(chatStatus) .. "/" .. tostring(chatName)
    )
    local expireStatus, expireName = ns.Manage:MatchChatNotice("Your auction of [Test Item] has expired.")
    check(
        "chat notice parser handles expiry",
        expireStatus == "expired" and expireName == "Test Item",
        tostring(expireStatus) .. "/" .. tostring(expireName)
    )

    calls.queryOwnedCalls = 0
    ns.Manage:OnChatLine("A buyer has been found for your auction of " .. linkText .. ".")
    check("chat notice waits briefly before applying", liveOwnedRow(967).status == "active")
    flushTimers(0.1)
    check(
        "chat notice defers ambiguous same-name row",
        liveOwnedRow(967).status == "active" and liveOwnedRow(968).status == "active",
        tostring(liveOwnedRow(967).status) .. "/" .. tostring(liveOwnedRow(968).status)
    )
    flushTimers()
    check("chat notice sends owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    removeOwned(967)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "chat notice resolves against dropped row",
        liveOwnedRow(967).status == "sold" and liveOwnedRow(968).status == "active",
        tostring(liveOwnedRow(967).status) .. "/" .. tostring(liveOwnedRow(968).status)
    )

    advanceTime(3)
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        968
    )
    ns.Manage:OnChatLine("A buyer has been found for your auction of " .. linkText .. ".")
    flushTimers()
    check(
        "duplicate chat notice does not mark another stack",
        liveOwnedRow(968).status == "sold" and liveOwnedRow(969).status == "active",
        tostring(liveOwnedRow(968).status) .. "/" .. tostring(liveOwnedRow(969).status)
    )
    check("duplicate notice sends one owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    calls.queryOwnedCalls = 0
    ns.Manage.active = false
    ns.Manage:OnChatLine("A buyer has been found for your auction of " .. linkText .. ".")
    flushTimers()
    ns.Manage.active = true
    check("inactive chat notice is ignored", calls.queryOwnedCalls == 0, calls.queryOwnedCalls)

    -- ChatFrame hook invokes the fallback parser for visible notices.
    advanceTime(3)
    local oldHook = rawget(_G, "hooksecurefunc")
    local oldChat1 = rawget(_G, "ChatFrame1")
    local oldChatCount = rawget(_G, "NUM_CHAT_WINDOWS")
    _G.hooksecurefunc = function(target, name, callback)
        local original = target[name]
        target[name] = function(self, ...)
            original(self, ...)
            callback(self, ...)
        end
    end
    _G.NUM_CHAT_WINDOWS = 1
    _G.ChatFrame1 = {
        AddMessage = function() end,
    }
    ns.Manage.chatHooked = false
    ns.Manage:HookChat()
    check("chat frame hook installs", ns.Manage.chatHooked == true)
    _G.ChatFrame1:AddMessage("A buyer has been found for your auction of " .. linkText .. ".")
    flushTimers(0.1)
    check(
        "chat frame hook updates owned row",
        liveOwnedRow(969).status == "sold",
        liveOwnedRow(969).status
    )
    _G.hooksecurefunc = oldHook
    _G.ChatFrame1 = oldChat1
    _G.NUM_CHAT_WINDOWS = oldChatCount
    _G.ERR_AUCTION_SOLD_S = oldSoldFormat
    _G.ERR_AUCTION_EXPIRED_S = oldExpiredFormat
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
    end
    run()
end

