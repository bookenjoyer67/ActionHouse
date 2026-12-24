local ADDON_NAME, ns = ...

local Deals = ns.Deals
local PLUGIN_ID = "actionhouse.deal-finder"
local counts = { flip = 0, vendor = 0 }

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

    handle:AddMainTab({
        id = "flip",
        name = "Flip",
        columns = FLIP_COLUMNS,
        defaultSort = { field = "profit", asc = false },
        hint = "Flip: recent resale after undercut + 5% cut  ·  Enter opens item in Buy  ·  r refresh",
        emptyText = "No Flip candidates. Scan with Auctionator or build recent price history, then refresh.",
        getRows = function(context)
            local universe = context.getDealUniverse and context.getDealUniverse() or context.getBuyRows()
            local rows = Deals:FlipCandidates(universe, Deals:Options(), context.formatMoney)
            counts.flip = #rows
            return rows
        end,
    })

    handle:AddMainTab({
        id = "vendor",
        name = "Vendor",
        columns = VENDOR_COLUMNS,
        defaultSort = { field = "profit", asc = false },
        hint = "Vendor: quote below NPC vendor value  ·  Enter opens item in Buy  ·  r refresh",
        emptyText = "No Vendor candidates with fresh quotes below NPC vendor value. Scan with Auctionator or search Buy, then refresh.",
        getRows = function(context)
            local universe = context.getDealUniverse and context.getDealUniverse() or context.getBuyRows()
            local rows = Deals:VendorCandidates(universe, Deals:Options(), context.formatMoney)
            counts.vendor = #rows
            return rows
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

    handle:AddStatusLines(function()
        return string.format(
            "flip threshold: %d%%; flip rows: %d; vendor rows: %d",
            Deals:GetFlipDiscount(),
            counts.flip,
            counts.vendor
        )
    end)
end

Deals:Init()
register()
