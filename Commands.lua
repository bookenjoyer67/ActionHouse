local ADDON_NAME, ns = ...
local Commands = {}

ns.Commands = Commands

local function findPlugin(query)
    query = tostring(query or ""):lower()
    for _, entry in ipairs(ns.Plugins:List()) do
        if entry.id:lower() == query or entry.name:lower() == query then
            return entry
        end
    end
    return nil
end

local function setPluginEnabled(rest, enabled)
    local id = ns.Compat.Trim(rest)
    if id == "" then
        ns.UI:SetMessage("Usage: :plugins " .. (enabled and "enable" or "disable") .. " <id|name>", true)
        return
    end
    local entry = findPlugin(id)
    if not entry then
        ns.UI:SetMessage("Unknown plugin: " .. id, true)
        return
    end
    local ok, message, callbackError = ns.Plugins:SetEnabled(entry.id, enabled)
    ns.UI:SetMessage(message or "", not ok or callbackError == true)
end

local function listPlugins()
    local entries = ns.Plugins:List()
    if #entries == 0 then
        ns:Print("plugins: none registered.")
        ns.UI:SetMessage("No plugins registered.")
        return
    end
    for _, entry in ipairs(entries) do
        local enabled = ns.Plugins:IsEnabled(entry)
        local available = not enabled or ns.Plugins:IsAvailable(entry)
        ns:Print(
            string.format(
                "plugins: %s (%s) - %s, %s",
                entry.name,
                entry.id,
                enabled and "enabled" or "disabled",
                available and "available" or "unavailable"
            )
        )
    end
    ns.UI:SetMessage("Plugins status printed to chat.")
end

ns.CommandTables = ns.CommandTables or {}

local pluginsCommands = {
    {
        name = "plugins",
        usage = "plugins [id|name] | plugins enable|disable <id|name> | plugins list",
        desc = "Open a plugin page, enable or disable a plugin, or list plugin status.",
        complete = function()
            local result = { "list", "enable ", "disable " }
            for _, entry in ipairs(ns.Plugins:List()) do
                result[#result + 1] = entry.id
            end
            return result
        end,
        run = function(rest)
            rest = ns.Compat.Trim(rest)
            local sub, tail = rest:match("^(%S+)%s*(.*)$")
            sub = (sub or ""):lower()
            if sub == "enable" then
                setPluginEnabled(tail, true)
                return
            elseif sub == "disable" then
                setPluginEnabled(tail, false)
                return
            elseif sub == "list" then
                listPlugins()
                return
            end
            if rest == "" then
                for _, entry in ipairs(ns.Plugins:List()) do
                    if
                        ns.Plugins:HasPage(entry)
                        and ns.Plugins:IsEnabled(entry)
                        and ns.Plugins:IsAvailable(entry)
                    then
                        ns.UI:OpenPlugins(entry.id)
                        return
                    end
                end
                ns.UI:OpenPlugins()
                return
            end
            local entry = findPlugin(rest)
            if not entry then
                ns.UI:SetMessage("Unknown plugin: " .. rest, true)
                return
            end
            if not ns.Plugins:HasPage(entry) then
                ns.UI:SetMessage(entry.name .. " has no plugin page. Its settings are in Settings.", true)
                return
            end
            if not ns.Plugins:IsEnabled(entry) then
                ns.UI:SetMessage(entry.name .. " is disabled. Enable it in Settings > Plugins.", true)
                return
            end
            if not ns.Plugins:IsAvailable(entry) then
                ns.UI:SetMessage(entry.name .. " is unavailable.", true)
                return
            end
            ns.UI:OpenPlugins(entry.id)
        end,
    },
}
ns.CommandTables.plugins[#ns.CommandTables.plugins + 1] = pluginsCommands[1]

local COMMANDS = {}
for _, commands in ipairs({
    ns.CommandTables.core,
    ns.CommandTables.plugins,
    ns.CommandTables.browse,
    ns.CommandTables.auction,
    ns.CommandTables.targets,
    ns.CommandTables.history,
    ns.CommandTables.theme,
}) do
    for _, command in ipairs(commands) do
        COMMANDS[#COMMANDS + 1] = command
    end
end

local LOOKUP = {}
for _, command in ipairs(COMMANDS) do
    LOOKUP[command.name] = command
    for _, alias in ipairs(command.aliases or {}) do
        LOOKUP[alias] = command
    end
end

function Commands:IsCoreCommand(word)
    return LOOKUP[tostring(word or ""):lower()] ~= nil
end

function Commands:Complete(text)
    text = tostring(text or "")
    local leading = text:match("^%s*") or ""
    local body = text:sub(#leading + 1)
    local word, rest = body:match("^(%S*)%s*(.*)$")
    word = word or ""
    rest = rest or ""
    local prefix = leading
    local hasTrailingSpace = body:match("%s$") ~= nil

    if rest == "" and not hasTrailingSpace then
        local results = {}
        local seen = {}
        local lowerWord = word:lower()
        local function addName(name)
            if seen[name] then
                return
            end
            seen[name] = true
            if name:sub(1, #lowerWord) == lowerWord then
                results[#results + 1] = prefix .. name
            end
        end
        for _, command in ipairs(COMMANDS) do
            addName(command.name)
        end
        if ns.Plugins and type(ns.Plugins.CommandNames) == "function" then
            for _, name in ipairs(ns.Plugins:CommandNames()) do
                addName(name)
            end
        end
        return results
    end

    local command = LOOKUP[word:lower()]
    if not command and ns.Plugins and type(ns.Plugins.FindCommand) == "function" then
        local pluginCommand, pluginEntry = ns.Plugins:FindCommand(word)
        if pluginCommand and pluginEntry and ns.Plugins:IsEnabled(pluginEntry) then
            command = pluginCommand
        end
    end
    if not command or not command.complete then
        return {}
    end

    local results = {}
    local lowerRest = rest:lower()
    local okComplete, candidates = pcall(command.complete, rest)
    if not okComplete or type(candidates) ~= "table" then
        candidates = {}
    end
    for _, candidate in ipairs(candidates) do
        if candidate:sub(1, #lowerRest) == lowerRest then
            results[#results + 1] = prefix .. word .. " " .. candidate
        end
    end
    return results
end

function Commands:Run(text)
    text = ns.Compat.Trim(text)
    -- Allow both ":q" and "/q" command spelling when entered through the
    -- ActionHouse command prompt, without registering a global WoW slash key.
    text = text:gsub("^/", "")
    ns.UI:Init()
    if text == "" then
        ns.UI:SetMessage("Type :help for commands.")
        return
    end

    local word, rest = text:match("^(%S+)%s*(.*)$")
    word = (word or ""):lower()
    rest = rest or ""
    local command = LOOKUP[word]
    local pluginEntry
    if not command and ns.Plugins and type(ns.Plugins.FindCommand) == "function" then
        command, pluginEntry = ns.Plugins:FindCommand(word)
    end
    if ns.UI:IsScanLocked() then
        local allowed = word == "status"
            or word == "mem"
            or word == "update"
            or (word == "scan" and rest:lower() == "status")
            or (pluginEntry ~= nil and command.allowDuringScan == true)
        if not allowed then
            ns.UI:SetMessage("Scan lock active. Press Esc to unlock controls while the scan continues.", true)
            return
        end
    end
    if not command then
        ns.UI:SetMessage("Unknown command: " .. word .. " (try :help)", true)
        return
    end
    if pluginEntry and not ns.Plugins:IsEnabled(pluginEntry) then
        ns.UI:SetMessage("Plugin " .. tostring(pluginEntry.name) .. " is disabled.", true)
        return
    end

    local ok, err = pcall(command.run, rest)
    if not ok then
        if pluginEntry then
            ns.UI:SetMessage("Plugin " .. tostring(pluginEntry.name) .. " command failed: " .. tostring(err), true)
        else
            ns.UI:SetMessage("Command error: " .. tostring(err), true)
        end
    end
    if ns.Tutorial then
        ns.Tutorial:Notify("command_ran", { command = word, rest = rest, ok = ok })
    end
end
