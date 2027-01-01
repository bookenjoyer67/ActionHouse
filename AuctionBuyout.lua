local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

local ITEM_BUYOUT_FALLBACK = 1.5
local ITEM_BUYOUT_REFRESH_RETRIES = 4

local scanLocked = ns.Compat.ScanLocked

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
