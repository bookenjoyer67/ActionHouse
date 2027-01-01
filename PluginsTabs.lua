local ADDON_NAME, ns = ...
local Plugins = ns.Plugins or {}
ns.Plugins = Plugins

local internal = Plugins.internal or {}
Plugins.internal = internal

local byId = internal.byId
local trim = internal.trim
local recordError = internal.recordError
local normalizeTabColumns = internal.normalizeTabColumns

local mainTabs = {}
local mainTabById = {}
internal.mainTabById = mainTabById

function Plugins:AddMainTab(pluginId, descriptor)
    local entry = byId[pluginId]
    if not entry or not entry.active then
        return false, "Unknown plugin: " .. tostring(pluginId)
    end
    if type(descriptor) ~= "table" then
        return false, "main tab descriptor must be a table"
    end
    local id = trim(descriptor.id):lower()
    if id == "" or not id:match("^[%w_%-%.]+$") then
        recordError(entry, "main tab", "invalid tab id")
        return false, "main tab id is invalid"
    end
    local coreLabels = ns.State and ns.State.TAB_LABELS or {}
    if coreLabels[id] then
        recordError(entry, "main tab", "reserved tab id " .. id)
        return false, "main tab id is reserved: " .. id
    end
    if mainTabById[id] then
        recordError(entry, "main tab", "duplicate tab id " .. id)
        return false, "main tab id is already registered: " .. id
    end
    local name = trim(descriptor.name)
    if name == "" then
        recordError(entry, "main tab", id .. " needs a name")
        return false, "main tab " .. id .. " needs a name"
    end
    if type(descriptor.getRows) ~= "function" then
        recordError(entry, "main tab", id .. " needs getRows")
        return false, "main tab " .. id .. " needs getRows"
    end
    if descriptor.onKey ~= nil and type(descriptor.onKey) ~= "function" then
        recordError(entry, "main tab", id .. " onKey must be a function")
        return false, "main tab " .. id .. " onKey must be a function"
    end
    if descriptor.getFilter ~= nil and type(descriptor.getFilter) ~= "function" then
        recordError(entry, "main tab", id .. " getFilter must be a function")
        return false, "main tab " .. id .. " getFilter must be a function"
    end
    if descriptor.setFilter ~= nil and type(descriptor.setFilter) ~= "function" then
        recordError(entry, "main tab", id .. " setFilter must be a function")
        return false, "main tab " .. id .. " setFilter must be a function"
    end
    if descriptor.filters ~= nil then
        local filters = descriptor.filters
        if type(filters) ~= "table" or type(filters.fields) ~= "table" or #filters.fields == 0 then
            recordError(entry, "main tab", id .. " filter schema must define fields")
            return false, "main tab " .. id .. " filter schema must define fields"
        end
        if type(filters.get) ~= "function" or type(filters.set) ~= "function" then
            recordError(entry, "main tab", id .. " filter schema needs get and set")
            return false, "main tab " .. id .. " filter schema needs get and set"
        end
        for _, field in ipairs(filters.fields) do
            if
                type(field) ~= "table"
                or trim(field.id) == ""
                or trim(field.label) == ""
                or (field.kind ~= "multi" and field.kind ~= "choice" and field.kind ~= "toggle" and field.kind ~= "number")
            then
                recordError(entry, "main tab", id .. " has an invalid filter field")
                return false, "main tab " .. id .. " has an invalid filter field"
            end
        end
    end
    local columns, columnErr = normalizeTabColumns(descriptor.columns)
    if not columns then
        recordError(entry, "main tab", columnErr)
        return false, columnErr
    end
    local defaultSort = descriptor.defaultSort
    local sortField = "price"
    local sortAsc = true
    if defaultSort ~= nil then
        if type(defaultSort) ~= "table" or trim(defaultSort.field) == "" then
            recordError(entry, "main tab", "invalid defaultSort")
            return false, "main tab defaultSort must define a field"
        end
        sortField = trim(defaultSort.field)
        sortAsc = defaultSort.asc ~= false
    end
    local tab = {
        id = id,
        name = name,
        pluginId = entry.id,
        entry = entry,
        columns = columns,
        getRows = descriptor.getRows,
        onKey = descriptor.onKey,
        getFilter = descriptor.getFilter,
        setFilter = descriptor.setFilter,
        filters = descriptor.filters,
        defaultSort = { field = sortField, asc = sortAsc },
        emptyText = trim(descriptor.emptyText),
        hint = trim(descriptor.hint),
    }
    entry.mainTabs[#entry.mainTabs + 1] = tab
    mainTabs[#mainTabs + 1] = tab
    mainTabById[id] = tab
    if ns.UI and type(ns.UI.RefreshPluginMainTabs) == "function" then
        pcall(ns.UI.RefreshPluginMainTabs, ns.UI)
    end
    return true
end

local function removeMainTabs(pluginId)
    local kept = {}
    for _, tab in ipairs(mainTabs) do
        if tab.pluginId == pluginId then
            mainTabById[tab.id] = nil
        else
            kept[#kept + 1] = tab
        end
    end
    mainTabs = kept
end

function Plugins:MainTabs()
    local result = {}
    for _, tab in ipairs(mainTabs) do
        if tab.entry.active and self:IsEnabled(tab.entry) and self:IsAvailable(tab.entry) then
            result[#result + 1] = tab
        end
    end
    return result
end

function Plugins:MainTab(id)
    id = trim(id):lower()
    local tab = mainTabById[id]
    if not tab then
        return nil
    end
    if not tab.entry.active or not self:IsEnabled(tab.entry) or not self:IsAvailable(tab.entry) then
        return nil
    end
    return tab
end

function Plugins:MakeMainTabContext(tab)
    local function ui()
        return ns.UI
    end
    return {
        apiVersion = Plugins.API_VERSION,
        pluginId = tab.pluginId,
        tabId = tab.id,
        getBuyRows = function()
            local current = ui()
            if current and type(current.GetBuyRowsSnapshot) == "function" then
                return current:GetBuyRowsSnapshot()
            end
            return {}
        end,
        getDealUniverse = function()
            local current = ui()
            if current and type(current.GetDealUniverseSnapshot) == "function" then
                return current:GetDealUniverseSnapshot()
            end
            return {}
        end,
        getDealUniverseView = function()
            local current = ui()
            if current and type(current.GetDealUniverseView) == "function" then
                return current:GetDealUniverseView()
            end
            return {}
        end,
        getDataRevisions = function()
            local current = ui()
            if current and type(current.SnapshotRevisions) == "function" then
                local ok, revisions = pcall(current.SnapshotRevisions, current)
                if ok and type(revisions) == "table" then
                    return revisions
                end
            end
            return {
                history = 0,
                market = 0,
                marketProvider = "none",
                buyRows = 0,
                itemMeta = 0,
                nowBucket = 0,
            }
        end,
        getTab = function()
            local current = ui()
            return current and current.state and current.state.tab or nil
        end,
        getMode = function()
            local current = ui()
            return current and current.state and current.state.mode or nil
        end,
        setMessage = function(text, isError)
            local current = ui()
            if current and type(current.PluginMessage) == "function" then
                current:PluginMessage(text, isError)
            elseif type(ns.Notify) == "function" then
                ns:Notify(text, isError)
            end
        end,
        openPrompt = function(options, onSubmit)
            local current = ui()
            if not current or not current.prompt or type(options) ~= "table" then
                return false
            end
            local text = options.text
            if text == nil then
                text = options.initialText
            end
            current.prompt:Open(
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
        refreshTab = function()
            local current = ui()
            if not current then
                return
            end
            if type(current.RefreshPluginMainTabData) == "function" then
                current:RefreshPluginMainTabData()
            end
            if type(current.Refresh) == "function" then
                current:Refresh()
            end
        end,
        formatMoney = function(copper)
            if ns.Money and type(ns.Money.FormatShort) == "function" then
                return ns.Money.FormatShort(tonumber(copper) or 0)
            end
            return tostring(copper or 0)
        end,
        notify = function(text, isError)
            if type(ns.Notify) == "function" then
                return ns:Notify(text, isError)
            end
        end,
        getAuctionHouseState = function()
            local current = ui()
            local state = current and current.state
            return {
                open = ns.Compat and type(ns.Compat.IsAuctionHouseOpen) == "function"
                        and ns.Compat:IsAuctionHouseOpen()
                    or false,
                shown = current and type(current.IsShown) == "function" and current:IsShown() or false,
                demo = state and state.demo == true or false,
                live = state and state.live == true or false,
                scanLocked = current and type(current.IsScanLocked) == "function" and current:IsScanLocked() or false,
            }
        end,
        isPluginEnabled = function(pluginId)
            return self:IsEnabled(pluginId)
        end,
    }
end

function Plugins:MainTabKey(id, token, isRepeat)
    local tab = mainTabById[trim(id):lower()]
    if
        not tab
        or not tab.onKey
        or not tab.entry.active
        or not self:IsEnabled(tab.entry)
        or not self:IsAvailable(tab.entry)
    then
        return false
    end
    local ok, handled = pcall(tab.onKey, token, isRepeat, self:MakeMainTabContext(tab))
    if not ok then
        recordError(tab.entry, "main tab key " .. tab.id, handled)
        return false
    end
    return handled == true
end

function Plugins:MainTabRows(id)
    local tab = mainTabById[trim(id):lower()]
    if not tab or not tab.entry.active or not self:IsEnabled(tab.entry) or not self:IsAvailable(tab.entry) then
        return {}
    end
    local ok, rows = pcall(tab.getRows, self:MakeMainTabContext(tab))
    if not ok then
        recordError(tab.entry, "main tab " .. tab.id, rows)
        return {}, tostring(rows)
    end
    if type(rows) ~= "table" then
        recordError(tab.entry, "main tab " .. tab.id, "getRows did not return a table")
        return {}, "getRows did not return a table"
    end
    return rows
end

internal.removeMainTabs = removeMainTabs
