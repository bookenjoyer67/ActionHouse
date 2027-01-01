local ADDON_NAME, ns = ...
local Actions = ns.Actions or {}

ns.Actions = Actions

local internal = Actions.internal or {}

local message = internal.message

local KIT_STEP_DELAY = 0.9

function Actions:OnAuctionResults(kind)
    if self.buyQueue then
        self:HandlePluginBuyResults(kind)
        return
    end
    if self.job then
        self:HandleQueryResults(kind)
    end
end

function Actions:OnAuctionFailed(_, reason)
    if self.buyQueue then
        local queue = self.buyQueue
        if queue and queue.current then
            self:SkipPluginBuyItem(reason or "auction query failed", false)
        else
            self:AbortPluginBuyQueue(reason or "auction query failed", true)
        end
        return
    end
    if self.job then
        self:FailJob(reason or "Auction house query failed.")
    end
end

-- Quote and purchase lifecycle ----------------------------------------------

function Actions:CheckQuote(guard, quote)
    if not guard or not quote then
        return true
    end
    if ns.Auction.quoteGuard == guard then
        ns.Auction.quoteGuard = nil
    end
    local maxTotal = (tonumber(guard.quantity) or 0) * (tonumber(guard.maxPrice) or 0)
    if maxTotal > 0 and (tonumber(quote.totalPrice) or 0) > maxTotal then
        local reason = string.format(
            "Quote for %s exceeds the %s ceiling; purchase cancelled.",
            ns.Money.Format(quote.totalPrice),
            ns.Money.FormatShort(guard.maxPrice)
        )
        if guard.kind == "pluginbuy" then
            guard.failedReason = reason
            if ns.Auction and ns.Auction.purchase then
                ns.Auction.purchase.context = guard
            end
        end
        ns.Auction:CancelCommodityPurchase(true)
        self.activeBuy = nil
        message(reason, true)
        if guard.kind == "kitbuy" then
            self:PauseKit("quote exceeded a component cap")
        elseif guard.kind == "pluginbuy" then
            if self.buyQueue and guard.queue == self.buyQueue and self.buyQueue.current == guard.entry then
                self:SkipPluginBuyItem(reason, true)
            end
        end
        return false
    end
    if guard.kind == "pluginbuy" then
        quote.requireConfirm = true
        quote.pluginBuyQueue = guard.queue
    end
    if guard.kind == "kitbuy" and self.kitRun and (tonumber(self.kitRun.budget) or 0) > 0 then
        local run = self.kitRun
        local reserve = 0
        for index = (run.index or 1) + 1, #(run.steps or {}) do
            local step = run.steps[index]
            if step then
                reserve = reserve
                    + (tonumber(step.estimate) or ((tonumber(step.buyQty) or 0) * (tonumber(step.maxPrice) or 0)))
            end
        end
        local allowed = (tonumber(run.budget) or 0) - (tonumber(run.spent) or 0) - reserve
        if (tonumber(quote.totalPrice) or 0) > allowed then
            ns.Auction:CancelCommodityPurchase(true)
            self.activeBuy = nil
            message(
                string.format(
                    "Quote for %s would exceed the remaining kit budget (%s available); purchase cancelled.",
                    ns.Money.Format(quote.totalPrice),
                    ns.Money.FormatShort(math.max(0, allowed))
                ),
                true
            )
            self:PauseKit("budget exceeded")
            return false
        end
    end
    guard.quote = quote
    guard.actualCost = tonumber(quote.totalPrice) or 0
    if quote.source ~= "selection" and guard.lotCount then
        quote.lotCount = guard.lotCount
        quote.source = "selection"
        quote.estimatedTotal = guard.expectedCost
        quote.maxPrice = guard.maxPrice
    end
    return true
end

function Actions:OnPurchaseSucceeded(context, quote)
    context = context or self.activeBuy
    local guard = ns.Auction and ns.Auction.quoteGuard
    if not context and guard and guard.quote == quote then
        context = guard
    end
    self.activeBuy = nil
    if context and context.kind == "pluginbuy" then
        local queue = self.buyQueue
        if queue and context.queue == queue and queue.current == context.entry then
            queue.bought = (tonumber(queue.bought) or 0) + (tonumber(context.quantity) or 1)
            queue.current = nil
            queue.stage = "idle"
            self:StartNextPluginBuyItem()
        end
        if ns.UI and ns.UI.Touch then
            ns.UI:Touch()
        end
        return
    end
    if not context or not context.spec then
        return
    end
    local spec = context.spec
    self:RememberLast(spec, spec.quantity)
    if context.obs then
        context.obs.source = "purchase"
        context.obs.canFill = true
        if context.kind == "buy" then
            ns.Targets:Observe(ns.Targets:KeyFor(spec.itemID), context.obs)
        end
    end
    if context.kind == "kitbuy" and self.kitRun then
        self:HandleKitPurchaseSuccess(context, quote)
    end
    if ns.UI and ns.UI.Touch then
        ns.UI:Touch()
    end
end

function Actions:OnPurchaseCancelled(context)
    self.activeBuy = nil
    if context and context.kind == "pluginbuy" then
        local queue = self.buyQueue
        if queue and context.queue == queue and queue.current == context.entry then
            if context.failedReason then
                self:SkipPluginBuyItem(context.failedReason, true)
            else
                self:AbortPluginBuyQueue("Bulk buy cancelled.", false)
            end
        end
        return
    end
    if context and context.kind == "kitbuy" and self.kitRun then
        self:PauseKit("purchase cancelled")
    end
end

function Actions:OnPurchaseFailed(context, reason)
    self.activeBuy = nil
    if context and context.kind == "pluginbuy" then
        local queue = self.buyQueue
        if queue and context.queue == queue and queue.current == context.entry then
            self:SkipPluginBuyItem(reason or "purchase failed", false)
        end
        return
    end
    if context and context.kind == "kitbuy" and self.kitRun then
        self:PauseKit(reason or "purchase failed")
    end
end

function Actions:OnPostSucceeded(form)
    if not form or not form.intentSpec then
        return
    end
    local spec = form.intentSpec
    local quantity = spec.quantity
    if ns.Sell and ns.Sell.GetFormQuantity then
        local ok, qty = pcall(ns.Sell.GetFormQuantity, ns.Sell, form)
        if ok and tonumber(qty) then
            quantity = tonumber(qty)
        end
    end
    local pricing = spec.pricing
    if type(pricing) == "table" and pricing.mode ~= "fixed" then
        local actualDuration = spec.duration
        if ns.Sell and ns.Sell.GetField then
            local field = ns.Sell:GetField(form, "duration")
            if field and field.value then
                actualDuration = field.value
            end
        end
        self:SetRule(form.itemID, pricing, actualDuration, form.name)
        self:RememberLast({
            kind = "post",
            itemID = form.itemID,
            itemName = form.name,
            quantity = quantity,
            pricing = pricing,
            duration = actualDuration,
        }, quantity)
    end
    form.intentSpec = nil
end

-- Observation queue ---------------------------------------------------------

function Actions:ObserveMany(requests, done)
    if self.observe or self.job or self.activeBuy or self.buyQueue then
        message("Another market action is still in progress.", true)
        if done then
            done({}, true)
        end
        return false
    end
    if not requests or #requests == 0 then
        if done then
            done({}, false)
        end
        return true
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        message(err, true)
        if done then
            done({}, true)
        end
        return false
    end
    self.observe = {
        requests = requests,
        index = 0,
        results = {},
        done = done,
        cancelled = false,
    }
    self:StartNextObserve()
    return true
end

function Actions:StartNextObserve()
    local observe = self.observe
    if not observe then
        return
    end
    if observe.cancelled or observe.index >= #observe.requests then
        self:FinishObserve()
        return
    end
    observe.index = observe.index + 1
    local request = observe.requests[observe.index]
    if not request or not request.itemID then
        self:StartNextObserve()
        return
    end
    local liveOk, liveErr = self:CheckLive(true)
    if not liveOk then
        observe.cancelled = true
        message(liveErr, true)
        self:FinishObserve()
        return
    end
    self.job = {
        kind = "observe",
        request = request,
        stage = "resolve",
        armed = true,
        opts = { background = true },
        suppressHistory = true,
    }
    self:SetSuppressHistory(true)
    self:SendItemQuery({ itemID = request.itemID, itemName = request.name })
end

function Actions:AdvanceObserve()
    local observe = self.observe
    if not observe then
        return
    end
    if observe.cancelled or observe.index >= #observe.requests then
        self:FinishObserve()
    else
        self:StartNextObserve()
    end
end

function Actions:FinishObserve()
    local observe = self.observe
    if not observe then
        return
    end
    self.observe = nil
    local callback = observe.done
    if callback then
        local ok, err = pcall(callback, observe.results, observe.cancelled)
        if not ok then
            message("Target check callback failed: " .. tostring(err), true)
        end
    end
end

function Actions:CancelBackground()
    local observe = self.observe
    if not observe then
        return
    end
    observe.cancelled = true
    if not self.job then
        self:FinishObserve()
    end
end

function Actions:CancelPending()
    if self.buyQueue then
        self:AbortPluginBuyQueue("Bulk buy cancelled.", false)
        return
    end
    local job = self.job
    if not job then
        return
    end
    if job.kind == "observe" then
        self:CancelBackground()
        return
    end
    local wasKit = job.opts and job.opts.kit
    local importKit = job.kind == "kitimport" and job.kitName or nil
    self:FinishJob()
    if wasKit then
        self:PauseKit("resolution cancelled")
    elseif importKit then
        message("Auctionator import cancelled; partial components may remain in kit " .. tostring(importKit) .. ".")
    else
        message("Action cancelled.")
    end
end

-- Kit runs ------------------------------------------------------------------

function Actions:HandleKitPurchaseSuccess(context, quote)
    local run = self.kitRun
    if not run then
        return
    end
    run.spent = (tonumber(run.spent) or 0) + (tonumber(quote and quote.totalPrice) or tonumber(context.actualCost) or 0)
    run.index = run.index + 1
    self.transitioning = true
    local token = (run.timerToken or 0) + 1
    run.timerToken = token
    C_Timer.After(KIT_STEP_DELAY, function()
        if self.kitRun ~= run or run.timerToken ~= token or run.paused then
            return
        end
        self.transitioning = false
        self:NextKitStep()
    end)
end

function Actions:NextKitStep()
    local run = self.kitRun
    if not run or run.paused then
        return
    end
    local step = run.steps[run.index]
    if not step then
        local spent = tonumber(run.spent) or 0
        local name = run.name
        self.kitRun = nil
        self.transitioning = false
        message(string.format("Kit %s complete. Spent %s.", tostring(name), ns.Money.FormatShort(spent)))
        if ns.UI and ns.UI.OpenBoard then
            ns.UI:OpenBoard("kit", { kit = name })
        end
        return
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        self:PauseKit(err)
        return
    end
    if self.activeBuy or self.job then
        self:PauseKit("another action interrupted the run")
        return
    end
    local spec = {
        kind = "buy",
        itemID = step.itemID,
        itemName = step.name,
        quantity = step.buyQty,
        maxPrice = step.maxPrice,
    }
    local started = self:Start(spec, {
        kind = "kitbuy",
        kit = true,
        source = "kit",
    })
    if not started then
        self:PauseKit("could not start the next component")
    end
end

function Actions:RunKit(name, opts)
    opts = opts or {}
    if not ns.Kits then
        message("Kits are unavailable.", true)
        return false
    end
    local kit = ns.Kits:Get(name)
    if not kit then
        message("No kit named " .. tostring(name) .. ".", true)
        return false
    end
    if #(kit.components or {}) == 0 then
        message("Kit " .. kit.name .. " has no components.", true)
        return false
    end
    if self.job or self.observe or self.activeBuy or self.buyQueue then
        message("Another market action is still in progress.", true)
        return false
    end
    if self.kitRun and not (self.kitRun.paused and self.kitRun.id == kit.id) then
        local reason = self.kitRun.paused and " is already paused. Stop it first." or " is already running."
        message("Kit " .. tostring(self.kitRun.name) .. reason, true)
        return false
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        message(err, true)
        return false
    end
    if ns.UI.sellForm and ns.UI.sellForm:IsShown() then
        message("Finish or close the sell form first.", true)
        return false
    end
    local priorRun = self.kitRun
    local spent = priorRun and priorRun.id == kit.id and priorRun.spent or 0
    local plan = ns.Kits:Plan(kit)
    local requests = {}
    for _, row in ipairs(plan.rows) do
        if row.buyQty > 0 then
            requests[#requests + 1] = {
                itemID = row.itemID,
                name = row.name,
                qty = row.buyQty,
                maxPrice = row.maxPrice,
                targetKey = ns.Targets:KeyFor(row.itemID),
            }
        end
    end
    if #requests == 0 then
        if priorRun and priorRun.id == kit.id then
            self.kitRun = nil
        end
        message("Kit " .. kit.name .. " is already covered by your bags.")
        if ns.UI.OpenBoard then
            ns.UI:OpenBoard("kit", { kit = kit.name })
        end
        return true
    end
    if ns.UI.OpenBoard then
        ns.UI:OpenBoard("kit", { kit = kit.name, busy = true, note = "Checking current prices..." })
    end
    local started = self:ObserveMany(requests, function(results, cancelled)
        if cancelled then
            if ns.UI.board and ns.UI.board:IsShown() then
                ns.UI.board:SetBusy(false)
            end
            local run = self.kitRun
            if run and run.id == kit.id and not run.paused then
                self.kitRun = nil
            end
            return
        end
        local blockers = {}
        local steps = {}
        local estimatedTotal = 0
        for _, request in ipairs(requests) do
            local obs = results[request.itemID]
            if
                not obs
                or (tonumber(obs.best) or math.huge) > request.maxPrice
                or (tonumber(obs.available) or 0) < request.qty
            then
                blockers[#blockers + 1] = string.format(
                    "%s (%d needed at ≤%s)",
                    request.name,
                    request.qty,
                    ns.Money.FormatShort(request.maxPrice)
                )
            else
                local cost = tonumber(obs.estimatedCost) or (request.qty * (tonumber(obs.best) or request.maxPrice))
                estimatedTotal = estimatedTotal + cost
                steps[#steps + 1] = {
                    itemID = request.itemID,
                    name = request.name,
                    buyQty = request.qty,
                    maxPrice = request.maxPrice,
                    estimate = cost,
                    observation = obs,
                }
            end
        end
        local budget = tonumber(kit.budget) or 0
        if #blockers == 0 and budget > 0 and (spent + estimatedTotal) > budget then
            blockers[#blockers + 1] = string.format(
                "budget: estimate %s + spent %s exceeds %s",
                ns.Money.FormatShort(estimatedTotal),
                ns.Money.FormatShort(spent),
                ns.Money.FormatShort(budget)
            )
        end
        if #blockers > 0 then
            if ns.Kits then
                ns.Kits.lastObservations = results
                ns.Kits.lastObservationsKit = kit.id
            end
            if ns.UI.board and ns.UI.board:IsShown() then
                ns.UI.board:SetBusy(false)
                ns.UI.board:SetNote("Blocked: " .. table.concat(blockers, "; "), true)
                ns.UI.board:Render()
            end
            message("Kit " .. kit.name .. " blocked: " .. table.concat(blockers, "; "), true)
            return
        end
        self.kitRun = {
            id = kit.id,
            name = kit.name,
            steps = steps,
            index = 1,
            spent = spent,
            budget = budget,
            paused = false,
            observations = results,
        }
        if ns.Kits then
            ns.Kits.lastObservations = results
            ns.Kits.lastObservationsKit = kit.id
        end
        if ns.UI.board and ns.UI.board:IsShown() then
            ns.UI.board:Hide()
        end
        self:NextKitStep()
    end)
    if not started and ns.UI.board and ns.UI.board:IsShown() then
        ns.UI.board:SetBusy(false)
        ns.UI.board:Render()
    end
    return started
end

function Actions:StopKit(name)
    local run = self.kitRun
    if not run then
        message("No kit run is active.")
        return false
    end
    if name and tostring(name):lower() ~= tostring(run.id) then
        message("Kit " .. tostring(run.name) .. " is the active run, not " .. tostring(name) .. ".", true)
        return false
    end
    run.paused = true
    if self.activeBuy and self.activeBuy.kind == "kitbuy" then
        if ns.Auction and ns.Auction.CancelCommodityPurchase then
            ns.Auction:CancelCommodityPurchase(true)
        end
        self.activeBuy = nil
    end
    if self.job and self.job.opts and self.job.opts.kit then
        self:FinishJob()
    end
    local label = run.name
    self.kitRun = nil
    self.transitioning = false
    message("Kit " .. tostring(label) .. " stopped.")
    if ns.UI.board and ns.UI.board:IsShown() then
        ns.UI.board:SetBusy(false)
        ns.UI.board:Render()
    end
    return true
end

function Actions:CapturesKeys()
    if self.buyQueue then
        return true
    end
    if self.observe and not (ns.UI and ns.UI.board and ns.UI.board:IsShown()) then
        return true
    end
    if self.job then
        return true
    end
    if self.transitioning then
        return true
    end
    if self.kitRun and not self.kitRun.paused and not self.activeBuy and not self.job then
        return true
    end
    return false
end

function Actions:HandleCapturedKey(token)
    if token == "Esc" then
        if self.buyQueue then
            self:AbortPluginBuyQueue("Bulk buy cancelled.", false)
        elseif self.kitRun and not self.kitRun.paused and not self.job then
            self:StopKit()
        elseif self.observe and not self.job then
            self:CancelBackground()
        else
            self:CancelPending()
        end
    end
    return true
end

function Actions:OnUIHidden()
    if self.buyQueue then
        self:AbortPluginBuyQueue("Auction house closed.", false, true)
    end
    if self.job then
        local job = self.job
        if job.kind == "observe" then
            self.job = nil
            self:SetSuppressHistory(false)
            if self.observe then
                self.observe.cancelled = true
                self:FinishObserve()
            end
        else
            local wasKit = job.opts and job.opts.kit
            self:FinishJob()
            if wasKit and self.kitRun then
                self.kitRun.paused = true
            end
        end
    end
    if self.observe then
        self.observe.cancelled = true
        if not self.job then
            self:FinishObserve()
        end
    end
    if self.kitRun and not self.kitRun.paused then
        self:PauseKit("auction house closed")
    end
    self.activeBuy = nil
    self.transitioning = false
end
