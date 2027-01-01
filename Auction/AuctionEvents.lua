local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

local call = ns.Compat.CallAuction
local safeText = ns.Compat.SafeText
local nowSeconds = ns.Compat.Now

local internal = Auction.internal or {}
local itemKeyString = internal.itemKeyString

function Auction:OnEvent(event, ...)
    if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        if not self.active or self.mode ~= "browse" then
            return
        end
        if self.pending ~= "browse" then
            self:NoteIgnoredBrowseEvent()
            return
        end
        local token
        if #self.browseRequests > 0 then
            token = table.remove(self.browseRequests, 1)
        end
        if token and self.pendingBrowseToken and token ~= self.pendingBrowseToken then
            self:NoteIgnoredBrowseEvent()
            return
        end
        if token and token == self.pendingBrowseToken then
            self.pendingBrowseToken = nil
        end
        self:ClearPending()
        self.lastError = nil
        if self.lastBrowseQuery then
            self.lastBrowseQueryAt = nowSeconds()
        end
        if self.browseQueued then
            local queued = self.browseQueued
            local queuedForce = self.browseQueuedForce
            self.browseQueued = nil
            self.browseQueuedForce = nil
            self.diagnostics = self.diagnostics or {}
            self.diagnostics.supersededSearches = (self.diagnostics.supersededSearches or 0) + 1
            self:Search(queued, queuedForce)
            return
        end
        self.rows = {}
        self:MarkRowsChanged()
        self.browseRowsByItemID = nil
        local ok, results = call("GetBrowseResults")
        self:SetBrowseResults((ok and type(results) == "table") and results or {}, false)
        self:Changed(true)
        if ns.Actions and ns.Actions.OnAuctionResults then
            ns.Actions:OnAuctionResults("browse")
        end
        if #self.rows == 0 then
            self:Notify("No results.")
        else
            self:Notify(string.format("%d results.", #self.rows))
        end
        if ns.Memory and type(ns.Memory.ScheduleSearchGC) == "function" then
            pcall(ns.Memory.ScheduleSearchGC, ns.Memory)
        end
        return
    end

    if event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        if not self.active or self.mode ~= "browse" then
            return
        end
        if self.pending ~= "more" then
            self:NoteIgnoredBrowseEvent()
            return
        end
        self:ClearPending()
        self.lastError = nil
        local ok, results = call("GetBrowseResults")
        self:SetBrowseResults((ok and type(results) == "table") and results or {}, true)
        self:Changed(false)
        return
    end

    if event == "AUCTION_HOUSE_BROWSE_FAILURE" then
        if not self.active or self.mode ~= "browse" or not self.pending then
            return
        end
        self:ResetBrowseRequests()
        self:ClearPending()
        if self.browseQueued then
            local queued = self.browseQueued
            local queuedForce = self.browseQueuedForce
            self.browseQueued = nil
            self.browseQueuedForce = nil
            self:Search(queued, queuedForce)
            return
        end
        self.lastError = "Auction house browse failed."
        self:Notify(self.lastError, true)
        if ns.Actions and ns.Actions.OnAuctionFailed then
            ns.Actions:OnAuctionFailed("browse", self.lastError)
        end
        self:Touch()
        return
    end

    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "COMMODITY_SEARCH_RESULTS_ADDED" then
        local itemID = ...
        if not self.active or self.mode ~= "detail" or not self.detail then
            return
        end
        if type(itemID) == "number" and tonumber(itemID) ~= self.detail.itemID then
            return
        end
        if self.itemBuyout and self.pending == "detail" and self.pendingDetailReason == "buyout-refresh" then
            self:ClearPending()
            self.lastError = nil
            self.detail.isCommodity = true
            self:BuildRows()
            self:Changed(true)
            self:ApplyItemBuyoutRefresh()
            return
        end
        if not self.pending then
            return
        end
        self.detail.isCommodity = true
        local detailReason = self.pendingDetailReason
        self:ClearPending()
        self.lastError = nil
        self:BuildRows()
        if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
            self:RecordHistoryView()
        end
        if
            event == "COMMODITY_SEARCH_RESULTS_UPDATED"
            and #self.rows == 0
            and detailReason == "action"
        then
            local name = self.detail and self.detail.name or "that item"
            self:Changed(true)
            self:Notify("Refreshing listings for " .. tostring(name) .. "...")
            self:ScheduleDetailRefresh("verify")
            return
        end
        if ns.Actions and ns.Actions.OnDetailRows then
            ns.Actions:OnDetailRows(self.detail, self.rows)
        end
        self:Changed(event == "COMMODITY_SEARCH_RESULTS_UPDATED")
        if ns.Actions and ns.Actions.OnAuctionResults then
            ns.Actions:OnAuctionResults("detail")
        end
        if #self.rows == 0 then
            if detailReason == "verify" then
                local name = self.detail and self.detail.name or "that item"
                self:Notify(
                    "No lots found for " .. tostring(name) .. ". Backspace returns to results.",
                    false
                )
            else
                self:Notify("No commodity lots found.")
            end
        else
            self:Notify(string.format("%d commodity lots.", #self.rows))
        end
        return
    end

    if event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED" then
        local itemKey = ...
        if not self.active or self.mode ~= "detail" or not self.detail then
            return
        end
        if type(itemKey) == "table" and itemKeyString(itemKey) ~= self.detail.keyString then
            return
        end
        if self.itemBuyout and self.pending == "detail" and self.pendingDetailReason == "buyout-refresh" then
            self:ClearPending()
            self.lastError = nil
            self.detail.isCommodity = false
            self:BuildRows()
            self:Changed(true)
            self:ApplyItemBuyoutRefresh()
            return
        end
        if not self.pending then
            return
        end
        self.detail.isCommodity = false
        local detailReason = self.pendingDetailReason
        self:ClearPending()
        self.lastError = nil
        self:BuildRows()
        if event == "ITEM_SEARCH_RESULTS_UPDATED" then
            self:RecordHistoryView()
        end
        if
            event == "ITEM_SEARCH_RESULTS_UPDATED"
            and #self.rows == 0
            and detailReason == "action"
        then
            local name = self.detail and self.detail.name or "that item"
            self:Changed(true)
            self:Notify("Refreshing listings for " .. tostring(name) .. "...")
            self:ScheduleDetailRefresh("verify")
            return
        end
        self:Changed(event == "ITEM_SEARCH_RESULTS_UPDATED")
        if ns.Actions and ns.Actions.OnAuctionResults then
            ns.Actions:OnAuctionResults("detail")
        end
        if #self.rows == 0 then
            if detailReason == "verify" then
                local name = self.detail and self.detail.name or "that item"
                self:Notify(
                    "No lots found for " .. tostring(name) .. ". Backspace returns to results.",
                    false
                )
            else
                self:Notify("No item lots found.")
            end
        else
            self:Notify(string.format("%d item lots.", #self.rows))
        end
        return
    end

    if event == "COMMODITY_PRICE_UPDATED" then
        local unitPrice, totalPrice = ...
        if not self.purchase then
            return
        end
        local quote = {
            itemID = self.purchase.itemID,
            quantity = self.purchase.quantity,
            unitPrice = tonumber(unitPrice) or 0,
            totalPrice = tonumber(totalPrice) or 0,
            name = self.purchase.name,
            source = self.purchase.source,
            lotCount = self.purchase.lotCount,
            minPrice = self.purchase.minPrice,
            maxPrice = self.purchase.maxPrice,
            estimatedTotal = self.purchase.estimatedTotal,
        }
        local guard = self.quoteGuard
        self.quote = quote
        if ns.Actions and ns.Actions.CheckQuote then
            if not ns.Actions:CheckQuote(guard, quote) then
                return
            end
            if guard then
                self.purchase.context = guard
            end
        end
        self:Notify("Price quote received.")
        if ns.UI and ns.UI.ShowCommodityQuote then
            ns.UI:ShowCommodityQuote(quote)
        end
        self:Touch()
        return
    end

    if event == "COMMODITY_PRICE_UNAVAILABLE" then
        if self.purchase then
            local context = self.purchase.context or self.quoteGuard
            call("CancelCommoditiesPurchase")
            self.purchase = nil
            self.quote = nil
            self.quoteGuard = nil
            self:Notify("That commodity is no longer available.", true)
            if context and ns.Actions and ns.Actions.OnPurchaseFailed then
                ns.Actions:OnPurchaseFailed(context, "commodity no longer available")
            end
            self:Touch()
        end
        return
    end

    if event == "COMMODITY_PURCHASE_SUCCEEDED" then
        local purchase = self.purchase
        local context = (purchase and purchase.context) or self.quoteGuard
        local quote = self.quote
        self.purchase = nil
        self.quote = nil
        self:Notify("Commodity purchase complete.")
        if ns.Scan and ns.Scan.NotifyAuctionAction then
            ns.Scan:NotifyAuctionAction()
        end
        if context and ns.Actions and ns.Actions.OnPurchaseSucceeded then
            ns.Actions:OnPurchaseSucceeded(context, quote)
        end
        self:Touch()
        self:ScheduleDetailRefresh("action", 0.6)
        return
    end

    if event == "COMMODITY_PURCHASE_FAILED" then
        local context = (self.purchase and self.purchase.context) or self.quoteGuard
        self.purchase = nil
        self.quote = nil
        self.quoteGuard = nil
        self:Notify("Commodity purchase failed.", true)
        if context and ns.Actions and ns.Actions.OnPurchaseFailed then
            ns.Actions:OnPurchaseFailed(context, "purchase failed")
        end
        self:Touch()
        return
    end

    if event == "ITEM_KEY_ITEM_INFO_RECEIVED" then
        local itemID = ...
        local keys = {}
        for key, waiter in pairs(self.keyWaiters) do
            if waiter.itemKey.itemID == itemID then
                keys[#keys + 1] = key
            end
        end
        for _, key in ipairs(keys) do
            self:TryKeyInfo(key)
        end
        if self.active then
            local detailRelevant = self.mode == "detail"
                and self.detail ~= nil
                and tonumber(self.detail.itemID) == tonumber(itemID)
            if detailRelevant or (self.mode == "browse" and self.browseNeedsInfoRebuild) then
                self:BuildRows()
                self:Changed(false)
                if
                    self.mode == "browse"
                    and not self.browseNeedsInfoRebuild
                    and ns.Actions
                    and ns.Actions.OnAuctionResults
                then
                    ns.Actions:OnAuctionResults("browse")
                end
            end
        end
        return
    end

    if event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        local itemID, success = ...
        if type(itemID) == "number" then
            if self.pendingItemMetaLoads then
                self.pendingItemMetaLoads[itemID] = nil
            end
            if success == false then
                self.failedItemMeta = self.failedItemMeta or {}
                self.failedItemMeta[itemID] = true
            else
                if self.failedItemMeta then
                    self.failedItemMeta[itemID] = nil
                end
                self:RemoveCache("itemMeta", itemID)
                if ns.UI and type(ns.UI.NoteItemInfoReceived) == "function" then
                    pcall(ns.UI.NoteItemInfoReceived, ns.UI, itemID)
                end
                if self.active and (self.mode == "browse" or self.mode == "detail") then
                    self:QueueItemInfoRefresh(itemID)
                end
            end
        end
        return
    end

    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local addonName, functionName = ...
        if ns.ProtectedActions and ns.ProtectedActions:IsBlockedAuctionAction(addonName, functionName) then
            local detail = functionName ~= nil and safeText(functionName) or ""
            if self.ownCancel then
                self:AbortOwnCancel("Protected auction action was blocked by the client.", true)
                return
            end
            if self.itemBuyout then
                local reason = "Protected auction action was blocked by the client"
                if detail ~= "" and detail ~= "nil" then
                    reason = reason .. " (" .. detail .. ")"
                end
                self.lastError = "Protected auction action was blocked by the client."
                self:AbortItemBuyout(reason, true)
                if self.active and self.mode == "detail" and self.detail then
                    self:ScheduleDetailRefresh("action")
                end
                return
            end
            if self.actionPending then
                local reason = "Protected auction action was blocked by the client."
                if detail ~= "" and detail ~= "nil" then
                    reason = "Protected auction action was blocked by the client (" .. detail .. ")."
                end
                self.actionPending = false
                self.actionAuctionID = nil
                self.actionKind = nil
                self.actionAwaitingConfirm = false
                self.actionWaitingForSent = nil
                self.actionTimerToken = (self.actionTimerToken or 0) + 1
                if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
                    ns.ProtectedActions:ClearBuyout()
                end
                if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                    ns.ProtectedActions:ClearBid()
                end
                self.lastError = reason
                self:Notify(reason, true)
                self:ScheduleDetailRefresh("action")
                self:Touch()
                return
            end
        end
        return
    end

    if event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        local auctionID = ...
        if self.itemBuyout then
            self:OnItemBuyoutSettled(auctionID)
            return
        end
        if self.actionPending and self.actionKind ~= "bid" and not self.actionAwaitingConfirm then
            local key = auctionID ~= nil and (tonumber(auctionID) or auctionID) or nil
            local expected = self.actionAuctionID ~= nil
                    and (tonumber(self.actionAuctionID) or self.actionAuctionID)
                or nil
            if key ~= nil and expected ~= nil and key == expected then
                self.actionPending = false
                self.actionAuctionID = nil
                self.actionKind = nil
                self.actionAwaitingConfirm = false
                self.actionWaitingForSent = nil
                self.actionTimerToken = (self.actionTimerToken or 0) + 1
                self.lastError = nil
                self:Notify("Auction action completed.")
                if ns.Scan and ns.Scan.NotifyAuctionAction then
                    ns.Scan:NotifyAuctionAction()
                end
                self:ScheduleDetailRefresh("action")
                self:Touch()
            end
        end
        return
    end

    if event == "AUCTION_HOUSE_SHOW_ERROR" then
        local errorValue = ...
        local message
        if type(errorValue) == "number" then
            local enum = rawget(_G, "Enum")
            local errors = enum and enum.AuctionHouseError
            if type(errors) == "table" then
                for name, value in pairs(errors) do
                    if value == errorValue then
                        message = tostring(name)
                        break
                    end
                end
            end
            if not message then
                message = "error " .. tostring(errorValue)
            end
        elseif errorValue ~= nil then
            message = safeText(errorValue)
        end
        if not message or message == "" then
            message = "unknown error"
        end
        self.lastError = message
        if self.itemBuyout then
            self:AbortItemBuyout("the auction house reported: " .. message, true)
            if self.active and self.mode == "detail" and self.detail then
                self:ScheduleDetailRefresh("action")
            end
            return
        end
        if self.actionPending then
            self.actionPending = false
            self.actionAuctionID = nil
            self.actionKind = nil
            self.actionAwaitingConfirm = false
            self.actionWaitingForSent = nil
            self.actionTimerToken = (self.actionTimerToken or 0) + 1
            if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
                ns.ProtectedActions:ClearBuyout()
            end
            if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                ns.ProtectedActions:ClearBid()
            end
            self:Notify("Auction action failed: " .. message, true)
            self:ScheduleDetailRefresh("action")
            self:Touch()
            return
        end
        return
    end

    if event == "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION" then
        local _, text, auctionID = ...
        local message = text ~= nil and safeText(text) or nil
        local key = auctionID ~= nil and (tonumber(auctionID) or auctionID) or nil
        if message and message ~= "" then
            if self.itemBuyout then
                local job = self.itemBuyout
                local applies = key == nil or (job.pending and job.pending[key] ~= nil)
                if applies then
                    self.lastError = message
                    self:AbortItemBuyout("the auction house reported: " .. message, true)
                    if self.active and self.mode == "detail" and self.detail then
                        self:ScheduleDetailRefresh("action")
                    end
                    return
                end
            end
            if self.actionPending then
                local expected = self.actionAuctionID ~= nil
                        and (tonumber(self.actionAuctionID) or self.actionAuctionID)
                    or nil
                local applies = key == nil or (expected ~= nil and key == expected)
                if applies then
                    self.actionPending = false
                    self.actionAuctionID = nil
                    self.actionKind = nil
                    self.actionAwaitingConfirm = false
                    self.actionWaitingForSent = nil
                    self.actionTimerToken = (self.actionTimerToken or 0) + 1
                    if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
                        ns.ProtectedActions:ClearBuyout()
                    end
                    if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                        ns.ProtectedActions:ClearBid()
                    end
                    self.lastError = message
                    self:Notify("Auction action failed: " .. message, true)
                    self:ScheduleDetailRefresh("action")
                    self:Touch()
                    return
                end
            end
        end
        return
    end

    if event == "AUCTION_CANCELED" then
        local auctionID = ...
        if self:OnOwnAuctionCanceled(auctionID) then
            return
        end
    end

    if event == "BIDS_UPDATED" or event == "AUCTION_CANCELED" then
        -- BIDS_UPDATED never settles a buyout; it only completes a single bid.
        if event == "BIDS_UPDATED" and self.actionPending and self.actionKind == "bid" and not self.actionAwaitingConfirm then
            self.actionPending = false
            self.actionAuctionID = nil
            self.actionKind = nil
            self.actionAwaitingConfirm = false
            self.actionWaitingForSent = nil
            self.actionTimerToken = (self.actionTimerToken or 0) + 1
            self.lastError = nil
            self:Notify("Auction action completed.")
            if ns.Scan and ns.Scan.NotifyAuctionAction then
                ns.Scan:NotifyAuctionAction()
            end
            self:ScheduleDetailRefresh("action")
        end
        self:Touch()
        return
    end

    if event == "UI_ERROR_MESSAGE" then
        local message = safeText(...)
        if not message or message == "" then
            return
        end
        if self.ownCancel then
            self.lastError = message
            self:AbortOwnCancel(message, true)
            return
        end
        if self.itemBuyout then
            self.lastError = message
            self:AbortItemBuyout("the auction house reported: " .. message, true)
            return
        end
        local hadAction = self.actionPending
        if hadAction then
            self.actionPending = false
            self.actionAuctionID = nil
            self.actionKind = nil
            self.actionAwaitingConfirm = false
            self.actionWaitingForSent = nil
            self.actionTimerToken = (self.actionTimerToken or 0) + 1
            if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
                ns.ProtectedActions:ClearBuyout()
            end
            if ns.ProtectedActions and ns.ProtectedActions.ClearBid then
                ns.ProtectedActions:ClearBid()
            end
        end
        if self.pending or self.purchase or hadAction then
            self.lastError = message
            self:Notify(message, true)
            if self.pending and message:lower():find("database", 1, true) then
                self:ClearPending()
            end
            self:Touch()
        end
        return
    end

    if event == "CHAT_MSG_SYSTEM" then
        local message = safeText(...)
        if not message then
            return
        end
        if self.actionPending and message ~= "" then
            self.lastError = nil
        end
        return
    end

    if event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        self:ResetThrottleTracking()
        self:Touch()
        return
    end

    if
        event == "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED"
        or event == "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED"
        or event == "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT"
        or event == "AUCTION_HOUSE_NEW_BID_RECEIVED"
    then
        self:Touch()
    end
end
