local ADDON_NAME, ns = ...

local Deals = ns.Deals
local PLUGIN_ID = "actionhouse.deal-finder"
local counts = { flip = 0, vendor = 0 }

local FLIP_COLUMNS = {
    { key = "index", label = "#", width = 0.06, align = "RIGHT" },
    { key = "name", label = "ITEM", width = 0.33, align = "LEFT" },
    { key = "qty", label = "QTY", width = 0.07, align = "RIGHT" },
    { key = "buy", label = "BUY", width = 0.14, align = "RIGHT" },
    { key = "typical", label = "TYPICAL", width = 0.14, align = "RIGHT" },
    { key = "pct", label = "DISC", width = 0.08, align = "RIGHT" },
    { key = "profit", label = "EST PROFIT", width = 0.18, align = "RIGHT" },
}

local VENDOR_COLUMNS = {
    { key = "index", label = "#", width = 0.06, align = "RIGHT" },
    { key = "name", label = "ITEM", width = 0.37, align = "LEFT" },
    { key = "qty", label = "QTY", width = 0.08, align = "RIGHT" },
    { key = "buy", label = "BUY", width = 0.15, align = "RIGHT" },
    { key = "vendor", label = "VENDOR", width = 0.15, align = "RIGHT" },
    { key = "profit", label = "EST PROFIT", width = 0.19, align = "RIGHT" },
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
                    description = "Minimum percent below the 30-day typical price for Flip candidates, with positive net profit after the 5% auction-house cut.",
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
            },
        },
    })
    if not handle then
        return
    end

    handle:AddMainTab({
        id = "flip",
        name = "Flip",
        after = "buy",
        columns = FLIP_COLUMNS,
        defaultSort = { field = "profit", asc = false },
        hint = "Flip: est profit after 5% cut  ·  Enter opens item in Buy  ·  r refresh",
        emptyText = "No Flip candidates. Search Buy first and build price history with at least 3 samples.",
        getRows = function(context)
            local rows = Deals:FlipCandidates(context.getBuyRows(), Deals:GetFlipDiscount(), context.formatMoney)
            counts.flip = #rows
            return rows
        end,
    })

    handle:AddMainTab({
        id = "vendor",
        name = "Vendor",
        after = "buy",
        columns = VENDOR_COLUMNS,
        defaultSort = { field = "profit", asc = false },
        hint = "Vendor: auction price below NPC vendor value  ·  Enter opens item in Buy  ·  r refresh",
        emptyText = "No Vendor candidates. Search Buy first; only items priced below their NPC vendor value appear here.",
        getRows = function(context)
            local rows = Deals:VendorCandidates(context.getBuyRows(), context.formatMoney)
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
