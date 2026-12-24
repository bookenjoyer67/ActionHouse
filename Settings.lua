local ADDON_NAME, ns = ...

local Settings = {}

local function parseSwitch(value)
    value = tostring(value or ""):lower()
    if value == "on" or value == "true" or value == "1" then
        return true
    end
    if value == "off" or value == "false" or value == "0" then
        return false
    end
    return nil
end

local definitions = {
    {
        id = "auto",
        key = "auto",
        label = "Open with auction house",
        description = "Open ActionHouse automatically when the auction house opens.",
        group = "General",
        kind = "switch",
        get = function()
            return ns.db.autoShow
        end,
        set = function(value)
            ns.db.autoShow = value
        end,
    },
    {
        id = "confirm",
        key = "confirm",
        label = "Confirm auction actions",
        description = "Ask for y/n before buying, bidding, and cancelling.",
        group = "General",
        kind = "choice",
        choices = {
            { value = "always", label = "Always" },
            { value = "off", label = "Off" },
        },
        get = function()
            if ns.db.confirm == "off" then
                return "off"
            end
            return "always"
        end,
        set = function(value)
            ns.db.confirm = value
        end,
    },
    {
        id = "update",
        key = "update",
        aliases = { "updates" },
        label = "Update notices",
        description = "Show a local notice when another ActionHouse user has a newer version.",
        group = "General",
        kind = "switch",
        get = function()
            return ns.db.updateNotices
        end,
        set = function(value)
            ns.db.updateNotices = value
            if ns.UpdateCheck then
                ns.UpdateCheck:ApplySetting()
            end
        end,
    },
    {
        id = "scrolloff",
        key = "scrolloff",
        label = "Scroll offset",
        description = "Rows kept above and below the cursor.",
        group = "General",
        kind = "number",
        min = 0,
        max = 20,
        step = 1,
        suffix = " rows",
        get = function()
            return tonumber(ns.db.scrolloff) or 10
        end,
        set = function(value)
            ns.db.scrolloff = value
            if ns.UI and ns.UI.state then
                ns.UI.state.scrolloff = value
                if ns.UI.Refresh then
                    ns.UI:Refresh()
                end
            end
        end,
    },
    {
        id = "theme",
        key = "theme",
        label = "Theme",
        description = "Choose the window colors, including WoW, joke, and custom themes.",
        group = "Appearance",
        kind = "action",
        action = "theme",
        get = function()
            return ns.Theme and ns.Theme:Name() or "midnight"
        end,
        set = function(value)
            if not ns.Theme or not ns.Theme:IsValid(value) then
                return false,
                    "theme must be one of: " .. (ns.Theme and table.concat(ns.Theme:GetNames(), ", ") or "midnight")
            end
            local ok, err = ns.Theme:Set(value, true)
            if not ok then
                return false, err or "Unknown theme."
            end
        end,
    },
    {
        id = "text",
        key = "text",
        aliases = { "textscale" },
        label = "Text size",
        description = "Scale all ActionHouse text and controls.",
        group = "Appearance",
        kind = "number",
        min = ns.Fonts.MIN,
        max = ns.Fonts.MAX,
        step = ns.Fonts.STEP,
        suffix = "%",
        get = function()
            return ns.Fonts:GetPercent()
        end,
        set = function(value)
            if not ns.UI or not ns.UI:SetTextScale(value) then
                return false, string.format("text must be %d-%d.", ns.Fonts.MIN, ns.Fonts.MAX)
            end
        end,
    },
    {
        id = "gags",
        key = "gags",
        label = "Joke theme effects",
        description = "Play the one-shot Flash Bang, Sap, and Murloc effects when a theme is selected.",
        group = "Appearance",
        kind = "switch",
        get = function()
            return ns.db.themeGags
        end,
        set = function(value)
            ns.db.themeGags = value
        end,
    },
    {
        id = "lens",
        key = "lens",
        label = "Value lens",
        description = "Show relative value annotations in Buy.",
        group = "Buying and selling",
        kind = "switch",
        get = function()
            return ns.db.valueLens
        end,
        set = function(value)
            ns.db.valueLens = value
            if ns.Value then
                ns.Value:ClearCache()
            end
            if ns.UI then
                ns.UI:LoadRows(false)
                ns.UI:Refresh()
            end
        end,
    },
    {
        id = "buyqty",
        key = "buyqty",
        label = "Prefill commodity quantity",
        description = "Start a commodity quantity prompt with the amount available at the selected price.",
        group = "Buying and selling",
        kind = "switch",
        get = function()
            return ns.db.buyQuantityAtPrice
        end,
        set = function(value)
            ns.db.buyQuantityAtPrice = value
        end,
    },
    {
        id = "postrules",
        key = "postrules",
        label = "Remember posting rules",
        description = "Remember relative posting rules and duration after a successful post.",
        group = "Buying and selling",
        kind = "switch",
        get = function()
            return ns.db.postRulesEnabled
        end,
        set = function(value)
            ns.db.postRulesEnabled = value
        end,
    },
    {
        id = "ator",
        key = "ator",
        aliases = { "auctionator" },
        label = "Auctionator fallback prices",
        description = "Use Auctionator's last low as a labelled fallback when live data is unavailable.",
        group = "Auctionator",
        kind = "switch",
        get = function()
            return ns.db.auctionatorPrices
        end,
        set = function(value)
            ns.db.auctionatorPrices = value
            if ns.Auctionator then
                ns.Auctionator:Invalidate(true)
            end
            if ns.UI then
                ns.UI:Refresh()
            end
        end,
        unavailable = function()
            return not (ns.Auctionator and ns.Auctionator:Available())
        end,
    },
    {
        id = "autoscan",
        key = "autoscan",
        label = "Scan when auction house opens",
        description = "Start one incremental Auctionator scan after the auction house opens.",
        group = "Auctionator",
        kind = "switch",
        get = function()
            return ns.db.auctionatorAutoScan
        end,
        set = function(value)
            ns.db.auctionatorAutoScan = value
        end,
        unavailable = function()
            return not (ns.Auctionator and ns.Auctionator:Available())
        end,
    },
    {
        id = "actionscan",
        key = "actionscan",
        label = "Scan after auction actions",
        description = "Start an incremental scan after a successful buy, bid, post, or cancellation finishes.",
        group = "Auctionator",
        kind = "switch",
        get = function()
            return ns.db.auctionatorScanAfterAction
        end,
        set = function(value)
            ns.db.auctionatorScanAfterAction = value
        end,
        unavailable = function()
            return not (ns.Auctionator and ns.Auctionator:Available())
        end,
    },
    {
        id = "periodicscan",
        key = "periodicscan",
        label = "Periodic scan while auction house is open",
        description = "Start an incremental scan when the last completed scan is older than the interval.",
        group = "Auctionator",
        kind = "switch",
        get = function()
            return ns.db.auctionatorPeriodicScan
        end,
        set = function(value)
            ns.db.auctionatorPeriodicScan = value
        end,
        unavailable = function()
            return not (ns.Auctionator and ns.Auctionator:Available())
        end,
    },
    {
        id = "scaninterval",
        key = "scaninterval",
        aliases = { "scanminutes" },
        label = "Scan interval",
        description = "Minutes between periodic scans while the auction house is open.",
        group = "Auctionator",
        kind = "number",
        min = 5,
        max = 1440,
        step = 5,
        suffix = " min",
        get = function()
            return tonumber(ns.db.auctionatorScanInterval) or 60
        end,
        set = function(value)
            ns.db.auctionatorScanInterval = value
            if ns.Scan and type(ns.Scan.CheckPeriodic) == "function" then
                ns.Scan:CheckPeriodic()
            end
        end,
        unavailable = function()
            return not (ns.Auctionator and ns.Auctionator:Available())
        end,
    },
    {
        id = "ownedscan",
        key = "ownedscan",
        label = "Automatic Owned checks",
        description = "Check Owned market prices when the Owned tab opens.",
        group = "Auctionator",
        kind = "switch",
        get = function()
            return ns.db.auctionatorOwnedScan
        end,
        set = function(value)
            ns.db.auctionatorOwnedScan = value
        end,
        unavailable = function()
            return not (ns.Auctionator and ns.Auctionator:Available())
        end,
    },
}

function Settings.NewCollection(settingsDefinitions, metadata)
    local self = setmetatable({}, { __index = Settings })
    self._definitions = settingsDefinitions or {}
    self._metadata = metadata or {}
    self._errors = self._metadata.errors or {}
    self._byId = {}
    self._byKey = {}
    for _, definition in ipairs(self._definitions) do
        self._byId[definition.id] = definition
        if definition.key then
            self._byKey[definition.key] = definition
        end
        for _, alias in ipairs(definition.aliases or {}) do
            self._byKey[alias] = definition
        end
    end
    return self
end

function Settings:Definitions()
    return self._definitions
end

function Settings:ErrorFor(id)
    return self._errors[id]
end

function Settings:Get(id)
    local definition = self._byId[id]
    if not definition then
        return nil
    end
    local ok, value = pcall(definition.get)
    if not ok then
        self._errors[id] = tostring(value)
        return nil
    end
    return value
end

local function choiceLabel(definition, value)
    for _, choice in ipairs(definition.choices or {}) do
        if choice.value == value then
            return choice.label
        end
    end
    return tostring(value)
end

function Settings:Display(id)
    local definition = self._byId[id]
    if not definition then
        return ""
    end
    local value = self:Get(id)
    if self:ErrorFor(id) then
        return "Error"
    end
    if definition.kind == "switch" then
        return value and "On" or "Off"
    elseif definition.kind == "choice" then
        return choiceLabel(definition, value)
    elseif definition.kind == "number" then
        return tostring(value or "") .. (definition.suffix or "")
    end
    return tostring(value or "")
end

function Settings:ChoiceLabel(id)
    local definition = self._byId[id]
    if not definition or not definition.choices then
        return ""
    end
    return choiceLabel(definition, self:Get(id))
end

function Settings:Unavailable(definition)
    if type(definition.unavailable) ~= "function" then
        return false
    end
    local ok, unavailable = pcall(definition.unavailable)
    return ok and unavailable == true
end

function Settings:Set(id, rawValue)
    local definition = self._byId[id]
    if not definition then
        return false, "Unknown setting: " .. tostring(id)
    end
    local value
    if definition.kind == "switch" then
        value = parseSwitch(rawValue)
        if value == nil then
            return false, definition.key .. " must be on or off."
        end
    elseif definition.kind == "choice" then
        local requested = tostring(rawValue or ""):lower()
        if definition.id == "confirm" and requested == "threshold" then
            requested = "always"
        end
        for _, choice in ipairs(definition.choices) do
            if tostring(choice.value):lower() == requested then
                value = choice.value
                break
            end
        end
        if value == nil then
            local names = {}
            for _, choice in ipairs(definition.choices) do
                names[#names + 1] = choice.value
            end
            return false, definition.key .. " must be " .. table.concat(names, ", ") .. "."
        end
    elseif definition.kind == "number" then
        local number = tonumber(rawValue)
        if not number or number < definition.min or number > definition.max then
            return false, string.format("%s must be %d-%d.", definition.key, definition.min, definition.max)
        end
        value = math.floor(number)
    elseif definition.kind == "action" then
        value = tostring(rawValue or "")
    else
        return false, "Unknown setting: " .. tostring(id)
    end

    local ok, err = definition.set(value)
    if ok == false then
        return false, err
    end
    local shown
    if definition.kind == "switch" then
        shown = value and "on" or "off"
    elseif definition.kind == "choice" or definition.kind == "number" then
        shown = tostring(value)
    else
        shown = self:Display(id)
    end
    return true, definition.key .. " = " .. shown
end

function Settings:SetByKey(key, value)
    key = tostring(key or ""):lower()
    local definition = self._byKey[key]
    if not definition then
        return false, "Unknown setting: " .. key
    end
    return self:Set(definition.id, tostring(value or ""):lower():gsub("%s+$", ""))
end

function Settings:Step(id, direction)
    local definition = self._byId[id]
    if not definition then
        return false
    end
    direction = direction and direction < 0 and -1 or 1
    local value = self:Get(id)
    if definition.kind == "switch" then
        return self:Set(id, value and "off" or "on")
    elseif definition.kind == "choice" then
        local choices = definition.choices or {}
        local index = 1
        for position, choice in ipairs(choices) do
            if choice.value == value then
                index = position
                break
            end
        end
        index = index + direction
        if index > #choices then
            index = 1
        elseif index < 1 then
            index = #choices
        end
        return self:Set(id, choices[index].value)
    elseif definition.kind == "number" then
        local nextValue = (tonumber(value) or definition.min) + direction * definition.step
        if nextValue < definition.min then
            nextValue = definition.min
        elseif nextValue > definition.max then
            nextValue = definition.max
        end
        return self:Set(id, nextValue)
    end
    return false
end

ns.Settings = Settings.NewCollection(definitions, { kind = "core" })
