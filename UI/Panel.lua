local ADDON_NAME, ns = ...

local Panel = {}
Panel.__index = Panel

ns.UI = ns.UI or {}
ns.UI.Panel = Panel

local internal = Panel.internal or {}
Panel.internal = internal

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

internal.S = S
internal.theme = theme
internal.setColor = setColor
internal.callPage = callPage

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
