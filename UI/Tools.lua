local ADDON_NAME, ns = ...

local Tools = {}
Tools.__index = Tools

ns.UI = ns.UI or {}
ns.UI.Tools = Tools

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

function Tools:New(parent)
    local self = setmetatable({}, Tools)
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
    self.pluginPages = {}
    self.pluginErrors = {}
    self.tabSignature = nil
    self.activeId = "settings"
    self.previousMode = nil
    self.messageText = ""
    self.messageIsError = false

    self.settingsPage = ns.UI.SettingsPage:New(self, self.content)

    self:ApplyTheme()
    return self
end

function Tools:IsShown()
    return self.frame and self.frame:IsShown()
end

function Tools:ApplyTheme()
    local c = theme()
    if not c.panelBg then
        return
    end
    self.bg:SetColorTexture(c.panelBg[1], c.panelBg[2], c.panelBg[3], 0.99)
    self.borderTop:SetColorTexture(c.border[1], c.border[2], c.border[3], c.border[4])
    setColor(self.close.text, c.dim)
    setColor(self.footer, self.messageIsError and c.red or c.dim)
    if self.settingsPage and self.settingsPage.ApplyTheme then
        self.settingsPage:ApplyTheme()
    end
    for _, data in pairs(self.pluginPages) do
        if data.page then
            callPage(data.page, "ApplyTheme")
        end
    end
    self:StyleTabs()
end

function Tools:StyleTabs()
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

function Tools:AvailableTabs()
    local tabs = { { id = "settings", name = "Settings", core = true } }
    for _, entry in ipairs(ns.Plugins:List()) do
        if ns.Plugins:IsAvailable(entry) then
            tabs[#tabs + 1] = { id = entry.id, name = entry.name, entry = entry }
        end
    end
    return tabs
end

function Tools:RefreshTabs()
    if not self.frame then
        return
    end
    local tabs = self:AvailableTabs()
    local signatureParts = {}
    for _, tab in ipairs(tabs) do
        signatureParts[#signatureParts + 1] = tab.id
    end
    local signature = table.concat(signatureParts, "|")
    if signature ~= self.tabSignature then
        self.tabSignature = signature
        self.tabIds = tabs
        for _, button in pairs(self.tabButtons) do
            button:Hide()
        end
        self.tabButtons = {}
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
    local found = false
    for _, tab in ipairs(tabs) do
        if tab.id == self.activeId then
            found = true
            break
        end
    end
    if not found then
        self.activeId = "settings"
    end
    self:StyleTabs()
end

function Tools:FindTab(id)
    for _, tab in ipairs(self.tabIds or {}) do
        if tab.id == id then
            return tab
        end
    end
    return nil
end

function Tools:MakeContext(frame, id)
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
        toggleFavorite = function(item)
            if ns.UI and ns.UI.PluginToggleFavorite then
                return ns.UI:PluginToggleFavorite(item)
            end
            return false
        end,
        close = function()
            self:Hide()
        end,
    }
end

function Tools:GetPluginPage(entry)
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
    data = { frame = frame, page = nil, entry = entry }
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

function Tools:RemovePlugin(id)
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
    self.tabSignature = nil
    if self:IsShown() then
        self:RefreshTabs()
        self:ShowActive()
    end
end

function Tools:RefreshToolsTabs()
    if not self.frame then
        return
    end
    self.tabSignature = nil
    self:RefreshTabs()
    if self:IsShown() then
        self:ShowActive()
    end
end

function Tools:SetPageMessage(text, isError)
    text = tostring(text or "")
    self.messageText = text
    self.messageIsError = not not isError
    if text ~= "" and ns.UI and ns.UI.SetMessage then
        ns.UI._inToolsMessage = true
        ns.UI:SetMessage(text, isError)
        ns.UI._inToolsMessage = nil
    end
    local c = theme()
    setColor(self.footer, self.messageIsError and c.red or c.dim)
    self.footer:SetText(text)
end

function Tools:HidePages()
    if self.settingsPage and self.settingsPage:IsShown() then
        self.settingsPage:Hide()
    end
    for _, data in pairs(self.pluginPages) do
        if data.page then
            local ok, err = callPage(data.page, "Hide")
            if not ok then
                self.pluginErrors[data.entry.id] = tostring(err)
            end
        end
        if data.frame then
            data.frame:Hide()
        end
    end
end

function Tools:ShowActive()
    local tab = self:FindTab(self.activeId)
    if not tab then
        self.activeId = "settings"
        tab = self:FindTab("settings")
    end
    self:HidePages()
    if tab and tab.core then
        self.settingsPage:Show()
    elseif tab and tab.entry then
        local page = self:GetPluginPage(tab.entry)
        if page then
            local frame = self.pluginPages[tab.entry.id].frame
            frame:Show()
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

function Tools:SwitchTab(id)
    if not self:FindTab(id) then
        return false
    end
    self.activeId = id
    self.messageText = ""
    self.messageIsError = false
    self.footer:SetText("")
    setColor(self.footer, theme().dim)
    self:ShowActive()
    return true
end

function Tools:Show(id)
    if not ns.UI then
        return
    end
    self:RefreshTabs()
    if id and self:FindTab(id) then
        self.activeId = id
    end
    if not self:FindTab(self.activeId) then
        self.activeId = "settings"
    end
    self.previousMode = ns.UI.state.mode
    ns.UI.state.mode = "TOOLS"
    self.messageText = ""
    self.messageIsError = false
    self.footer:SetText("")
    self.frame:Show()
    self:ShowActive()
    self:Layout()
    self:Render()
    ns.UI:UpdateStatus()
    ns.UI:FocusKeys()
end

function Tools:Hide()
    if not self:IsShown() then
        return
    end
    self:HidePages()
    self.frame:Hide()
    if ns.UI and ns.UI.state then
        if ns.UI.state.mode == "TOOLS" then
            local returnMode = self.previousMode
            if returnMode == nil or returnMode == "TOOLS" then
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

function Tools:Layout()
    self.tabBar:SetHeight(S(28))
    self.content:ClearAllPoints()
    self.content:SetPoint("TOPLEFT", 1, -S(31))
    self.content:SetPoint("TOPRIGHT", -1, -S(31))
    self.content:SetPoint("BOTTOMLEFT", 1, S(23))
    self.content:SetPoint("BOTTOMRIGHT", -1, S(23))
    self.footer:ClearAllPoints()
    self.footer:SetPoint("BOTTOMLEFT", S(12), S(4))
    self.footer:SetPoint("BOTTOMRIGHT", -S(12), S(4))
    if self.settingsPage and self.settingsPage:IsShown() then
        self.settingsPage:Layout()
    end
    local tab = self:FindTab(self.activeId)
    if tab and tab.entry then
        local data = self.pluginPages[tab.entry.id]
        if data and data.page then
            callPage(data.page, "Layout")
        end
    end
    self:StyleTabs()
end

function Tools:Render()
    local tab = self:FindTab(self.activeId)
    if tab and tab.entry then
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

function Tools:Key(token, isRepeat)
    if token == "Esc" then
        self:Hide()
        return true
    elseif token == "]" or token == "Tab" then
        local ids = {}
        for _, tab in ipairs(self.tabIds or {}) do
            ids[#ids + 1] = tab.id
        end
        local index = 1
        for position, id in ipairs(ids) do
            if id == self.activeId then
                index = position
                break
            end
        end
        index = index + 1
        if index > #ids then
            index = 1
        end
        self:SwitchTab(ids[index])
        return true
    elseif token == "[" or token == "S-Tab" then
        local ids = {}
        for _, tab in ipairs(self.tabIds or {}) do
            ids[#ids + 1] = tab.id
        end
        local index = #ids
        for position, id in ipairs(ids) do
            if id == self.activeId then
                index = position
                break
            end
        end
        index = index - 1
        if index < 1 then
            index = #ids
        end
        self:SwitchTab(ids[index])
        return true
    elseif token == ":" then
        ns.UI:OpenCommand()
        return true
    end

    local tab = self:FindTab(self.activeId)
    if tab and tab.core then
        return self.settingsPage:Key(token, isRepeat)
    elseif tab and tab.entry then
        local data = self.pluginPages[tab.entry.id]
        if data and data.page then
            local ok, handled = callPage(data.page, "Key", token, isRepeat)
            if not ok then
                self.pluginErrors[tab.entry.id] = tostring(handled)
                self:SetPageMessage("Plugin " .. tab.name .. " failed: " .. tostring(handled), true)
            end
        end
    end
    return true
end
