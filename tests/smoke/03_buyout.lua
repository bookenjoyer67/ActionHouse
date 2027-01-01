-- Regression: buying a lot keeps the current item detail screen, including
-- the original query breadcrumb, instead of jumping back to browse results.
buyoutDetailKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }

-- Buying the last lot retries once before declaring the item empty.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
detailLabel = ns.Auction:GetQueryLabel()
check(
    "detail label keeps original search query",
    detailLabel:find("/copper", 1, true) ~= nil and detailLabel:find("Test Item", 1, true) ~= nil,
    detailLabel
)
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check("buyout regression detail row", #ns.Auction:GetRows() == 1, #ns.Auction:GetRows())
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBid = nil
ns.UI:ConfirmBuyout(ns.UI.state:GetSelected())
check(
    "buyout regression uses Blizzard buyout popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 201
        and __securePopups.BUYOUT_AUCTION.data.buyout == 300000
        and calls.placeBid == nil,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.buyout)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check(
    "buyout regression sent",
    calls.placeBid ~= nil and calls.placeBid.auctionID == 201 and calls.placeBid.amount == 300000,
    calls.placeBid and calls.placeBid.amount
)
savedItemResult = table.remove(itemResults, 1)
calls.browse = nil
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 201)
check(
    "buyout regression delays detail refresh after action",
    ns.Auction.mode == "detail" and ns.Auction.pending == nil,
    tostring(ns.Auction.mode) .. "/" .. tostring(ns.Auction.pending)
)
flushTimers(0.5)
check(
    "buyout regression refreshes detail after action",
    ns.Auction.mode == "detail"
        and ns.Auction.pending == "detail"
        and ns.Auction.pendingDetailReason == "action",
    tostring(ns.Auction.pending) .. "/" .. tostring(ns.Auction.pendingDetailReason)
)
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check(
    "empty post-buyout detail stays on the item",
    ns.Auction.mode == "detail"
        and ns.Auction.detail ~= nil
        and calls.browse == nil
        and ns.Auction:GetQueryLabel() == "/copper > Test Item",
    tostring(ns.Auction.mode) .. "/" .. tostring(calls.browse) .. "/" .. ns.Auction:GetQueryLabel()
)
check(
    "empty post-buyout detail starts verification",
    ns.Auction.pending == nil
        and #ns.Auction:GetRows() == 0
        and ns.UI.state:GetRowCount() == 0
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Refreshing listings", 1, true) ~= nil
        and not ns.UI.messageText:find("No lots", 1, true),
    tostring(ns.UI.messageText)
)
flushTimers(0.5)
check(
    "post-buyout verification sends detail query",
    ns.Auction.pending == "detail"
        and ns.Auction.pendingDetailReason == "verify"
        and ns.Auction.mode == "detail",
    tostring(ns.Auction.pending) .. "/" .. tostring(ns.Auction.pendingDetailReason)
)
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check(
    "verified empty post-buyout detail explains how to leave",
    ns.Auction.mode == "detail"
        and ns.Auction.detail ~= nil
        and calls.browse == nil
        and #ns.Auction:GetRows() == 0
        and ns.Auction:GetQueryLabel() == "/copper > Test Item"
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("No lots found", 1, true) ~= nil
        and not ns.UI.messageText:find("No lots remaining", 1, true)
        and ns.UI.messageText:find("Backspace", 1, true) ~= nil,
    tostring(ns.Auction.mode) .. "/" .. tostring(calls.browse) .. "/" .. tostring(ns.UI.messageText)
)
check("buyout regression keeps query text", ns.Auction:GetQueryText() == "copper", ns.Auction:GetQueryText())
ns.UI:Back()
check(
    "back after empty post-buyout returns to browse",
    ns.Auction.mode == "browse" and ns.Auction:GetQueryLabel() == "/copper" and ns.UI.state:GetRowCount() == 2,
    tostring(ns.Auction.mode) .. "/" .. tostring(ns.UI.state:GetRowCount())
)
table.insert(itemResults, 1, savedItemResult)

-- Buying one lot while another remains survives a transient empty update.
remainingItemResult = copyItemResult(savedItemResult)
remainingItemResult.auctionID = 202
itemResults[1] = savedItemResult
itemResults[2] = remainingItemResult
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check("buyout regression starts with two detail rows", #ns.Auction:GetRows() == 2, #ns.Auction:GetRows())
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBid = nil
ns.UI:ConfirmBuyout(ns.UI.state:GetSelected())
check(
    "single buyout opens Blizzard popup without sending from addon",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 201
        and __securePopups.BUYOUT_AUCTION.data.buyout == 300000
        and calls.placeBid == nil,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
table.remove(itemResults, 1)
table.remove(itemResults, 1)
calls.browse = nil
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 201)
flushTimers(0.5)
check(
    "remaining-lot buyout refreshes detail after action",
    ns.Auction.mode == "detail" and ns.Auction.pendingDetailReason == "action",
    tostring(ns.Auction.pendingDetailReason)
)
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check(
    "transient empty post-buyout update waits for verification",
    ns.Auction.mode == "detail"
        and ns.Auction.pending == nil
        and #ns.Auction:GetRows() == 0
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Refreshing listings", 1, true) ~= nil,
    tostring(ns.Auction.mode) .. "/" .. tostring(ns.UI.messageText)
)
table.insert(itemResults, 1, remainingItemResult)
flushTimers(0.5)
check(
    "transient empty post-buyout verification refreshes detail",
    ns.Auction.pending == "detail" and ns.Auction.pendingDetailReason == "verify",
    tostring(ns.Auction.pending) .. "/" .. tostring(ns.Auction.pendingDetailReason)
)
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check(
    "remaining-lot buyout stays on item detail",
    ns.Auction.mode == "detail"
        and ns.Auction.detail ~= nil
        and calls.browse == nil
        and ns.Auction:GetQueryLabel() == "/copper > Test Item",
    tostring(ns.Auction.mode) .. "/" .. tostring(calls.browse) .. "/" .. ns.Auction:GetQueryLabel()
)
check(
    "remaining-lot buyout shows the other listing",
    #ns.Auction:GetRows() == 1
        and #ns.UI.state.rows == 1
        and ns.UI.state.rows[1].auctionID == 202
        and type(ns.UI.messageText) == "string"
        and not ns.UI.messageText:find("No lots", 1, true),
    tostring(ns.UI.state:GetRowCount()) .. "/" .. tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].auctionID)
)
ns.UI:Back()
check(
    "back after remaining-lot buyout returns to browse",
    ns.Auction.mode == "browse" and ns.UI.state:GetRowCount() == 2,
    tostring(ns.Auction.mode) .. "/" .. tostring(ns.UI.state:GetRowCount())
)
itemResults[1] = savedItemResult
itemResults[2] = nil

-- A post-buyout detail timeout keeps the item screen and asks for a refresh.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBid = nil
ns.UI:ConfirmBuyout(ns.UI.state:GetSelected())
check(
    "single buyout opens Blizzard popup without sending from addon",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 201
        and __securePopups.BUYOUT_AUCTION.data.buyout == 300000
        and calls.placeBid == nil,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
table.remove(itemResults, 1)
calls.browse = nil
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 201)
flushTimers(0.5)
flushTimers(10)
check(
    "post-buyout detail timeout stays on item detail",
    ns.Auction.mode == "detail"
        and ns.Auction.detail ~= nil
        and calls.browse == nil
        and ns.Auction:GetQueryLabel() == "/copper > Test Item"
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("did not respond", 1, true) ~= nil,
    tostring(ns.Auction.mode) .. "/" .. tostring(calls.browse) .. "/" .. tostring(ns.UI.messageText)
)
ns.UI:Back()
table.insert(itemResults, 1, savedItemResult)

-- Navigating away cancels a scheduled post-buyout refresh.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBid = nil
ns.UI:ConfirmBuyout(ns.UI.state:GetSelected())
check(
    "single buyout opens Blizzard popup without sending from addon",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 201
        and __securePopups.BUYOUT_AUCTION.data.buyout == 300000
        and calls.placeBid == nil,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
table.remove(itemResults, 1)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 201)
ns.UI:Back()
calls.search = nil
calls.browse = nil
flushTimers(0.5)
check(
    "stale post-buyout refresh is ignored after leaving detail",
    ns.Auction.mode == "browse"
        and calls.search == nil
        and calls.browse == nil
        and ns.Auction.pending == nil,
    tostring(ns.Auction.mode) .. "/" .. tostring(calls.search) .. "/" .. tostring(ns.Auction.pending)
)
table.insert(itemResults, 1, savedItemResult)

-- A non-purchase detail timeout still falls back to the saved results.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
flushTimers(10)
check(
    "detail timeout restores search results",
    ns.Auction.mode == "browse"
        and ns.Auction.detail == nil
        and ns.UI.state:GetRowCount() == 2
        and ns.Auction:GetQueryLabel() == "/copper"
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("did not respond", 1, true) ~= nil,
    tostring(ns.Auction.mode) .. "/" .. ns.Auction:GetQueryLabel() .. "/" .. tostring(ns.UI.messageText)
)

-- Non-commodity quantity buyout: a row is a price bucket of identical auctions.

-- Buying four items from one 10-item price bucket, not from another price.
bucket = copyItemResult(savedItemResult)
bucket.auctionID = 300
bucket.quantity = 10
bucket.buyoutAmount = 250
bucket.bidAmount = 200
bucket.containsOwnerItem = false
otherBucket = copyItemResult(savedItemResult)
otherBucket.auctionID = 310
otherBucket.quantity = 5
otherBucket.buyoutAmount = 300000
otherBucket.containsOwnerItem = false
openItemDetail({ bucket, otherBucket })
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBids = {}
rowMouseDown(1, "RightButton")
check(
    "right click in Buy opens the item quantity prompt",
    ns.UI:IsPromptOpen()
        and ns.UI.prompt.edit:GetText() == "1"
        and not ns.UI.confirm:IsShown()
        and #(calls.placeBids or {}) == 0,
    ns.UI.prompt.edit and ns.UI.prompt.edit:GetText()
)
ns.UI.prompt:Close()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBids = {}
ns.UI:PrimaryAction("buyout")
check(
    "item buyout quantity prompt is prefilled with one",
    ns.UI:IsPromptOpen() and ns.UI.prompt.edit:GetText() == "1" and not ns.UI.confirm:IsShown(),
    ns.UI.prompt.edit and ns.UI.prompt.edit:GetText()
)
ns.UI.prompt.edit:SetText("11")
ns.UI.prompt:Submit()
check(
    "quantity above selected price bucket is rejected",
    ns.Auction.itemBuyout == nil
        and not ns.UI.confirm:IsShown()
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("exceeds maximum", 1, true) ~= nil
        and #(calls.placeBids or {}) == 0,
    tostring(ns.UI.messageText)
)
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("4")
preConfirmOpenCount = 0
savedOpenConfirm = ns.UI.OpenConfirm
ns.UI.OpenConfirm = function(ui, ...)
    preConfirmOpenCount = preConfirmOpenCount + 1
    return savedOpenConfirm(ui, ...)
end
ns.UI.prompt:Submit()
ns.UI.OpenConfirm = savedOpenConfirm
check(
    "bucket buyout goes straight to Blizzard popup without addon confirmation",
    preConfirmOpenCount == 0
        and not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 300
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #(calls.placeBids or {}) == 0,
    tostring(preConfirmOpenCount)
        .. "/"
        .. tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
check(
    "first bucket buyout opens Blizzard popup without addon PlaceBid",
    not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 300
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #(calls.placeBids or {}) == 0,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check(
    "first bucket purchase sent from Blizzard popup",
    #(calls.placeBids or {}) == 1
        and calls.placeBids[1].auctionID == 300
        and calls.placeBids[1].amount == 250,
    calls.placeBids[1] and calls.placeBids[1].amount
)
check(
    "queue shows one buyout popup at a time",
    __securePopups.BUYOUT_AUCTION == nil and not ns.UI.confirm:IsShown()
)
ns.Auction:OnEvent("BIDS_UPDATED")
check(
    "bid update before settlement does not advance the bucket queue",
    #calls.placeBids == 1
        and ns.Auction.itemBuyout ~= nil
        and __securePopups.BUYOUT_AUCTION == nil
        and not ns.UI.confirm:IsShown()
)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 300)
check(
    "bucket settlement refreshes the next listing",
    ns.Auction.pending == "detail" and ns.Auction.pendingDetailReason == "buyout-refresh",
    tostring(ns.Auction.pending) .. "/" .. tostring(ns.Auction.pendingDetailReason)
)
bucket.auctionID = 301
purchaseItemResultsRefresh()
check(
    "refreshed bucket row opens next Blizzard buyout popup",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 301
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 1,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("second bucket item sent", #calls.placeBids == 2 and calls.placeBids[2].auctionID == 301)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 301)
bucket.auctionID = 302
purchaseItemResultsRefresh()
check(
    "third bucket Blizzard popup targets next auction",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 302
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("third bucket item sent", #calls.placeBids == 3 and calls.placeBids[3].auctionID == 302)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 302)
bucket.auctionID = 303
purchaseItemResultsRefresh()
check(
    "fourth bucket Blizzard popup targets next auction",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 303
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("fourth bucket item sent", #calls.placeBids == 4 and calls.placeBids[4].auctionID == 303)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 303)
check(
    "bucket bulk buyout completes at selected price",
    ns.Auction.itemBuyout == nil
        and #calls.placeBids == 4
        and calls.placeBids[4].amount == 250
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Bulk buyout complete: 4 items", 1, true) ~= nil,
    tostring(ns.UI.messageText)
)
flushTimers(0.5)
purchaseItemResultsRefresh()
ns.UI:Back()
check("back to browse after bucket purchases", ns.Auction.mode == "browse")

-- Exact 4-auction price bucket at 25s: after each settled purchase the
-- refresh can briefly still return the purchased auctionID; retry the refresh
-- until the next auctionID is available instead of aborting the queue.
do
    local sack = copyItemResult(savedItemResult)
    sack.auctionID = 400
    sack.quantity = 4
    sack.buyoutAmount = 2500
    sack.bidAmount = 2000
    sack.containsOwnerItem = false
    openItemDetail({ sack })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    rowMouseDown(1, "RightButton")
    check("4x sack quantity prompt opens", ns.UI:IsPromptOpen(), tostring(ns.UI.messageText))
    ns.UI.prompt.edit:SetText("4")
    ns.UI.prompt:Submit()
    check(
        "4x sack goes straight to first Blizzard popup without addon confirmation",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 400
            and __securePopups.BUYOUT_AUCTION.data.buyout == 2500
            and #calls.placeBids == 0,
        tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    check(
        "4x sack first auction sent",
        #calls.placeBids == 1
            and calls.placeBids[1].auctionID == 400
            and calls.placeBids[1].amount == 2500,
        calls.placeBids[1] and calls.placeBids[1].amount
    )
    local sackIDs = { 400, 401, 402, 403 }
    for index = 1, 3 do
        check(
            "4x sack waits for settlement before next popup " .. index,
            __securePopups.BUYOUT_AUCTION == nil and #calls.placeBids == index
        )
        ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", sackIDs[index])
        purchaseItemResultsRefresh()
        check(
            "4x sack stale refresh keeps queue active",
            ns.Auction.itemBuyout ~= nil and __securePopups.BUYOUT_AUCTION == nil,
            tostring(ns.UI.messageText)
        )
        sack.auctionID = sackIDs[index + 1]
        sack.quantity = 4 - index
        purchaseItemResultsRefresh()
        check(
            "4x sack refreshed auction " .. (index + 1) .. " popup opens",
            __securePopups.BUYOUT_AUCTION ~= nil
                and __securePopups.BUYOUT_AUCTION.data.auctionID == sackIDs[index + 1]
                and __securePopups.BUYOUT_AUCTION.data.buyout == 2500
                and #calls.placeBids == index,
            tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
        )
        SimulateSecurePopupClick("BUYOUT_AUCTION")
        check(
            "4x sack auction " .. (index + 1) .. " sent",
            #calls.placeBids == index + 1
                and calls.placeBids[index + 1].auctionID == sackIDs[index + 1]
                and calls.placeBids[index + 1].amount == 2500,
            calls.placeBids[index + 1]
                and (tostring(calls.placeBids[index + 1].auctionID) .. "/" .. tostring(calls.placeBids[index + 1].amount))
        )
    end
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", sackIDs[4])
    check(
        "4x sack bulk buyout completes all four at 25s",
        ns.Auction.itemBuyout == nil
            and #calls.placeBids == 4
            and tostring(ns.UI.messageText):find("Bulk buyout complete: 4 items for 1g", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()
end

-- Visual mode can buy across different price buckets.
visualLow = copyItemResult(savedItemResult)
visualLow.auctionID = 320
visualLow.quantity = 1
visualLow.buyoutAmount = 250
visualLow.containsOwnerItem = false
visualHigh = copyItemResult(savedItemResult)
visualHigh.auctionID = 321
visualHigh.quantity = 1
visualHigh.buyoutAmount = 500
visualHigh.containsOwnerItem = false
openItemDetail({ visualLow, visualHigh })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
InputSim.pressKey("b")
check(
    "visual item buy skips quantity prompt and addon confirmation",
    not ns.UI:IsPromptOpen()
        and not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 320
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 0,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
check(
    "visual first buyout opens Blizzard popup",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 320
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 0
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("visual first purchase sent", #calls.placeBids == 1 and calls.placeBids[1].auctionID == 320)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 320)
purchaseItemResultsRefresh()
check(
    "visual next bucket Blizzard popup becomes ready",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 321
        and __securePopups.BUYOUT_AUCTION.data.buyout == 500
        and #calls.placeBids == 1,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check(
    "visual second purchase uses next price bucket",
    #calls.placeBids == 2 and calls.placeBids[2].auctionID == 321 and calls.placeBids[2].amount == 500,
    calls.placeBids[2] and calls.placeBids[2].amount
)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 321)
check("visual bucket buyout completes", ns.Auction.itemBuyout == nil and #calls.placeBids == 2)
flushTimers(0.5)
purchaseItemResultsRefresh()
ns.UI:Back()

-- Visual item buy includes every available item in the selected buckets.
do
    local visualManyLow = copyItemResult(savedItemResult)
    visualManyLow.auctionID = 322
    visualManyLow.quantity = 2
    visualManyLow.buyoutAmount = 250
    visualManyLow.containsOwnerItem = false
    local visualManyHigh = copyItemResult(savedItemResult)
    visualManyHigh.auctionID = 323
    visualManyHigh.quantity = 1
    visualManyHigh.buyoutAmount = 500
    visualManyHigh.containsOwnerItem = false
    openItemDetail({ visualManyLow, visualManyHigh })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    InputSim.pressKey("B")
    check(
        "visual item buy includes bucket quantities",
        not ns.UI:IsPromptOpen()
            and not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 322
            and __securePopups.BUYOUT_AUCTION.data.buyout == 250
            and #calls.placeBids == 0,
        tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    InputSim.pressKey("n")
    check(
        "cancelled visual item buy places no bids",
        #calls.placeBids == 0
            and __securePopups.BUYOUT_AUCTION == nil
            and ns.Auction.itemBuyout == nil
            and not ns.UI.confirm:IsShown(),
        tostring(ns.Auction.itemBuyout)
    )
    ns.UI:Back()
end

ownPool, ownErr = ns.Auction:GetItemBuyoutPool(bucket, {
    { view = "item", auctionID = 998, status = "yours", buyout = 250, qty = 1 },
})
check("bulk buyout rejects own listing", ownPool == nil and ownErr:find("own", 1, true) ~= nil, ownErr)
noBuyoutPool, noBuyoutErr = ns.Auction:GetItemBuyoutPool(bucket, {
    { view = "item", auctionID = 999, buyout = 0, qty = 1 },
})
check("bulk buyout rejects missing buyout", noBuyoutPool == nil and noBuyoutErr:find("buyout", 1, true) ~= nil, noBuyoutErr)

-- Failure during refresh of the next listing stops remaining purchases.
failBucket = copyItemResult(savedItemResult)
failBucket.auctionID = 330
failBucket.quantity = 2
failBucket.buyoutAmount = 250
failBucket.containsOwnerItem = false
openItemDetail({ failBucket })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("2")
ns.UI.prompt:Submit()
check(
    "failure test buyout popup opens",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 330
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 0
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 330)
ns.Auction:OnEvent("UI_ERROR_MESSAGE", "Auction not available.")
check(
    "refresh failure stops remaining bucket purchases",
    ns.Auction.itemBuyout == nil
        and #calls.placeBids == 1
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Bulk buyout stopped after 1 of 2 items", 1, true) ~= nil,
    tostring(ns.UI.messageText)
)
flushTimers(0.5)
flushTimers(10)
purchaseItemResultsRefresh()
ns.UI:Back()

-- Throttle wait keeps the refreshed next prompt waiting until ready.
throttleBucket = copyItemResult(savedItemResult)
throttleBucket.auctionID = 340
throttleBucket.quantity = 2
throttleBucket.buyoutAmount = 250
throttleBucket.containsOwnerItem = false
openItemDetail({ throttleBucket })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("2")
ns.UI.prompt:Submit()
check(
    "throttle test first popup opens",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 340
        and #calls.placeBids == 0
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 340)
throttleReady = false
throttleBucket.auctionID = 341
purchaseItemResultsRefresh()
check(
    "throttle wait keeps next bucket popup from opening",
    __securePopups.BUYOUT_AUCTION == nil
        and not ns.UI.confirm:IsShown()
        and ns.Auction.itemBuyout ~= nil
        and ns.Auction.itemBuyout.awaitingConfirm == true
        and #calls.placeBids == 1,
    tostring(ns.UI.messageText)
)
throttleReady = true
ns.Auction:RefreshNextItemBuyoutPromptIfWaiting(ns.Auction.itemBuyout)
check(
    "ready next bucket popup opens after throttle clears",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 341
        and #calls.placeBids == 1,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("ready next bucket prompt sends second purchase", #calls.placeBids == 2 and calls.placeBids[2].auctionID == 341)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 341)
check("throttled bucket flow completes", ns.Auction.itemBuyout == nil and #calls.placeBids == 2)
flushTimers(0.5)
purchaseItemResultsRefresh()
ns.UI:Back()

-- Regression: an unconfirmed purchase times out without claiming success.
fallbackBucket = copyItemResult(savedItemResult)
fallbackBucket.auctionID = 350
fallbackBucket.quantity = 2
fallbackBucket.buyoutAmount = 250
fallbackBucket.containsOwnerItem = false
openItemDetail({ fallbackBucket })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("2")
ns.UI.prompt:Submit()
check(
    "fallback test popup opens before sending",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 350
        and #calls.placeBids == 0
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("fallback test sent first purchase", #calls.placeBids == 1 and __securePopups.BUYOUT_AUCTION == nil)
flushTimers(1.5)
check(
    "unconfirmed buyout timeout aborts without reporting success",
    ns.Auction.itemBuyout == nil
        and #calls.placeBids == 1
        and not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION == nil
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("not confirmed", 1, true) ~= nil
        and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
    tostring(ns.UI.messageText)
)
flushTimers(0.5)
purchaseItemResultsRefresh()
ns.UI:Back()

-- Confirm off still requires the hardware prompt for later items.
previousConfirmSetting = ns.db.confirm
ns.db.confirm = "off"
confirmOffBucket = copyItemResult(savedItemResult)
confirmOffBucket.auctionID = 360
confirmOffBucket.quantity = 2
confirmOffBucket.buyoutAmount = 250
confirmOffBucket.containsOwnerItem = false
openItemDetail({ confirmOffBucket })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("2")
ns.UI.prompt:Submit()
check(
    "confirm off opens secure Blizzard buyout popup for first item",
    not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 360
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 0,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("confirm-off first popup sends first item", #calls.placeBids == 1 and calls.placeBids[1].auctionID == 360)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 360)
confirmOffBucket.auctionID = 361
purchaseItemResultsRefresh()
check(
    "confirm off still opens Blizzard popup for next item",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 361
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 1,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("confirm-off popup sends second item", #calls.placeBids == 2 and calls.placeBids[2].auctionID == 361)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 361)
check("confirm-off bucket flow completes", ns.Auction.itemBuyout == nil)
ns.db.confirm = previousConfirmSetting
flushTimers(0.5)
purchaseItemResultsRefresh()
ns.UI:Back()

-- Leaving the detail aborts unsent purchases and closes the prompt.
abortBucket = copyItemResult(savedItemResult)
abortBucket.auctionID = 370
abortBucket.quantity = 2
abortBucket.buyoutAmount = 250
abortBucket.containsOwnerItem = false
openItemDetail({ abortBucket })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("2")
ns.UI.prompt:Submit()
SimulateSecurePopupClick("BUYOUT_AUCTION")
check(
    "abort test sent first item",
    #calls.placeBids == 1 and __securePopups.BUYOUT_AUCTION == nil and ns.Auction.itemBuyout ~= nil
)
ns.UI:Back()
check(
    "leaving detail aborts bucket buyout",
    ns.Auction.itemBuyout == nil
        and ns.Auction.mode == "browse"
        and not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION == nil,
    tostring(ns.Auction.itemBuyout) .. "/" .. tostring(ns.Auction.mode)
)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 370)
check("aborted bucket buyout sends no remaining item", #calls.placeBids == 1)

;(function()
    -- Regression: BIDS_UPDATED alone does not settle a pending buyout.
    local bidsOnlyBucket = copyItemResult(savedItemResult)
    bidsOnlyBucket.auctionID = 380
    bidsOnlyBucket.quantity = 2
    bidsOnlyBucket.buyoutAmount = 250
    bidsOnlyBucket.containsOwnerItem = false
    openItemDetail({ bidsOnlyBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("2")
    ns.UI.prompt:Submit()
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    ns.Auction:OnEvent("BIDS_UPDATED")
    local bidsOnlyJob = ns.Auction.itemBuyout
    check(
        "BIDS_UPDATED alone does not complete the bulk buyout",
        bidsOnlyJob ~= nil
            and bidsOnlyJob.succeeded == 0
            and bidsOnlyJob.quantity == 0
            and ns.CancelService.PendingCount(bidsOnlyJob) == 1
            and #calls.placeBids == 1
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    ns.Auction:AbortItemBuyout("test cleanup", false, true)
    ns.UI:Back()

    -- Regression: a completion for an unrelated auction is ignored.
    local wrongIDBucket = copyItemResult(savedItemResult)
    wrongIDBucket.auctionID = 390
    wrongIDBucket.quantity = 2
    wrongIDBucket.buyoutAmount = 250
    wrongIDBucket.containsOwnerItem = false
    openItemDetail({ wrongIDBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("2")
    ns.UI.prompt:Submit()
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 999)
    local wrongIDJob = ns.Auction.itemBuyout
    check(
        "completion for an unrelated auction does not settle pending purchase",
        wrongIDJob ~= nil
            and wrongIDJob.succeeded == 0
            and wrongIDJob.quantity == 0
            and ns.CancelService.PendingCount(wrongIDJob) == 1
            and #calls.placeBids == 1
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    ns.Auction:OnEvent("BIDS_UPDATED")
    check(
        "wrong-auction completion and bid update leave pending purchase",
        ns.Auction.itemBuyout == wrongIDJob
            and wrongIDJob.succeeded == 0
            and wrongIDJob.quantity == 0
            and ns.CancelService.PendingCount(wrongIDJob) == 1
            and #calls.placeBids == 1
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    ns.Auction:AbortItemBuyout("test cleanup", false, true)
    ns.UI:Back()

    -- Regression: a blocked protected action aborts the active buyout.
    local blockedBucket = copyItemResult(savedItemResult)
    blockedBucket.auctionID = 395
    blockedBucket.quantity = 2
    blockedBucket.buyoutAmount = 250
    blockedBucket.containsOwnerItem = false
    openItemDetail({ blockedBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("2")
    ns.UI.prompt:Submit()
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    ns.Auction:OnEvent("ADDON_ACTION_BLOCKED", "ActionHouse", "PlaceBid")
    check(
        "blocked action event aborts the active buyout with an error",
        ns.Auction.itemBuyout == nil
            and #calls.placeBids == 1
            and not ns.UI.confirm:IsShown()
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("blocked", 1, true) ~= nil
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()

    -- Single-action PlaceBid settles only on a matching purchase completion.
    local singleActionRow = copyItemResult(savedItemResult)
    singleActionRow.auctionID = 399
    singleActionRow.quantity = 1
    singleActionRow.buyoutAmount = 250
    singleActionRow.containsOwnerItem = false
    openItemDetail({ singleActionRow })
    calls.placeBid = nil
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:ConfirmBuyout(ns.UI.state:GetSelected())
    check(
        "single action opens Blizzard buyout popup without addon PlaceBid",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 399
            and __securePopups.BUYOUT_AUCTION.data.buyout == 250
            and calls.placeBid == nil
            and ns.Auction.actionPending == true,
        tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    check(
        "single action sends buyout from Blizzard popup",
        calls.placeBid ~= nil and calls.placeBid.auctionID == 399 and ns.Auction.actionPending == true,
        calls.placeBid and calls.placeBid.auctionID
    )
    ns.Auction:OnEvent("BIDS_UPDATED")
    check(
        "BIDS_UPDATED does not complete a single auction action",
        ns.Auction.actionPending == true
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Auction action completed", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 399)
    check(
        "single auction action completes on matching purchase event",
        ns.Auction.actionPending == false
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Auction action completed.", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()
end)()

-- Secure Blizzard BUYOUT_AUCTION popup flow regressions ---------------------
do
    local secureBucket = copyItemResult(savedItemResult)
    secureBucket.auctionID = 500
    secureBucket.quantity = 2
    secureBucket.buyoutAmount = 750
    secureBucket.containsOwnerItem = false
    openItemDetail({ secureBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("2")
    ns.UI.prompt:Submit()
    check(
        "secure buyout opens Blizzard popup for first auction",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 500
            and __securePopups.BUYOUT_AUCTION.data.buyout == 750
            and #(calls.placeBids or {}) == 0,
        tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    ns.UI.frame:ProtectedClick("confirm")
    check(
        "addon confirm macro does not call PlaceBid for a secure buyout popup",
        #(calls.placeBids or {}) == 0
            and __securePopups.BUYOUT_AUCTION ~= nil
            and ns.UI.confirm.confirmButton:GetAttribute("macrotext")
                == '/run ActionHouseVimFrame:ProtectedClick("confirm")'
    )
    InputSim.pressKey("y")
    check(
        "keyboard y accepts Blizzard buyout popup through Blizzard OnAccept",
        #(calls.placeBids or {}) == 1
            and calls.placeBids[1].auctionID == 500
            and calls.placeBids[1].amount == 750
            and __securePopups.BUYOUT_AUCTION == nil
            and ns.Auction.itemBuyout ~= nil,
        calls.placeBids[1] and calls.placeBids[1].amount
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 500)
    secureBucket.auctionID = 501
    secureBucket.quantity = 1
    purchaseItemResultsRefresh()
    check(
        "second secure buyout popup uses refreshed auction and step price",
        __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 501
            and __securePopups.BUYOUT_AUCTION.data.buyout == 750
            and #calls.placeBids == 1,
        tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    InputSim.pressKey("n")
    check(
        "cancelling Blizzard buyout popup stops queue without claiming completion",
        ns.Auction.itemBuyout == nil
            and __securePopups.BUYOUT_AUCTION == nil
            and #calls.placeBids == 1
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("cancelled", 1, true) ~= nil
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 501)
    check("late completion after popup cancel sends nothing more", #calls.placeBids == 1)
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()

    -- Controller A confirms the secure popup through the same key path.
    local padBucket = copyItemResult(savedItemResult)
    padBucket.auctionID = 510
    padBucket.quantity = 1
    padBucket.buyoutAmount = 250
    padBucket.containsOwnerItem = false
    openItemDetail({ padBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("1")
    ns.UI.prompt:Submit()
    check(
        "controller test opens Blizzard buyout popup",
        __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 510
            and __securePopups.BUYOUT_AUCTION.data.buyout == 250
            and #(calls.placeBids or {}) == 0
    )
    InputSim.simulateGamepadButton("PAD1")
    check(
        "controller A confirms Blizzard buyout popup once",
        #(calls.placeBids or {}) == 1
            and calls.placeBids[1].auctionID == 510
            and calls.placeBids[1].amount == 250
            and __securePopups.BUYOUT_AUCTION == nil,
        calls.placeBids[1] and calls.placeBids[1].amount
    )
    ns.Gamepad:SetActive(false)
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 510)
    check("controller buyout completes on confirmed purchase", ns.Auction.itemBuyout == nil)
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()

    -- Missing Blizzard popup support aborts the queue with a clear error.
    local missingBucket = copyItemResult(savedItemResult)
    missingBucket.auctionID = 520
    missingBucket.quantity = 1
    missingBucket.buyoutAmount = 250
    missingBucket.containsOwnerItem = false
    openItemDetail({ missingBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("1")
    local savedPopupShow = StaticPopup_Show
    StaticPopup_Show = function()
        return nil
    end
    ns.UI.prompt:Submit()
    StaticPopup_Show = savedPopupShow
    check(
        "unavailable Blizzard buyout popup aborts without purchase",
        ns.Auction.itemBuyout == nil
            and #(calls.placeBids or {}) == 0
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("unavailable", 1, true) ~= nil
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()
end
setItemResults({ savedItemResult })

ns.Manage.optimisticCancelled = {}
ownedResults[3] = {
    auctionID = 303,
    itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
    quantity = 5,
    bidAmount = 900,
    buyoutAmount = 1800,
    timeLeftSeconds = 3600,
    status = 0,
}
ns.UI:SetTab("owned")
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers()
check("shift owned rows", ns.UI.state:GetRowCount() == 3, ns.UI.state:GetRowCount())

;(function()
    local function fireEvent(frame, event, ...)
        local handler = frame and frame.__scripts and frame.__scripts.OnEvent
        if handler then
            handler(frame, event, ...)
        end
    end

    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    shiftDown = false
    ns.UI.shiftCompareState = false
    ns.UI:ClearShiftComparison()
    gameTooltip.__shown = false
    gameTooltip.__owner = nil
    gameTooltip.__link = nil
    gameTooltip.__compare = false
    local shiftOwnedRow1 = ns.UI.state.rows[1]
    local shiftOwnedRow2 = ns.UI.state.rows[2]
    local shiftFrame1 = rowFrameFor(1)
    local shiftFrame2 = rowFrameFor(2)
    shiftDown = false
    fireEvent(ns.UI.updateEvents, "MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    check(
        "shift modifier event inspects cursor row without update",
        gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow1.itemLink
            and gameTooltip.__owner == shiftFrame1
            and gameTooltip.__compare == true
            and ns.UI.state.cursor == 1,
        tostring(gameTooltip.__link) .. "/" .. tostring(gameTooltip.__compare)
    )
    shiftDown = true
    rowMouseEnter(2)
    check(
        "shift hover does not replace cursor tooltip",
        gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow1.itemLink
            and gameTooltip.__owner == shiftFrame1,
        tostring(gameTooltip.__link)
    )
    ns.Keymap:OnKey("j", "J")
    check(
        "shift keyboard move updates cursor tooltip",
        ns.UI.state.cursor == 2
            and gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow2.itemLink
            and gameTooltip.__owner == shiftFrame2,
        tostring(ns.UI.state.cursor) .. "/" .. tostring(gameTooltip.__link)
    )
    rowMouseEnter(1)
    local shiftFrameLeave = rowFrameFor(1)
    if shiftFrameLeave and shiftFrameLeave.__scripts.OnLeave then
        shiftFrameLeave.__scripts.OnLeave(shiftFrameLeave)
    end
    check(
        "shift row leave preserves cursor tooltip",
        gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow2.itemLink
            and gameTooltip.__owner == shiftFrame2,
        tostring(gameTooltip.__link)
    )
    ns.UI.list.frame.__scripts.OnMouseWheel(ns.UI.list.frame, 1)
    check(
        "shift wheel move updates cursor tooltip",
        ns.UI.state.cursor == 1
            and gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow1.itemLink
            and gameTooltip.__owner == shiftFrame1,
        tostring(ns.UI.state.cursor) .. "/" .. tostring(gameTooltip.__link)
    )
    mouseLeftDown = true
    rowMouseDown(2, "LeftButton")
    rowMouseUp(2, "LeftButton")
    mouseLeftDown = false
    check(
        "shift click updates cursor tooltip",
        ns.UI.state.cursor == 2
            and gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow2.itemLink
            and gameTooltip.__owner == shiftFrame2,
        tostring(ns.UI.state.cursor) .. "/" .. tostring(gameTooltip.__link)
    )
    shiftDown = false
    fireEvent(ns.UI.updateEvents, "MODIFIER_STATE_CHANGED", "LSHIFT", 0)
    check(
        "shift release hides cursor tooltip",
        gameTooltip.__shown == false
            and gameTooltip.__compare == false
            and ns.UI.shiftCompareState == false
            and ns.UI.frame:GetScript("OnUpdate") == nil,
        tostring(gameTooltip.__shown) .. "/" .. tostring(ns.UI.shiftCompareState)
    )
end)()

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ownedShiftRow = ns.UI.state:GetSelected()
check("shift owned row link", ownedShiftRow and ownedShiftRow.itemLink ~= nil, ownedShiftRow and ownedShiftRow.itemLink)
ownedShiftFrame = ns.UI.list.rowFrames[ns.UI.state.cursor - ns.UI.state.top + 1]
gameTooltip.__shown = false
gameTooltip.__owner = nil
gameTooltip.__link = nil
gameTooltip.__lines = 0
shiftDown = true
ns.UI:UpdateShiftComparison()
check("shift owned tooltip shown", gameTooltip.__shown == true)
check("shift owned tooltip link", gameTooltip.__link == ownedShiftRow.itemLink, gameTooltip.__link)
check("shift owned tooltip owner", ownedShiftFrame ~= nil and gameTooltip.__owner == ownedShiftFrame)
shiftDown = false
ns.UI:UpdateShiftComparison()
check("shift owned tooltip hidden", gameTooltip.__shown == false)
shiftDown = true
ns.UI:UpdateShiftComparison()
check("shift owned tooltip reshown", gameTooltip.__shown == true)
ownedUnlinkedIndex = nil
for index, row in ipairs(ns.UI.state.rows) do
    if not row.itemLink then
        ownedUnlinkedIndex = index
    end
end
check("shift owned unlinked row", ownedUnlinkedIndex ~= nil)
ns.UI.state:SetCursor(ownedUnlinkedIndex)
ns.UI:Refresh()
rowMouseEnter(1)
ns.UI:UpdateShiftComparison()
check(
    "shift owned unlinked cursor ignores linked hover",
    gameTooltip.__shown == false and ns.UI.shiftTooltipRow == nil,
    tostring(gameTooltip.__shown) .. "/" .. tostring(ns.UI.shiftTooltipRow)
)
if rowFrameFor(1).__scripts.OnLeave then
    rowFrameFor(1).__scripts.OnLeave(rowFrameFor(1))
end
shiftDown = false

ns.UI.state:SetCursor(2)
ns.UI:Refresh()
cancelRow = ns.UI.state:GetSelected()
check("cancel cursor row is active", cancelRow and cancelRow.auctionID == 301, cancelRow and cancelRow.auctionID)
cursorBeforeCancel = ns.UI.state.cursor
rowsBeforeCancel = ns.UI.state:GetRowCount()
check("cancel accepted", ns.Manage:CancelOwned(cancelRow) == true)
check(
    "managed cancel opens Blizzard popup",
    __securePopups.CANCEL_AUCTION ~= nil and __securePopups.CANCEL_AUCTION.data.auctionID == cancelRow.auctionID
)
SimulateSecurePopupClick()
for index, info in ipairs(ownedResults) do
    if info.auctionID == cancelRow.auctionID then
        table.remove(ownedResults, index)
        break
    end
end
ns.Manage:OnEvent("AUCTION_CANCELED", cancelRow.auctionID)
flushTimers()
check("cancel drops row", ns.UI.state:GetRowCount() == rowsBeforeCancel - 1, ns.UI.state:GetRowCount())
check("cancel keeps cursor", ns.UI.state.cursor == cursorBeforeCancel, ns.UI.state.cursor)

calls.ownedInfoCalls = 0
calls.canCancelCalls = 0
calls.cancelCostCalls = 0
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
ns.Manage:OnEvent("AUCTION_CANCELED", 302)
flushTimers()
check(
    "cancel events coalesce into one owned rebuild",
    calls.ownedInfoCalls == #ownedResults,
    tostring(calls.ownedInfoCalls) .. "/" .. tostring(#ownedResults)
)
check(
    "cancel eligibility is lazy per selected row",
    calls.canCancelCalls <= 1 and calls.cancelCostCalls <= 1,
    tostring(calls.canCancelCalls) .. "/" .. tostring(calls.cancelCostCalls)
)
check("previous cancel pin cleared", ns.Manage.cancelPin == nil, ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID)

ns.Manage.ownedTerminal = {}
ns.Manage.ownedSnapshots = {}
ns.Manage.ownedPendingByName = {}
ns.Manage.ownedNotices = {}
ownedResults = {
    {
        auctionID = 501,
        itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2770",
        quantity = 1,
        bidAmount = 1000,
        buyoutAmount = 2000,
        timeLeftSeconds = 3000,
        status = 0,
        bidder = nil,
    },
    {
        auctionID = 502,
        itemKey = { itemID = 2771, itemLevel = 32, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2771",
        quantity = 1,
        bidAmount = 2000,
        buyoutAmount = 4000,
        timeLeftSeconds = 2000,
        status = 0,
        bidder = nil,
    },
    {
        auctionID = 503,
        itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2770",
        quantity = 1,
        bidAmount = 3000,
        buyoutAmount = 6000,
        timeLeftSeconds = 1000,
        status = 0,
        bidder = nil,
    },
}
ns.UI:SetTab("owned")
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers()
check("pin fixture rows", ns.UI.state:GetRowCount() == 3, ns.UI.state:GetRowCount())
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
pinCancelRow = ns.UI.state:GetSelected()
check("pin cancel row", pinCancelRow and pinCancelRow.auctionID == 502, pinCancelRow and pinCancelRow.auctionID)
pinCursor = ns.UI.state.cursor
check("pin cancel accepted", ns.Manage:CancelOwned(pinCancelRow) == true)
check(
    "pin created",
    ns.Manage.cancelPin ~= nil and ns.Manage.cancelPin.auctionID == 502,
    ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID
)
SimulateSecurePopupClick()

ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers(0)
check("pin keeps cursor while auction present", ns.UI.state.cursor == pinCursor, ns.UI.state.cursor)
check(
    "pin survives refresh while auction present",
    ns.Manage.cancelPin ~= nil and ns.Manage.cancelPin.auctionID == 502,
    ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID
)

for index, info in ipairs(ownedResults) do
    if info.auctionID == 502 then
        table.remove(ownedResults, index)
        break
    end
end
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers(0)
check("pin keeps cursor on settling refresh", ns.UI.state.cursor == pinCursor, ns.UI.state.cursor)
check(
    "pin cleared once auction gone",
    ns.Manage.cancelPin == nil,
    ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID
)

ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers(0)
check("ordinary refresh preserves cursor after pin cleared", ns.UI.state.cursor == pinCursor, ns.UI.state.cursor)

ns.Manage:OnEvent("AUCTION_CANCELED", 502)
flushTimers()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
expiryCancelRow = ns.UI.state:GetSelected()
check(
    "expiry cancel row",
    expiryCancelRow and expiryCancelRow.auctionID == 501,
    expiryCancelRow and expiryCancelRow.auctionID
)
check("expiry cancel accepted", ns.Manage:CancelOwned(expiryCancelRow) == true)
SimulateSecurePopupClick()
advanceTime(21)
for index, info in ipairs(ownedResults) do
    if info.auctionID == 501 then
        table.remove(ownedResults, index)
        break
    end
end
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers()
check("long delayed cancel keeps cursor after row removed", ns.UI.state.cursor == 1, ns.UI.state.cursor)
check("long delayed pin clears once auction gone", ns.Manage.cancelPin == nil, ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID)

ns.Manage:OnEvent("AUCTION_CANCELED", 501)
flushTimers()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
tabCancelRow = ns.UI.state:GetSelected()
check("tab switch cancel row", tabCancelRow and tabCancelRow.auctionID == 503, tabCancelRow and tabCancelRow.auctionID)
check("tab switch cancel accepted", ns.Manage:CancelOwned(tabCancelRow) == true)
SimulateSecurePopupClick()
check(
    "tab switch pin active",
    ns.Manage.cancelPin ~= nil and ns.Manage.cancelPin.auctionID == 503,
    ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID
)
ns.UI:SetTab("buy")
check("tab switch clears pin", ns.Manage.cancelPin == nil, ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID)

calls.ownedInfoCalls = 0
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
ns.Manage:OnEvent("AUCTION_CANCELED", 503)
flushTimers()
check("owned events do not rebuild while on buy tab", calls.ownedInfoCalls == 0, calls.ownedInfoCalls)

originalSetColumns = ns.UI.List.SetColumns
setColumnsCalls = 0
ns.UI.List.SetColumns = function(list, spec)
    setColumnsCalls = setColumnsCalls + 1
    return originalSetColumns(list, spec)
end
ns.UI:Refresh()
ns.UI:Refresh()
ns.UI.List.SetColumns = originalSetColumns
check("refresh reuses unchanged list columns", setColumnsCalls == 0, setColumnsCalls)

themeNames = table.concat(ns.Theme:GetNames(), ",")
check(
    "theme names include all themes",
    themeNames:find("midnight", 1, true) ~= nil
        and themeNames:find("parchment", 1, true) ~= nil
        and themeNames:find("highcontrast", 1, true) ~= nil
        and themeNames:find("nord", 1, true) ~= nil
        and themeNames:find("espresso", 1, true) ~= nil
        and themeNames:find("catppuccin-mocha", 1, true) ~= nil
        and themeNames:find("catppuccin-macchiato", 1, true) ~= nil
        and themeNames:find("catppuccin-frappe", 1, true) ~= nil
        and themeNames:find("catppuccin-latte", 1, true) ~= nil
        and themeNames:find("dracula", 1, true) ~= nil
        and themeNames:find("gruvbox-dark", 1, true) ~= nil
        and themeNames:find("tokyo-night", 1, true) ~= nil
        and themeNames:find("rose-pine", 1, true) ~= nil
        and themeNames:find("stormwind", 1, true) ~= nil
        and themeNames:find("orgrimmar", 1, true) ~= nil
        and themeNames:find("moonglade", 1, true) ~= nil
        and themeNames:find("icecrown", 1, true) ~= nil
        and themeNames:find("fel", 1, true) ~= nil
        and themeNames:find("molten-core", 1, true) ~= nil
        and themeNames:find("flash-bang", 1, true) ~= nil
        and themeNames:find("sap", 1, true) ~= nil
        and themeNames:find("literally-me", 1, true) ~= nil
        and themeNames:find("kenergy", 1, true) ~= nil
        and themeNames:find("blade-runner-2049", 1, true) ~= nil
        and themeNames:find("duskwood", 1, true) ~= nil
        and themeNames:find("ironforge", 1, true) ~= nil
        and themeNames:find("thunder-bluff", 1, true) ~= nil
        and themeNames:find("zandalar", 1, true) ~= nil
        and themeNames:find("elwynn", 1, true) ~= nil
        and themeNames:find("dalaran", 1, true) ~= nil
        and themeNames:find("blackrock-spire", 1, true) ~= nil
        and themeNames:find("ungoro", 1, true) ~= nil
        and themeNames:find("murloc", 1, true) ~= nil
        and themeNames:find("hearthstone-inn", 1, true) ~= nil
        and themeNames:find("kanagawa", 1, true) ~= nil
        and themeNames:find("everforest", 1, true) ~= nil
        and themeNames:find("solarized-light", 1, true) ~= nil
        and themeNames:find("capuchin", 1, true) == nil,
    themeNames
)
for _, themeName in ipairs(ns.Theme:GetNames()) do
    local palette = ns.Theme:GetPalette(themeName)
    check(
        "theme palette contrast keys " .. themeName,
        palette ~= nil and palette.dim ~= nil and palette.selectedText ~= nil
    )
end
roseQuality = ns.Theme:GetPalette("rose-pine").quality
check(
    "theme quality keyed from zero",
    roseQuality ~= nil and roseQuality[0] ~= nil and roseQuality[1] ~= nil and roseQuality[0][2] ~= roseQuality[1][2],
    roseQuality and roseQuality[1] and roseQuality[1][2]
)
check(
    "rose-pine uncommon quality is green",
    roseQuality ~= nil
        and roseQuality[2] ~= nil
        and roseQuality[2][2] > roseQuality[2][1]
        and roseQuality[2][2] > roseQuality[2][3],
    roseQuality and roseQuality[2] and roseQuality[2][2]
)
NEW_THEME_NAMES = {
    "stormwind",
    "orgrimmar",
    "moonglade",
    "icecrown",
    "fel",
    "molten-core",
    "flash-bang",
    "sap",
    "literally-me",
    "kenergy",
    "blade-runner-2049",
    "duskwood",
    "ironforge",
    "thunder-bluff",
    "zandalar",
    "elwynn",
    "dalaran",
    "blackrock-spire",
    "ungoro",
    "murloc",
    "hearthstone-inn",
    "kanagawa",
    "everforest",
    "solarized-light",
}
for _, themeName in ipairs(NEW_THEME_NAMES) do
    local palette = ns.Theme:GetPalette(themeName)
    check("new theme exists " .. themeName, palette ~= nil and ns.Theme:GetDisplayName(themeName) ~= themeName)
    check(
        "new theme readable text " .. themeName,
        themeContrast(palette.text, palette.panelBg) >= 4.5
            and themeContrast(palette.dim, palette.panelBg) >= 4.5
            and themeContrast(palette.gold, palette.titleBg) >= 4.5,
        themeName
    )
    check(
        "new theme readable selection " .. themeName,
        themeContrast(palette.selectedText, themeComposite(palette.cursorFill, palette.rowStripe2)) >= 4.5,
        themeName
    )
    if palette.quality then
        for quality = 0, 7 do
            check(
                "new theme quality complete " .. themeName .. " " .. quality,
                palette.quality[quality] ~= nil and themeContrast(palette.quality[quality], palette.panelBg) >= 4.0
            )
        end
    end
end
check(
    "theme display names with spaces resolve",
    ns.Theme:IsValid("Flash Bang")
        and ns.Theme:IsValid("Molten Core")
        and ns.Theme:IsValid("Literally Me")
        and ns.Theme:IsValid("Blade Runner 2049")
        and ns.Theme:IsValid("Thunder Bluff")
        and ns.Theme:IsValid("Blackrock Spire")
        and ns.Theme:IsValid("Un'Goro Crater")
        and ns.Theme:IsValid("Hearthstone Inn")
        and ns.Theme:IsValid("Solarized Light")
)
check(
    "theme aliases resolve",
    ns.Theme:IsValid("flashbang")
        and ns.Theme:IsValid("gosling")
        and ns.Theme:IsValid("drive")
        and ns.Theme:IsValid("ken")
        and ns.Theme:IsValid("barbie")
        and ns.Theme:IsValid("br2049")
        and ns.Theme:IsValid("blackrock")
        and ns.Theme:IsValid("ungoro-crater")
        and ns.Theme:IsValid("un'goro")
        and ns.Theme:IsValid("crater")
        and ns.Theme:IsValid("hearthstone")
        and ns.Theme:IsValid("inn")
        and ns.Theme:IsValid("solarized")
        and ns.Theme:IsValid("sol-light")
)
midnightBg = ns.Theme:Current().bg[1]
ns.Commands:Run("theme espresso")
check("espresso theme applied", ns.Theme:Name() == "espresso" and ns.db.theme == "espresso", ns.Theme:Name())
check("espresso changes palette", ns.Theme:Current().bg[1] ~= midnightBg)
ns.Commands:Run("theme capuchin")
check("legacy capuchin alias removed", ns.Theme:Name() == "espresso" and ns.db.theme == "espresso", ns.Theme:Name())
check(
    "legacy alias rejected as unknown",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Unknown theme", 1, true) ~= nil,
    ns.UI.messageText
)
ns.db.theme = "capuchin"
ns.Theme:Init()
check(
    "saved capuchin migrates to espresso",
    ns.Theme:Name() == "espresso" and ns.db.theme == "espresso",
    tostring(ns.Theme:Name()) .. "/" .. tostring(ns.db.theme)
)
ns.Commands:Run("set theme=parchment")
check("set theme parchment", ns.Theme:Name() == "parchment" and ns.db.theme == "parchment", ns.Theme:Name())
check("parchment is light", ns.Theme:Current().bg[1] > 0.5, ns.Theme:Current().bg[1])
ns.Commands:Run("theme not-a-theme")
check("invalid theme rejected", ns.Theme:Name() == "parchment" and ns.db.theme == "parchment", ns.Theme:Name())
check(
    "invalid theme message",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Unknown theme", 1, true) ~= nil,
    ns.UI.messageText
)

ns.Commands:Run("theme catppuccin-mocha")
check("catppuccin mocha dark", ns.Theme:Name() == "catppuccin-mocha" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme catppuccin-macchiato")
check("catppuccin macchiato applied", ns.Theme:Name() == "catppuccin-macchiato" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme catppuccin-frappe")
check("catppuccin frappe applied", ns.Theme:Name() == "catppuccin-frappe" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme catppuccin-latte")
check(
    "catppuccin latte light",
    ns.Theme:Name() == "catppuccin-latte" and ns.Theme:Current().bg[1] > 0.5,
    ns.Theme:Current().bg[1]
)
ns.Commands:Run("theme dracula")
check("dracula theme applied", ns.Theme:Name() == "dracula" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme gruvbox-dark")
check("gruvbox dark theme applied", ns.Theme:Name() == "gruvbox-dark" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme tokyo-night")
check("tokyo night theme applied", ns.Theme:Name() == "tokyo-night" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme rose-pine")
check("rose pine theme applied", ns.Theme:Name() == "rose-pine" and ns.Theme:Current().bg[1] < 0.5)

for _, themeName in ipairs(NEW_THEME_NAMES) do
    ns.Commands:Run("theme " .. themeName)
    check("new theme applies " .. themeName, ns.Theme:Name() == themeName and ns.db.theme == themeName)
end
ns.Commands:Run("theme flash bang")
check(
    "flash bang display name applies",
    ns.Theme:Name() == "flash-bang" and ns.db.theme == "flash-bang",
    ns.Theme:Name()
)
check(
    "flash bang command fires gag",
    ns.UI.themeGag ~= nil and ns.UI.themeGag.kind == "flash" and ns.UI.themeEffects.flash.__shown,
    ns.UI.themeGag and ns.UI.themeGag.kind
)
flashPeak = ns.UI.themeGag.peak
ns.UI:OnUpdate(0.14)
check(
    "flash bang gag fades",
    ns.UI.themeGag ~= nil and ns.UI.themeEffects.flash.__color[4] < flashPeak,
    ns.UI.themeEffects.flash.__color[4]
)
ns.UI:OnUpdate(0.2)
check("flash bang gag clears", ns.UI.themeGag == nil and not ns.UI.themeEffects.flash.__shown)

ns.Commands:Run("theme sap")
check(
    "sap applies with gag",
    ns.Theme:Name() == "sap" and ns.UI.themeGag ~= nil and ns.UI.themeGag.kind == "sap",
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.UI:OnUpdate(0.2)
check(
    "sap gag drifts without hijacking status",
    ns.UI.themeGag ~= nil
        and ns.UI.themeEffects.zzz[1].__shown
        and ns.UI.messageText == "theme = sap"
        and not ns.UI.themePicker:IsShown(),
    ns.UI.messageText
)
ns.UI:OnUpdate(2)
check("sap gag clears", ns.UI.themeGag == nil and not ns.UI.themeEffects.zzz[1].__shown)

ns.Commands:Run("theme murloc")
check(
    "murloc applies with bubble gag",
    ns.Theme:Name() == "murloc" and ns.UI.themeGag ~= nil and ns.UI.themeGag.kind == "murloc",
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.UI:OnUpdate(0.35)
check(
    "murloc bubbles rise without hijacking status",
    ns.UI.themeGag ~= nil and ns.UI.themeEffects.bubbles[2].__shown and ns.UI.messageText == "theme = murloc",
    ns.UI.messageText
)
ns.UI:OnUpdate(2)
check("murloc gag clears", ns.UI.themeGag == nil and not ns.UI.themeEffects.bubbles[2].__shown)

ns.Commands:Run("theme hearthstone-inn")
check(
    "hearthstone inn is static",
    ns.Theme:Name() == "hearthstone-inn" and ns.UI.themeGag == nil and ns.UI.messageText == "theme = hearthstone-inn",
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.Commands:Run("theme thunder bluff")
check("thunder bluff display name applies", ns.Theme:Name() == "thunder-bluff", ns.Theme:Name())
ns.Commands:Run("theme un'goro crater")
check("un'goro display name applies", ns.Theme:Name() == "ungoro", ns.Theme:Name())
ns.Commands:Run("theme solarized")
check("solarized alias applies", ns.Theme:Name() == "solarized-light", ns.Theme:Name())

ns.Commands:Run("theme midnight")
ns.Commands:Run("theme")
flashIndex = nil
for index, themeName in ipairs(ns.Theme:GetNames()) do
    if themeName == "flash-bang" then
        flashIndex = index
        break
    end
end
serialBeforePreview = ns.UI.themeGagSerial
ns.UI.themePicker:Select(flashIndex)
check(
    "theme preview stays silent",
    ns.Theme:Name() == "flash-bang" and ns.UI.themeGag == nil and ns.UI.themeGagSerial == serialBeforePreview,
    tostring(ns.Theme:Name()) .. "/" .. tostring(ns.UI.themeGagSerial)
)
ns.UI.themePicker:Apply()
check(
    "theme picker commit fires gag once",
    ns.UI.themeGag ~= nil and ns.UI.themeGag.kind == "flash" and ns.UI.themeGagSerial == serialBeforePreview + 1,
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.UI:OnUpdate(1)

ns.Commands:Run("set gags=off")
check("gags off setting", ns.db.themeGags == false and ns.UI.messageText == "gags = off", ns.UI.messageText)
serialWithGagsOff = ns.UI.themeGagSerial
ns.Commands:Run("theme murloc")
check(
    "gags off suppresses murloc effects",
    ns.Theme:Name() == "murloc" and ns.UI.themeGag == nil and ns.UI.themeGagSerial == serialWithGagsOff,
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.Commands:Run("theme flash-bang")
check(
    "gags off suppresses effects",
    ns.Theme:Name() == "flash-bang" and ns.UI.themeGag == nil and ns.UI.themeGagSerial == serialWithGagsOff,
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.Commands:Run("set gags=on")
check("gags on setting", ns.db.themeGags == true and ns.UI.messageText == "gags = on", ns.UI.messageText)

ns.Commands:Run("theme midnight")
check("theme restored to midnight", ns.Theme:Name() == "midnight" and ns.db.theme == "midnight")
ns.Commands:Run("theme")
check(
    "theme command opens picker",
    ns.UI.themePicker:IsShown() and ns.UI.state.mode == "THEME" and ns.UI.themePicker.selected == 1,
    tostring(ns.UI.themePicker:IsShown()) .. "/" .. tostring(ns.UI.state.mode)
)
ns.UI.themePicker:Key("G")
check("theme picker G selects last", ns.UI.themePicker.selected == #ns.Theme:GetNames())
check(
    "highlighting theme switches live",
    ns.UI.themePicker:IsShown() and ns.Theme:Name() == "solarized-light" and ns.db.theme == "solarized-light",
    ns.Theme:Name()
)
check("theme picker renders window", #ns.UI.themePicker.names == #ns.Theme:GetNames())
ns.UI.themePicker:Key("Enter")
check(
    "theme picker applies selected",
    not ns.UI.themePicker:IsShown() and ns.Theme:Name() == "solarized-light" and ns.db.theme == "solarized-light",
    ns.Theme:Name()
)
ns.Commands:Run("theme")
ns.UI.themePicker:Key("Space")
check(
    "theme picker applies selected with Space",
    not ns.UI.themePicker:IsShown() and ns.Theme:Name() == "solarized-light",
    ns.Theme:Name()
)
ns.Commands:Run("theme")
check(
    "theme picker preselects current",
    ns.UI.themePicker:IsShown() and ns.UI.themePicker.selected == #ns.Theme:GetNames(),
    ns.UI.themePicker.selected
)
ns.UI.themePicker:Key("k")
check("theme picker k switches live", ns.UI.themePicker:IsShown() and ns.Theme:Name() == "everforest", ns.Theme:Name())
ns.UI.themePicker:Key("Esc")
check(
    "theme picker escape leaves highlighted theme",
    not ns.UI.themePicker:IsShown() and ns.UI.state.mode == "NORMAL" and ns.Theme:Name() == "everforest",
    ns.Theme:Name()
)
ns.Commands:Run("theme midnight")
check("theme restored again", ns.Theme:Name() == "midnight")

ns.Commands:Run("theme create mytheme from nord")
check(
    "custom theme created",
    ns.Theme:Name() == "mytheme"
        and ns.db.theme == "mytheme"
        and ns.db.customThemes.mytheme ~= nil
        and ns.db.customThemes.mytheme.base == "nord",
    ns.Theme:Name()
)
check("custom theme listed", ns.Theme:IsValid("mytheme") and not ns.Theme:IsBuiltin("mytheme"))
nordBg = ns.Theme:GetPalette("nord").bg[1]
ns.Commands:Run("theme set mytheme bg #101820")
check(
    "custom theme color set",
    ns.Theme:Current().bg[1] < nordBg and ns.Theme:Current().bg[1] < 0.1,
    ns.Theme:Current().bg[1]
)
ns.Commands:Run("theme set mytheme nope #101820")
check(
    "custom theme invalid slot rejected",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Unknown color slot", 1, true) ~= nil,
    ns.UI.messageText
)
ns.Commands:Run("theme set mytheme text notacolor")
check(
    "custom theme invalid color rejected",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Invalid color", 1, true) ~= nil,
    ns.UI.messageText
)
ns.Commands:Run("theme delete nord")
check(
    "built-in theme cannot be deleted",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Cannot delete built-in", 1, true) ~= nil,
    ns.UI.messageText
)
ns.Commands:Run("theme delete mytheme")
check(
    "custom theme deleted and fallback",
    ns.db.customThemes.mytheme == nil and ns.Theme:Name() == "midnight",
    ns.Theme:Name()
)

ns.Commands:Run("theme")
ns.UI.themePicker:Key("c")
check("picker custom prompt open", ns.UI:IsPromptOpen())
ns.UI.prompt.edit:SetText("myui")
ns.UI.prompt:Submit()
check(
    "picker created custom theme",
    ns.db.customThemes.myui ~= nil and ns.Theme:Name() == "myui" and ns.UI.themePicker:IsShown(),
    ns.Theme:Name()
)
ns.UI.themePicker:Key("e")
check(
    "picker editor opened",
    ns.UI.themePicker.view == "editor" and ns.UI.themePicker.editThemeName == "myui",
    ns.UI.themePicker.view
)
ns.UI.themePicker:Key("Space")
check("editor color prompt open from Space", ns.UI:IsPromptOpen())
ns.UI.prompt.edit:SetText("#112233")
ns.UI.prompt:Submit()
check(
    "editor changed color",
    type(ns.db.customThemes.myui.colors.bg) == "string" and ns.db.customThemes.myui.colors.bg:sub(1, 7) == "#112233",
    ns.db.customThemes.myui.colors.bg
)
ns.UI.themePicker:Key("r")
check("editor reset color", ns.db.customThemes.myui.colors.bg == nil)
for _, handler in ipairs((ns.UI.themePicker.frame.__hooks and ns.UI.themePicker.frame.__hooks.OnMouseDown) or {}) do
    handler(ns.UI.themePicker.frame, "MiddleButton")
end
check("middle click returns editor to themes", ns.UI.themePicker.view == "themes" and ns.UI.themePicker:IsShown())
flushTimers()
for _, handler in ipairs((ns.UI.themePicker.frame.__hooks and ns.UI.themePicker.frame.__hooks.OnMouseDown) or {}) do
    handler(ns.UI.themePicker.frame, 3)
end
check("middle click closes theme picker after editor flow", not ns.UI.themePicker:IsShown())
ns.Commands:Run("theme")
ns.UI.themePicker:Key("Delete")
check("delete custom confirm shown", ns.UI.confirm:IsShown())
ns.UI.confirm:Resolve(true)
check("picker deleted custom theme", ns.db.customThemes.myui == nil and ns.Theme:Name() == "midnight", ns.Theme:Name())
ns.UI.themePicker:Key("Esc")

ns.UI:OpenCommand()
ns.UI.prompt.edit:SetText("theme midnight")
ns.UI.prompt:Submit()
ns.UI:OpenCommand()
ns.UI.prompt:RefreshSuggestion()
check(
    "command history ghost suggestion",
    ns.UI.prompt.suggestionCandidate == "theme midnight",
    ns.UI.prompt.suggestionCandidate
)
ns.UI.prompt.edit:SetText("the")
ns.UI.prompt:RefreshSuggestion()
check(
    "command history prefix suggestion",
    ns.UI.prompt.suggestionCandidate == "theme midnight",
    ns.UI.prompt.suggestionCandidate
)
ns.UI.prompt:Complete(1)
check("command history tab accepts", ns.UI.prompt.edit:GetText() == "theme midnight", ns.UI.prompt.edit:GetText())
ns.UI.prompt:Complete(-1)
check("command history shift-tab restores", ns.UI.prompt.edit:GetText() == "the", ns.UI.prompt.edit:GetText())
ns.UI.prompt:Close()
ns.UI:OpenCommand()
ns.UI.prompt.edit:SetText("prob")
ns.UI.prompt:RefreshSuggestion()
ns.UI.prompt:Complete(1)
check("command completion fallback works", ns.UI.prompt.edit:GetText() == "probe", ns.UI.prompt.edit:GetText())
ns.UI.prompt:Close()

