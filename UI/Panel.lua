local ADDON_NAME, ns = ...

local Panel = {}
Panel.__index = Panel

ns.UI = ns.UI or {}
ns.UI.Panel = Panel

local function S(value)
    return ns.Fonts:Scale(value)
end

local function theme()
    return ns.Theme:Current()
end

local setColor = ns.SetTextColor

local function callPage(page, method, ...)
    if not page or type(page[method]) ~= "function" then
        return true
    end
    local args = { ... }
    return pcall(page[method], page, unpack(args))
end

function Panel:New(parent, options)
    options = options or {}
    local self = setmetatable({}, Panel)
    self.kind = options.kind or "settings"
    self.mode = options.mode or "SETTINGS"
    self.emptyText = options.emptyText or ""
    self.defaultHint = options.defaultHint or ""
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 1, -29)
    self.frame:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -1, -29)
    self.frame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -1, 24)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 40)
    self.frame:EnableMouse(true)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()
    self.borderTop = self.frame:CreateTexture(nil, "BORDER")
    self.borderTop:SetPoint("TOPLEFT")
    self.borderTop:SetPoint("TOPRIGHT")
    self.borderTop:SetHeight(1)

    self.tabBar = CreateFrame("Frame", nil, self.frame)
    self.tabBar:SetPoint("TOPLEFT", 1, -1)
    self.tabBar:SetPoint("TOPRIGHT", -1, -1)
    self.tabBar:SetHeight(S(28))

    self.title = ns.Fonts:Create(self.tabBar, "ARTWORK", "GameFontNormalLarge")
    self.title:SetPoint("LEFT", S(12), 0)
    self.title:SetText(self.kind == "settings" and "Settings" or "Plugins")

    self.close = CreateFrame("Button", nil, self.tabBar)
    self.close:SetSize(S(74), S(22))
    self.close:SetPoint("RIGHT", -S(8), 0)
    self.close.text = ns.Fonts:Create(self.close, "ARTWORK", "GameFontNormalSmall")
    self.close.text:SetAllPoints()
    self.close.text:SetText("Esc close")
    self.close.text:SetJustifyH("CENTER")
    self.close:SetScript("OnClick", function()
        self:Hide()
    end)

    self.sidebarTop = 1
    self.sidebarVisible = 8
    if self.kind == "settings" then
        self.sidebar = CreateFrame("Frame", nil, self.frame)
        self.sidebar:SetPoint("TOPLEFT", 1, -S(31))
        self.sidebar:SetPoint("BOTTOMLEFT", 1, S(23))
        self.sidebar:SetWidth(S(168))
        self.sidebar:EnableMouse(true)
        self.sidebar:EnableMouseWheel(true)
        self.sidebar.bg = self.sidebar:CreateTexture(nil, "BACKGROUND")
        self.sidebar.bg:SetAllPoints()
        self.sidebar.border = self.sidebar:CreateTexture(nil, "BORDER")
        self.sidebar.border:SetPoint("TOPRIGHT")
        self.sidebar.border:SetPoint("BOTTOMRIGHT")
        self.sidebar.border:SetWidth(1)
        self.sidebar:SetScript("OnMouseWheel", function(_, delta)
            self:ScrollSidebar(delta > 0 and -3 or 3)
        end)
    end

    self.content = CreateFrame("Frame", nil, self.frame)
    self.content:SetPoint("TOPLEFT", 1, -S(31))
    self.content:SetPoint("TOPRIGHT", -1, -S(31))
    self.content:SetPoint("BOTTOMLEFT", 1, S(23))
    self.content:SetPoint("BOTTOMRIGHT", -1, S(23))

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", S(12), S(4))
    self.footer:SetPoint("BOTTOMRIGHT", -S(12), S(4))
    self.footer:SetHeight(S(18))
    self.footer:SetJustifyH("LEFT")
    self.footer:SetWordWrap(false)

    self.tabButtons = {}
    self.tabIds = {}
    self.settingsPages = {}
    self.managerPage = nil
    self.pluginPages = {}
    self.pluginErrors = {}
    self.tabSignature = nil
    self.activeId = nil
    self.previousMode = nil
    self.messageText = ""
    self.messageIsError = false

    self:ApplyTheme()
    return self
end

function Panel:IsShown()
    return self.frame and self.frame:IsShown()
end

function Panel:ApplyTheme()
    local c = theme()
    if not c.panelBg then
        return
    end
    self.bg:SetColorTexture(c.panelBg[1], c.panelBg[2], c.panelBg[3], 0.99)
    self.borderTop:SetColorTexture(c.border[1], c.border[2], c.border[3], c.border[4])
    setColor(self.close.text, c.dim)
    setColor(self.title, c.gold)
    if self.sidebar then
        self.sidebar.bg:SetColorTexture(c.titleBg[1], c.titleBg[2], c.titleBg[3], 0.65)
        self.sidebar.border:SetColorTexture(c.border[1], c.border[2], c.border[3], c.border[4])
    end
    setColor(self.footer, self.messageIsError and c.red or c.dim)
    for _, page in pairs(self.settingsPages) do
        if page and page.ApplyTheme then
            page:ApplyTheme()
        end
    end
    if self.managerPage then
        self.managerPage:ApplyTheme()
    end
    for _, data in pairs(self.pluginPages) do
        if data.page and data.shown and ns.Plugins:IsEnabled(data.entry) then
            callPage(data.page, "ApplyTheme")
        end
    end
    self:StyleTabs()
end

function Panel:StyleTabs()
    local c = theme()
    for id, button in pairs(self.tabButtons) do
        local active = id == self.activeId
        button.bg:SetColorTexture(
            active and c.tabActiveBg[1] or c.tabInactiveBg[1],
            active and c.tabActiveBg[2] or c.tabInactiveBg[2],
            active and c.tabActiveBg[3] or c.tabInactiveBg[3],
            active and c.tabActiveBg[4] or c.tabInactiveBg[4]
        )
        setColor(button.text, active and c.gold or c.dim)
    end
end

function Panel:AvailableTabs()
    local tabs = {}
    if self.kind == "settings" then
        tabs[#tabs + 1] = {
            id = "actionhouse",
            name = "ActionHouse",
            kind = "settings",
            provider = ns.Settings,
        }
        if #ns.Plugins:ManageableList() > 0 then
            tabs[#tabs + 1] = {
                id = "plugin-manager",
                name = "Plugins",
                kind = "manager",
            }
        end
        for _, entry in ipairs(ns.Plugins:List()) do
            if ns.Plugins:HasSettings(entry) and ns.Plugins:IsEnabled(entry) and ns.Plugins:IsAvailable(entry) then
                tabs[#tabs + 1] = {
                    id = "plugin-settings:" .. entry.id,
                    name = ns.Plugins:SettingsTitle(entry),
                    kind = "settings",
                    provider = ns.Plugins:SettingsFor(entry),
                    entry = entry,
                }
            end
        end
    else
        for _, entry in ipairs(ns.Plugins:List()) do
            if ns.Plugins:HasPage(entry) and ns.Plugins:IsEnabled(entry) and ns.Plugins:IsAvailable(entry) then
                tabs[#tabs + 1] = {
                    id = entry.id,
                    name = entry.name,
                    kind = "plugin",
                    entry = entry,
                }
            end
        end
    end
    return tabs
end

function Panel:RefreshTabs()
    if not self.frame then
        return
    end
    local tabs = self:AvailableTabs()
    local signatureParts = {}
    for _, tab in ipairs(tabs) do
        signatureParts[#signatureParts + 1] = tab.id .. ":" .. tab.name
    end
    local signature = table.concat(signatureParts, "|")
    if signature ~= self.tabSignature then
        self.tabSignature = signature
        self.tabIds = tabs
        for _, button in pairs(self.tabButtons) do
            button:Hide()
        end
        self.tabButtons = {}
        if self.kind == "settings" then
            for _, tab in ipairs(tabs) do
                local button = CreateFrame("Button", nil, self.sidebar)
                button:SetSize(S(158), S(25))
                button.bg = button:CreateTexture(nil, "BACKGROUND")
                button.bg:SetAllPoints()
                button.text = ns.Fonts:Create(button, "ARTWORK", "GameFontNormalSmall")
                button.text:SetPoint("LEFT", S(10), 0)
                button.text:SetPoint("RIGHT", -S(6), 0)
                button.text:SetJustifyH("LEFT")
                button.text:SetWordWrap(false)
                button.text:SetText(tab.name)
                button:SetScript("OnClick", function()
                    self:SwitchTab(tab.id)
                    if ns.UI then
                        ns.UI:FocusKeys()
                    end
                end)
                self.tabButtons[tab.id] = button
            end
        else
            local width = S(108)
            if #tabs > 3 then
                width = math.max(S(66), math.floor((self.tabBar:GetWidth() - S(90)) / #tabs))
            end
            local previous
            for _, tab in ipairs(tabs) do
                local button = CreateFrame("Button", nil, self.tabBar)
                button:SetSize(width, S(22))
                if previous then
                    button:SetPoint("LEFT", previous, "RIGHT", S(4), 0)
                else
                    button:SetPoint("LEFT", S(8), 0)
                end
                button.bg = button:CreateTexture(nil, "BACKGROUND")
                button.bg:SetAllPoints()
                button.text = ns.Fonts:Create(button, "ARTWORK", "GameFontNormalSmall")
                button.text:SetAllPoints()
                button.text:SetJustifyH("CENTER")
                button.text:SetText(tab.name)
                button:SetScript("OnClick", function()
                    self:SwitchTab(tab.id)
                    if ns.UI then
                        ns.UI:FocusKeys()
                    end
                end)
                self.tabButtons[tab.id] = button
                previous = button
            end
        end
    end
    if not self:FindTab(self.activeId) then
        self.activeId = tabs[1] and tabs[1].id or nil
    end
    self:EnsureSidebarActive()
    self:StyleTabs()
end

function Panel:EnsureSidebarActive()
    if self.kind ~= "settings" or not self.sidebar then
        return
    end
    local index = 1
    for position, tab in ipairs(self.tabIds or {}) do
        if tab.id == self.activeId then
            index = position
            break
        end
    end
    local visible = self.sidebarVisible or 8
    if index < self.sidebarTop then
        self.sidebarTop = index
    elseif index >= self.sidebarTop + visible then
        self.sidebarTop = index - visible + 1
    end
    self:LayoutSidebar()
end

function Panel:LayoutSidebar()
    if not self.sidebar then
        return
    end
    local height = self.sidebar:GetHeight() or 0
    local rowHeight = S(26)
    self.sidebarVisible = math.max(1, math.floor(height / rowHeight))
    local total = #(self.tabIds or {})
    local maxTop = math.max(1, total - self.sidebarVisible + 1)
    if self.sidebarTop > maxTop then
        self.sidebarTop = maxTop
    end
    if self.sidebarTop < 1 then
        self.sidebarTop = 1
    end
    for index, tab in ipairs(self.tabIds or {}) do
        local button = self.tabButtons[tab.id]
        if button then
            local visibleIndex = index - self.sidebarTop + 1
            if visibleIndex >= 1 and visibleIndex <= self.sidebarVisible then
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", 0, -((visibleIndex - 1) * rowHeight))
                button:SetSize(S(168), rowHeight - S(1))
                button:Show()
            else
                button:Hide()
            end
        end
    end
end

function Panel:ScrollSidebar(delta)
    local total = #(self.tabIds or {})
    local maxTop = math.max(1, total - (self.sidebarVisible or 8) + 1)
    self.sidebarTop = math.max(1, math.min(maxTop, (self.sidebarTop or 1) + delta))
    self:LayoutSidebar()
    if ns.UI then
        ns.UI:FocusKeys()
    end
end

function Panel:EditingPage()
    local tab = self:FindTab(self.activeId)
    if tab and tab.kind == "settings" then
        local page = self.settingsPages[tab.id]
        if page and page.IsEditingText and page:IsEditingText() then
            return page
        end
    end
    return nil
end

function Panel:FindTab(id)
    for _, tab in ipairs(self.tabIds or {}) do
        if tab.id == id then
            return tab
        end
    end
    return nil
end

function Panel:UpdateShiftComparison(shift)
    local tab = self:FindTab(self.activeId)
    if not tab or tab.kind ~= "plugin" then
        local tooltip = rawget(_G, "GameTooltip")
        if tooltip then
            tooltip:Hide()
        end
        return
    end
    local data = self.pluginPages[tab.entry.id]
    if data and data.page then
        callPage(data.page, "UpdateShiftComparison", shift == true)
    end
end

function Panel:FindSetting(query)
    query = tostring(query or ""):match("^%s*(.-)%s*$"):lower()
    if query == "" then
        return false
    end
    for _, tab in ipairs(self.tabIds or {}) do
        if tab.kind == "settings" and tab.provider then
            for _, definition in ipairs(tab.provider:Definitions()) do
                local haystack = table
                    .concat({
                        tostring(definition.label or ""),
                        tostring(definition.description or ""),
                        tostring(definition.group or ""),
                        tostring(definition.id or ""),
                        tostring(tab.name or ""),
                    }, " ")
                    :lower()
                if haystack:find(query, 1, true) then
                    self:SwitchTab(tab.id)
                    self:GetSettingsPage(tab):SelectId(definition.id)
                    return true
                end
            end
        elseif tab.kind == "manager" then
            for _, entry in ipairs(ns.Plugins:ManageableList()) do
                local haystack = table
                    .concat({
                        tostring(entry.name or ""),
                        tostring(entry.description or ""),
                        tostring(entry.id or ""),
                        "plugin management",
                    }, " ")
                    :lower()
                if haystack:find(query, 1, true) then
                    self:SwitchTab(tab.id)
                    self:GetManagerPage():SelectId(entry.id)
                    return true
                end
            end
        end
    end
    self:SetPageMessage("No setting matches: " .. query, true)
    return false
end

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

function Panel:Layout()
    self.tabBar:SetHeight(S(28))
    self.content:ClearAllPoints()
    if self.kind == "settings" then
        self.content:SetPoint("TOPLEFT", S(170), -S(31))
        self.content:SetPoint("TOPRIGHT", -1, -S(31))
        self.content:SetPoint("BOTTOMLEFT", S(170), S(23))
        self.content:SetPoint("BOTTOMRIGHT", -1, S(23))
        self.sidebar:ClearAllPoints()
        self.sidebar:SetPoint("TOPLEFT", 1, -S(31))
        self.sidebar:SetPoint("BOTTOMLEFT", 1, S(23))
        self.sidebar:SetWidth(S(168))
        self:LayoutSidebar()
    else
        self.content:SetPoint("TOPLEFT", 1, -S(31))
        self.content:SetPoint("TOPRIGHT", -1, -S(31))
        self.content:SetPoint("BOTTOMLEFT", 1, S(23))
        self.content:SetPoint("BOTTOMRIGHT", -1, S(23))
    end
    self.footer:ClearAllPoints()
    self.footer:SetPoint("BOTTOMLEFT", S(12), S(4))
    self.footer:SetPoint("BOTTOMRIGHT", -S(12), S(4))
    for _, page in pairs(self.settingsPages) do
        if page:IsShown() then
            page:Layout()
        end
    end
    if self.managerPage and self.managerPage:IsShown() then
        self.managerPage:Layout()
    end
    local tab = self:FindTab(self.activeId)
    if tab and tab.kind == "plugin" then
        local data = self.pluginPages[tab.entry.id]
        if data and data.page then
            callPage(data.page, "Layout")
        end
    end
    self:StyleTabs()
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

function Panel:Cycle(delta)
    local ids = {}
    for _, tab in ipairs(self.tabIds or {}) do
        ids[#ids + 1] = tab.id
    end
    if #ids == 0 then
        return
    end
    local index = 1
    for position, id in ipairs(ids) do
        if id == self.activeId then
            index = position
            break
        end
    end
    index = index + delta
    if index > #ids then
        index = 1
    elseif index < 1 then
        index = #ids
    end
    self:SwitchTab(ids[index])
end

function Panel:Key(token, isRepeat)
    local navigation = ns.Keys.Navigation(token)
    if token == "Esc" then
        self:Hide()
        return true
    elseif token == "]" or navigation == "Tab" then
        self:Cycle(1)
        return true
    elseif token == "[" or navigation == "S-Tab" then
        self:Cycle(-1)
        return true
    elseif token == ":" then
        ns.UI:OpenCommand()
        return true
    end

    local tab = self:FindTab(self.activeId)
    if tab and tab.kind == "settings" then
        return self:GetSettingsPage(tab):Key(token, isRepeat)
    elseif tab and tab.kind == "manager" then
        return self:GetManagerPage():Key(token, isRepeat)
    elseif tab and tab.kind == "plugin" then
        local data = self.pluginPages[tab.entry.id]
        if data and data.page then
            local pageToken = token
            if token == "w" then
                pageToken = "Up"
            elseif token == "s" then
                pageToken = "Down"
            end
            local ok, handled = callPage(data.page, "Key", pageToken, isRepeat)
            if not ok then
                self.pluginErrors[tab.entry.id] = tostring(handled)
                self:SetPageMessage("Plugin " .. tab.name .. " failed: " .. tostring(handled), true)
            end
        end
    end
    return true
end
