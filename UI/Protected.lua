local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local shiftDown = ns.Compat.IsShiftDown

local function setItemComparison(tooltip, compare)
    if compare then
        local show = rawget(_G, "GameTooltip_ShowCompareItem")
        if type(show) == "function" then
            pcall(show, tooltip)
        end
    else
        local hide = rawget(_G, "GameTooltip_HideShoppingTooltips")
        if type(hide) == "function" then
            pcall(hide, tooltip)
        end
    end
end

function UI:ShowUpgradeTooltip(row, owner, compare)
    local tooltip = rawget(_G, "GameTooltip")
    if not tooltip or not row or not row.itemLink then
        return
    end
    if compare == nil then
        compare = shiftDown()
    end
    tooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local linked = pcall(tooltip.SetHyperlink, tooltip, row.itemLink)
    if not linked then
        tooltip:AddLine(tostring(row.name or "?"))
    end
    tooltip:Show()
    setItemComparison(tooltip, compare == true)
end

function UI:IsShiftComparisonActive()
    return self.shiftCompareState == true
end

function UI:ClearShiftComparison()
    self.shiftTooltipRow = nil
    self.shiftTooltipOwner = nil
    local tooltip = rawget(_G, "GameTooltip")
    if tooltip then
        local hide = rawget(_G, "GameTooltip_HideShoppingTooltips")
        if type(hide) == "function" then
            pcall(hide, tooltip)
        end
        tooltip:Hide()
    end
end

function UI:UpdateShiftComparison(shiftOverride)
    local shift
    if type(shiftOverride) == "boolean" then
        shift = shiftOverride
    else
        shift = shiftDown()
    end
    local wasComparing = self.shiftCompareState == true
    self.shiftCompareState = shift

    if not self.frame or not self.frame:IsShown() or not self.state or self.state.demo then
        self:ClearShiftComparison()
        return
    end

    local panel = self:ShownPanel()
    if panel then
        self.shiftTooltipRow = nil
        self.shiftTooltipOwner = nil
        if panel.UpdateShiftComparison then
            panel:UpdateShiftComparison(shift)
        else
            self:ClearShiftComparison()
        end
        return
    end

    local blocked = (self.prompt and self.prompt:IsShown())
        or (self.confirm and self.confirm:IsShown())
        or (self.help and self.help:IsShown())
        or (self.sellForm and self.sellForm:IsShown())

    if not shift then
        if wasComparing or self.shiftTooltipRow or self.shiftTooltipOwner then
            self:ClearShiftComparison()
        end
        local hover = self.hoverUpgrade
        if
            wasComparing
            and not blocked
            and hover
            and hover.view == "upgrade"
            and hover.itemLink
            and self.hoverUpgradeRow
        then
            self:ShowUpgradeTooltip(hover, self.hoverUpgradeRow, false)
        end
        return
    end

    if blocked then
        self:ClearShiftComparison()
        return
    end

    local row = self.state:GetSelected()
    if not row or not row.itemLink then
        self:ClearShiftComparison()
        return
    end
    local rowFrame
    if self.list and self.list.rowFrames and self.list.state then
        local index = self.state.cursor - self.state.top + 1
        rowFrame = self.list.rowFrames[index]
    end
    local owner = rowFrame or self.frame
    if self.shiftTooltipRow == row and self.shiftTooltipOwner == owner then
        return
    end
    self:ClearShiftComparison()
    self.shiftTooltipRow = row
    self.shiftTooltipOwner = owner
    self:ShowUpgradeTooltip(row, owner, true)
end

function UI:PrimaryAction(action, count)
    if self:BlockScanAction() then
        return
    end
    if self.state.demo then
        if action then
            self:DemoAction(action, count)
        else
            self:DemoPrimaryAction()
        end
        return
    end

    local tab = self.state.tab
    local row = self.state:GetSelected()

    if self:GetPluginTab(tab) then
        if self.state.visualAnchor and (action == nil or action == "buy" or action == "buyout") then
            local selection = self.state:GetSelection()
            self.state:StopVisual()
            self:Refresh()
            if ns.Actions and type(ns.Actions.RequestPluginBuy) == "function" then
                ns.Actions:RequestPluginBuy(selection)
            end
            return
        end
        if action ~= nil then
            self:SetMessage("Press Enter to open the selected item in Buy.", true)
            return
        end
        if not row or not row.name then
            self:SetMessage("No item selected.", true)
            return
        end
        self:PluginSearchBuy(row.name)
        return
    end

    if tab == "buy" then
        if not self:IsLive() then
            self:SetMessage("Live Buy is unavailable.", true)
            return
        end
        if ns.Auction:IsItemBuyoutActive() then
            self:SetMessage("A bulk buyout is in progress.", true)
            return
        end
        if not row then
            self:SetMessage("No row selected.", true)
            return
        end
        if self.state.visualAnchor and (action == nil or action == "buy" or action == "buyout") then
            local selection = self.state:GetSelection()
            self.state:StopVisual()
            self:Refresh()
            if ns.Auction.detail and ns.Auction.detail.isCommodity then
                self:ConfirmCommoditySelectionPurchase(selection)
            else
                self:ConfirmItemSelectionPurchase(selection)
            end
            return
        end
        if self.state.visualAnchor and action == "bid" then
            self:SetMessage("Buying is single-target only for bids. Esc leaves visual mode.", true)
            return
        end
        local explicitCount = tonumber(count)
        if explicitCount then
            explicitCount = math.max(1, math.floor(explicitCount))
        end
        if action == nil then
            if row.view == "browse" then
                ns.Auction:OpenItem(row)
            elseif row.view == "commodity" then
                self:PromptCommodityQuantity(row, explicitCount)
            elseif row.view == "item" then
                if (row.buyout or 0) > 0 then
                    self:PromptItemQuantity(row, nil, explicitCount)
                else
                    self:ConfirmBid(row)
                end
            end
            return
        end
        if action == "buy" or action == "buyout" then
            if row.view == "commodity" then
                self:PromptCommodityQuantity(row, explicitCount)
            elseif row.view == "item" then
                if action == "buy" and (row.buyout or 0) <= 0 then
                    self:ConfirmBid(row)
                elseif (row.buyout or 0) > 0 then
                    self:PromptItemQuantity(row, nil, explicitCount)
                else
                    self:ConfirmBuyout(row)
                end
            elseif row.view == "browse" then
                ns.Auction:OpenItem(row)
            end
            return
        end
        if action == "bid" then
            if row.view == "item" then
                self:ConfirmBid(row)
            else
                self:SetMessage("Select an item auction to bid; Enter opens a search row.", true)
            end
            return
        end
        self:SetMessage("Action not available in the Buy tab.", true)
        return
    end

    if tab == "sell" then
        if action ~= nil and action ~= "post" then
            self:SetMessage("Sell: p or right click opens the posting form.", true)
            return
        end
        local selection
        if self.state.visualAnchor then
            selection = self.state:GetSelection()
        elseif row then
            selection = { row }
        else
            selection = {}
        end
        if #selection == 0 then
            self:SetMessage("No bag item selected.", true)
            return
        end
        if self.state.visualAnchor then
            self.state:StopVisual()
            self:Refresh()
        end
        if #selection > 1 then
            ns.Sell:OpenBatchForm(selection)
        else
            ns.Sell:OpenForm(selection[1])
        end
        return
    end

    if tab == "owned" then
        if action == "cancel" or action == nil then
            if ns.Manage and ns.Manage.IsCancelJobActive and ns.Manage:IsCancelJobActive() then
                self:SetMessage("A bulk cancel is already in progress.", true)
                return
            end
            if self.state.visualAnchor then
                local selection = self.state:GetSelection()
                self.state:StopVisual()
                self:Refresh()
                self:ConfirmCancelOwnedSelection(selection)
                return
            end
            local explicitCount = tonumber(count)
            if explicitCount and explicitCount > 1 then
                local selection = {}
                local startIndex = self.state.cursor or 1
                local lastIndex = math.min(#self.state.rows, startIndex + explicitCount - 1)
                for index = startIndex, lastIndex do
                    if self.state.rows[index] then
                        selection[#selection + 1] = self.state.rows[index]
                    end
                end
                self:ConfirmCancelOwnedSelection(selection)
                return
            end
            self:ConfirmCancelOwned(row)
        else
            self:SetMessage("Owned: x/Enter/Space or right click cancels, r refreshes.", true)
        end
        return
    end

    if tab == "bids" then
        if action == nil or action == "bid" then
            self:ConfirmRaiseBid(row)
        elseif action == "buy" or action == "buyout" then
            if row and (row.buyout or 0) > 0 then
                self:ConfirmRaiseBid(row, row.buyout)
            else
                self:SetMessage("That bid has no buyout.", true)
            end
        else
            self:SetMessage("Bids: Enter/b raise, B buyout, r refresh.", true)
        end
        return
    end
end

function UI:HandleProtectedClick(kind)
    if not self.frame or not self.frame:IsShown() then
        return false
    end
    if kind == "confirm" then
        if self.confirm and self.confirm:IsShown() then
            self.confirm:Accept(true)
            return true
        end
    elseif kind == "post" then
        if
            self.sellForm
            and self.sellForm:IsShown()
            and self.sellForm.postButton
            and not self.sellForm.postButton.disabled
            and self.sellForm.Post
        then
            self.sellForm:Post()
            return true
        end
    end
    return false
end

function UI:MouseContextAction()
    if self:BlockScanAction() then
        return
    end
    local tab = self.state.tab
    if self:GetPluginTab(tab) then
        if self.state.visualAnchor then
            local selection = self.state:GetSelection()
            self.state:StopVisual()
            self:Refresh()
            if ns.Actions and type(ns.Actions.RequestPluginBuy) == "function" then
                ns.Actions:RequestPluginBuy(selection)
            end
            return
        end
        local row = self.state:GetSelected()
        if row and row.name then
            self:PluginSearchBuy(row.name)
        else
            self:SetMessage("No item selected.", true)
        end
        return
    end
    if tab ~= "buy" and tab ~= "sell" and tab ~= "owned" then
        return
    end
    if tab == "buy" and not self.state.demo and not self:IsLive() then
        self:SetMessage("Live Buy is unavailable.", true)
        return
    end

    local visual = self.state.visualAnchor ~= nil
    if self.state.demo then
        if visual then
            if tab == "buy" then
                self:DemoVisualAction("buy")
            elseif tab == "sell" then
                self:DemoVisualAction("post")
            elseif tab == "owned" then
                self:DemoVisualAction("cancel")
            end
            return
        end
        local row = self.state:GetSelected()
        if not row then
            self:SetMessage("No row selected.", true)
            return
        end
        if tab == "buy" then
            self:DemoAction(row.kind == "commodity" and "buy" or "buyout", 1)
        else
            self:DemoAction(tab == "sell" and "post" or "cancel", 1)
        end
        return
    end

    if tab == "buy" then
        self:PrimaryAction("buyout")
    elseif tab == "sell" then
        self:PrimaryAction("post")
    elseif tab == "owned" then
        self:PrimaryAction("cancel")
    end
end

function UI:SearchSelected()
    if self:BlockScanAction() then
        return
    end
    local row = self.state:GetSelected()
    if not row then
        self:SetMessage("No row selected.", true)
        return
    end
    self:RememberSearch(row.name or "")
    if self:IsLive() then
        ns.Auction:Search(row.name or "", true)
        return
    end
    self.state:SetSearch(row.name or "")
    self:SetMessage("Search: " .. (row.name or ""))
    self:Refresh()
end
