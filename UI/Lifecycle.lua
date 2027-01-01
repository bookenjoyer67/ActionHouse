local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local snapshots = ns.UI.snapshots

function UI:CanUse()
    local inCombat = _G.InCombatLockdown and _G.InCombatLockdown() or false
    if inCombat then
        ns:Notify("ActionHouse cannot open in combat.")
        return false
    end
    return true
end

function UI:ShowDemo(tab)
    self:Init()
    if self:BlockScanAction() then
        return
    end
    if not self:CanUse() then
        return
    end
    if ns.Tutorial and not ns.Tutorial:IsSettingUp() then
        ns.Tutorial:OnExternalDemo()
    end
    if ns.Auction and not self.state.demo then
        ns.Auction:CancelCommodityPurchase(true)
        ns.Auction:CancelItemBuyout(true)
    end
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    self:HidePanels()
    self.state.demo = true
    self.state.live = false
    self.state.keytest = false
    self.state.paused = false
    if not tab or not self:TabAvailable(tab) then
        tab = "buy"
    end
    if not self.state:SetTab(tab) then
        self.state:SetTab("buy")
    end
    self.state.mode = "NORMAL"
    self:LoadRows()
    self.frame:Show()
    self:SetMessage("Demo mode: fixtures only. y/n confirmations work; right click rows for buy/post/cancel; no AH actions are sent.")
    self:Refresh()
    self:RefreshTabs()
    self:FocusKeys()
    self:ResetTutorialBaseline()
end

function UI:ShowReal(options)
    self:Init()
    if not self:CanUse() then
        return
    end
    if ns.Tutorial then
        ns.Tutorial:OnExternalDemo()
    end
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    self:HidePanels()
    self.state.demo = false
    self.state.live = true
    self.state.keytest = false
    self.state.paused = false
    self.state.mode = "NORMAL"
    if ns.Auction and not ns.Auction:IsActive() then
        ns.Auction:OnShow()
    end
    if ns.Sell and not ns.Sell:IsActive() then
        ns.Sell:OnShow()
    end
    if ns.Manage and not ns.Manage:IsActive() then
        ns.Manage:OnShow()
    end
    self.state.search = ""
    self.state.filter = ""
    self.state.sort.field = "price"
    self.state.sort.asc = true
    self.state:SetTab("buy")
    self:LoadRows(true)
    self.frame:Show()
    self:SuppressBlizzardAuctionHouse()
    if not options or options.favorites ~= false then
        ns.Auction:SearchFavorites()
    elseif #ns.Auction:GetRows() == 0 then
        self:SetMessage("Live Buy. Press / to search; right click a row to open or buy. :blizzard for the normal AH.")
    else
        self:SetMessage("Live Buy. Press / to search; Enter drills in; b bid; B buyout; right click opens or buys.")
    end
    self:Refresh()
    self:RefreshTabs()
    self:FocusKeys()
    self:ResetTutorialBaseline()
end

function UI:Toggle()
    if self:BlockScanAction() then
        return
    end
    if self:IsShown() then
        self:Hide()
        return
    end
    if not self:CanUse() then
        return
    end
    if ns.Compat:IsAuctionHouseOpen() then
        self:ShowDefaultView()
        self:MaybeShowTutorialWelcome()
    else
        self:ShowDemo("buy")
    end
end

function UI:StartKeytest()
    self:Init()
    if not self:CanUse() then
        return
    end
    if ns.Auction and not self.state.demo then
        ns.Auction:CancelCommodityPurchase(true)
        ns.Auction:CancelItemBuyout(true)
    end
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    self:HidePanels()
    self.state.demo = true
    self.state.live = false
    self.state.keytest = true
    self.state:SetTab("buy")
    self:LoadRows()
    self.state.mode = "NORMAL"
    self.keytestLog = {}
    self.frame:Show()
    self:SetMessage("Key test: press keys. Esc exits. The log is saved to ActionHouseDB.")
    self:Refresh()
    self:RefreshTabs()
    self:FocusKeys()
end

function UI:KeytestKey(token, raw)
    if token == "Esc" then
        self.state.keytest = false
        self:SetMessage("Key test ended. Last token: " .. tostring(token))
        self:Refresh()
        return true
    end

    self.keytestLog = self.keytestLog or {}
    local entry = string.format("%s => %s", tostring(raw or "?"), tostring(token or "?"))
    self.keytestLog[#self.keytestLog + 1] = entry
    if #self.keytestLog > 60 then
        table.remove(self.keytestLog, 1)
    end
    if ns.db then
        local copy = {}
        for index, value in ipairs(self.keytestLog) do
            copy[index] = value
        end
        ns.db.keytest = {
            at = time(),
            log = copy,
        }
    end
    self:SetMessage("Key test  raw: " .. tostring(raw) .. "   token: " .. tostring(token))
    return true
end

function UI:GetKeyFocusName()
    local focus = _G.GetCurrentKeyBoardFocus and _G.GetCurrentKeyBoardFocus() or nil
    if not focus then
        return "none"
    end
    if focus.GetName then
        local ok, name = pcall(focus.GetName, focus)
        if ok and name then
            return name
        end
    end
    return "unnamed"
end

function UI:DemoPrimaryAction()
    local row = self.state:GetSelected()
    if not row then
        self:SetMessage("No row selected.", true)
        return
    end
    local action = "buyout"
    if self.state.tab == "sell" then
        action = "post"
    elseif self.state.tab == "owned" then
        action = "cancel"
    elseif self.state.tab == "buy" and row.kind == "commodity" then
        action = "buy"
    elseif self.state.tab == "bids" or row.buyout == 0 then
        action = "bid"
    end
    self:DemoAction(action, 1)
end

function UI:DemoAction(action, count)
    local row = self.state:GetSelected()
    if not row then
        self:SetMessage("No row selected.", true)
        return
    end

    count = math.max(1, tonumber(count) or 1)
    local name = row.name or "?"
    local text
    local detail

    if action == "buyout" then
        local price = row.buyout or 0
        if price <= 0 then
            self:SetMessage("That lot has no buyout; use b to bid.", true)
            return
        end
        text = string.format("Demo buyout: %s for %s?", name, ns.Money.FormatShort(price))
        detail = "Demo buyout confirmed: " .. name
    elseif action == "bid" then
        local price = row.bid or row.price or 0
        text = string.format("Demo bid: %s on %s?", ns.Money.FormatShort(price), name)
        detail = "Demo bid confirmed: " .. name
    elseif action == "buy" then
        local unit = row.price or 0
        text = string.format("Demo buy: %dx %s for %s?", count, name, ns.Money.FormatShort(unit * count))
        detail = string.format("Demo purchase confirmed: %dx %s", count, name)
    elseif action == "post" then
        text = string.format("Demo post: %s (deposit shown in the real form)?", name)
        detail = "Demo post confirmed: " .. name
    elseif action == "cancel" then
        text = string.format("Demo cancel: %s (cancel fee shown in the real view)?", name)
        detail = "Demo cancel confirmed: " .. name
    else
        text = string.format("Demo action %s on %s?", tostring(action), name)
        detail = "Demo action confirmed: " .. name
    end

    self.lastAction = { action = action, count = count }
    self:OpenConfirm(text, function()
        self:SetMessage(detail)
        self:Refresh()
    end, function()
        self:SetMessage("Demo action cancelled.")
        self:Refresh()
    end, nil, { action = action, source = "demo" })
end

function UI:DemoVisualAction(action)
    local selection = self.state:GetSelection()
    if #selection == 0 then
        self:SetMessage("Nothing selected.", true)
        return
    end
    local selected = #selection
    local label = action == "cancel" and "cancel" or (action == "buy" and "buy" or "post")
    local noun = action == "buy" and "lots" or (selected == 1 and "auction" or "auctions")
    local text = string.format("Demo %s: %d selected %s?", label, selected, noun)
    self.state:StopVisual()
    self:OpenConfirm(text, function()
        self:SetMessage(string.format("Demo %s confirmed for %d selected rows.", label, selected))
        self:Refresh()
    end, function()
        self:SetMessage("Demo visual action cancelled.")
        self:Refresh()
    end, nil, { action = action, visual = true, lots = selected, source = "demo" })
end

function UI:OnAuctionDataChanged(reset)
    if not self.frame or not self:IsShown() then
        return
    end
    if self.state.demo then
        return
    end
    if self.state.tab == "buy" then
        self.state.live = true
        self.state:SetRows(self:ApplyValueLens(ns.Auction:GetRows()), reset ~= false)
        self:Refresh()
        return
    end
    if self:GetPluginTab(self.state.tab) then
        self:LoadRows(reset ~= false)
        self:Refresh()
    end
end

function UI:OnSellDataChanged(reset)
    if not self.frame or not self:IsShown() then
        return
    end
    if self.state.demo or self.state.tab ~= "sell" then
        return
    end
    self.state.live = false
    self.state:SetRows(ns.Sell:GetRows(), reset ~= false)
    self:Refresh()
end

function UI:OnManageDataChanged(tab, reset)
    if not self.frame or not self:IsShown() then
        return
    end
    if self.state.demo or self.state.tab ~= tab then
        return
    end
    local rows = tab == "owned" and ns.Manage:GetOwnedRows() or ns.Manage:GetBidRows()
    self.state.live = false
    self.state:SetRows(rows, reset ~= false)
    self:Refresh()
end

function UI:ShowSellForm(form)
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    if self.sellForm then
        self.sellForm:Show(form)
    end
end

function UI:HideSellForm()
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
        self:LoadRows(false)
        self:Refresh()
    end
end

function UI:Back()
    if self.sellForm and self.sellForm:IsShown() then
        self:HideSellForm()
        return
    end
    if self:IsLive() then
        ns.Auction:Back()
        return
    end
    self:SetMessage("Nothing to go back to.")
end

function UI:GoBack()
    if self.prompt and self.prompt:IsShown() then
        self.prompt:Close(true)
        return
    end
    if self:IsScanLocked() or (self.state and self.state.mode ~= "NORMAL") then
        ns.Keymap:OnKey("Esc", "ESCAPE", false)
        self:FocusKeys()
        return
    end
    self:Back()
    self:FocusKeys()
end

function UI:Exit()
    self:CloseAH()
end

function UI:RefreshAll()
    if self:BlockScanAction() then
        return
    end
    if self.state.demo then
        self:LoadRows(true)
        self:Refresh()
        return
    end
    if self.state.tab == "buy" then
        ns.Auction:Refresh()
    elseif self.state.tab == "sell" then
        ns.Sell:RefreshBags()
        self:SetMessage("Refreshing bags.")
    elseif self.state.tab == "owned" then
        if type(ns.Manage.RefreshOwnedMarket) == "function" then
            ns.Manage:RefreshOwnedMarket()
        end
        ns.Manage:RefreshOwned()
    elseif self.state.tab == "bids" then
        ns.Manage:RefreshBids()
    elseif self:GetPluginTab(self.state.tab) then
        self:LoadRows(false)
        self:Refresh()
        self:SetMessage("Refreshed " .. self:TabLabel(self.state.tab) .. ".")
    end
end

function UI:RequestMore()
    if self:BlockScanAction() then
        return
    end
    if self.state.tab == "buy" and not self.state.demo then
        ns.Auction:RequestMore()
        return
    end
    self:SetMessage("Load more is only available on live Buy results.")
end

function UI:BidSelected(amount)
    if self.state.tab == "bids" and not self.state.demo then
        self:ConfirmRaiseBid(self.state:GetSelected(), amount)
        return
    end
    if not self:IsLive() then
        self:SetMessage("Bids are only wired for live Buy results.", true)
        return
    end
    local row = self.state:GetSelected()
    if not row or row.view ~= "item" then
        self:SetMessage("Select an item auction to bid.", true)
        return
    end
    self:ConfirmBid(row, amount)
end

function UI:BuySelected(quantity)
    if not self:IsLive() then
        self:SetMessage("Buying is only wired for live Buy results.", true)
        return
    end
    if ns.Auction:IsItemBuyoutActive() then
        self:SetMessage("A bulk buyout is in progress.", true)
        return
    end
    local row = self.state:GetSelected()
    if not row then
        self:SetMessage("No row selected.", true)
        return
    end
    if row.view == "commodity" then
        if quantity and quantity > 0 then
            ns.Auction:StartCommodityPurchase(quantity)
        else
            self:PromptCommodityQuantity(row, quantity)
        end
    elseif row.view == "item" then
        if (row.buyout or 0) > 0 then
            self:PromptItemQuantity(row, nil, quantity)
        else
            self:ConfirmBid(row)
        end
    elseif row.view == "browse" then
        ns.Auction:OpenItem(row)
    end
end

function UI:RepeatLast(count)
    if not self.state.demo then
        if ns.Actions then
            ns.Actions:Repeat(count)
        end
        return
    end
    if not self.lastAction then
        self:SetMessage("No action to repeat.")
        return
    end
    self:DemoAction(self.lastAction.action, self.lastAction.count)
end

function UI:RequestClose()
    if self:BlockScanAction() then
        return
    end
    if self:ShownPanel() then
        self:HidePanels()
        return
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide()
        return
    end
    if self.confirm and self.confirm:IsShown() then
        self.confirm:Resolve(false)
        return
    end
    if self.help and self.help:IsShown() then
        self.help:Hide()
        return
    end
    if self.themePicker and self.themePicker:IsShown() then
        self.themePicker:Hide()
        return
    end
    if self.tutorialPanel and self.tutorialPanel:IsHubShown() then
        if ns.Tutorial then
            ns.Tutorial:CloseHub()
        end
        return
    end
    self:CloseAH()
end

function UI:CloseAH()
    local wasReal = not self.state.demo
    self:Hide()
    self:RestoreBlizzardAuctionHouseMouse()
    if wasReal then
        ns.Compat:CloseAuctionHouse()
    end
end

function UI:Hide()
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:RestoreBlizzardAuctionHouseMouse()
    if ns.Auction and ns.Auction.ownCancel and ns.Auction.AbortOwnCancel then
        ns.Auction:AbortOwnCancel(nil)
    end
    if ns.Manage and ns.Manage.IsCancelJobActive and ns.Manage:IsCancelJobActive() then
        ns.Manage:AbortCancelJob(nil, false)
    end
    if ns.ProtectedActions then
        ns.ProtectedActions:ClearCancel()
        if ns.ProtectedActions.ClearBuyout then
            ns.ProtectedActions:ClearBuyout()
        end
        if ns.ProtectedActions.ClearBid then
            ns.ProtectedActions:ClearBid()
        end
    end
    if self.list and self.list.CancelMouseDrag then
        self.list:CancelMouseDrag()
    end
    if ns.Tutorial then
        ns.Tutorial:OnUIHidden()
    end
    self:HideScanOverlay()
    self:ClearShiftComparison()
    self.hoverUpgrade = nil
    self.hoverUpgradeRow = nil
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if not self.state.demo and ns.Auction then
        ns.Auction:CancelCommodityPurchase(true)
        ns.Auction:CancelItemBuyout(true)
    end
    if ns.Actions and ns.Actions.OnUIHidden then
        ns.Actions:OnUIHidden()
    end
    if self.prompt then
        self.prompt:Close(false)
    end
    if self.confirm then
        self.confirm:Close()
    end
    if self.help then
        self.help:Hide()
    end
    if self.categorySheet then
        self.categorySheet:HideSearchHint()
    end
    if self.themePicker then
        self.themePicker:Hide()
    end
    self:HidePanels()
    if self.filtersPanel then
        self.filtersPanel:Hide(true)
    end
    if self.board and self.board:IsShown() then
        self.board.frame:Hide()
        self.board.busy = false
        self.board.previousMode = nil
    end
    self:ReleaseKeys()
    if self.frame then
        self.frame:Hide()
    end
    if self.state then
        self.state.mode = "NORMAL"
        self.state:ClearTransient()
        self.state:StopVisual()
    end
    if self.statusBar then
        self:UpdateStatus()
    end
end

function UI:ShowBlizzard()
    self:Hide()
    self:RestoreBlizzardAuctionHouseMouse()
    ns.Compat:RevealBlizzard()
    ns:Print("Returned to the normal auction house UI. Use /ahv or :live to bring ActionHouse back.")
end

local function marketUnavailableMessage()
    if ns.Market and type(ns.Market.Provider) == "function" and not ns.Market:Provider() then
        return "ActionHouse: Auctionator plugin addon is not enabled."
    end
    return "Auctionator is not installed or not loaded."
end

function UI:ShowAuctionator()
    if not ns.Market or not ns.Market:Available() then
        self:SetMessage(marketUnavailableMessage(), true)
        return false
    end
    if self.state.demo then
        self:SetMessage("Auctionator is unavailable in demo mode.", true)
        return false
    end
    self:Hide()
    self:RestoreBlizzardAuctionHouseMouse()
    ns.Compat:RevealBlizzard()
    ns:Print("Switched to Auctionator's auction house UI. Use /ahv or :live to return.")
    return true
end

function UI:ShowAuctionatorSearch(terms, exact)
    if not ns.Market or not ns.Market:Available() then
        self:SetMessage(marketUnavailableMessage(), true)
        return false
    end
    if self.state.demo then
        self:SetMessage("Auctionator is unavailable in demo mode.", true)
        return false
    end
    if not ns.Compat:IsAuctionHouseOpen() then
        self:SetMessage("Open the auction house first.", true)
        return false
    end
    if type(terms) == "string" then
        terms = { terms }
    end
    local cleaned = {}
    for _, term in ipairs(terms or {}) do
        term = ns.Compat.Trim(term)
        if term ~= "" then
            cleaned[#cleaned + 1] = term
        end
    end
    if #cleaned == 0 then
        self:SetMessage("No item selected to search in Auctionator.", true)
        return false
    end
    local label = table.concat(cleaned, ", ")
    self:Hide()
    self:RestoreBlizzardAuctionHouseMouse()
    ns.Compat:RevealBlizzard()
    local ok, err = ns.Market:MultiSearch(cleaned, exact)
    if ok then
        ns:Print("Opened in Auctionator: " .. label .. ". Use /ahv or :live to return.")
    else
        ns:Print("Auctionator search failed: " .. tostring(err or "unknown error") .. ". Use /ahv or :live to return.")
    end
    return ok
end

function UI:OnCombat(disabled)
    if not self.frame then
        return
    end
    self.state.paused = disabled
    if ns.Tutorial then
        ns.Tutorial:OnCombat(disabled)
    end
    if disabled then
        self:ReleaseKeys()
        self:SetMessage("Combat detected: keyboard capture paused.", true)
    else
        self:SetMessage("Combat ended: keyboard capture resumed.")
        if self.frame:IsShown() then
            self:FocusKeys()
        end
    end
    self:UpdateStatus()
end

function UI:OnAuctionHouseShow()
    self:Init()
    if ns.Compat then
        ns.Compat.ahOpen = true
    end
    if ns.Memory and type(ns.Memory.CancelScheduledGC) == "function" then
        ns.Memory:CancelScheduledGC()
    end
    if ns.Market then
        ns.Market:Init()
    end
    if ns.Scan and type(ns.Scan.OnAuctionHouseShow) == "function" then
        ns.Scan:OnAuctionHouseShow()
    end
    if ns.Auction then
        ns.Auction:OnShow()
    end
    if ns.Sell then
        ns.Sell:OnShow()
    end
    if ns.Manage then
        ns.Manage:OnShow()
    end
    if ns.db and ns.db.autoShow then
        self:ShowReal()
        self:MaybeShowTutorialWelcome()
    end
    if ns.Scan and type(ns.Scan.ScheduleAutoStart) == "function" then
        ns.Scan:ScheduleAutoStart()
    end
    if ns.Scan and type(ns.Scan.CheckPeriodic) == "function" then
        ns.Scan:CheckPeriodic()
    end
    if ns.Plugins and type(ns.Plugins.Emit) == "function" then
        pcall(ns.Plugins.Emit, ns.Plugins, "auction_house_show", { open = true })
    end
end

function UI:OnAuctionHouseClosed()
    if ns.Compat then
        ns.Compat.ahOpen = false
    end
    self:RestoreBlizzardAuctionHouseMouse()
    if not self.frame then
        return
    end
    if ns.Scan and type(ns.Scan.OnAuctionHouseClosed) == "function" then
        ns.Scan:OnAuctionHouseClosed()
        self:SyncScanState()
    end
    if ns.Auction then
        ns.Auction:OnClose()
    end
    if ns.Sell then
        ns.Sell:OnClose()
    end
    if ns.Manage then
        ns.Manage:OnClose()
    end
    if ns.Market and type(ns.Market.Invalidate) == "function" then
        ns.Market:Invalidate(false)
    end
    if ns.ItemIndex and type(ns.ItemIndex.ClearSessionCache) == "function" then
        ns.ItemIndex:ClearSessionCache()
    end
    if ns.Value and type(ns.Value.ClearCache) == "function" then
        ns.Value:ClearCache()
    end
    snapshots.resetCaches()
    self.itemInfoRefreshToken = (self.itemInfoRefreshToken or 0) + 1
    if self.log then
        self.log = {}
    end
    if self.state and not self.state.demo then
        self.state:SetRows({}, true)
    end
    if self.frame:IsShown() and not self.state.demo then
        self:Hide()
    end
    if ns.Memory and type(ns.Memory.OnAuctionHouseClosed) == "function" then
        ns.Memory:OnAuctionHouseClosed()
    end
    if ns.Plugins and type(ns.Plugins.Emit) == "function" then
        pcall(ns.Plugins.Emit, ns.Plugins, "auction_house_closed", { open = false })
    end
end

function UI:OnMoney()
    if self.frame and self.frame:IsShown() then
        self:UpdateStatus()
    end
end
