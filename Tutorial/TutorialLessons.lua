local ADDON_NAME, ns = ...


local TutorialLessons = {}
ns.TutorialLessons = TutorialLessons

local CORE_ID = "core"

local function textHasContent(value)
    return tostring(value or ""):match("%S") ~= nil
end

local RULES = {
    move = function(event)
        return event.name == "cursor_moved" and (tonumber(event.delta) or 0) > 0
    end,
    search = function(event)
        return event.name == "search_submitted" and event.tab == "buy" and textHasContent(event.text)
    end,
    buy = function(event)
        return event.name == "confirm_resolved"
            and event.accepted == true
            and event.action == "buy"
            and event.source == "demo"
    end,
    sell = function(event)
        return event.name == "confirm_resolved"
            and event.accepted == true
            and event.action == "post"
            and event.source == "demo"
    end,
    decline_cancel = function(event)
        return event.name == "confirm_resolved"
            and event.accepted == false
            and event.action == "cancel"
            and event.source == "demo"
    end,
    bids = function(event)
        return event.name == "tab_changed" and event.tab == "bids"
    end,
    help = function(event)
        return event.name == "help_closed"
    end,
    command = function(event)
        return event.name == "command_ran" and event.command == "version" and event.ok == true
    end,
    visual = function(event)
        return event.name == "confirm_resolved"
            and event.accepted == true
            and event.visual == true
            and event.action == "buy"
            and (tonumber(event.lots) or 0) >= 2
            and event.source == "demo"
    end,
    theme = function(event)
        return event.name == "theme_applied" and textHasContent(event.theme)
    end,
    history = function(event)
        return event.name == "history_closed"
    end,
    status = function(event)
        return event.name == "command_ran" and event.command == "status" and event.ok == true
    end,
}

local LESSONS = {
    {
        id = CORE_ID,
        title = "Getting around",
        shortTitle = "Basics",
        summary = "Navigation, mouse controls, search, filters, buying, visual mode, selling, owned auctions, and commands.",
        tab = "buy",
        steps = {
            {
                id = "move",
                title = "Move around",
                text = "The list is driven from the keyboard. Use j and k to move down and up. Counts work too: 3j moves three rows. You can also left-click a row to select it.",
                action = "Press j to move down at least one row.",
                hint = "With the list focused, press j (or Down).",
                target = "list",
                rule = RULES.move,
            },
            {
                id = "mouse",
                title = "Mouse and back",
                text = "Left-click selects a row and right-click runs the row's main action. Press v (or V) for visual mode, or drag across rows with the mouse. Middle-click goes back like Backspace. Buttons and Sell form fields are clickable too.",
                info = true,
                target = "list",
            },
            {
                id = "search",
                title = "Find an item",
                text = "Press / to search. Type copper and press Enter to filter the demo items. In live Buy, / also accepts @class or @class/subclass searches, quoted names or item IDs, and @clear.",
                action = "Open / and submit a non-empty search.",
                hint = "Press /, type copper, then press Enter.",
                target = "search",
                rule = RULES.search,
            },
            {
                id = "filters",
                title = "Filter live searches",
                text = "In live Buy, try @weapon/sword copper to combine a category with text, or run F (or :filters) for level, Uncollected, Usable, and rarity filters. In Filters, a applies, c clears, and Esc cancels; active filters appear in the search bar.",
                info = true,
                target = "search",
            },
            {
                id = "buy",
                title = "Buy and confirm",
                text = "B buys the selected row and opens a live quantity prompt. Commodity buys purchase the requested quantity from the market; item buyouts buy from the selected price one auction at a time, each with its own y confirmation. Use b to bid and Enter, o, or Space for the primary action; right-click also runs it. Live purchases are always confirmed.",
                action = "Press B, then press y in the confirmation. This is a simulated demo purchase.",
                hint = "Select Copper Ore, press B, then y.",
                target = "list",
                rule = RULES.buy,
            },
            {
                id = "visual_start",
                title = "Start a visual selection",
                text = "Visual mode selects a range of rows. Press v or V, or drag across rows with the mouse. The cursor gets an accent bar and every selected row is tinted.",
                action = "Press v to start visual mode.",
                hint = "Press v.",
                target = "list",
                rule = function(event)
                    return event.name == "visual_started"
                end,
            },
            {
                id = "visual_buy",
                title = "Extend and buy selected lots",
                text = "j and k extend the selection. With Buy rows selected, b, B, Enter, o, or Space buys all selected price lots, cheapest first. Normal item buys stay in one price bucket; visual item buys skip the quantity prompt and take every available item in the selected rows, but each auction still gets its own y confirmation. In Sell, p or Enter posts selected stacks together.",
                action = "Press j to select at least two rows, then press b and confirm with y.",
                hint = "Press j, then b, then y.",
                target = "list",
                rule = RULES.visual,
            },
            {
                id = "inspect",
                title = "Inspect and compare",
                text = "Hold Shift to show Blizzard's item comparison for the cursor row, not the hovered row. In live Buy, the VAL column compares each item with its 30-day typical lowest price when available; :sort value puts the biggest discounts first, and :set lens=off hides the column.",
                info = true,
                target = "list",
            },
            {
                id = "sell",
                title = "Sell from your bags",
                text = "Sell lists auctionable bag items. Enter, o, p, or Space opens the posting form; in visual mode, p or Enter posts selected stacks together. Click fields or duration choices, or use j/k, i/e, and h/l; durations are 2h, 8h, and 24h.",
                action = "Press Tab to reach Sell, select a bag stack, press Enter (or o, p, or Space), then y.",
                hint = "Press Tab, then Enter/p on a bag stack, then y.",
                target = "tabs:sell",
                rule = RULES.sell,
            },
            {
                id = "owned",
                title = "Owned auctions",
                text = "Owned shows your active, sold, and expired auctions. The MARKET column checks live buckets against your own listings, with a compact market-scan progress strip in the status bar that pauses while the auction house is busy: competitive when another seller matches your price, undercut when another seller is cheaper, or best deals anywhere when nobody is at or below you; row details show the compared price and check age. Enter, Space, x, Delete, or right-click cancels; in visual mode, Enter, Space, or x cancels the selected range one listing at a time, and a count such as 3x cancels three. Live cancels use Blizzard's CANCEL_AUCTION popup: y/Y confirms and n/N/Esc declines. In this demo, ActionHouse's confirmation stands in for that popup. Sold and expired items are collected at the mailbox.",
                action = "Press Tab to reach Owned, press x, then press n to decline the cancellation.",
                hint = "Press Tab to Owned, select an active auction, press x, then n.",
                target = "tabs:owned",
                rule = RULES.decline_cancel,
            },
            {
                id = "bids",
                title = "Bids",
                text = "Bids lists auctions you have bid on. Enter, b, o, or Space raises a bid; B buys out when the auction has a buyout.",
                action = "Press Tab to open the Bids tab.",
                hint = "Press Tab until Bids is active.",
                target = "tabs:bids",
                rule = RULES.bids,
            },
            {
                id = "help",
                title = "Help is always one key away",
                text = "The ? key opens the full keymap and command reference from any normal screen, including the Take the tour button.",
                action = "Press ?, then close help with q or Esc.",
                hint = "Press ?, then q (or Esc).",
                target = "tabs",
                rule = RULES.help,
            },
            {
                id = "command",
                title = "Commands cover the rest",
                text = "Press : to open the command line. Commands have completion and history, just like search.",
                action = "Press :, type version, and press Enter.",
                hint = "Press :, type version, then press Enter.",
                target = "status",
                rule = RULES.command,
            },
        },
        completeText = "You know the essentials. Press ? at any time for the full keymap, and run :tutorial to replay any lesson.",
    },
    {
        id = "themes",
        title = "Themes and customization",
        shortTitle = "Themes",
        summary = "Open the theme picker with :theme and apply a theme of your choice.",
        tab = "buy",
        steps = {
            {
                id = "preview",
                title = "Choose a theme",
                text = "ActionHouse ships with many themes. :theme opens the theme picker, where j/k previews a palette and Enter applies it. :theme <name> switches directly, and :theme create makes your own.",
                action = "Press :, run theme, then choose a theme with j/k and press Enter to apply it.",
                hint = "Press :, type theme, press Enter; choose with j/k, then press Enter.",
                target = "status",
                rule = RULES.theme,
            },
        },
        completeText = "Your selected theme is now applied. Run :theme to change it again, :theme create <name> to make a custom theme, or :theme slots to see editable colors.",
    },
    {
        id = "history",
        title = "Favorites and price history",
        shortTitle = "History and favorites",
        summary = "Mark items you watch and inspect recorded price samples.",
        tab = "buy",
        steps = {
            {
                id = "favorites",
                title = "Favorites",
                text = "Press f on a Buy or Upgrades item to toggle its favorite star. :favorites searches your favorite items. Favorites belong to the live auction house, so they are read-only in the demo.",
                info = true,
                target = "list",
            },
            {
                id = "history",
                title = "Inspect price history",
                text = "ActionHouse records prices when you view lots and after Auctionator scans, and can import Auctionator's daily history. :history opens the selected item's chart and trend summary; :auctionator history imports one item.",
                action = "Press : and run history. Close the panel with Esc or q.",
                hint = "Press :, run history, then press Esc.",
                target = "list",
                rule = RULES.history,
            },
        },
        completeText = "Use :history [itemID|name] to open any tracked item, and :history clear to remove samples.",
    },
    {
        id = "power",
        title = "Settings and diagnostics",
        shortTitle = "Settings and diagnostics",
        summary = "Tune preferences and check the client when something looks wrong.",
        tab = "buy",
        steps = {
            {
                id = "status",
                title = "Check status",
                text = ":status prints the addon version, auction state, throttle state, and UI mode. It is the first thing to run when something looks wrong.",
                action = "Press : and run status.",
                hint = "Press :, type status, then press Enter.",
                target = "status",
                rule = RULES.status,
            },
            {
                id = "more",
                title = "More commands",
                text = "Settings and Plugins are separate buttons and panels; :settings opens ActionHouse, plugin management, and plugin settings, while :plugins opens plugin pages. Disable or enable plugins from Settings > Plugins or with :plugins disable/enable. :want <item> <= <price> and :wants track targets; :kit plans a shopping list and :kit run guides checkout; :rules lists posting rules and . repeats the last buy or post. Cheap Upgrades is a Plugins page when the ActionHouse: Cheap Upgrades plugin addon, Cheap Upgrades, and ActionHouse are enabled. The ActionHouse: Deal Finder plugin addon adds Flip, Vendor, and Disenchant main tabs using live Buy, Auctionator scan, and price-history quotes; open them with :flip, :vendor, or :disenchant, press F on a deal tab for its persistent filter panel (same A/C/Esc controls as Buy Filters; :filter expressions also work, for example cat=materials profit>=1g), and tune Flip with :set flipdiscount=5-90, :set flipmaxage=1-30, :set flipqty=1-1000, and :set flipfalling=on|off. :scan controls Auctionator scans when the ActionHouse: Auctionator addon is enabled, and :auctionator opens Auctionator, shares shopping lists, and imports price history.",
                info = true,
                target = "status",
            },
        },
        completeText = "Run :help for the full command list, or /ahv status from chat for diagnostics.",
    },
}

local LESSON_BY_ID = {}
for index, lesson in ipairs(LESSONS) do
    lesson.index = index
    LESSON_BY_ID[lesson.id] = lesson
end

TutorialLessons.CORE_ID = CORE_ID
TutorialLessons.LESSONS = LESSONS
TutorialLessons.LESSONS_BY_ID = LESSON_BY_ID
