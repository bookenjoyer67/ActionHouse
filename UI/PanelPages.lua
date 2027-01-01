local ADDON_NAME, ns = ...

local Panel = ns.UI.Panel
local internal = Panel.internal

local S = internal.S
local theme = internal.theme
local setColor = internal.setColor
local callPage = internal.callPage

local function copySelectedRow()
    local ui = ns.UI
    local state = ui and ui.state
    if not state or type(state.GetSelected) ~= "function" then
        return nil
    end
    local ok, row = pcall(state.GetSelected, state)
    if not ok or type(row) ~= "table" then
        return nil
    end
    local copy = {}
    for _, key in ipairs({
        "name",
        "itemID",
        "itemLink",
        "quality",
        "icon",
        "level",
        "reqLevel",
        "qty",
        "price",
        "buyout",
        "minBid",
        "bid",
        "view",
        "status",
        "marketDetail",
        "valueDetail",
        "seller",
        "timeLeft",
        "slot",
        "specText",
        "upgradeText",
    }) do
        if row[key] ~= nil and type(row[key]) ~= "function" then
            copy[key] = row[key]
        end
    end
    if type(row.itemKey) == "table" then
        copy.itemKey = {}
        for key, value in pairs(row.itemKey) do
            if type(value) ~= "function" and type(value) ~= "table" then
                copy.itemKey[key] = value
            end
        end
    end
    return copy
end

local function readItemInfo(value)
    if value == nil then
        return nil
    end
    local cItem = rawget(_G, "C_Item")
    local getInfo = (cItem and cItem.GetItemInfo) or rawget(_G, "GetItemInfo")
    if type(getInfo) ~= "function" then
        return nil
    end
    local ok, name, link, quality, itemLevel, minLevel, class, subclass, stackCount, equipLoc, icon =
        pcall(getInfo, value)
    if not ok or type(name) ~= "string" or name == "" then
        return nil
    end
    if not icon and ns.ItemIcon then
        icon = ns.ItemIcon(tonumber(value), type(link) == "string" and link or nil)
    end
    return {
        name = name,
        link = link,
        quality = quality,
        itemLevel = itemLevel,
        minLevel = minLevel,
        class = class,
        subclass = subclass,
        stackCount = stackCount,
        equipLoc = equipLoc,
        icon = icon,
    }
end

function Panel:MakeContext(frame, id)
    return {
        apiVersion = ns.Plugins.API_VERSION,
        pluginId = id,
        frame = frame,
        scale = function(value)
            return S(value)
        end,
        createFont = function(parent, layer, template)
            return ns.Fonts:Create(parent, layer or "ARTWORK", template or "GameFontHighlight")
        end,
        colors = function()
            local current = theme()
            local copy = {}
            for key, value in pairs(current) do
                if type(value) == "table" then
                    local color = {}
                    for index, component in ipairs(value) do
                        color[index] = component
                    end
                    copy[key] = color
                else
                    copy[key] = value
                end
            end
            return copy
        end,
        setMessage = function(text, isError)
            self:SetPageMessage(text, isError)
        end,
        searchBuy = function(query)
            if ns.UI and ns.UI.PluginSearchBuy then
                ns.UI:PluginSearchBuy(query)
            end
        end,
        openPrompt = function(options, onSubmit)
            if not ns.UI or not ns.UI.prompt or type(options) ~= "table" then
                return false
            end
            local text = options.text
            if text == nil then
                text = options.initialText
            end
            ns.UI.prompt:Open(
                options.prefix or ":",
                tostring(text or ""),
                options.historyKey,
                onSubmit,
                options.completion,
                options.selectAll,
                options.suggest,
                options.onChange,
                options.onClosed
            )
            return true
        end,
        toggleFavorite = function(item)
            if ns.UI and ns.UI.PluginToggleFavorite then
                return ns.UI:PluginToggleFavorite(item)
            end
            return false
        end,
        getAuctionHouseState = function()
            local ui = ns.UI
            local state = ui and ui.state
            return {
                open = ns.Compat and type(ns.Compat.IsAuctionHouseOpen) == "function"
                        and ns.Compat:IsAuctionHouseOpen()
                    or false,
                shown = ui and type(ui.IsShown) == "function" and ui:IsShown() or false,
                demo = state and state.demo == true or false,
                live = state and state.live == true or false,
                scanLocked = ui and type(ui.IsScanLocked) == "function" and ui:IsScanLocked() or false,
            }
        end,
        getSelection = copySelectedRow,
        getTab = function()
            local state = ns.UI and ns.UI.state
            return state and state.tab or nil
        end,
        getMode = function()
            local state = ns.UI and ns.UI.state
            return state and state.mode or nil
        end,
        getItemInfo = readItemInfo,
        formatMoney = function(copper)
            if ns.Money and type(ns.Money.FormatShort) == "function" then
                return ns.Money.FormatShort(tonumber(copper) or 0)
            end
            return tostring(copper or 0)
        end,
        itemIcon = function(itemID, itemLink)
            if ns.ItemIcon then
                return ns.ItemIcon(tonumber(itemID), itemLink)
            end
            return nil
        end,
        isPluginEnabled = function(pluginId)
            return ns.Plugins and type(ns.Plugins.IsEnabled) == "function" and ns.Plugins:IsEnabled(pluginId) or false
        end,
        close = function()
            self:Hide()
        end,
    }
end

function Panel:GetSettingsPage(tab)
    local page = self.settingsPages[tab.id]
    if not page then
        page = ns.UI.SettingsPage:New(self, self.content, tab.provider)
        page.frame:SetAllPoints(self.content)
        self.settingsPages[tab.id] = page
    end
    return page
end

function Panel:GetManagerPage()
    if not self.managerPage then
        self.managerPage = ns.UI.PluginManager:New(self, self.content)
        self.managerPage.frame:SetAllPoints(self.content)
    end
    return self.managerPage
end

function Panel:GetPluginPage(entry)
    local data = self.pluginPages[entry.id]
    if data then
        return data.page
    end
    if self.pluginErrors[entry.id] then
        return nil
    end
    local frame = CreateFrame("Frame", nil, self.content)
    frame:SetAllPoints(self.content)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:Hide()
    data = { frame = frame, page = nil, entry = entry, shown = false }
    self.pluginPages[entry.id] = data
    local ok, page = pcall(entry.create, self:MakeContext(frame, entry.id))
    if not ok or (type(page) ~= "table" and type(page) ~= "userdata") then
        self.pluginErrors[entry.id] = ok and "did not return a page" or tostring(page)
        frame:Hide()
        return nil
    end
    data.page = page
    return page
end

function Panel:RemovePlugin(id)
    local data = self.pluginPages[id]
    if data then
        if data.page then
            callPage(data.page, "Hide")
        end
        if data.frame then
            data.frame:Hide()
        end
    end
    self.pluginPages[id] = nil
    self.pluginErrors[id] = nil
    local settingsKey = "plugin-settings:" .. id
    local settingsPage = self.settingsPages[settingsKey]
    if settingsPage then
        settingsPage:Hide()
    end
    self.settingsPages[settingsKey] = nil
    self.tabSignature = nil
    self:RefreshTabs()
    if self:IsShown() then
        self:ShowActive()
    end
end

function Panel:SetPageMessage(text, isError)
    text = tostring(text or "")
    self.messageText = text
    self.messageIsError = not not isError
    if text ~= "" and ns.UI and ns.UI.SetMessage then
        ns.UI._inPanelMessage = true
        ns.UI:SetMessage(text, isError)
        ns.UI._inPanelMessage = nil
    end
    local c = theme()
    setColor(self.footer, self.messageIsError and c.red or c.dim)
    self.footer:SetText(text)
end

function Panel:HidePages()
    for _, page in pairs(self.settingsPages) do
        if page:IsShown() then
            page:Hide()
        end
    end
    if self.managerPage and self.managerPage:IsShown() then
        self.managerPage:Hide()
    end
    for _, data in pairs(self.pluginPages) do
        if data.page and data.shown then
            local ok, err = callPage(data.page, "Hide")
            if not ok then
                self.pluginErrors[data.entry.id] = tostring(err)
            end
        end
        if data.frame then
            data.frame:Hide()
        end
        data.shown = false
    end
end

function Panel:ShowActive()
    local tab = self:FindTab(self.activeId)
    if not tab then
        self.activeId = self.tabIds[1] and self.tabIds[1].id or nil
        tab = self:FindTab(self.activeId)
    end
    self:HidePages()
    if not tab then
        local c = theme()
        self.messageText = ""
        self.messageIsError = false
        local empty = self.emptyText
        if self.kind == "plugins" then
            local hasPage = false
            for _, entry in ipairs(ns.Plugins:List()) do
                if ns.Plugins:HasPage(entry) then
                    hasPage = true
                    break
                end
            end
            if hasPage then
                empty = "No enabled plugin pages are currently available."
            end
        end
        setColor(self.footer, c.dim)
        self.footer:SetText(empty)
        self:StyleTabs()
        return
    end
    if tab.kind == "settings" then
        local page = self:GetSettingsPage(tab)
        page:Show()
    elseif tab.kind == "manager" then
        self:GetManagerPage():Show()
    elseif tab.entry then
        local page = self:GetPluginPage(tab.entry)
        if page then
            local data = self.pluginPages[tab.entry.id]
            data.frame:Show()
            data.shown = true
            callPage(page, "ApplyTheme")
            local ok, err = callPage(page, "Show")
            if not ok then
                self.pluginErrors[tab.entry.id] = tostring(err)
                self:SetPageMessage("Plugin " .. tab.name .. " failed: " .. tostring(err), true)
            else
                callPage(page, "Layout")
            end
        else
            local reason = self.pluginErrors[tab.entry.id] or "could not be opened"
            self:SetPageMessage("Plugin " .. tab.name .. " failed: " .. tostring(reason), true)
        end
    end
    self:StyleTabs()
    self:Render()
end

function Panel:SwitchTab(id)
    if not self:FindTab(id) then
        return false
    end
    self.activeId = id
    self.messageText = ""
    self.messageIsError = false
    self.footer:SetText(self.defaultHint)
    setColor(self.footer, theme().dim)
    self:EnsureSidebarActive()
    self:ShowActive()
    return true
end

function Panel:Show(id)
    if not ns.UI then
        return
    end
    self:RefreshTabs()
    if id and self:FindTab(id) then
        self.activeId = id
    end
    if not self:FindTab(self.activeId) then
        self.activeId = self.tabIds[1] and self.tabIds[1].id or nil
    end
    self.previousMode = ns.UI.state.mode
    ns.UI.state.mode = self.mode
    self.messageText = ""
    self.messageIsError = false
    self.footer:SetText(self.defaultHint)
    setColor(self.footer, theme().dim)
    self.frame:Show()
    self:ShowActive()
    self:Layout()
    self:Render()
    ns.UI:UpdateStatus()
    ns.UI:FocusKeys()
end

function Panel:Hide()
    if not self:IsShown() then
        return
    end
    self:HidePages()
    self.frame:Hide()
    if ns.UI and ns.UI.state then
        if ns.UI.state.mode == self.mode then
            local returnMode = self.previousMode
            if returnMode == nil or returnMode == self.mode then
                returnMode = "NORMAL"
            end
            ns.UI.state.mode = returnMode
        end
        self.previousMode = nil
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    else
        self.previousMode = nil
    end
end

function Panel:Render()
    local tab = self:FindTab(self.activeId)
    if not tab then
        return
    end
    if tab.kind == "settings" then
        local page = self:GetSettingsPage(tab)
        page:Render()
    elseif tab.kind == "manager" then
        self:GetManagerPage():Render()
    elseif tab.kind == "plugin" then
        local data = self.pluginPages[tab.entry.id]
        if data and data.page then
            local ok, err = callPage(data.page, "Render")
            if not ok then
                self.pluginErrors[tab.entry.id] = tostring(err)
                self:SetPageMessage("Plugin " .. tab.name .. " failed: " .. tostring(err), true)
            end
        end
    end
end
