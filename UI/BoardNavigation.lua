local ADDON_NAME, ns = ...

local Board = ns.UI.Board
local internal = Board.internal

local shortMoney = internal.shortMoney

function Board:Selected()
    return self.items[self.cursor]
end

function Board:Move(delta)
    self.cursor = self.cursor + (delta or 1)
    self.pendingG = false
    self:Render(true)
end

function Board:SelectAllRefresh()
    local targets = ns.Targets:List()
    if #targets == 0 then
        return
    end
    self:RefreshTargets(targets)
end

function Board:RefreshTargets(targets)
    if self.busy or not targets or #targets == 0 then
        return
    end
    local requests = {}
    for _, target in ipairs(targets) do
        requests[#requests + 1] = {
            itemID = target.itemID,
            name = target.name,
            maxPrice = target.maxPrice,
            targetKey = target.key or ns.Targets:KeyFor(target.itemID),
        }
    end
    self.busy = true
    self:SetNote(string.format("Checking %d target%s...", #requests, #requests == 1 and "" or "s"))
    self:Render()
    ns.Actions:ObserveMany(requests, function(_, cancelled)
        self.busy = false
        if cancelled then
            self:SetNote("Check cancelled; completed rows were updated.")
        else
            self:SetNote("Checked " .. tostring(#requests) .. " target" .. (#requests == 1 and "" or "s") .. ".")
        end
        if self:IsShown() then
            self:Render()
        end
    end)
end

function Board:EditSelected()
    local item = self:Selected()
    if not item then
        return
    end
    local initial
    local onSubmit
    if item.type == "target" then
        local target = item.target
        initial = shortMoney(target.maxPrice)
        onSubmit = function(text)
            local maxPrice, err = ns.Actions:ParsePrice(text)
            if not maxPrice then
                ns.UI:SetMessage(err or "Enter a price.", true)
                return
            end
            local updated
            updated, err = ns.Targets:Add(target.itemID, target.name, maxPrice)
            if not updated then
                ns.UI:SetMessage(err or "Could not update target.", true)
                return
            end
            ns.UI:SetMessage(string.format("Want: %s at or below %s.", target.name, shortMoney(maxPrice)))
            self:Render()
        end
    elseif item.type == "component" then
        local entry = item.row
        initial = string.format("%d %s", entry.need, shortMoney(entry.maxPrice))
        onSubmit = function(text)
            local quantity, maxPrice = ns.Actions:ParseQuantityAndPrice(text)
            if not quantity then
                ns.UI:SetMessage(maxPrice or "Enter: <qty> <price>", true)
                return
            end
            if not ns.Kits:UpdateComponent(item.kit.name, entry.itemID, quantity, maxPrice) then
                ns.UI:SetMessage("Could not update component.", true)
                return
            end
            self:SetNote("")
            self:Render()
        end
    end
    if not onSubmit then
        return
    end
    ns.UI.prompt:Open("edit ", initial, "edit", function(text)
        onSubmit(text)
        ns.UI:FocusKeys()
    end, nil, true, false)
end

function Board:DeleteSelected()
    local item = self:Selected()
    if not item then
        return
    end
    if item.type == "target" then
        local target = item.target
        ns.UI:OpenConfirm("Remove target " .. tostring(target.name) .. "?", function()
            ns.Targets:Remove(target.key or ns.Targets:KeyFor(target.itemID))
            ns.UI:SetMessage("Target removed.")
            self:Render()
        end, nil, "BOARD")
    elseif item.type == "kit" then
        local kit = item.kit
        ns.UI:OpenConfirm("Delete kit " .. tostring(kit.name) .. "?", function()
            ns.Kits:Delete(kit.name)
            ns.UI:SetMessage("Kit deleted.")
            self.cursor = 1
            self:Render()
        end, nil, "BOARD")
    elseif item.type == "component" then
        local entry = item.row
        ns.UI:OpenConfirm("Remove " .. tostring(entry.name) .. " from " .. tostring(item.kit.name) .. "?", function()
            ns.Kits:RemoveComponent(item.kit.name, tostring(entry.itemID))
            self:SetNote("")
            self:Render()
        end, nil, "BOARD")
    end
end

function Board:OpenKit(name)
    self.kind = "kit"
    self.kitName = name
    self.cursor = 1
    self.top = 1
    self.noteText = ""
    self.noteError = false
    self:Render()
end

function Board:RunSelectedTarget()
    local item = self:Selected()
    if not item or item.type ~= "target" then
        return
    end
    local target = item.target
    local defaultQuantity = math.max(1, tonumber(target.obs and target.obs.available) or 1)
    ns.UI.prompt:Open("qty ", tostring(defaultQuantity), "edit", function(text)
        local quantity, err = ns.Money.ParseQuantity(text, 999999)
        if not quantity then
            ns.UI:SetMessage(err or "Invalid quantity.", true)
            return
        end
        self:Hide()
        ns.Actions:Start({
            kind = "buy",
            itemID = target.itemID,
            itemName = target.name,
            quantity = quantity,
            maxPrice = target.maxPrice,
        }, { allowBoard = true, source = "target" })
        ns.UI:FocusKeys()
    end, nil, true, false)
end

function Board:RunSelectedComponent()
    local item = self:Selected()
    if not item or item.type ~= "component" then
        return
    end
    local entry = item.row
    if entry.buyQty <= 0 then
        ns.UI:SetMessage(tostring(entry.name) .. " is already covered by your bags.")
        return
    end
    self:Hide()
    ns.Actions:Start({
        kind = "buy",
        itemID = entry.itemID,
        itemName = entry.name,
        quantity = entry.buyQty,
        maxPrice = entry.maxPrice,
    }, { allowBoard = true, source = "kit-row" })
end

function Board:SearchInAuctionator()
    local item = self:Selected()
    if not item then
        return
    end
    local terms = {}
    if item.type == "target" and item.target and item.target.name then
        terms[1] = item.target.name
    elseif item.type == "kit" and item.kit then
        for _, component in ipairs(item.kit.components or {}) do
            if component.name then
                terms[#terms + 1] = component.name
            end
        end
    elseif item.type == "component" and item.row and item.row.name then
        terms[1] = item.row.name
    end
    if #terms == 0 then
        self:SetNote("Nothing to search in Auctionator.", true)
        self:Render()
        return
    end
    if ns.UI and ns.UI.ShowAuctionatorSearch then
        ns.UI:ShowAuctionatorSearch(terms, true)
    end
end

function Board:Key(token)
    if not self:IsShown() then
        return true
    end
    if self.busy then
        if token == "Esc" or token == "q" then
            self:Hide()
        end
        return true
    end
    if self.pendingG then
        self.pendingG = false
        if token == "g" then
            self.cursor = 1
            self.top = 1
            self:Render(true)
        end
        return true
    end
    local navigation = ns.Keys.Navigation(token)
    if token == "Esc" or token == "q" or token == "Q" then
        self:Hide()
        return true
    elseif navigation == "Down" then
        self:Move(1)
    elseif navigation == "Up" then
        self:Move(-1)
    elseif token == "g" then
        self.pendingG = true
    elseif token == "G" then
        self.cursor = #self.items
        self:Render(true)
    elseif token == "C-d" or token == "PageDown" then
        self:Move(5)
    elseif token == "C-u" or token == "PageUp" then
        self:Move(-5)
    elseif token == "Backspace" and self.kind == "kit" then
        self.kind = "kits"
        self.kitName = nil
        self.cursor = 1
        self.top = 1
        self.noteText = ""
        self:Render()
    elseif token == "Enter" or token == "o" or token == "Space" then
        local item = self:Selected()
        if not item then
            return true
        end
        if self.kind == "targets" then
            self:RunSelectedTarget()
        elseif self.kind == "kits" then
            self:OpenKit(item.kit.name)
        elseif self.kind == "kit" then
            self:RunSelectedComponent()
        end
    elseif token == "r" then
        if self.kind == "targets" then
            local item = self:Selected()
            if item and item.target then
                self:RefreshTargets({ item.target })
            end
        elseif self.kind == "kit" then
            local kit = ns.Kits:Get(self.kitName)
            if kit then
                ns.Actions:RunKit(kit.name)
            end
        end
    elseif token == "R" then
        if self.kind == "targets" then
            self:SelectAllRefresh()
        elseif self.kind == "kit" then
            local kit = ns.Kits:Get(self.kitName)
            if kit then
                ns.Actions:RunKit(kit.name)
            end
        end
    elseif token == "e" then
        if self.kind == "targets" or self.kind == "kit" then
            self:EditSelected()
        end
    elseif token == "A" then
        self:SearchInAuctionator()
    elseif token == "d" or token == "Delete" then
        if self.kind ~= "kit" then
            self:DeleteSelected()
        end
    elseif token == "b" and self.kind == "kit" then
        local kit = ns.Kits:Get(self.kitName)
        if kit then
            ns.Kits:SetUseBags(kit.name, not kit.useBags)
            self:SetNote("Bag subtraction " .. (kit.useBags and "on" or "off") .. ".")
            self:Render()
        end
    end
    return true
end
