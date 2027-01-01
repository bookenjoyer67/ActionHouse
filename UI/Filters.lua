local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local Filters = ns.UI.Filters or {}
ns.UI.Filters = Filters

local internal = Filters.internal or {}
Filters.internal = internal

local copyFilterTable = internal.copyFilterTable
local isNumericItem = internal.isNumericItem

function Filters:ShowWithProvider(kind, provider, draft, title)
    if not self:IsShown() then
        self.previousMode = ns.UI and ns.UI.state and ns.UI.state.mode or nil
        if self.previousMode == "FILTERS" then
            self.previousMode = nil
        end
    end
    self.providerKind = kind
    self.provider = provider
    self.title:SetText(title or "Buy Filters")
    self.draft = draft
    self.editing = nil
    self.editPreview = nil
    self.itemsDirty = true
    self.cursor = 1
    self.top = 1
    self.pendingG = false
    self.hoveredIndex = nil
    self.hoveredLevelIndex = nil
    if ns.UI and ns.UI.listHeader then
        ns.UI.listHeader:Hide()
    end
    if ns.UI and ns.UI.listArea then
        ns.UI.listArea:Hide()
    end
    self.frame:Show()
    if ns.UI then
        ns.UI.state.mode = "FILTERS"
        ns.UI:Refresh()
        ns.UI:FocusKeys()
    end
    return true
end

function Filters:Show()
    if not self.frame then
        return false
    end
    if not ns.Filters or not ns.Auction or not ns.Auction.GetFilters then
        return false
    end
    local applied = ns.Auction:GetFilters()
    if not applied then
        return false
    end
    return self:ShowWithProvider("buy", nil, ns.Filters.Copy(applied), "Buy Filters")
end

function Filters:ShowDeal(pluginTab)
    if not self.frame or not pluginTab or type(pluginTab.filters) ~= "table" then
        return false
    end
    local provider = pluginTab.filters
    if type(provider.get) ~= "function" or type(provider.set) ~= "function" then
        return false
    end
    local ok, draft = pcall(provider.get)
    if not ok or type(draft) ~= "table" then
        return false
    end
    return self:ShowWithProvider(
        "plugin",
        provider,
        copyFilterTable(draft),
        provider.title or ((pluginTab.name or "Deal Finder") .. " Filters")
    )
end

function Filters:Hide(skipRefresh)
    if not self.frame or not self:IsShown() then
        return
    end
    if self.editing then
        self:CloseLevelEditor(false)
    end
    self.frame:Hide()
    if ns.UI then
        if ns.UI.listHeader then
            ns.UI.listHeader:Show()
        end
        if ns.UI.listArea then
            ns.UI.listArea:Show()
        end
        if ns.UI.state and ns.UI.state.mode == "FILTERS" then
            local returnMode = self.previousMode
            if not returnMode or returnMode == "FILTERS" then
                returnMode = "NORMAL"
            end
            ns.UI.state.mode = returnMode
        end
        self.previousMode = nil
        if not skipRefresh then
            ns.UI:Refresh()
            ns.UI:FocusKeys()
        end
        ns.UI:UpdateStatus()
    end
end

function Filters:Key(token, isRepeat)
    if self.pendingG then
        self.pendingG = false
        if token == "g" then
            self.cursor = 1
            self.top = 1
            self:Render()
        end
        return true
    end
    if not self:IsEditingText() then
        local targetIndex = self.hoveredLevelIndex
        local target = targetIndex and self.items[targetIndex]
        if not isNumericItem(target) then
            targetIndex = self.cursor
            target = self.items[targetIndex]
        end
        if isNumericItem(target) then
            if token == "i" or token == "e" then
                self.cursor = targetIndex
                self:BeginLevelEdit(target.which)
                return true
            elseif type(token) == "string" and token:match("^%d$") then
                self.cursor = targetIndex
                self:BeginLevelEdit(target.which, token)
                return true
            end
        end
    end
    if token == "-" or token == "=" or token == "+" then
        local item = self:Selected()
        if item and isNumericItem(item) then
            self:AdjustLevel(item.which, (token == "-" and -1 or 1) * self:AdjustStep())
        end
        return true
    end
    if token == "Left" or token == "Right" then
        local item = self:Selected()
        if item and item.kind == "choice" then
            self:CycleChoice(item, token == "Right" and 1 or -1)
        end
        return true
    end
    local navigation = ns.Keys.Navigation(token)
    if token == "Esc" or token == "q" or token == "Q" then
        self:Hide()
    elseif navigation == "Down" then
        self:Move(1)
    elseif navigation == "Up" then
        self:Move(-1)
    elseif token == "g" then
        self.pendingG = true
    elseif token == "G" or token == "End" then
        self.cursor = #self.items
        self:Render()
    elseif token == "Home" then
        self.cursor = 1
        self:Render()
    elseif token == "C-d" or token == "PageDown" then
        self:Move(self.visibleRows or 5)
    elseif token == "C-u" or token == "PageUp" then
        self:Move(-(self.visibleRows or 5))
    elseif token == "Enter" or token == "o" or token == "Space" then
        if not isRepeat then
            self:ToggleSelected()
        end
    elseif token == "A" then
        if not isRepeat then
            self:Apply()
        end
    elseif token == "C" then
        if not isRepeat then
            self:Clear()
        end
    elseif navigation == "Tab" then
        self:Hide(true)
        ns.UI:NextTab(1)
        ns.UI:FocusKeys()
    elseif navigation == "S-Tab" then
        self:Hide(true)
        ns.UI:NextTab(-1)
        ns.UI:FocusKeys()
    end
    return true
end
