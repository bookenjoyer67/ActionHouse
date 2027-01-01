local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

local scanLocked = ns.Compat.ScanLocked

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
