local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

function UI:OpenCommand()
    if self:BlockScanAction() then
        return
    end
    self:Init()
    if not self:IsShown() then
        self:ShowDefaultView()
    end
    self.prompt:Open(":", "", "cmd", function(text)
        ns.Commands:Run(text)
    end, function(text)
        return self:CommandPromptMatches(text)
    end, nil, true)
end

local SEARCH_HISTORY_LIMIT = 20

function UI:CommandHistoryMatches(text)
    local prompt = ns.UI.Prompt
    local history = prompt and prompt.GetHistory and prompt.GetHistory("cmd") or {}
    local current = ns.Compat.Trim(text):gsub("^:", "")
    local needle = current:lower()
    local results = {}
    local seen = {}
    for index = #history, 1, -1 do
        local entry = ns.Compat.Trim(history[index]):gsub("^:", "")
        local key = entry:lower()
        if entry ~= "" and entry ~= current and not seen[key] then
            if needle == "" or key:sub(1, #needle) == needle then
                seen[key] = true
                results[#results + 1] = entry
                if #results >= SEARCH_HISTORY_LIMIT then
                    break
                end
            end
        end
    end
    return results
end

function UI:CommandPromptMatches(text)
    local results = {}
    local seen = {}
    local function add(candidate)
        candidate = tostring(candidate or "")
        local key = candidate:lower()
        if candidate ~= "" and not seen[key] and key ~= tostring(text or ""):lower() then
            seen[key] = true
            results[#results + 1] = candidate
        end
    end
    for _, entry in ipairs(self:CommandHistoryMatches(text)) do
        add(entry)
    end
    if ns.Commands and ns.Commands.Complete then
        for _, entry in ipairs(ns.Commands:Complete(text) or {}) do
            add(entry)
        end
    end
    return results
end

function UI:RememberSearch(text)
    local prompt = ns.UI.Prompt
    if prompt and prompt.AppendHistory then
        prompt.AppendHistory("search", text)
    end
end

function UI:SearchHistoryMatches(text)
    local prompt = ns.UI.Prompt
    local history = prompt and prompt.GetHistory and prompt.GetHistory("search") or {}
    local current = tostring(text or "")
    local needle = ns.Compat.Trim(current):lower()
    local results = {}
    local seen = {}
    local function add(candidate)
        if type(candidate) ~= "string" or candidate == "" then
            return false
        end
        local key = candidate:lower()
        if candidate == current or seen[key] or #results >= SEARCH_HISTORY_LIMIT then
            return false
        end
        seen[key] = true
        results[#results + 1] = candidate
        return true
    end
    if ns.Categories then
        for _, candidate in ipairs(ns.Categories.Complete(text) or {}) do
            add(candidate)
        end
    end
    if ns.ItemIndex and needle ~= "" and needle:sub(1, 1) ~= "@" then
        for _, candidate in ipairs(ns.ItemIndex:Complete(text, SEARCH_HISTORY_LIMIT) or {}) do
            add(candidate)
        end
    end
    for index = #history, 1, -1 do
        local entry = tostring(history[index] or "")
        local key = entry:lower()
        if entry ~= "" and entry ~= current and not seen[key] then
            if needle == "" or key:sub(1, #needle) == needle then
                if add(entry) and #results >= SEARCH_HISTORY_LIMIT then
                    break
                end
            end
        end
    end
    return results
end

function UI:OpenFilters()
    if self:BlockScanAction() then
        return false
    end
    self:Init()
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    local pluginTab = self:GetPluginTab(self.state.tab)
    if pluginTab and pluginTab.filters then
        if not self.filtersPanel then
            self:SetMessage("Deal Finder filters are unavailable.", true)
            return false
        end
        if self.prompt and self.prompt:IsShown() then
            self.prompt:Close(false)
        end
        local shown = self.filtersPanel:ShowDeal(pluginTab)
        if shown then
            self:SetMessage(
                (pluginTab.name or "Deal Finder")
                    .. " filters: mouse/wheel adjust values, right-click/Enter toggles, j/k move, A apply, C clear, Esc close."
            )
        end
        return shown
    end
    if not self:IsLive() then
        self:SetMessage("Buy filters are available on the live Buy tab.", true)
        return false
    end
    if not ns.Auction or not ns.Auction:IsActive() then
        self:SetMessage("Open the auction house first.", true)
        return false
    end
    if not self.filtersPanel then
        self:SetMessage("Buy filters are unavailable.", true)
        return false
    end
    if self.prompt and self.prompt:IsShown() then
        self.prompt:Close(false)
    end
    local shown = self.filtersPanel:Show()
    if shown then
        self:SetMessage("Buy filters: mouse/wheel adjust levels, right-click toggles, j/k move, Enter edit/toggle, a apply, c clear, Esc close.")
    end
    return shown
end

function UI:CloseFilters()
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide()
        return true
    end
    return false
end

function UI:OpenSearch()
    if self:BlockScanAction() then
        return
    end
    self:Init()
    if not self:IsShown() then
        self:ShowDefaultView()
    end
    if self:IsLive() then
        local initialText = ns.Auction:GetQueryText()
        local categorySheet = self.categorySheet
        if categorySheet then
            categorySheet:ShowSearchHint(initialText)
        end
        self.prompt:Open("/", initialText, "search", function(text)
            self:SubmitSearch(text)
        end, function(text)
            return self:SearchHistoryMatches(text)
        end, true, true, function(text)
            if categorySheet then
                categorySheet:UpdateSearchHint(text)
            end
        end, function()
            if categorySheet then
                categorySheet:HideSearchHint()
            end
        end)
        return
    end
    if self.categorySheet then
        self.categorySheet:HideSearchHint()
    end
    self.prompt:Open("/", self.state.search, "search", function(text)
        self:SubmitSearch(text)
    end, function(text)
        return self:SearchHistoryMatches(text)
    end, true, true)
end

function UI:SubmitSearch(text)
    if self:BlockScanAction() then
        return
    end
    if not self:IsLive() and ns.Categories and ns.Categories.IsQualifier(text) then
        self:SetMessage("Category search (@...) is only available on the live Buy tab.", true)
        return
    end
    self:RememberSearch(text)
    if ns.Tutorial then
        ns.Tutorial:Notify("search_submitted", { text = text, tab = self.state.tab })
    end
    if self:IsLive() then
        ns.Auction:Search(text)
        return
    end
    local sourceTab = self.state.tab
    self.state:SetSearch(text)
    self.state.cursor = 1
    local hasText = tostring(text or ""):match("%S") ~= nil
    if sourceTab ~= "buy" and hasText and self.state:GetRowCount() == 0 then
        self:SetTab("buy")
        if self.state.demo then
            self.state:SetSearch(text)
            self.state.cursor = 1
            self:Refresh()
        else
            ns.Auction:Search(text)
            self:Refresh()
        end
        local sourceLabel = ns.State.TAB_LABELS[sourceTab] or sourceTab
        self:SetMessage("No matches on " .. sourceLabel .. ". Searching Buy for " .. tostring(text))
        return
    end
    self:SetMessage(text == "" and "Search cleared." or ("Search: " .. text))
    self:Refresh()
end

function UI:SetSearch(text)
    self:SubmitSearch(text)
end

function UI:SetFilter(text)
    if self:BlockScanAction() then
        return
    end
    if self:IsLive() then
        self:SetMessage("Local row filters are unavailable on live Buy; press F or use :filters for server filters.", true)
        return
    end
    local pluginTab = self:GetPluginTab(self.state.tab)
    if pluginTab and type(pluginTab.setFilter) == "function" then
        local ok, err = pcall(pluginTab.setFilter, tostring(text or ""), ns.Plugins:MakeMainTabContext(pluginTab))
        if not ok then
            self:SetMessage("Plugin filter failed: " .. tostring(err), true)
            return
        end
        self:LoadRows(false)
        self:Refresh()
        self:SetMessage(text ~= "" and ("Filter: " .. tostring(text)) or "Filter cleared.")
        return
    end
    self.state:SetFilter(text)
    self:Refresh()
end

function UI:SetSort(field, asc)
    if self:BlockScanAction() then
        return
    end
    self.state.sort.field = field
    self.state.sort.asc = asc ~= false
    if self:IsLive() then
        if field == "value" then
            self:LoadRows(false)
            self:Refresh()
            return
        end
        ns.Auction:SetSort(field, asc)
        self:Refresh()
        return
    end
    self.state:SetSort(field, asc)
    self:Refresh()
end

function UI:ShowHelp()
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:Init()
    if not self:IsShown() then
        if not self:CanUse() then
            return
        end
        self:ShowDefaultView()
    end
    self.help:Show()
end

function UI:OpenBoard(kind, opts)
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:Init()
    if not self.board then
        self:SetMessage("Board is unavailable.", true)
        return false
    end
    if not self:IsShown() then
        if not self:CanUse() then
            return false
        end
        if ns.Compat:IsAuctionHouseOpen() then
            self:ShowDefaultView()
        else
            self:ShowDemo("buy")
        end
    end
    self.board:Show(kind, opts)
    return true
end

function UI:OpenHistory(entry)
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:Init()
    if not self.historyPanel then
        self:SetMessage("Price history is unavailable.", true)
        return
    end
    if type(entry) == "table" then
        if entry.view then
            self.historyPanel:ShowForRow(entry)
        elseif entry.key then
            self.historyPanel:ShowForKey(entry.key)
        elseif entry.itemID then
            self.historyPanel:ShowForItemID(entry.itemID, entry.name)
        end
    elseif entry ~= nil then
        self.historyPanel:ShowForItemID(entry)
    else
        self.historyPanel:ShowForRow(self.state:GetSelected())
    end
end

function UI:OpenThemePicker()
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:Init()
    if not self:IsShown() then
        if not self:CanUse() then
            return
        end
        self:ShowDefaultView()
    end
    if self.themePicker then
        self.themePicker:Show()
    end
end

function UI:ShownPanel()
    if self.settingsPanel and self.settingsPanel:IsShown() then
        return self.settingsPanel
    end
    if self.pluginsPanel and self.pluginsPanel:IsShown() then
        return self.pluginsPanel
    end
    return nil
end

function UI:HidePanels()
    if self.settingsPanel and self.settingsPanel:IsShown() then
        self.settingsPanel:Hide()
    end
    if self.pluginsPanel and self.pluginsPanel:IsShown() then
        self.pluginsPanel:Hide()
    end
end

function UI:OpenPanel(panel, id)
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:Init()
    if self:BlockScanAction() then
        return
    end
    if not self:CanUse() then
        return
    end
    if not self:IsShown() then
        self:ShowDefaultView()
    end
    if not panel then
        return
    end
    if self.state.mode == "CONFIRM" or self.state.mode == "SELLFORM" then
        self:SetMessage("Close the open form before opening this panel.", true)
        return
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    local other = panel == self.settingsPanel and self.pluginsPanel or self.settingsPanel
    if other and other:IsShown() then
        other:Hide()
    end
    panel:Show(id)
    self:RefreshTabs()
end

function UI:OpenSettings(id)
    self:OpenPanel(self.settingsPanel, id or "actionhouse")
end

function UI:OpenPlugins(id)
    self:OpenPanel(self.pluginsPanel, id)
end

function UI:RefreshPluginPanels()
    self:RefreshPluginMainTabs()
    for _, panel in ipairs({ self.settingsPanel, self.pluginsPanel }) do
        if panel then
            panel:RefreshTabs()
            if panel:IsShown() then
                panel:ShowActive()
            end
        end
    end
end

function UI:RemovePluginPanels(id)
    self:RefreshPluginMainTabs()
    for _, panel in ipairs({ self.settingsPanel, self.pluginsPanel }) do
        if panel then
            panel:RemovePlugin(id)
        end
    end
end

function UI:PluginMessage(text, isError)
    local panel = self:ShownPanel()
    if panel then
        panel:SetPageMessage(text, isError)
    else
        self:SetMessage(text, isError)
    end
end

function UI:PluginSearchBuy(query)
    query = tostring(query or "")
    if query == "" then
        self:PluginMessage("No item selected.", true)
        return false
    end
    if self.state.demo then
        self:PluginMessage("Search Buy is unavailable in demo mode.", true)
        return false
    end
    if self:BlockScanAction() then
        return false
    end
    if not ns.Compat:IsAuctionHouseOpen() then
        self:PluginMessage("Open the auction house first.", true)
        return false
    end
    self:HidePanels()
    self:RememberSearch(query)
    self:SetTab("buy")
    ns.Auction:Search(query, true)
    self:SetMessage("Searching Buy for " .. query)
    return true
end

function UI:PluginToggleFavorite(item)
    if self.state.demo then
        self:PluginMessage("Favorites are unavailable in demo mode.", true)
        return false
    end
    if type(item) ~= "table" then
        self:PluginMessage("No item selected.", true)
        return false
    end
    local row = {
        name = tostring(item.name or ""),
        itemID = tonumber(item.itemID),
        itemLink = type(item.itemLink) == "string" and item.itemLink or nil,
        level = tonumber(item.level) or 0,
        kind = type(item.kind) == "string" and item.kind or "item",
        itemKey = type(item.itemKey) == "table" and item.itemKey or nil,
    }
    local ok = ns.Auction and ns.Auction:ToggleFavorite(row) or false
    if ok then
        local panel = self:ShownPanel()
        if panel then
            panel:SetPageMessage(row.name ~= "" and ("Toggled favorite: " .. row.name) or "Toggled favorite.")
        end
    else
        self:PluginMessage("Could not toggle favorite.", true)
    end
    return ok ~= false
end
