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

local FILTER_FIELDS = {
    {
        id = "categories",
        kind = "multi",
        label = "Category",
        options = {
            { value = "materials", label = "Materials" },
            { value = "consumables", label = "Consumables" },
            { value = "recipes", label = "Recipes" },
            { value = "gems", label = "Gems" },
            { value = "armor", label = "Armor" },
            { value = "weapons", label = "Weapons" },
            { value = "containers", label = "Containers" },
            { value = "pets", label = "Pets" },
            { value = "other", label = "Other" },
        },
    },
    {
        id = "sources",
        kind = "multi",
        label = "Source",
        options = {
            { value = "buy", label = "Buy" },
            { value = "auctionator", label = "Auctionator" },
            { value = "history", label = "History" },
        },
    },
    {
        id = "trend",
        kind = "choice",
        label = "Trend",
        options = {
            { value = "any", label = "Any" },
            { value = "nofalling", label = "Exclude falling" },
            { value = "rising", label = "Rising only" },
            { value = "stable", label = "Stable only" },
        },
    },
    {
        id = "quality",
        kind = "choice",
        label = "Quality",
        options = {
            { value = 0, label = "Any" },
            { value = 2, label = "Uncommon+" },
            { value = 3, label = "Rare+" },
            { value = 4, label = "Epic" },
        },
    },
    {
        id = "minDiscount",
        kind = "number",
        label = "Minimum discount",
        min = 0,
        max = 100,
        step = 1,
        suffix = "%",
        zeroIsAny = true,
    },
    {
        id = "minNet",
        kind = "number",
        label = "Minimum net profit/unit",
        min = 0,
        max = 99999999,
        step = 100,
        money = true,
        zeroIsAny = true,
    },
    {
        id = "minProfit",
        kind = "number",
        label = "Minimum estimated profit",
        min = 0,
        max = 99999999,
        step = 100,
        money = true,
        zeroIsAny = true,
    },
    {
        id = "minPrice",
        kind = "number",
        label = "Minimum buy price",
        min = 0,
        max = 99999999,
        step = 100,
        money = true,
        zeroIsAny = true,
    },
    {
        id = "maxPrice",
        kind = "number",
        label = "Maximum buy price",
        min = 0,
        max = 99999999,
        step = 100,
        money = true,
        zeroIsAny = true,
    },
    {
        id = "minQty",
        kind = "number",
        label = "Minimum quantity",
        min = 0,
        max = 10000,
        step = 1,
        zeroIsAny = true,
    },
    {
        id = "maxAge",
        kind = "number",
        label = "Maximum quote age",
        min = 0,
        max = 30,
        step = 1,
        suffix = "d",
        zeroIsAny = true,
    },
}

local function filterProvider(tabId, title)
    return {
        title = title,
        fields = FILTER_FIELDS,
        get = function()
            return Deals:GetFilter(tabId)
        end,
        set = function(state)
            Deals:SetFilter(tabId, state)
            return true
        end,
        clear = function()
            Deals:ClearFilter(tabId)
            return true
        end,
        validate = function(state)
            local categories = 0
            for _, value in pairs(state.categories or {}) do
                if value ~= false then
                    categories = categories + 1
                end
            end
            local sources = 0
            for _, value in pairs(state.sources or {}) do
                if value ~= false then
                    sources = sources + 1
                end
            end
            if categories == 0 then
                return false, "Keep at least one category selected."
            end
            if sources == 0 then
                return false, "Keep at least one source selected."
            end
            return true
        end,
        summary = function(state)
            return Deals:DescribeFilter(state)
        end,
    }
end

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

    local candidateCache = {}
    local universeCache = nil
    local function clearCandidateCache()
        for tabId in pairs(candidateCache) do
            candidateCache[tabId] = nil
        end
        universeCache = nil
    end

    local handle = api.RegisterPlugin({
        id = PLUGIN_ID,
        name = "Deal Finder",
        version = addonVersion(),
        apiVersion = api.APIVersion,
        description = "Flip and vendor deal tabs built from current Buy results.",
        onEnabledChanged = function()
            clearCandidateCache()
        end,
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

    local function copyCachedRows(rows)
        local copy = {}
        for index, row in ipairs(rows) do
            local cloned = {}
            for key, value in pairs(row) do
                if key == "itemKey" and type(value) == "table" then
                    local itemKey = {}
                    for itemKeyField, itemKeyValue in pairs(value) do
                        itemKey[itemKeyField] = itemKeyValue
                    end
                    cloned.itemKey = itemKey
                else
                    cloned[key] = value
                end
            end
            copy[index] = cloned
        end
        return copy
    end

    local function revisionKey(context)
        if type(context.getDataRevisions) ~= "function" then
            return nil
        end
        local revisions = context.getDataRevisions()
        if type(revisions) ~= "table" then
            revisions = {}
        end
        return table.concat({
            tostring(revisions.history or 0),
            tostring(revisions.market or 0),
            tostring(revisions.marketProvider or ""),
            tostring(revisions.buyRows or 0),
            tostring(revisions.itemMeta or 0),
            tostring(revisions.nowBucket or 0),
        }, "|")
    end

    local function candidateKey(context, tabId, extra)
        local revisions = revisionKey(context)
        if not revisions then
            return nil
        end
        local options = Deals:Options()
        return table.concat({
            tostring(tabId),
            revisions,
            tostring(type(Deals.DataRevision) == "function" and Deals:DataRevision() or 0),
            tostring(options.discount),
            tostring(options.maxAgeDays),
            tostring(options.qtyCap),
            tostring(options.allowFalling),
            Deals:DescribeFilter(Deals:GetFilter(tabId)),
            tostring(extra or ""),
        }, "|")
    end

    local function getUniverse(context)
        local key = revisionKey(context)
        if key and universeCache and universeCache.key == key then
            return universeCache.rows
        end
        local rows = context.getDealUniverse and context.getDealUniverse() or context.getBuyRows()
        if key then
            universeCache = { key = revisionKey(context) or key, rows = rows }
        end
        return rows
    end

    local function cachedRows(context, tabId, extra, build)
        local key = candidateKey(context, tabId, extra)
        if not key then
            local rows = build()
            counts[tabId] = #rows
            return rows
        end
        local cached = candidateCache[tabId]
        if cached and cached.key == key then
            counts[tabId] = #cached.rows
            return copyCachedRows(cached.rows)
        end
        local rows = build()
        candidateCache[tabId] = { key = candidateKey(context, tabId, extra) or key, rows = rows }
        counts[tabId] = #rows
        return copyCachedRows(rows)
    end

    handle:AddMainTab({
        id = "flip",
        name = "Flip",
        columns = FLIP_COLUMNS,
        defaultSort = { field = "profit", asc = false },
        hint = "Flip: F filter  ·  recent resale after undercut + 5% cut  ·  Enter opens in Buy  ·  visual B buys selected  ·  r refresh",
        emptyText = "No Flip candidates match. Scan with Auctionator or build recent history; press F to adjust filters.",
        filters = filterProvider("flip", "Flip Filters"),
        getFilter = function()
            return Deals:DescribeFilter(Deals:GetFilter("flip"))
        end,
        setFilter = function(expression)
            Deals:SetFilter("flip", expression)
        end,
        getRows = function(context)
            return cachedRows(context, "flip", nil, function()
                return filteredRows("flip", Deals:FlipCandidates(getUniverse(context), Deals:Options(), context.formatMoney))
            end)
        end,
    })

    handle:AddMainTab({
        id = "vendor",
        name = "Vendor",
        columns = VENDOR_COLUMNS,
        defaultSort = { field = "profit", asc = false },
        hint = "Vendor: F filter  ·  quote below NPC vendor value  ·  Enter opens in Buy  ·  visual B buys selected  ·  r refresh",
        emptyText = "No Vendor candidates match. Scan with Auctionator or search Buy; press F to adjust filters.",
        filters = filterProvider("vendor", "Vendor Filters"),
        getFilter = function()
            return Deals:DescribeFilter(Deals:GetFilter("vendor"))
        end,
        setFilter = function(expression)
            Deals:SetFilter("vendor", expression)
        end,
        getRows = function(context)
            return cachedRows(context, "vendor", nil, function()
                return filteredRows("vendor", Deals:VendorCandidates(getUniverse(context), Deals:Options(), context.formatMoney))
            end)
        end,
    })

    handle:AddMainTab({
        id = "disenchant",
        name = "Disenchant",
        columns = DISENCHANT_COLUMNS,
        defaultSort = { field = "profit", asc = false },
        hint = "Disenchant: F filter  ·  conservative material value after 5% cut  ·  Enter opens in Buy  ·  visual B buys selected  ·  r refresh",
        emptyText = "No Disenchant candidates match. Auctionator/history needs fresh material prices and eligible armor/weapon quotes; press F to adjust filters.",
        filters = filterProvider("disenchant", "Disenchant Filters"),
        getFilter = function()
            return Deals:DescribeFilter(Deals:GetFilter("disenchant"))
        end,
        setFilter = function(expression)
            Deals:SetFilter("disenchant", expression)
        end,
        getRows = function(context)
            local skill = enchantingSkill()
            return cachedRows(context, "disenchant", "skill=" .. tostring(skill), function()
                local rows = Disenchant:Candidates(getUniverse(context), Deals:Options(), context.formatMoney, skill)
                return filteredRows("disenchant", rows)
            end)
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
            Deals:DescribeFilter(Deals:GetFilter("flip")),
            Deals:DescribeFilter(Deals:GetFilter("vendor")),
            Deals:DescribeFilter(Deals:GetFilter("disenchant"))
        )
    end)
end

Deals:Init()
register()
