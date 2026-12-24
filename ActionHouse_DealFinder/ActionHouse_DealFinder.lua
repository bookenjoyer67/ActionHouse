local ADDON_NAME, ns = ...

local Deals = ns.Deals
local Disenchant = ns.Disenchant
local PLUGIN_ID = "actionhouse.deal-finder"
local counts = { flip = 0, vendor = 0, disenchant = 0 }

local FLIP_COLUMNS = {
    { key = "index", label = "#", width = 0.05, align = "RIGHT" },
    { key = "name", label = "ITEM", width = 0.25, align = "LEFT" },
    { key = "qty", label = "QTY", width = 0.07, align = "RIGHT" },
    { key = "buy", label = "BUY", width = 0.11, align = "RIGHT" },
    { key = "typical", label = "RESALE", width = 0.11, align = "RIGHT" },
    { key = "pct", label = "DISC", width = 0.06, align = "RIGHT" },
    { key = "net", label = "NET", width = 0.08, align = "RIGHT" },
    { key = "profit", label = "EST PROFIT", width = 0.15, align = "RIGHT" },
    { key = "source", label = "SRC", width = 0.12, align = "RIGHT" },
}

local VENDOR_COLUMNS = {
    { key = "index", label = "#", width = 0.05, align = "RIGHT" },
    { key = "name", label = "ITEM", width = 0.27, align = "LEFT" },
    { key = "qty", label = "QTY", width = 0.07, align = "RIGHT" },
    { key = "buy", label = "BUY", width = 0.14, align = "RIGHT" },
    { key = "vendor", label = "VENDOR", width = 0.14, align = "RIGHT" },
    { key = "profit", label = "EST PROFIT", width = 0.17, align = "RIGHT" },
    { key = "source", label = "SRC", width = 0.16, align = "RIGHT" },
}

local DISENCHANT_COLUMNS = {
    { key = "index", label = "#", width = 0.05, align = "RIGHT" },
    { key = "name", label = "ITEM", width = 0.25, align = "LEFT" },
    { key = "qty", label = "QTY", width = 0.07, align = "RIGHT" },
    { key = "level", label = "ILVL", width = 0.06, align = "RIGHT" },
    { key = "buy", label = "BUY", width = 0.12, align = "RIGHT" },
    { key = "typical", label = "DE VALUE", width = 0.14, align = "RIGHT" },
    { key = "profit", label = "EST PROFIT", width = 0.18, align = "RIGHT" },
    { key = "source", label = "SRC", width = 0.13, align = "RIGHT" },
}

local function addonVersion()
    local cAddons = rawget(_G, "C_AddOns")
    local get = cAddons and cAddons.GetAddOnMetadata or rawget(_G, "GetAddOnMetadata")
    if type(get) == "function" then
        local ok, value = pcall(get, ADDON_NAME, "Version")
        if ok and type(value) == "string" and value ~= "" then
            return value
        end
    end
    return "1"
end

local function enchantingSkill()
    local getNum = rawget(_G, "GetNumSkillLines")
    local getInfo = rawget(_G, "GetSkillLineInfo")
    if type(getInfo) ~= "function" then
        return nil
    end
    local total = type(getNum) == "function" and (tonumber(getNum()) or 0) or 20
    for index = 1, total do
        local ok, name, _header, skill = pcall(getInfo, index)
        if ok and type(name) == "string" and name:lower() == "enchanting" then
            return tonumber(skill) or 0
        end
    end
    return 0
end

local function filterKeyHandler(tabId)
    return function(token, isRepeat, context)
        if isRepeat or token ~= "F" then
            return false
        end
        if type(context.openPrompt) ~= "function" then
            return false
        end
        context.openPrompt({
            prefix = "F",
            text = Deals:GetFilter(tabId),
            historyKey = "deal-filter-" .. tabId,
            selectAll = true,
            completion = function()
                return Deals:FilterCompletions()
            end,
        }, function(text)
            Deals:SetFilter(tabId, text)
            context.refreshTab()
            local value = Deals:GetFilter(tabId)
            context.setMessage(value ~= "" and ("Filter: " .. value) or "Filter cleared.")
        end)
        return true
    end
end

local function register()
    local api = rawget(_G, "ActionHouseAPI")
    if
        type(api) ~= "table"
        or type(api.APIVersion) ~= "number"
        or api.APIVersion < 1
        or type(api.RegisterPlugin) ~= "function"
    then
        return
    end

    local handle = api.RegisterPlugin({
        id = PLUGIN_ID,
        name = "Deal Finder",
        version = addonVersion(),
        apiVersion = api.APIVersion,
        description = "Flip and vendor deal tabs built from current Buy results.",
        settings = {
            title = "Deal Finder",
            items = {
                {
                    id = "flipdiscount",
                    aliases = { "flip" },
                    label = "Minimum flip discount",
                    description = "Minimum percent below the conservative recent resale price for Flip candidates, with positive net profit after a 1c undercut and the 5% auction-house cut.",
                    kind = "number",
                    min = Deals.MIN_FLIP_DISCOUNT,
                    max = Deals.MAX_FLIP_DISCOUNT,
                    step = Deals.FLIP_DISCOUNT_STEP,
                    suffix = "%",
                    get = function()
                        return Deals:GetFlipDiscount()
                    end,
                    set = function(value)
                        local ok, err = Deals:SetFlipDiscount(value)
                        if not ok then
                            return false, err
                        end
                        if type(api.RefreshUI) == "function" then
                            pcall(api.RefreshUI)
                        end
                    end,
                },
                {
                    id = "flipmaxage",
                    aliases = { "maxage" },
                    label = "Maximum quote age",
                    description = "Ignore Flip and Vendor quotes whose live/Auctionator/history evidence is older than this many days.",
                    kind = "number",
                    min = Deals.MIN_FLIP_MAX_AGE,
                    max = Deals.MAX_FLIP_MAX_AGE,
                    step = 1,
                    suffix = " days",
                    get = function()
                        return Deals:GetFlipMaxAge()
                    end,
                    set = function(value)
                        local ok, err = Deals:SetFlipMaxAge(value)
                        if not ok then
                            return false, err
                        end
                        if type(api.RefreshUI) == "function" then
                            pcall(api.RefreshUI)
                        end
                    end,
                },
                {
                    id = "flipqty",
                    aliases = { "qty" },
                    label = "Flip quantity cap",
                    description = "Quantity used for Flip estimated total profit; available quantity is still shown separately.",
                    kind = "number",
                    min = Deals.MIN_FLIP_QTY,
                    max = Deals.MAX_FLIP_QTY,
                    step = 5,
                    suffix = " items",
                    get = function()
                        return Deals:GetFlipQty()
                    end,
                    set = function(value)
                        local ok, err = Deals:SetFlipQty(value)
                        if not ok then
                            return false, err
                        end
                        if type(api.RefreshUI) == "function" then
                            pcall(api.RefreshUI)
                        end
                    end,
                },
                {
                    id = "flipfalling",
                    aliases = { "falling" },
                    label = "Allow falling markets",
                    description = "Include Flip candidates whose recent price trend is falling. Off by default because falling prices are poor resale targets.",
                    kind = "switch",
                    get = function()
                        return Deals:GetFlipFalling()
                    end,
                    set = function(value)
                        Deals:SetFlipFalling(value == true)
                        if type(api.RefreshUI) == "function" then
                            pcall(api.RefreshUI)
                        end
                    end,
                },
            },
        },
    })
    if not handle then
        return
    end

    local function filteredRows(tabId, rows)
        rows = Deals:FilterRows(rows, Deals:GetFilter(tabId))
        counts[tabId] = #rows
        return rows
    end

    handle:AddMainTab({
        id = "flip",
        name = "Flip",
        columns = FLIP_COLUMNS,
        defaultSort = { field = "profit", asc = false },
        hint = "Flip: F filter  ·  recent resale after undercut + 5% cut  ·  Enter opens in Buy  ·  r refresh",
        emptyText = "No Flip candidates match. Scan with Auctionator or build recent history; press F to adjust filters.",
        onKey = filterKeyHandler("flip"),
        getFilter = function()
            return Deals:GetFilter("flip")
        end,
        setFilter = function(expression)
            Deals:SetFilter("flip", expression)
        end,
        getRows = function(context)
            local universe = context.getDealUniverse and context.getDealUniverse() or context.getBuyRows()
            return filteredRows("flip", Deals:FlipCandidates(universe, Deals:Options(), context.formatMoney))
        end,
    })

    handle:AddMainTab({
        id = "vendor",
        name = "Vendor",
        columns = VENDOR_COLUMNS,
        defaultSort = { field = "profit", asc = false },
        hint = "Vendor: F filter  ·  quote below NPC vendor value  ·  Enter opens in Buy  ·  r refresh",
        emptyText = "No Vendor candidates match. Scan with Auctionator or search Buy; press F to adjust filters.",
        onKey = filterKeyHandler("vendor"),
        getFilter = function()
            return Deals:GetFilter("vendor")
        end,
        setFilter = function(expression)
            Deals:SetFilter("vendor", expression)
        end,
        getRows = function(context)
            local universe = context.getDealUniverse and context.getDealUniverse() or context.getBuyRows()
            return filteredRows("vendor", Deals:VendorCandidates(universe, Deals:Options(), context.formatMoney))
        end,
    })

    handle:AddMainTab({
        id = "disenchant",
        name = "Disenchant",
        columns = DISENCHANT_COLUMNS,
        defaultSort = { field = "profit", asc = false },
        hint = "Disenchant: F filter  ·  conservative material value after 5% cut  ·  Enter opens in Buy  ·  r refresh",
        emptyText = "No Disenchant candidates match. Auctionator/history needs fresh material prices and eligible armor/weapon quotes; press F to adjust filters.",
        onKey = filterKeyHandler("disenchant"),
        getFilter = function()
            return Deals:GetFilter("disenchant")
        end,
        setFilter = function(expression)
            Deals:SetFilter("disenchant", expression)
        end,
        getRows = function(context)
            local universe = context.getDealUniverse and context.getDealUniverse() or context.getBuyRows()
            local rows = Disenchant:Candidates(universe, Deals:Options(), context.formatMoney, enchantingSkill())
            return filteredRows("disenchant", rows)
        end,
    })

    handle:AddCommand({
        name = "flip",
        aliases = { "flips" },
        usage = "flip",
        desc = "Open the Flip deal-finder tab.",
        run = function()
            local ok, err = api.OpenMainTab("flip")
            if not ok and type(api.Notify) == "function" then
                api.Notify(err or "Could not open the Flip tab.", true)
            end
        end,
    })

    handle:AddCommand({
        name = "vendor",
        usage = "vendor",
        desc = "Open the Vendor deal-finder tab.",
        run = function()
            local ok, err = api.OpenMainTab("vendor")
            if not ok and type(api.Notify) == "function" then
                api.Notify(err or "Could not open the Vendor tab.", true)
            end
        end,
    })

    handle:AddCommand({
        name = "disenchant",
        aliases = { "de" },
        usage = "disenchant",
        desc = "Open the Disenchant deal-finder tab.",
        run = function()
            local ok, err = api.OpenMainTab("disenchant")
            if not ok and type(api.Notify) == "function" then
                api.Notify(err or "Could not open the Disenchant tab.", true)
            end
        end,
    })

    handle:AddStatusLines(function()
        return string.format(
            "flip threshold: %d%%; flip rows: %d; vendor rows: %d; disenchant rows: %d; filters: flip=%s vendor=%s disenchant=%s",
            Deals:GetFlipDiscount(),
            counts.flip,
            counts.vendor,
            counts.disenchant,
            Deals:GetFilter("flip") ~= "" and Deals:GetFilter("flip") or "none",
            Deals:GetFilter("vendor") ~= "" and Deals:GetFilter("vendor") or "none",
            Deals:GetFilter("disenchant") ~= "" and Deals:GetFilter("disenchant") or "none"
        )
    end)
end

Deals:Init()
register()
