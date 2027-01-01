local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

local ITEM_BUYOUT_FALLBACK = 1.5
local ITEM_BUYOUT_REFRESH_RETRIES = 4

local call = ns.Compat.CallAuction
local scanLocked = ns.Compat.ScanLocked
local safeText = ns.Compat.SafeText
local nowSeconds = ns.Compat.Now

local internal = Auction.internal or {}
local itemKeyString = internal.itemKeyString

function Auction:Init()
    if self.frame then
        return
    end

    self.active = false
    self.mode = "browse"
    self.queryText = ""
    self.hasQueried = false
    self.rowsRevision = self.rowsRevision or 0
    self.itemMetaRevision = self.itemMetaRevision or 0
    self.rows = {}
    self:MarkRowsChanged()
    self.browseSnapshot = {}
    self.detail = nil
    self.pending = nil
    self.pendingToken = nil
    self.pendingDetailReason = nil
    self.detailRefreshSeq = 0
    self.lastError = nil
    self.quote = nil
    self.purchase = nil
    self.quoteGuard = nil
    self.itemBuyout = nil
    self.lastItemBuyoutPlan = nil
    self.suppressHistory = false
    self.actionPending = false
    self.actionAuctionID = nil
    self.actionKind = nil
    self.actionAwaitingConfirm = false
    self.actionWaitingForSent = nil
    self.maxQuantity = nil
    self.itemMeta = {}
    self.keyInfo = {}
    self.keyWaiters = {}
    self.sortField = "price"
    self.sortAsc = true
    self.throttleDownFor = 0
    self.throttleStuck = false
    self.browseRequests = {}
    self.pendingBrowseToken = nil
    self.timeoutWaitingForSent = nil
    self.favoritesQuery = false
    self.exactSearch = false
    self.queryRaw = ""
    self.category = nil
    self.filters = ns.Filters and ns.Filters.Default() or nil
    self.favoriteCache = {}
    self.rowKeyCache = {}
    self.cacheSizes = {
        itemMeta = 0,
        keyInfo = 0,
        rowKeyCache = 0,
        favoriteCache = 0,
    }
    self.browseResultCount = 0
    self.browseNeedsInfoRebuild = false
    self.diagnostics = {
        buildRowsCalls = 0,
        browseUpdates = 0,
        browseBuildsDuringScan = 0,
        ignoredBrowseEvents = 0,
        maxBrowseRows = 0,
    }

    if ns.Throttle then
        ns.Throttle:Init()
        ns.Throttle:Register("auction", function(kind)
            self:OnThrottleEvent(kind)
        end)
    end

    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event, ...)
        self:OnEvent(event, ...)
    end)

    local events = {
        "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
        "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
        "AUCTION_HOUSE_BROWSE_FAILURE",
        "COMMODITY_SEARCH_RESULTS_UPDATED",
        "COMMODITY_SEARCH_RESULTS_ADDED",
        "ITEM_SEARCH_RESULTS_UPDATED",
        "ITEM_SEARCH_RESULTS_ADDED",
        "COMMODITY_PRICE_UPDATED",
        "COMMODITY_PRICE_UNAVAILABLE",
        "COMMODITY_PURCHASE_SUCCEEDED",
        "COMMODITY_PURCHASE_FAILED",
        "ITEM_KEY_ITEM_INFO_RECEIVED",
        "GET_ITEM_INFO_RECEIVED",
        "ITEM_DATA_LOAD_RESULT",
        "BIDS_UPDATED",
        "AUCTION_HOUSE_PURCHASE_COMPLETED",
        "AUCTION_HOUSE_SHOW_ERROR",
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        "AUCTION_CANCELED",
        "UI_ERROR_MESSAGE",
        "CHAT_MSG_SYSTEM",
        "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT",
        "AUCTION_HOUSE_NEW_BID_RECEIVED",
        "ADDON_ACTION_BLOCKED",
        "ADDON_ACTION_FORBIDDEN",
    }

    for _, event in ipairs(events) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
end

function Auction:GetCommodityMaxQuantity()
    return self.maxQuantity
end

function Auction:GetCommodityPriceQuantity(row)
    if not row then
        return nil
    end
    local price = tonumber(row.price)
    local total = 0
    if price then
        for _, candidate in ipairs(self.rows or {}) do
            if candidate.view == "commodity" and tonumber(candidate.price) == price then
                total = total + (tonumber(candidate.qty) or 0)
            end
        end
    end
    if total <= 0 then
        total = tonumber(row.qty) or 0
    end
    if self.maxQuantity and total > self.maxQuantity then
        total = self.maxQuantity
    end
    return total > 0 and total or nil
end

function Auction:StartCommodityPurchase(quantity)
    if scanLocked() then
        return
    end
    if not self.active or not self.detail or not self.detail.isCommodity then
        self:Notify("Select a commodity lot first.", true)
        return
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return
    end
    if self.purchase or self.quote then
        self:Notify("A commodity purchase is already in progress.", true)
        return
    end
    quantity = math.floor(tonumber(quantity) or 0)
    if quantity < 1 then
        self:Notify("Quantity must be at least 1.", true)
        return
    end
    if self.maxQuantity and quantity > self.maxQuantity then
        self:Notify("Only " .. tostring(self.maxQuantity) .. " available.", true)
        return
    end
    local sent, err = call("StartCommoditiesPurchase", self.detail.itemID, quantity)
    if not sent then
        self:Notify("Purchase request failed: " .. tostring(err), true)
        return
    end
    self.purchase = {
        itemID = self.detail.itemID,
        quantity = quantity,
        name = self.detail.name,
    }
    self.quote = nil
    self.lastError = nil
    local purchase = self.purchase
    self:Notify("Requesting price quote...")
    self:Touch()
    C_Timer.After(12, function()
        if self.purchase == purchase and not self.quote then
            local context = self.quoteGuard
            self.quoteGuard = nil
            self:CancelCommodityPurchase(true)
            self:Notify("Commodity quote timed out.", true)
            if context and ns.Actions and ns.Actions.OnPurchaseFailed then
                ns.Actions:OnPurchaseFailed(context, "quote timed out")
            end
            self:Touch()
        end
    end)
end

function Auction:PlanCommoditySelection(rows)
    if not self.active or not self.detail or not self.detail.isCommodity then
        return nil, "Select commodity price lots in one item detail."
    end
    if self.purchase or self.quote then
        return nil, "A commodity purchase is already in progress."
    end
    if not rows or #rows == 0 then
        return nil, "No commodity lots selected."
    end
    local plan = {
        itemID = self.detail.itemID,
        name = self.detail.name,
        rows = rows,
        ownRows = {},
        otherRows = {},
        totalQuantity = 0,
        ownQuantity = 0,
        otherQuantity = 0,
        estimatedTotal = 0,
        otherEstimatedTotal = 0,
    }
    for _, row in ipairs(rows) do
        if row.view ~= "commodity" then
            return nil, "Visual buy supports commodity price lots only."
        end
        if tonumber(row.itemID) ~= tonumber(plan.itemID) then
            return nil, "Select lots of the same item."
        end
        local quantity = math.floor(tonumber(row.qty) or 0)
        local price = tonumber(row.price) or 0
        if quantity < 1 or price < 1 then
            return nil, "Selected lot has no available quantity."
        end
        plan.totalQuantity = plan.totalQuantity + quantity
        plan.estimatedTotal = plan.estimatedTotal + quantity * price
        if row.status == "yours" then
            if row.auctionID == nil then
                return nil, "Your listing has no auction ID."
            end
            plan.ownRows[#plan.ownRows + 1] = row
            plan.ownQuantity = plan.ownQuantity + quantity
        else
            plan.otherRows[#plan.otherRows + 1] = row
            plan.otherQuantity = plan.otherQuantity + quantity
            plan.otherEstimatedTotal = plan.otherEstimatedTotal + quantity * price
            if not plan.otherMinPrice or price < plan.otherMinPrice then
                plan.otherMinPrice = price
            end
            if not plan.otherMaxPrice or price > plan.otherMaxPrice then
                plan.otherMaxPrice = price
            end
        end
    end
    if plan.totalQuantity < 1 then
        return nil, "Quantity must be at least 1."
    end
    if self.maxQuantity and plan.totalQuantity > self.maxQuantity then
        return nil, "Only " .. tostring(self.maxQuantity) .. " available."
    end
    return plan
end

function Auction:StartPlannedCommodityPurchase(itemID, name, rows, quantity, estimatedTotal, minPrice, maxPrice)
    if scanLocked() then
        return false
    end
    if not self.active or not self.detail or tonumber(self.detail.itemID) ~= tonumber(itemID) then
        self:Notify("The selected commodity is no longer open.", true)
        return false
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return false
    end
    if self.purchase or self.quote then
        self:Notify("A commodity purchase is already in progress.", true)
        return false
    end
    local sent, err = call("StartCommoditiesPurchase", itemID, quantity)
    if not sent then
        self:Notify("Purchase request failed: " .. tostring(err), true)
        return false
    end
    self.purchase = {
        itemID = itemID,
        quantity = quantity,
        name = self.detail.name or name,
        source = "selection",
        lotCount = #rows,
        minPrice = minPrice,
        maxPrice = maxPrice,
        estimatedTotal = estimatedTotal,
    }
    self.quote = nil
    self.lastError = nil
    local purchase = self.purchase
    self:Notify(string.format("Requesting price quote for %d items across %d lots...", quantity, #rows))
    self:Touch()
    C_Timer.After(12, function()
        if self.purchase == purchase and not self.quote then
            self:CancelCommodityPurchase(true)
            self:Notify("Commodity quote timed out.", true)
            self:Touch()
        end
    end)
    return true
end

function Auction:StartCommoditySelectionPurchase(rows)
    if scanLocked() then
        return false
    end
    local plan, err = self:PlanCommoditySelection(rows)
    if not plan then
        self:Notify(err, true)
        return false
    end
    if #plan.ownRows > 0 then
        self:Notify("Selection includes your own listing.", true)
        return false
    end
    return self:StartPlannedCommodityPurchase(
        plan.itemID,
        plan.name,
        plan.otherRows,
        plan.otherQuantity,
        plan.otherEstimatedTotal,
        plan.otherMinPrice,
        plan.otherMaxPrice
    )
end

local function itemBuyoutPrice(row)
    return math.floor(tonumber(row and row.buyout) or 0)
end

local function itemRowQuantity(row)
    return math.floor(tonumber(row and row.qty) or 0)
end

function Auction:IsItemBuyoutActive()
    return self.itemBuyout ~= nil
end

function Auction:GetItemBuyoutPool(anchorRow, visualRows)
    if visualRows then
        if #visualRows == 0 then
            return nil, "No auctions selected."
        end
        local pool = {}
        local total = 0
        for _, row in ipairs(visualRows) do
            if not row or row.view ~= "item" then
                return nil, "Bulk buyout supports item auctions only."
            end
            if row.status == "yours" then
                return nil, "Selection includes your own listing."
            end
            local price = itemBuyoutPrice(row)
            local quantity = itemRowQuantity(row)
            if not row.auctionID or price < 1 then
                return nil, "Selected auction has no buyout."
            end
            if quantity < 1 then
                return nil, "Selected auction has no quantity."
            end
            pool[#pool + 1] = row
            total = total + quantity
        end
        return pool, total
    end

    if not anchorRow or anchorRow.view ~= "item" then
        return nil, "Select an item auction first."
    end
    if anchorRow.status == "yours" then
        return nil, "You cannot buy your own listing."
    end
    if not anchorRow.auctionID then
        return nil, "That auction has no auction ID."
    end
    local price = itemBuyoutPrice(anchorRow)
    if price < 1 then
        return nil, "That auction has no buyout."
    end
    local pool = {}
    local total = 0
    for _, row in ipairs(self.rows or {}) do
        if
            row.view == "item"
            and row.status ~= "yours"
            and row.auctionID ~= nil
            and itemBuyoutPrice(row) == price
        then
            local quantity = itemRowQuantity(row)
            if quantity > 0 then
                pool[#pool + 1] = row
                total = total + quantity
            end
        end
    end
    if #pool == 0 then
        return nil, "No buyout auctions are available at that price."
    end
    return pool, total
end

function Auction:PlanItemQuantityPurchase(anchorRow, quantity, visualRows)
    if scanLocked() then
        return nil, "Auction actions are blocked during a scan."
    end
    if not self.active or not self.detail then
        return nil, "Open an item first."
    end
    if self.detail.isCommodity then
        return nil, "Use the commodity purchase flow for commodity items."
    end
    if self.itemBuyout then
        return nil, "A bulk buyout is already in progress."
    end
    if self.actionPending or self.purchase or self.quote or self.ownCancel then
        return nil, "Finish the current auction action first."
    end
    quantity = math.floor(tonumber(quantity) or 0)
    if quantity < 1 then
        return nil, "Quantity must be at least 1."
    end
    local pool, maxQuantity = self:GetItemBuyoutPool(anchorRow, visualRows)
    if not pool then
        return nil, maxQuantity
    end
    if quantity > maxQuantity then
        if visualRows then
            return nil, string.format("Only %d items are available in the selection.", maxQuantity)
        end
        return nil, string.format("Only %d items are available at that price.", maxQuantity)
    end

    local steps = {}
    local remaining = quantity
    local totalCost = 0
    local firstAuctionID
    local firstPrice
    for _, row in ipairs(pool) do
        if remaining > 0 then
            local rowQuantity = itemRowQuantity(row)
            local rowPrice = itemBuyoutPrice(row)
            local take = math.min(remaining, rowQuantity)
            if take > 0 then
                if not firstAuctionID then
                    firstAuctionID = row.auctionID
                    firstPrice = rowPrice
                end
                for _ = 1, take do
                    steps[#steps + 1] = { price = rowPrice }
                end
                totalCost = totalCost + take * rowPrice
                remaining = remaining - take
            end
        end
    end
    if remaining > 0 or #steps ~= quantity then
        return nil, "Not enough items are available in the selection."
    end
    local singlePrice = true
    for _, step in ipairs(steps) do
        if step.price ~= firstPrice then
            singlePrice = false
            break
        end
    end
    local plan = {
        itemID = self.detail.itemID,
        itemKey = self.detail.itemKey,
        keyString = self.detail.keyString,
        name = self.detail.name or "item",
        steps = steps,
        requested = quantity,
        quantity = quantity,
        totalCost = totalCost,
        price = firstPrice,
        restrictPrice = visualRows == nil,
        singlePrice = singlePrice,
        firstAuctionID = firstAuctionID,
        firstPrice = firstPrice,
    }
    self.lastItemBuyoutPlan = string.format(
        "requested=%d items=%d total=%d firstPrice=%d auctions=%s",
        quantity,
        plan.quantity,
        plan.totalCost,
        firstPrice or 0,
        tostring(firstAuctionID)
    )
    return plan
end

function Auction:FinishItemBuyout(job)
    if self.itemBuyout ~= job then
        return
    end
    self.itemBuyout = nil
    job.token = (job.token or 0) + 1
    job.promptToken = (job.promptToken or 0) + 1
    job.pending = {}
    job.pendingOrder = {}
    job.awaitingConfirm = false
    job.awaitingRefresh = false
    job.promptShown = false
    if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
        ns.ProtectedActions:ClearBuyout()
    end
    self.lastError = nil
    self:Notify(
        string.format(
            "Bulk buyout complete: %d item%s for %s.",
            job.quantity,
            job.quantity == 1 and "" or "s",
            ns.Money.Format(job.totalCost or 0)
        )
    )
    if ns.Scan and ns.Scan.NotifyAuctionAction then
        ns.Scan:NotifyAuctionAction()
    end
    self:ScheduleDetailRefresh("action")
    self:Touch()
    if type(job.onComplete) == "function" then
        local ok, err = pcall(job.onComplete, job)
        if not ok then
            self:Notify("Bulk buy queue failed: " .. tostring(err), true)
        end
    end
end

function Auction:AbortItemBuyout(reason, isError, silent)
    local job = self.itemBuyout
    if not job then
        return false
    end
    self.itemBuyout = nil
    job.token = (job.token or 0) + 1
    job.promptToken = (job.promptToken or 0) + 1
    job.pending = {}
    job.pendingOrder = {}
    job.awaitingConfirm = false
    job.awaitingRefresh = false
    job.promptShown = false
    if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
        ns.ProtectedActions:ClearBuyout()
    end
    local confirm = ns.UI and ns.UI.confirm
    if confirm and confirm:IsShown() and confirm.meta and confirm.meta.itemBuyout then
        confirm:Close()
    end
    if not silent then
        local message = reason
        if reason and reason ~= "" then
            if job.succeeded and job.succeeded > 0 then
                message = string.format(
                    "Bulk buyout stopped after %d of %d item%s: %s.",
                    job.succeeded,
                    job.total,
                    job.total == 1 and "" or "s",
                    tostring(reason)
                )
                self:ScheduleDetailRefresh("action")
            else
                message = "Bulk buyout stopped: " .. tostring(reason) .. "."
            end
        end
        if message and message ~= "" then
            self:Notify(message, isError)
        end
    end
    self:Touch()
    if type(job.onAbort) == "function" then
        local ok, err = pcall(job.onAbort, job, reason, silent)
        if not ok then
            self:Notify("Bulk buy queue failed: " .. tostring(err), true)
        end
    end
    return true
end

function Auction:CancelItemBuyout(silent)
    if not self.itemBuyout then
        return false
    end
    return self:AbortItemBuyout(nil, false, silent)
end

function Auction:TakeItemBuyoutPending(job, key)
    if not job or not job.pending or next(job.pending) == nil then
        return nil
    end
    local chosen
    if key ~= nil and job.pending[key] ~= nil then
        chosen = key
    else
        for _, pendingKey in ipairs(job.pendingOrder or {}) do
            if job.pending[pendingKey] ~= nil then
                chosen = pendingKey
                break
            end
        end
    end
    if chosen == nil then
        return nil
    end
    local row = job.pending[chosen]
    job.pending[chosen] = nil
    return chosen, row
end

function Auction:ItemBuyoutPromptRow(job)
    local step = job and job.steps and job.steps[job.index]
    if not step then
        return nil
    end
    return {
        name = job.name or "item",
        qty = 1,
        buyout = tonumber(step.price) or 0,
        auctionID = job.currentAuctionID,
    }
end

function Auction:IsItemBuyoutPromptReady(job)
    if not job or self.itemBuyout ~= job then
        return false
    end
    if not job.currentAuctionID or ns.CancelService.PendingCount(job) > 0 then
        return false
    end
    if not self:IsOwnCancelPromptReady(job) then
        return false
    end
    return self.active ~= false
end

function Auction:ShowItemBuyoutPopup(job, token, row)
    if
        not job
        or self.itemBuyout ~= job
        or job.promptToken ~= token
        or not job.awaitingConfirm
        or job.promptShown
    then
        return false
    end
    if not row or not row.auctionID then
        return false
    end
    if not self:IsItemBuyoutPromptReady(job) then
        return false
    end
    local auctionID = job.currentAuctionID
    local price = tonumber(row.buyout) or 0
    if auctionID == nil or price < 1 then
        job.awaitingConfirm = false
        self:AbortItemBuyout("the next purchase is unavailable", true)
        return false
    end
    local key = tonumber(auctionID) or auctionID
    local pendingRow = job.pending[key]
    if pendingRow == nil then
        pendingRow = { auctionID = auctionID, price = price, step = job.index }
        job.pending[key] = pendingRow
        job.pendingOrder[#job.pendingOrder + 1] = key
        job.sentCount = (job.sentCount or 0) + 1
    end
    local function fail(message)
        if self.itemBuyout ~= job or job.promptToken ~= token then
            return
        end
        job.promptShown = false
        job.awaitingConfirm = false
        self.lastError = message
        self:AbortItemBuyout(message, true)
        if self.active and self.mode == "detail" and self.detail then
            self:ScheduleDetailRefresh("action")
        end
    end
    local callbacks = {
        onAccepted = function(confirmedID)
            if self.itemBuyout ~= job or job.promptToken ~= token then
                return
            end
            job.promptShown = false
            if not job.awaitingConfirm then
                return
            end
            if confirmedID ~= nil and tostring(confirmedID) ~= tostring(job.currentAuctionID) then
                return
            end
            job.awaitingConfirm = false
            job.promptToken = (job.promptToken or 0) + 1
            local rowPending = job.pending[key] or pendingRow
            rowPending.accepted = true
            job.token = (job.token or 0) + 1
            local sentToken = job.token
            C_Timer.After(ITEM_BUYOUT_FALLBACK, function()
                if self.itemBuyout == job and ns.CancelService.PendingCount(job) > 0 and job.token == sentToken then
                    self.lastError = "buyout was not confirmed; check the listings and try again"
                    self:AbortItemBuyout(self.lastError, true)
                    if self.active and self.mode == "detail" and self.detail then
                        self:ScheduleDetailRefresh("action")
                    end
                end
            end)
            local sentIndex = rowPending.step or job.index
            self:Notify(string.format("Buying item %d of %d...", sentIndex, job.total))
            self:Touch()
        end,
        onCancelled = function()
            if self.itemBuyout ~= job or job.promptToken ~= token then
                return
            end
            job.promptShown = false
            job.awaitingConfirm = false
            self:StopItemBuyout(job, token)
        end,
        onFailed = fail,
        onCleaned = function()
            if self.itemBuyout == job and job.promptToken == token then
                job.promptShown = false
                job.awaitingConfirm = false
            end
        end,
    }
    job.promptShown = true
    local actions = ns.ProtectedActions
    local shown = actions and actions.ShowBuyoutPrompt and actions:ShowBuyoutPrompt(auctionID, price, callbacks)
    if not shown then
        job.promptShown = false
        if self.itemBuyout == job and job.awaitingConfirm then
            fail("Blizzard buyout confirmation is unavailable.")
        end
        return false
    end
    return true
end

function Auction:SendNextItemBuyout()
    return self:PromptNextItemBuyout()
end

function Auction:CanContinueItemBuyout(job, token, auctionID)
    if not job or self.itemBuyout ~= job or not job.awaitingConfirm then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    if auctionID ~= nil and tonumber(job.currentAuctionID) ~= tonumber(auctionID) then
        return false
    end
    if not self:IsItemBuyoutPromptReady(job) then
        return false
    end
    return self.active ~= false
end

function Auction:RefreshNextItemBuyoutPromptIfWaiting(job)
    job = job or self.itemBuyout
    if not job or self.itemBuyout ~= job then
        return false
    end
    if not job.awaitingConfirm or job.promptShown then
        return false
    end
    if not job.currentAuctionID then
        return false
    end
    if not self:IsItemBuyoutPromptReady(job) then
        return false
    end
    local row = self:ItemBuyoutPromptRow(job)
    if not row then
        return false
    end
    return self:ShowItemBuyoutPopup(job, job.promptToken, row)
end

function Auction:NotifyBlockedItemBuyoutPrompt(job, token)
    if self.itemBuyout ~= job or job.promptToken ~= token or not job.awaitingConfirm then
        return
    end
    if not self:IsItemBuyoutPromptReady(job) then
        self:Notify("Waiting for previous buyout; try again in a moment.")
        self:RefreshNextItemBuyoutPromptIfWaiting(job)
    end
end

function Auction:PromptNextItemBuyout()
    local job = self.itemBuyout
    if not job then
        return false
    end
    if job.awaitingConfirm then
        return self:RefreshNextItemBuyoutPromptIfWaiting(job)
    end
    if not self.active or self.mode ~= "detail" or not self.detail or self.detail.keyString ~= job.keyString then
        self:AbortItemBuyout("the item is no longer open", true)
        return false
    end
    if job.index > job.total then
        if ns.CancelService.PendingCount(job) == 0 then
            self:FinishItemBuyout(job)
        end
        return false
    end
    local row = self:ItemBuyoutPromptRow(job)
    if not row or not job.currentAuctionID then
        if job.index <= job.total then
            self:AbortItemBuyout("the next purchase is unavailable", true)
        end
        return false
    end
    if ns.CancelService.PendingCount(job) > 0 then
        return false
    end
    local ui = ns.UI
    if not ui or not ui.IsShown or not ui:IsShown() then
        self:AbortItemBuyout("the window is not available", true)
        return false
    end
    if not ns.ProtectedActions or not ns.ProtectedActions.ShowBuyoutPrompt then
        self:AbortItemBuyout("Blizzard buyout confirmation is unavailable.", true)
        return false
    end
    job.awaitingConfirm = true
    job.promptShown = false
    job.promptToken = (job.promptToken or 0) + 1
    local token = job.promptToken
    return self:ShowItemBuyoutPopup(job, token, row)
end

function Auction:ContinueItemBuyoutPurchase(job, token, auctionID)
    job = job or self.itemBuyout
    if not job or self.itemBuyout ~= job then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    if auctionID ~= nil and tonumber(job.currentAuctionID) ~= tonumber(auctionID) then
        return false
    end
    return self:RefreshNextItemBuyoutPromptIfWaiting(job)
end

function Auction:StopItemBuyout(job, token)
    job = job or self.itemBuyout
    if not job or self.itemBuyout ~= job then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    job.promptToken = (job.promptToken or 0) + 1
    return self:AbortItemBuyout("you cancelled the remaining purchases", true)
end

function Auction:RequestItemBuyoutRefresh()
    local job = self.itemBuyout
    if not job or ns.CancelService.PendingCount(job) > 0 then
        return false
    end
    if self.pending == "detail" and self.pendingDetailReason == "buyout-refresh" then
        job.awaitingRefresh = true
        return true
    end
    job.awaitingRefresh = true
    return self:SendDetailSearch("buyout-refresh")
end

function Auction:ApplyItemBuyoutRefresh()
    local job = self.itemBuyout
    if not job then
        return false
    end
    local step = job.steps and job.steps[job.index]
    if not step then
        return false
    end
    local price = tonumber(step.price) or 0
    local found
    for _, row in ipairs(self.rows or {}) do
        if
            row.view == "item"
            and row.status ~= "yours"
            and row.auctionID ~= nil
            and row.auctionID ~= job.lastAuctionID
            and itemBuyoutPrice(row) == price
        then
            found = row
            break
        end
    end
    if not found then
        local remainingAtPrice = 0
        for index = job.index or 1, job.total or 0 do
            local queued = job.steps and job.steps[index]
            if queued and (tonumber(queued.price) or 0) == price then
                remainingAtPrice = remainingAtPrice + 1
            end
        end
        for _, row in ipairs(self.rows or {}) do
            local quantity = itemRowQuantity(row)
            if
                row.view == "item"
                and row.status ~= "yours"
                and row.auctionID == job.lastAuctionID
                and itemBuyoutPrice(row) == price
                and quantity > 0
                and quantity <= remainingAtPrice
            then
                found = row
                break
            end
        end
    end
    if not found then
        local retries = (job.refreshRetries or 0) + 1
        if retries <= ITEM_BUYOUT_REFRESH_RETRIES then
            job.refreshRetries = retries
            self:RequestItemBuyoutRefresh()
            return false
        end
        self:AbortItemBuyout("no more listings were available at the selected price", true)
        return false
    end
    job.refreshRetries = 0
    job.currentAuctionID = found.auctionID
    job.awaitingRefresh = false
    job.awaitingConfirm = false
    self:Notify(string.format("Ready to buy item %d of %d.", job.index, job.total))
    self:Touch()
    self:PromptNextItemBuyout()
    return true
end

function Auction:OnItemBuyoutSettled(auctionID)
    local job = self.itemBuyout
    if not job or not job.pending or next(job.pending) == nil then
        return false
    end
    if auctionID == nil then
        return false
    end
    local key = tonumber(auctionID) or auctionID
    if job.pending[key] == nil then
        return false
    end
    local confirmedKey, pendingRow = self:TakeItemBuyoutPending(job, key)
    if confirmedKey == nil or not pendingRow then
        return false
    end
    job.token = (job.token or 0) + 1
    job.promptToken = (job.promptToken or 0) + 1
    job.awaitingConfirm = false
    job.promptShown = false
    if ns.ProtectedActions and ns.ProtectedActions.ClearBuyout then
        ns.ProtectedActions:ClearBuyout()
    end
    job.succeeded = (job.succeeded or 0) + 1
    job.quantity = (job.quantity or 0) + 1
    job.totalCost = (job.totalCost or 0) + (tonumber(pendingRow.price) or 0)
    job.lastAuctionID = pendingRow.auctionID or auctionID
    job.currentAuctionID = nil
    job.refreshRetries = 0
    job.index = (job.index or 1) + 1
    local pendingCount = ns.CancelService.PendingCount(job)
    if pendingCount == 0 and job.index > job.total then
        self:FinishItemBuyout(job)
        return true
    end
    if job.index <= job.total then
        job.awaitingRefresh = false
        self:RequestItemBuyoutRefresh()
    end
    self:Touch()
    return true
end

function Auction:StartItemBuyoutPlan(plan)
    if scanLocked() then
        self:Notify("Auction actions are blocked during a scan.", true)
        return false
    end
    if not self.active or not self.detail then
        self:Notify("Open an item first.", true)
        return false
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is already in progress.", true)
        return false
    end
    if self.actionPending or self.purchase or self.quote or self.ownCancel then
        self:Notify("Finish the current auction action first.", true)
        return false
    end
    if not plan or not plan.steps or #plan.steps == 0 or not plan.firstAuctionID then
        self:Notify("No auctions selected for bulk buyout.", true)
        return false
    end
    if self.detail.keyString ~= plan.keyString then
        self:Notify("The selected item is no longer open.", true)
        return false
    end
    local currentByID = {}
    for _, row in ipairs(self.rows or {}) do
        if row.view == "item" and row.auctionID ~= nil then
            currentByID[row.auctionID] = row
        end
    end
    local first = currentByID[plan.firstAuctionID]
    if not first or first.status == "yours" or itemBuyoutPrice(first) ~= tonumber(plan.firstPrice) then
        self:Notify("The selected listing is no longer available.", true)
        return false
    end
    self.itemBuyout = {
        steps = plan.steps,
        index = 1,
        total = #plan.steps,
        succeeded = 0,
        quantity = 0,
        totalCost = 0,
        plannedCost = plan.totalCost,
        name = plan.name,
        itemID = plan.itemID,
        keyString = plan.keyString,
        pending = {},
        pendingOrder = {},
        sentCount = 0,
        currentAuctionID = plan.firstAuctionID,
        lastAuctionID = nil,
        refreshRetries = 0,
        awaitingConfirm = false,
        awaitingRefresh = false,
        promptShown = false,
        promptToken = 0,
        token = 0,
        onComplete = plan.onComplete,
        onAbort = plan.onAbort,
        pluginBuyQueue = plan.pluginBuyQueue,
    }
    self.lastError = nil
    self:PromptNextItemBuyout()
    return true
end

function Auction:ContinueItemBuyout()
    return self:OnItemBuyoutSettled(nil)
end

function Auction:IsOwnCancelPromptReady(job)
    if ns.CancelService.PendingCount(job) > 0 then
        return false
    end
    if ns.Compat:IsThrottled() == false then
        return false
    end
    if ns.Throttle then
        if ns.Throttle.IsQueued and ns.Throttle:IsQueued() then
            return false
        end
        if ns.Throttle.GetState then
            local state = ns.Throttle:GetState()
            if state and (state.inFlight or state.state == "sending") then
                return false
            end
        end
    end
    return true
end

function Auction:ArmOwnCancelTimeout(job)
    if not job or self.ownCancel ~= job or ns.CancelService.PendingCount(job) <= 0 then
        return
    end
    job.token = (job.token or 0) + 1
    local token = job.token
    C_Timer.After(15, function()
        if self.ownCancel ~= job or job.token ~= token then
            return
        end
        local remaining = ns.CancelService.PendingCount(job)
        if remaining <= 0 then
            return
        end
        ns.CancelService.DropPending(job)
        if job.awaitingConfirm then
            self.lastError = "Cancel status unknown; press y to continue."
            self:Notify(self.lastError, true)
            return
        end
        self:AbortOwnCancel("Cancel timed out; bulk purchase stopped.", true)
    end)
end

function Auction:FinishOwnCancellationJob(job)
    self.ownCancel = nil
    ns.CancelService.Clear(job, "done")
    if job.otherQuantity < 1 then
        self:Notify("Your listings were cancelled.")
        self:Refresh()
        self:Touch()
        return
    end
    self:StartPlannedCommodityPurchase(
        job.itemID,
        job.name,
        job.otherRows,
        job.otherQuantity,
        job.otherEstimatedTotal,
        job.otherMinPrice,
        job.otherMaxPrice
    )
end

function Auction:PromptNextOwnCancel(job)
    job = job or self.ownCancel
    if not job or self.ownCancel ~= job then
        return false
    end
    if job.awaitingConfirm then
        return false
    end
    if not self.active or not self.detail or tonumber(self.detail.itemID) ~= tonumber(job.itemID) then
        self:AbortOwnCancel("Bulk purchase stopped because the item is no longer open.", true)
        return false
    end
    local own = job.ownRows and job.ownRows[job.index]
    if not own or own.auctionID == nil then
        job.awaitingConfirm = false
        if ns.CancelService.PendingCount(job) > 0 then
            self:ArmOwnCancelTimeout(job)
            self:Touch()
        else
            self:FinishOwnCancellationJob(job)
        end
        return false
    end
    local token = ns.CancelService.BeginPrompt(job, own.auctionID)
    local function accepted(auctionID)
        if self.ownCancel ~= job or job.promptToken ~= token or not job.awaitingConfirm then
            return
        end
        local currentOwn = job.ownRows and job.ownRows[job.index]
        if not currentOwn or tonumber(currentOwn.auctionID) ~= tonumber(auctionID) then
            return
        end
        local key = tonumber(currentOwn.auctionID) or currentOwn.auctionID
        ns.CancelService.RecordPending(job, key, currentOwn)
        self:Notify(string.format("Cancelling your listing %d of %d...", job.index - 1, #job.ownRows))
        self:ArmOwnCancelTimeout(job)
        self:Touch()
    end
    local function cancelled()
        if self.ownCancel ~= job or job.promptToken ~= token then
            return
        end
        self:StopOwnCancel(job, token)
    end
    local function failed(message)
        if self.ownCancel ~= job or job.promptToken ~= token then
            return
        end
        self:AbortOwnCancel("Cancel failed: " .. tostring(message or "unknown error"), true)
    end
    return ns.ProtectedActions:ShowCancelPrompt(own.auctionID, {
        onAccepted = accepted,
        onCancelled = cancelled,
        onFailed = failed,
    })
end

function Auction:OnOwnAuctionCanceled(auctionID)
    local job = self.ownCancel
    if not job or not job.pending or next(job.pending) == nil then
        return false
    end
    local key = tonumber(auctionID) or auctionID
    local confirmedKey = ns.CancelService.TakePending(job, key)
    if confirmedKey == nil then
        return false
    end
    job.token = (job.token or 0) + 1
    local pendingCount = ns.CancelService.PendingCount(job)
    if pendingCount == 0 then
        if job.awaitingConfirm then
            self:Touch()
            return true
        end
        if job.index <= #(job.ownRows or {}) then
            self:PromptNextOwnCancel(job)
        else
            self:FinishOwnCancellationJob(job)
        end
        return true
    end
    self:ArmOwnCancelTimeout(job)
    self:Touch()
    return true
end

function Auction:StopOwnCancel(job, token)
    job = job or self.ownCancel
    if not job or self.ownCancel ~= job then
        return false
    end
    if token ~= nil and token ~= job.promptToken then
        return false
    end
    ns.CancelService.ClearPrompt(job)
    return self:AbortOwnCancel("Bulk purchase cancelled; remaining own listings were not cancelled.", true)
end

function Auction:AbortOwnCancel(message, isError)
    local job = self.ownCancel
    if not job then
        return false
    end
    self.ownCancel = nil
    ns.CancelService.Clear(job, "aborted")
    if ns.ProtectedActions and ns.ProtectedActions.ClearCancel then
        ns.ProtectedActions:ClearCancel()
    end
    if message then
        self:Notify(message, isError)
    end
    self:Touch()
    return true
end

function Auction:CancelOwnLotsAndPurchaseSelection(plan)
    if scanLocked() then
        return false
    end
    if not plan or #plan.ownRows == 0 then
        self:Notify("No own listings were selected.", true)
        return false
    end
    if self.ownCancel then
        self:Notify("Your listings are already being cancelled.", true)
        return false
    end
    if not self.active or not self.detail or tonumber(self.detail.itemID) ~= tonumber(plan.itemID) then
        self:Notify("The selected commodity is no longer open.", true)
        return false
    end
    if self.purchase or self.quote or self.actionPending then
        self:Notify("Another auction action is in progress.", true)
        return false
    end
    local ownRows = {}
    for _, row in ipairs(plan.ownRows) do
        if row.auctionID ~= nil then
            ownRows[#ownRows + 1] = row
        end
    end
    if #ownRows == 0 then
        self:Notify("Your listing has no auction ID.", true)
        return false
    end
    self.ownCancel = ns.CancelService.NewJob(ownRows, 0, {
        itemID = plan.itemID,
        name = plan.name,
        ownRows = ownRows,
        otherRows = plan.otherRows,
        otherQuantity = plan.otherQuantity,
        otherEstimatedTotal = plan.otherEstimatedTotal,
        otherMinPrice = plan.otherMinPrice,
        otherMaxPrice = plan.otherMaxPrice,
    })
    return self:PromptNextOwnCancel()
end

function Auction:ConfirmCommodityPurchase()
    if scanLocked() then
        return
    end
    if not self.purchase then
        return
    end
    local sent, err = call("ConfirmCommoditiesPurchase", self.purchase.itemID, self.purchase.quantity)
    if not sent then
        self:Notify("Purchase failed: " .. tostring(err), true)
        return
    end
    self:Notify("Purchasing...")
    self:Touch()
end

function Auction:CancelCommodityPurchase(silent)
    local context = self.purchase and (self.purchase.context or self.quoteGuard) or self.quoteGuard
    self.quoteGuard = nil
    if not self.purchase then
        self.quote = nil
        if context and ns.Actions and ns.Actions.OnPurchaseCancelled then
            ns.Actions:OnPurchaseCancelled(context)
        end
        return
    end
    call("CancelCommoditiesPurchase")
    self.purchase = nil
    self.quote = nil
    if context and ns.Actions and ns.Actions.OnPurchaseCancelled then
        ns.Actions:OnPurchaseCancelled(context)
    end
    if not silent then
        self:Notify("Purchase cancelled.")
        self:Touch()
    end
end

function Auction:PromptBuyout(auctionID, amount)
    if scanLocked() then
        return false
    end
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false
    end
    amount = math.floor(tonumber(amount) or 0)
    if not auctionID or amount < 1 then
        self:Notify("That auction has no valid price.", true)
        return false
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return false
    end
    if self.actionPending then
        self:Notify("An auction action is already pending.", true)
        return false
    end
    if not ns.ProtectedActions or not ns.ProtectedActions.ShowBuyoutPrompt then
        self:Notify("Blizzard buyout confirmation is unavailable.", true)
        return false
    end
    self:CancelDetailRefresh()
    self.actionPending = true
    self.actionAuctionID = auctionID
    self.actionKind = "buyout"
    self.actionAwaitingConfirm = true
    self.actionWaitingForSent = nil
    self.lastError = nil
    local function clearAction()
        self.actionPending = false
        self.actionAuctionID = nil
        self.actionKind = nil
        self.actionAwaitingConfirm = false
        self.actionWaitingForSent = nil
        self.actionTimerToken = (self.actionTimerToken or 0) + 1
    end
    local callbacks = {
        onAccepted = function(confirmedID)
            if
                self.actionAuctionID == nil
                or tostring(self.actionAuctionID) ~= tostring(confirmedID)
                or not self.actionAwaitingConfirm
            then
                return
            end
            self.actionAwaitingConfirm = false
            self.lastError = nil
            self:Notify("Buyout sent; refreshing...")
            if ns.Throttle and ns.Throttle:IsQueued() then
                self.actionWaitingForSent = true
            else
                self.actionWaitingForSent = nil
                self:ArmActionFallback()
            end
            self:Touch()
        end,
        onCancelled = function()
            if not self.actionAwaitingConfirm then
                return
            end
            clearAction()
            self:Notify("Buyout cancelled.")
            self:Touch()
        end,
        onFailed = function(message)
            if not self.actionAwaitingConfirm then
                return
            end
            clearAction()
            self.lastError = "Buyout failed: " .. tostring(message or "confirmation unavailable")
            self:Notify(self.lastError, true)
            self:Touch()
        end,
        onCleaned = function()
            if self.actionAwaitingConfirm then
                clearAction()
            end
        end,
    }
    local shown = ns.ProtectedActions:ShowBuyoutPrompt(auctionID, amount, callbacks)
    if not shown and self.actionAwaitingConfirm then
        self:Notify("Blizzard buyout confirmation is unavailable.", true)
    end
    return shown == true
end

function Auction:PromptBid(auctionID, amount)
    if scanLocked() then
        return false
    end
    if not self.active then
        self:Notify("Open the auction house first.", true)
        return false
    end
    amount = math.floor(tonumber(amount) or 0)
    if not auctionID or amount < 1 then
        self:Notify("That auction has no valid price.", true)
        return false
    end
    if self.itemBuyout then
        self:Notify("A bulk buyout is in progress.", true)
        return false
    end
    if self.actionPending then
        self:Notify("An auction action is already pending.", true)
        return false
    end
    if not ns.ProtectedActions or not ns.ProtectedActions.ShowBidPrompt then
        self:Notify("Blizzard bid confirmation is unavailable.", true)
        return false
    end
    self:CancelDetailRefresh()
    self.actionPending = true
    self.actionAuctionID = auctionID
    self.actionKind = "bid"
    self.actionAwaitingConfirm = true
    self.actionWaitingForSent = nil
    self.lastError = nil
    local function clearAction()
        self.actionPending = false
        self.actionAuctionID = nil
        self.actionKind = nil
        self.actionAwaitingConfirm = false
        self.actionWaitingForSent = nil
        self.actionTimerToken = (self.actionTimerToken or 0) + 1
    end
    local callbacks = {
        onAccepted = function(confirmedID)
            if
                self.actionAuctionID == nil
                or tostring(self.actionAuctionID) ~= tostring(confirmedID)
                or not self.actionAwaitingConfirm
            then
                return
            end
            self.actionAwaitingConfirm = false
            self.lastError = nil
            self:Notify("Bid sent; refreshing...")
            if ns.Throttle and ns.Throttle:IsQueued() then
                self.actionWaitingForSent = true
            else
                self.actionWaitingForSent = nil
                self:ArmActionFallback()
            end
            self:Touch()
        end,
        onCancelled = function()
            if not self.actionAwaitingConfirm then
                return
            end
            clearAction()
            self:Notify("Bid cancelled.")
            self:Touch()
        end,
        onFailed = function(message)
            if not self.actionAwaitingConfirm then
                return
            end
            clearAction()
            self.lastError = "Bid failed: " .. tostring(message or "confirmation unavailable")
            self:Notify(self.lastError, true)
            self:Touch()
        end,
        onCleaned = function()
            if self.actionAwaitingConfirm then
                clearAction()
            end
        end,
    }
    local shown = ns.ProtectedActions:ShowBidPrompt(auctionID, amount, callbacks)
    if not shown and self.actionAwaitingConfirm then
        self:Notify("Blizzard bid confirmation is unavailable.", true)
    end
    return shown == true
end

function Auction:PlaceBid(auctionID, amount, kind)
    if kind == "buyout" then
        return self:PromptBuyout(auctionID, amount)
    end
    return self:PromptBid(auctionID, amount)
end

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

