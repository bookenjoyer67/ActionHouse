local ADDON_NAME, ns = ...
local Sell = ns.Sell or {}

ns.Sell = Sell

local safeText = ns.Compat.SafeText

local internal = Sell.internal or {}
Sell.internal = internal

local sellTabVisible = internal.sellTabVisible

function Sell:Init()
    if self.frame then
        return
    end

    self.active = false
    self.rows = {}
    self.form = nil
    self.posting = false
    self.postForm = nil
    self.postJob = nil
    self.lastError = nil
    self.bagRefreshToken = 0
    self.priceCacheCount = 0

    if ns.Throttle then
        ns.Throttle:Init()
        ns.Throttle:Register("sell", function(kind)
            self:OnThrottleEvent(kind)
        end)
    end

    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event, ...)
        self:OnEvent(event, ...)
    end)
    for _, event in ipairs({
        "BAG_UPDATE_DELAYED",
        "ITEM_LOCK_CHANGED",
        "AUCTION_HOUSE_AUCTION_CREATED",
        "AUCTION_MULTISELL_START",
        "AUCTION_MULTISELL_FAILURE",
        "AUCTION_MULTISELL_UPDATE",
        "COMMODITY_SEARCH_RESULTS_UPDATED",
        "ITEM_SEARCH_RESULTS_UPDATED",
        "UI_ERROR_MESSAGE",
    }) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
end

function Sell:Notify(text, isError)
    text = tostring(text or "")
    if text == "" then
        return
    end
    if ns.UI and ns.UI.SetMessage and ns.UI:IsShown() then
        ns.UI:SetMessage(text, isError)
    else
        ns:Print(text)
    end
end

function Sell:Changed(reset)
    if ns.UI and ns.UI.OnSellDataChanged then
        ns.UI:OnSellDataChanged(reset)
    end
end

function Sell:IsActive()
    return self.active and true or false
end

function Sell:GetRows()
    return self.rows or {}
end

function Sell:GetForm()
    return self.form
end

function Sell:IsPosting()
    return self.posting
end

function Sell:OnShow()
    self:Init()
    self.active = true
end

function Sell:OnClose()
    self.active = false
    self.prefetch = nil
    self.prefetchRowKey = nil
    self.prefetchToken = (self.prefetchToken or 0) + 1
    self.priceCache = {}
    self.priceCacheCount = 0
    self:CloseForm()
    self.rows = {}
    self.lastError = nil
    self.posting = false
    self.postForm = nil
    self.postJob = nil
    self:Changed(true)
end

function Sell:OnEvent(event, ...)
    if event == "BAG_UPDATE_DELAYED" then
        if self.active and sellTabVisible() then
            self:ScheduleBagRefresh()
        end
        return
    end

    if event == "ITEM_LOCK_CHANGED" then
        if self.active and not self.form and sellTabVisible() then
            self:ScheduleBagRefresh()
        end
        return
    end

    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        self:HandleCommodityPrice(...)
        return
    end

    if event == "ITEM_SEARCH_RESULTS_UPDATED" then
        self:HandleItemPrice(...)
        return
    end

    if event == "AUCTION_HOUSE_AUCTION_CREATED" then
        self:HandlePostSuccess()
        return
    end

    if event == "AUCTION_MULTISELL_FAILURE" then
        self:HandlePostFailure("Auction post failed.")
        return
    end

    if event == "AUCTION_MULTISELL_START" then
        if self.posting and self.postJob then
            self:ArmPostTimeout(self.postJob, 10)
            self:HandleMultisellStart()
        end
        return
    end

    if event == "AUCTION_MULTISELL_UPDATE" then
        self:HandleMultisellUpdate(...)
        return
    end

    if event == "UI_ERROR_MESSAGE" then
        local message = safeText(...)
        if self.posting and message and message ~= "" then
            self:HandlePostFailure(message)
        end
        return
    end
end

function Sell:GetStatusLines()
    local form = self.form
    local formText = "none"
    if form then
        formText = string.format("%s %s", form.name, form.commodity and "commodity" or "item")
        if form.stacks then
            formText = formText .. string.format(" x%d stacks", #form.stacks)
        end
    end
    local autoPrice = self:ShouldAutoPopulatePrice()
    if form then
        autoPrice = form.autoPrice
    end
    return {
        "active=" .. tostring(self.active),
        "rows=" .. tostring(#self.rows),
        "form=" .. formText,
        "autoprice=" .. tostring(autoPrice),
        "price=" .. (form and self:GetPriceLabel(form) or "none"),
        "posting=" .. tostring(self.posting),
        "lastError=" .. tostring(self.lastError or "none"),
    }
end
