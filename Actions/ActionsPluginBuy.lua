local ADDON_NAME, ns = ...
local Actions = ns.Actions or {}

ns.Actions = Actions

local internal = Actions.internal or {}
Actions.internal = internal

local message = internal.message
local copyItemKey = internal.copyItemKey
local itemKeyMatches = internal.itemKeyMatches

local function closeBoardIfNeeded()
    if ns.UI and ns.UI.board and ns.UI.board:IsShown() and not ns.UI.board.busy then
        ns.UI.board:Hide()
    end
end
internal.closeBoardIfNeeded = closeBoardIfNeeded

function Actions:PlanPluginBuySelection(rows)
    if type(rows) ~= "table" or #rows == 0 then
        return nil, "No rows selected."
    end
    local entries = {}
    local totalMax = 0
    local validCount = 0
    for _, row in ipairs(rows) do
        local itemID = type(row) == "table" and tonumber(row.itemID) or nil
        local name = type(row) == "table" and tostring(row.name or "") or ""
        local maxPrice = type(row) == "table" and math.floor(tonumber(row.buy) or 0) or 0
        local valid = itemID ~= nil and itemID > 0 and name:match("%S") ~= nil and maxPrice > 0
        local entry = {
            itemID = itemID,
            itemKey = type(row) == "table" and copyItemKey(row.itemKey) or nil,
            name = name:match("%S") and name or ("Item " .. tostring(itemID or "?")),
            maxPrice = maxPrice,
            quantity = 1,
            valid = valid,
            reason = valid and nil or "missing item or buy price",
        }
        entries[#entries + 1] = entry
        if valid then
            validCount = validCount + 1
            totalMax = totalMax + maxPrice
        end
    end
    if validCount == 0 then
        return nil, "Selected rows have no item with a listed buy price."
    end
    return entries, totalMax, validCount
end

function Actions:PluginBuyBusyReason()
    if self.buyQueue then
        return "A bulk buy is already in progress."
    end
    if self.activeBuy or self.job or self.observe then
        return "Another market action is still in progress."
    end
    if self.kitRun then
        return "Kit " .. tostring(self.kitRun.name) .. " is active. Stop it first."
    end
    local Auction = ns.Auction
    if
        Auction
        and (
            Auction.itemBuyout
            or Auction.purchase
            or Auction.quote
            or Auction.quoteGuard
            or Auction.ownCancel
            or Auction.actionPending
        )
    then
        return "Finish the current auction action first."
    end
    return nil
end

function Actions:RequestPluginBuy(rows)
    local entries, totalMaxOrErr, validCount = self:PlanPluginBuySelection(rows)
    if not entries then
        message(totalMaxOrErr or "No rows selected.", true)
        return false
    end
    local busy = self:PluginBuyBusyReason()
    if busy then
        message(busy, true)
        return false
    end
    if self.kitRun then
        message("A kit run is active. Stop it first.", true)
        return false
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        message(err, true)
        return false
    end
    local UI = ns.UI
    if UI then
        if UI.sellForm and UI.sellForm:IsShown() then
            message("Finish or close the sell form first.", true)
            return false
        end
        if UI.confirm and UI.confirm:IsShown() then
            message("Resolve the current confirmation first.", true)
            return false
        end
    end
    closeBoardIfNeeded()
    local invalidCount = #entries - validCount
    local summary = string.format(
        "Buy %d selected item%s up to %s total? ActionHouse searches each item, buys only at or below its listed price, and asks y before each purchase.",
        validCount,
        validCount == 1 and "" or "s",
        ns.Money.Format(totalMaxOrErr or 0)
    )
    if invalidCount > 0 then
        summary = summary
            .. string.format(" %d selected row%s have no usable item price and will be skipped.", invalidCount, invalidCount == 1 and "" or "s")
    end
    if not UI or not UI.OpenConfirm then
        return false
    end
    local draft = { entries = entries, totalMax = totalMaxOrErr or 0 }
    UI:OpenConfirm(summary, function()
        self:StartPluginBuyQueue(draft)
    end, function()
        message("Bulk buy cancelled.")
    end, nil, {
        action = "buyout",
        visual = true,
        lots = validCount,
        source = "plugin-buy-queue",
    })
    return true
end

function Actions:StartPluginBuyQueue(draft)
    if not draft or type(draft.entries) ~= "table" or #draft.entries == 0 then
        return false
    end
    local busy = self:PluginBuyBusyReason()
    if busy then
        message(busy, true)
        return false
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        message(err, true)
        return false
    end
    local UI = ns.UI
    if UI.state.tab ~= "buy" then
        UI:SetTab("buy")
    end
    if UI.state.tab ~= "buy" then
        message("Could not switch to Buy.", true)
        return false
    end
    self.buyQueue = {
        entries = draft.entries,
        index = 0,
        bought = 0,
        skipped = {},
        stage = "idle",
        token = 0,
        promptToken = 0,
    }
    self:StartNextPluginBuyItem()
    return true
end

function Actions:StartNextPluginBuyItem()
    local queue = self.buyQueue
    if not queue then
        return
    end
    queue.current = nil
    queue.stage = "idle"
    queue.token = (queue.token or 0) + 1
    local entry
    while queue.index < #queue.entries do
        queue.index = queue.index + 1
        local candidate = queue.entries[queue.index]
        if candidate.valid then
            entry = candidate
            break
        end
        queue.skipped[#queue.skipped + 1] = {
            name = candidate.name,
            reason = candidate.reason or "missing item or price",
        }
    end
    if not entry then
        self:FinishPluginBuyQueue()
        return
    end
    queue.current = entry
    local ok, err = self:CheckLive(true)
    if not ok then
        self:AbortPluginBuyQueue(err or "Bulk buy stopped.", true)
        return
    end
    local Auction = ns.Auction
    if
        not Auction
        or Auction.itemBuyout
        or Auction.purchase
        or Auction.quote
        or Auction.quoteGuard
        or Auction.ownCancel
        or Auction.actionPending
    then
        self:AbortPluginBuyQueue("another auction action is in progress", true)
        return
    end
    queue.stage = "search"
    local UI = ns.UI
    if UI and UI.SetMessage then
        UI:SetMessage(
            string.format("Bulk buy %d/%d: searching %s...", queue.index, #queue.entries, entry.name)
        )
    end
    Auction:Search(entry.name, true)
end

function Actions:SkipPluginBuyItem(reason, quiet)
    local queue = self.buyQueue
    if not queue or not queue.current then
        return
    end
    local entry = queue.current
    local text = tostring(reason or "unavailable")
    queue.skipped[#queue.skipped + 1] = { name = entry.name, reason = text }
    if not quiet then
        message(string.format("Skipped %s: %s.", entry.name, text), true)
    end
    queue.current = nil
    queue.stage = "idle"
    queue.token = (queue.token or 0) + 1
    local token = queue.token
    local function advance()
        if self.buyQueue ~= queue or queue.token ~= token then
            return
        end
        self:StartNextPluginBuyItem()
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, advance)
    else
        advance()
    end
end

function Actions:FinishPluginBuyQueue()
    local queue = self.buyQueue
    if not queue then
        return
    end
    self.buyQueue = nil
    queue.stage = "done"
    local bought = tonumber(queue.bought) or 0
    local skipped = queue.skipped or {}
    local text
    if #skipped == 0 then
        text = string.format("Bulk buy complete: bought %d item%s.", bought, bought == 1 and "" or "s")
    else
        local parts = {}
        for index = 1, math.min(#skipped, 3) do
            parts[#parts + 1] = string.format("%s (%s)", skipped[index].name, skipped[index].reason)
        end
        if #skipped > 3 then
            parts[#parts + 1] = string.format("+%d more", #skipped - 3)
        end
        text = string.format(
            "Bulk buy complete: bought %d item%s; skipped %d (%s).",
            bought,
            bought == 1 and "" or "s",
            #skipped,
            table.concat(parts, "; ")
        )
    end
    message(text, bought == 0 and #skipped > 0)
end

function Actions:AbortPluginBuyQueue(reason, isError, silent)
    local queue = self.buyQueue
    if not queue then
        return false
    end
    self.buyQueue = nil
    queue.stage = "aborted"
    queue.current = nil
    local confirm = ns.UI and ns.UI.confirm
    if confirm and confirm:IsShown() and confirm.meta and confirm.meta.pluginBuyQueue == queue then
        confirm:Close()
    end
    local Auction = ns.Auction
    if Auction then
        if Auction.itemBuyout and Auction.itemBuyout.pluginBuyQueue == queue then
            Auction:AbortItemBuyout(reason, false, true)
        end
        local context = Auction.purchase and (Auction.purchase.context or Auction.quoteGuard) or Auction.quoteGuard
        if context and context.kind == "pluginbuy" and context.queue == queue then
            Auction:CancelCommodityPurchase(true)
        end
    end
    if self.activeBuy and self.activeBuy.kind == "pluginbuy" and self.activeBuy.queue == queue then
        self.activeBuy = nil
    end
    if not silent then
        local bought = tonumber(queue.bought) or 0
        local text = reason and tostring(reason) or "Bulk buy stopped."
        text = string.format("%s Bought %d of %d selected rows.", text, bought, #queue.entries)
        message(text, isError)
    end
    return true
end

function Actions:HandlePluginBuyItemComplete(queue, entry, job)
    if self.buyQueue ~= queue or queue.current ~= entry then
        return
    end
    queue.bought = (tonumber(queue.bought) or 0) + (tonumber(job and job.quantity) or tonumber(entry.quantity) or 1)
    queue.current = nil
    queue.stage = "idle"
    self:StartNextPluginBuyItem()
end

function Actions:HandlePluginBuyItemAborted(queue, entry, reason, silent)
    if self.buyQueue ~= queue or queue.current ~= entry then
        return
    end
    self:AbortPluginBuyQueue(reason or "purchase stopped", true, silent)
end

function Actions:HandlePluginBuyItemDetail(queue, entry, rows)
    local Auction = ns.Auction
    local best
    local bestPrice
    local foundAny = false
    for _, row in ipairs(rows or {}) do
        if row.view == "item" and row.auctionID and row.status ~= "yours" then
            local price = math.floor(tonumber(row.buyout) or 0)
            if price > 0 then
                foundAny = true
                if price <= entry.maxPrice and (not bestPrice or price < bestPrice) then
                    best = row
                    bestPrice = price
                end
            end
        end
    end
    if not best then
        if foundAny then
            self:SkipPluginBuyItem(
                string.format("cheapest live buyout is above %s", ns.Money.FormatShort(entry.maxPrice)),
                false
            )
        else
            self:SkipPluginBuyItem("no live buyout listed", false)
        end
        return
    end
    local plan, err = Auction:PlanItemQuantityPurchase(best, tonumber(entry.quantity) or 1)
    if not plan then
        self:SkipPluginBuyItem(err or "could not plan the purchase", false)
        return
    end
    message(
        string.format(
            "Buy %d %s for %s in Blizzard's dialog (cap %s, y confirms each auction).",
            tonumber(plan.quantity) or 1,
            tostring(plan.name or entry.name),
            ns.Money.Format(plan.totalCost),
            ns.Money.FormatShort(entry.maxPrice)
        )
    )
    queue.stage = "buyout"
    plan.onComplete = function(job)
        self:HandlePluginBuyItemComplete(queue, entry, job)
    end
    plan.onAbort = function(job, reason, silent)
        self:HandlePluginBuyItemAborted(queue, entry, reason, silent)
    end
    plan.pluginBuyQueue = queue
    if not Auction:StartItemBuyoutPlan(plan) then
        if self.buyQueue == queue and queue.current == entry then
            self:SkipPluginBuyItem("the listing was no longer available", false)
        end
    end
end

function Actions:HandlePluginBuyCommodityDetail(queue, entry, rows)
    local cheapest
    local cheapestPrice
    for _, row in ipairs(rows or {}) do
        if row.view == "commodity" then
            local price = tonumber(row.price) or 0
            local qty = tonumber(row.qty) or 0
            if price > 0 and qty > 0 and (not cheapestPrice or price < cheapestPrice) then
                cheapest = row
                cheapestPrice = price
            end
        end
    end
    if not cheapest then
        self:SkipPluginBuyItem("no live commodity lots listed", false)
        return
    end
    if cheapest.status == "yours" then
        self:SkipPluginBuyItem("the cheapest lot is your own listing", false)
        return
    end
    if cheapestPrice > entry.maxPrice then
        self:SkipPluginBuyItem(
            string.format("cheapest live price is above %s", ns.Money.FormatShort(entry.maxPrice)),
            false
        )
        return
    end
    local quantity = tonumber(entry.quantity) or 1
    queue.stage = "confirm"
    queue.promptToken = (queue.promptToken or 0) + 1
    local token = queue.promptToken
    local text = string.format(
        "Buy %d %s up to %s each? Live price: %s.",
        quantity,
        entry.name,
        ns.Money.FormatShort(entry.maxPrice),
        ns.Money.FormatShort(cheapestPrice)
    )
    ns.UI:OpenConfirm(text, function()
        local current = self.buyQueue
        if current ~= queue or queue.current ~= entry or queue.promptToken ~= token then
            return
        end
        local Auction = ns.Auction
        if
            not Auction.detail
            or tonumber(Auction.detail.itemID) ~= entry.itemID
            or not Auction.detail.isCommodity
        then
            self:SkipPluginBuyItem("the commodity is no longer open", false)
            return
        end
        local context = {
            kind = "pluginbuy",
            queue = queue,
            entry = entry,
            quantity = quantity,
            maxPrice = entry.maxPrice,
        }
        if Auction.quoteGuard then
            Auction.quoteGuard = nil
        end
        Auction.quoteGuard = context
        self.activeBuy = context
        queue.stage = "commodity"
        Auction:StartCommodityPurchase(quantity)
        if not Auction.purchase then
            if Auction.quoteGuard == context then
                Auction.quoteGuard = nil
            end
            if self.activeBuy == context then
                self.activeBuy = nil
            end
            if self.buyQueue == queue and queue.current == entry then
                self:SkipPluginBuyItem("could not request a commodity quote", false)
            end
        end
    end, function()
        local current = self.buyQueue
        if current == queue and queue.current == entry and queue.promptToken == token then
            self:AbortPluginBuyQueue("Bulk buy cancelled.", false)
        end
    end, nil, {
        action = "buyout",
        visual = true,
        lots = quantity,
        source = "plugin-buy-queue",
        pluginBuyQueue = queue,
        promptToken = token,
    })
end

function Actions:HandlePluginBuyResults(kind)
    local queue = self.buyQueue
    if not queue or not queue.current then
        return
    end
    local entry = queue.current
    local Auction = ns.Auction
    if not Auction then
        return
    end
    if queue.stage == "search" and kind == "browse" then
        if Auction.mode ~= "browse" then
            return
        end
        local exact
        local fallback
        for _, row in ipairs(Auction:GetRows() or {}) do
            if tonumber(row.itemID) == entry.itemID then
                if itemKeyMatches(entry.itemKey, row.itemKey) then
                    exact = row
                    break
                end
                fallback = fallback or row
            end
        end
        local row = exact or fallback
        if not row then
            self:SkipPluginBuyItem("no live item found", false)
            return
        end
        queue.stage = "detail"
        Auction:OpenItem(row)
        return
    end
    if queue.stage == "detail" and kind == "detail" then
        if Auction.mode ~= "detail" or not Auction.detail then
            return
        end
        if tonumber(Auction.detail.itemID) ~= entry.itemID then
            return
        end
        if Auction.detail.isCommodity then
            self:HandlePluginBuyCommodityDetail(queue, entry, Auction:GetRows() or {})
        else
            self:HandlePluginBuyItemDetail(queue, entry, Auction:GetRows() or {})
        end
    end
end
