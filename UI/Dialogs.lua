local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

function UI:OpenConfirm(text, onYes, onNo, returnMode, meta)
    self:Init()
    self.confirm:Open(text, onYes, onNo, returnMode, meta)
end

function UI:ConfirmCancelOwned(row)
    if not row or row.view ~= "owned" then
        self:SetMessage("Select an owned auction first.", true)
        return
    end
    if row.status == "sold" then
        self:SetMessage("That auction is sold; collect it at the mailbox.", true)
        return
    end
    if row.status == "expired" then
        self:SetMessage("That auction expired; collect it at the mailbox.", true)
        return
    end
    if ns.Manage and ns.Manage.EnsureCancelInfo then
        ns.Manage:EnsureCancelInfo(row)
    end
    if not row.canCancel then
        self:SetMessage("That auction cannot be cancelled right now.", true)
        return
    end
    ns.Manage:CancelOwned(row)
end

function UI:ConfirmCancelOwnedSelection(rows)
    if not rows or #rows == 0 then
        self:SetMessage("Select owned auctions first.", true)
        return
    end
    if ns.Manage and ns.Manage.IsCancelJobActive and ns.Manage:IsCancelJobActive() then
        self:SetMessage("A bulk cancel is already in progress.", true)
        return
    end
    local eligible = {}
    local skipped = 0
    for _, row in ipairs(rows) do
        if not row or row.view ~= "owned" or not row.auctionID or row.status == "sold" or row.status == "expired" then
            skipped = skipped + 1
        else
            if ns.Manage and ns.Manage.EnsureCancelInfo then
                ns.Manage:EnsureCancelInfo(row)
            end
            if row.canCancel then
                eligible[#eligible + 1] = row
            else
                skipped = skipped + 1
            end
        end
    end
    if #eligible == 0 then
        self:SetMessage("No selected auctions can be cancelled right now.", true)
        return
    end
    if #eligible == 1 then
        self:ConfirmCancelOwned(eligible[1])
        return
    end
    local suffix = skipped > 0 and string.format(" (%d skipped).", skipped) or "."
    self:SetMessage(
        string.format("Confirm cancelling %d auctions in Blizzard's dialog%s y confirms.", #eligible, suffix)
    )
    ns.Manage:StartCancelJob(eligible)
end

local function itemBuyoutPromptText(job, row, waiting)
    local text = string.format(
        "Buy item %d of %d: %s for %s?",
        tonumber(job.index) or 1,
        tonumber(job.total) or 1,
        tostring(row.name or "item"),
        ns.Money.Format(row.buyout or 0)
    )
    if waiting then
        text = text .. "  [waiting]"
    end
    return text
end

function UI:ShowNextItemBuyoutPrompt(job, row, token, waiting)
    if not self.frame or not self:IsShown() or self.state.demo or not row or not job then
        return false
    end
    if not ns.Auction or ns.Auction.mode ~= "detail" then
        return false
    end
    if ns.Auction and ns.Auction.RefreshNextItemBuyoutPromptIfWaiting then
        return ns.Auction:RefreshNextItemBuyoutPromptIfWaiting(job) and true or false
    end
    return false
end

function UI:RefreshNextItemBuyoutPrompt(job, row, token, waiting)
    if not ns.Auction or not ns.Auction.RefreshNextItemBuyoutPromptIfWaiting then
        return false
    end
    return ns.Auction:RefreshNextItemBuyoutPromptIfWaiting(job) and true or false
end

function UI:ConfirmRaiseBid(row, amount)
    if not row or row.view ~= "bids" then
        self:SetMessage("Select a bid first.", true)
        return
    end
    amount = math.floor(tonumber(amount) or tonumber(row.minBid) or tonumber(row.price) or 0)
    if amount < 1 then
        self:SetMessage("That bid has no valid amount.", true)
        return
    end
    ns.Manage:RaiseBid(row, amount)
end

function UI:PromptCommodityQuantity(row, defaultQuantity)
    if not row or row.view ~= "commodity" then
        self:SetMessage("Select a commodity lot first.", true)
        return
    end
    local maxQuantity = ns.Auction:GetCommodityMaxQuantity()
    local explicit = tonumber(defaultQuantity)
    if explicit then
        defaultQuantity = math.max(1, math.floor(explicit))
    elseif ns.db and ns.db.buyQuantityAtPrice == false then
        defaultQuantity = 1
    else
        defaultQuantity = ns.Auction:GetCommodityPriceQuantity(row) or 1
    end
    if maxQuantity and defaultQuantity > maxQuantity then
        defaultQuantity = maxQuantity
    end
    defaultQuantity = math.max(1, math.floor(defaultQuantity))
    self.prompt:Open("qty", tostring(defaultQuantity), "qty", function(text)
        local quantity, err
        if text:match("^%s*$") then
            quantity = defaultQuantity
        else
            quantity, err = ns.Money.ParseQuantity(text, maxQuantity)
        end
        if not quantity then
            self:SetMessage(err or "Invalid quantity.", true)
            return
        end
        ns.Auction:StartCommodityPurchase(quantity)
    end, nil, true)
end

function UI:PromptItemQuantity(row, visualRows, defaultQuantity)
    if not row or row.view ~= "item" then
        self:SetMessage("Select an item auction first.", true)
        return
    end
    local pool, maxQuantityOrErr = ns.Auction:GetItemBuyoutPool(row, visualRows)
    if not pool then
        self:SetMessage(maxQuantityOrErr or "No buyout auctions are available.", true)
        return
    end
    local maxQuantity = maxQuantityOrErr
    local requested = math.floor(tonumber(defaultQuantity) or 1)
    if requested < 1 then
        requested = 1
    end
    if requested > maxQuantity then
        requested = maxQuantity
    end
    self.prompt:Open("qty", tostring(requested), "qty", function(text)
        local quantity, err
        if text:match("^%s*$") then
            quantity = requested
        else
            quantity, err = ns.Money.ParseQuantity(text, maxQuantity)
        end
        if not quantity then
            self:SetMessage(err or "Invalid quantity.", true)
            return
        end
        self:ConfirmItemQuantityPurchase(row, quantity, visualRows)
    end, nil, true)
end

function UI:ConfirmItemQuantityPurchase(row, quantity, visualRows)
    local plan, err = ns.Auction:PlanItemQuantityPurchase(row, quantity, visualRows)
    if not plan then
        ns.Auction:Notify(err, true)
        return
    end
    local name = plan.name or "item"
    local text
    if plan.quantity == 1 then
        text = string.format(
            "Buy 1 %s for %s in Blizzard's dialog (y confirms).",
            name,
            ns.Money.Format(plan.totalCost)
        )
    elseif plan.restrictPrice or plan.singlePrice then
        text = string.format(
            "Buy %d %s at %s each for %s in Blizzard's dialog (y confirms each auction).",
            plan.quantity,
            name,
            ns.Money.Format(plan.price),
            ns.Money.Format(plan.totalCost)
        )
    else
        text = string.format(
            "Buy %d %s from selected prices for %s in Blizzard's dialog (y confirms each auction).",
            plan.quantity,
            name,
            ns.Money.Format(plan.totalCost)
        )
    end
    self:SetMessage(text)
    ns.Auction:StartItemBuyoutPlan(plan)
end

function UI:ConfirmBid(row, amount)
    if not row or row.view ~= "item" or not row.auctionID then
        self:SetMessage("Select an item auction first.", true)
        return
    end
    amount = math.floor(tonumber(amount) or tonumber(row.bidAmount) or 0)
    if amount < 1 then
        self:SetMessage("That auction has no valid bid price.", true)
        return
    end
    ns.Auction:PromptBid(row.auctionID, amount)
end

function UI:ConfirmBuyout(row)
    if not row or row.view ~= "item" or not row.auctionID then
        self:SetMessage("Select an item auction first.", true)
        return
    end
    local amount = math.floor(tonumber(row.buyout) or 0)
    if amount < 1 then
        self:SetMessage("That auction has no valid buyout.", true)
        return
    end
    ns.Auction:PromptBuyout(row.auctionID, amount)
end

function UI:ShowCommodityQuote(quote)
    if not quote or not self:IsShown() then
        return
    end
    if not self:IsLive() or self.state.tab ~= "buy" then
        ns.Auction:CancelCommodityPurchase(true)
        return
    end
    if not quote.requireConfirm and not self:ConfirmRequired() then
        ns.Auction:ConfirmCommodityPurchase()
        return
    end
    local text
    if quote.source == "selection" then
        text = string.format(
            "Buy %dx %s across %d price lots for %s total (up to %s each)?",
            quote.quantity,
            tostring(quote.name or "commodity"),
            tonumber(quote.lotCount) or 1,
            ns.Money.Format(quote.totalPrice),
            ns.Money.FormatShort(quote.maxPrice or quote.unitPrice)
        )
        if quote.estimatedTotal and quote.estimatedTotal ~= quote.totalPrice then
            text = text .. string.format(" Selected estimate: %s.", ns.Money.Format(quote.estimatedTotal))
        end
    else
        text = string.format(
            "Buy %dx %s for %s (%s each)?",
            quote.quantity,
            tostring(quote.name or "commodity"),
            ns.Money.Format(quote.totalPrice),
            ns.Money.FormatShort(quote.unitPrice)
        )
    end
    local meta
    if quote.pluginBuyQueue then
        meta = {
            action = "buyout",
            visual = true,
            lots = tonumber(quote.quantity) or 1,
            source = "plugin-buy-queue",
            pluginBuyQueue = quote.pluginBuyQueue,
        }
    end
    self:OpenConfirm(text, function()
        ns.Auction:ConfirmCommodityPurchase()
    end, function()
        ns.Auction:CancelCommodityPurchase()
    end, nil, meta)
end

function UI:ConfirmCommoditySelectionPurchase(rows)
    local plan, err = ns.Auction:PlanCommoditySelection(rows)
    if not plan then
        ns.Auction:Notify(err, true)
        return
    end
    if #plan.ownRows == 0 then
        ns.Auction:StartCommoditySelectionPurchase(rows)
        return
    end
    if plan.otherQuantity > 0 then
        self:SetMessage(
            string.format(
                "Confirm cancelling %d of your own lots in Blizzard's dialog (y confirms).",
                #plan.ownRows
            )
        )
    else
        self:SetMessage(
            string.format(
                "Confirm cancelling your %d own %s in Blizzard's dialog (y confirms).",
                #plan.ownRows,
                #plan.ownRows == 1 and "lot" or "lots"
            )
        )
    end
    ns.Auction:CancelOwnLotsAndPurchaseSelection(plan)
end

function UI:ConfirmItemSelectionPurchase(rows)
    if not rows or #rows == 0 then
        self:SetMessage("No auctions selected.", true)
        return
    end
    local pool, maxQuantityOrErr = ns.Auction:GetItemBuyoutPool(rows[1], rows)
    if not pool then
        self:SetMessage(maxQuantityOrErr or "No buyout auctions are available.", true)
        return
    end
    self:ConfirmItemQuantityPurchase(rows[1], maxQuantityOrErr, rows)
end
