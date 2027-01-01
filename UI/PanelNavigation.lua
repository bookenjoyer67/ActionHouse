local ADDON_NAME, ns = ...

local Panel = ns.UI.Panel
local internal = Panel.internal

local callPage = internal.callPage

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
