local ADDON_NAME, ns = ...
local Help = {}
Help.__index = Help

ns.UI = ns.UI or {}
ns.UI.Help = Help

local MAX_LINES = 32
local LINE_HEIGHT = 16
local COLORS = ns.Theme:Current()

local LINES = {
    "ActionHouse — Vim-mode auction house for WoW Forever",
    "",
    "MODES",
    "  NORMAL   navigation and actions",
    "  INSERT   search, filter, commands, form fields",
    "  SELLFORM edit a posting form",
    "  VISUAL   select rows (v/V; cursor has accent bar, visual has tint + bar)",
    "  COMMAND  : command line",
    "  BOARD    targets / kits: j k / s w move, Enter act, r refresh/run, e edit, d delete",
    "  CONFIRM  y, Enter, Space, A, or Confirm accepts; n/Esc, B, or Cancel cancels",
    "",
    "NAVIGATION",
    "  j k / s w       down / up (count works: 5j; unbind movement keys to use s w)",
    "  gg G Home End   first / last (5G = row 5)",
    "  Ctrl-d Ctrl-u   half page",
    "  Ctrl-f Ctrl-b   full page",
    "  H M L           top / middle / bottom of the screen",
    "  gutter          cursor row shows its absolute line; others show distance",
    "  gt gT Tab S-Tab next / previous tab (h l / a d also work)",
    "  /               search Buy, filter Sell/Owned/Bids",
    "                  grey suffix previews a recent search; Tab accepts",
    "                  Shift-Tab restores the previous prefix",
    "  :               command line; grey suffix previews recent commands",
    "                  Tab accepts / completes; Shift-Tab restores prefix",
    "  n N             next / previous match",
    "  * #             search the selected item name",
    "  m               load more Buy results",
    "  Backspace       back; Esc closes only the Sell form; twice quickly closes buy qty",
    "  Esc             back out of topmost prompt/panel/editor; never quits ActionHouse",
    "  q / Q / :q      quit ActionHouse and close the auction house (Esc does not)",
    "  A               search the selected item in Auctionator (when installed)",
    "  .               repeat the last buy or post rule (count overrides qty)",
    "  Ctrl-= Ctrl--   zoom in / out (50-200%; Ctrl-wheel also zooms; saved)",
    "",
    "GAMEPAD",
    "  D-pad up/down   move rows (hold to repeat)",
    "  D-pad left/right previous / next tab",
    "  A / Cross       accept, open, submit a prompt",
    "  B / Circle      back: close panel/prompt or return from detail",
    "  View/Back       same as B / Circle",
    "  Start/Menu      exit ActionHouse (title bar Back / Exit also clickable)",
    "  X / Square      toggle visual mode",
    "  Y / Triangle    b action (bid, or buy in visual mode)",
    "  LB / RB         previous / next tab; LT / RT page up / down",
    "  qty / number    left/right adjusts the value without typing",
    "  free text       search, commands, and names still need the keyboard",
    "  protected popups  A confirms, B cancels (same protected path as y)",
    "",
    "MOUSE",
    "  left click      select a row",
    "  left drag       drag across rows to enter visual mode",
    "  right click     Buy open/buy, Sell post, Owned cancel",
    "                  (clicked row or active visual selection)",
    "  middle click    back (same as Backspace); cancels a prompt",
    "  mouse wheel     scroll lists; Ctrl-wheel adjusts text size",
    "  buttons         click Confirm/Cancel or Sell Post/Close",
    "",
    "LIVE BUY",
    "  /               server search; Tab completes items/@paths; corner box follows",
    "  @               category path from the Blizzard tree, then text",
    "  @armor/mail/feet boots   mail boots + text search",
    "  @armor/mail/boots        boots alias for the Feet slot",
    "  @clear          clear the category and keep the text search",
    "  F :filters      edit level range, Uncollected, Usable, rarity filters",
    "                  mouse/wheel or +/- level, right-click toggles, Apply/Clear buttons",
    "                  A applies staged changes, C clears, Esc closes; Enter edits exactly",
    '  "Name"          exact item name search (native exact-match filter)',
    '  "2770"          quoted item ID/link opens that exact item\'s lots',
    "  Enter o Space   drill into a search row",
    "  B               buy out an item; opens a quantity prompt (Enter/Space accepts; Esc/middle click cancels)",
    "                  commodity defaults to available at that price (buyqty)",
    "                  item defaults to 1 and buys only that buyout price",
    "  v / V then b/B  buy selected commodity lots or item auctions together",
    "                  item auctions buy all selected quantities without a qty prompt",
    "  f               toggle favorite on the selected Buy/Upgrades item",
    "  :favorites      search your favorite items",
    "  b               bid on an item auction",
    "  :buy 20         buy 20 of a commodity directly",
    "  :buy 20 <item> <= <price>  capped commodity order; quote is rechecked",
    "                  against the ceiling before you confirm",
    "  VAL             relative to 30-day typical lowest price (if confident)",
    "                  :sort value orders discounts first; :set lens=off hides",
    "  :bid 5g         place a custom bid",
    "  m               request more results",
    "  Backspace       return from item detail",
    "  r R             re-run the current buying query",
    "  :b / :blizzard  hide ActionHouse and show Blizzard's AH",
    "",
    "SELL",
    "  p Enter Space   open the posting form for the selected bag item",
    "  v / V then p/Enter/Space  post selected stacks of the same item together",
    "                  Quantity is the total items across selected stacks",
    "  j k / s w Tab   move between form fields (or click a field)",
    "  h l / a d       change duration or move between gold / silver / copper",
    "  + = -           adjust selected field or price value by 1 unit",
    "                  (wheel over a field or price value works too)",
    "  i e / click     type quantity or a price value directly",
    "                  Tab saves and moves g > s > c (wraps); Enter saves + exits;",
    "                  Esc discards; input starts at the hovered price value",
    "  Enter p Space / Post  post the form immediately (or click Post Auction)",
    "                  posting shows a progress bar per stack and locks input",
    "  Esc (posting)   cancel remaining multi-sell stacks",
    "  :price          retry the lowest-listing price lookup",
    "  :post <qty> <item> [under <amt>|match|at <price>] [2h|8h|24h]",
    "                  stage a ruled commodity post; Enter still submits",
    "  :rules [forget <item>|clear]  remembered duration + relative rule",
    "  price fallback  uses Auctionator's last low when a live quote is absent",
    "  ActionHouse: Auctionator addon supplies Auctionator prices, scans and lists;",
    "  uncheck it in the AddOns list to remove the integration completely",
    "  Esc             close the form and unlock the item",
    "  r               refresh the bag list",
    "",
    "OWNED",
    "  x Enter Space   cancel selected auction(s) (visual selection or Nx)",
    "  r               refresh owned auctions",
    "  sold/expired    collect at the mailbox",
    "",
    "BIDS",
    "  Enter b Space   raise the selected bid",
    "  B               buyout the selected bid when a buyout exists",
    "  r               refresh bids",
    "",
    "SETTINGS AND PLUGINS",
    "  Settings button / :settings  open ActionHouse + plugin settings",
    "  Plugins button / :plugins    open plugin pages in a separate panel",
    "  h l / [ ] / Tab      switch sidebar pages inside the open panel",
    "  j k Enter Right Left move/edit; - = adjust numbers; { } section jump; / find setting",
    "  mouse wheel scrolls; wheel/right-click on a value box changes only that value",
    "  Esc                  close the open panel",
    "  Neither panel is in Buy/Sell/Owned/Bids or reached with h l / gt gT.",
    "  Settings > Plugins enables/disables plugins; disabled plugins receive no callbacks.",
    "  Plugins with settings add a named Settings tab; plugin pages stay in Plugins.",
    "",
    "CHEAP UPGRADES PLUGIN ADDON",
    "  Enter o Space   search the selected upgrade in Buy",
    "  f               toggle favorite for the selected upgrade",
    "  r               re-read CheapUpgrades results",
    "  > <             cycle or reverse the sort",
    "  Scan from /cu first; ActionHouse does not run scans.",
    "  Uncheck ActionHouse_CheapUpgrades in the AddOns list to disable it completely.",
    "",
    "DEAL FINDER PLUGIN ADDON",
    "  Flip tab          recent resale minus 1c undercut + 5% cut; stale/falling excluded",
    "  Vendor tab        fresh quote below NPC vendor value across Buy/Auctionator/history",
    "  Disenchant tab    standard Classic minimum material yields after 5% cut",
    "  :flip / :flips    open Flip   :vendor  open Vendor   :disenchant / :de  open DE",
    "  F                 per-tab filter panel (same controls as Buy Filters; A apply, C clear, Esc close)",
    "  :filter <expr>    shortcut: cat=materials src=buy profit>=1g disc>=25 qty>=20 age<=2",
    "  Enter / right-click opens selected item in Buy; r refreshes the deal tab",
    "  v / V then b/B/Enter/Space or right-click queues selected rows; y confirms each buy",
    "  :set flipdiscount=5-90  :set flipmaxage=1-30  :set flipqty=1-1000  :set flipfalling=on|off",
    "  Uncheck ActionHouse_DealFinder in the AddOns list to disable it completely.",
    "",
    "COMMANDS",
    "  :tutorial [start [lesson]|stop|reset|status]  account-wide hands-on tour",
    "  :help  :demo [buy|sell|owned|bids]  :probe [live]",
    "  :probedump  :keytest  :toggle  :focus  :b / :blizzard  :q",
    "  :status  :mem [mark|gc]  :update [on|off]  :back  :refresh  :live  :more",
    "  :sell  :owned  :bids  :tab <name>  :settings  :upgrades  :flip  :vendor  :disenchant",
    "  :plugins [id]  :plugins list  :plugins enable|disable <id|name>",
    "  :search <text>  :clear  :filter <expr>  :filters [clear]",
    "  :sort <field> [asc|desc]  :set <key>=<value>",
    "  :buy [qty]  :bid [money]  :raise [money]",
    "  :post  :price  :cancel  :messages  :version  :favorites",
    "  :want <item> <= <price>  flag an item by unit-price ceiling (no quantity)",
    "  :wants  target board (r check, R check all, Enter/Space buy, e edit ceiling, d remove)",
    "  :kit add <name> <qty> <item> <= <price>  add a kit component",
    "  :kit <name>  :kit run <name>  :kit stop [name]  :kit budget/bags/remove/delete",
    "  :kit run preflights every component and asks y/n per purchase",
    "  :set lens=on|off  :set postrules=on|off  :set ator=on|off",
    "  :set buyqty=on|off  :set gags=on|off  :set ownedscan=on|off",
    "  :set autoscan=on|off  :set actionscan=on|off  :set periodicscan=on|off",
    "  :set scaninterval=5-1440  :set flipdiscount=5-90",
    "  :set text=50-200",
    "  :theme [name] (no name opens picker)",
    "  :theme create <name> [from <base>]  :theme set <name> <slot> <#hex>",
    "  :theme delete <name>  :theme slots",
    "  themes: midnight, parchment, highcontrast, nord, espresso,",
    "          catppuccin-*, dracula, gruvbox-dark, tokyo-night, rose-pine,",
    "          stormwind, orgrimmar, moonglade, icecrown, fel, molten-core,",
    "          flash-bang, sap, literally-me, kenergy, blade-runner-2049,",
    "          duskwood, ironforge, thunder-bluff, zandalar, elwynn, dalaran,",
    "          blackrock-spire, ungoro, murloc, hearthstone-inn,",
    "          kanagawa, everforest, solarized-light",
    "  :scan [incremental|replicate|status]  (Auctionator)",
    "  :auctionator [status|lists|import|export|history|sync|search|exact]",
    "  :auctionator import <list> [as <kit>] [markup <pct>]  share lists",
    "  :auctionator export <kit> [as <name>]  write an Auctionator list",
    "  :history [itemID|name|clear]  price history and trend panel",
    "",
    "DEMO MODE",
    "  /ahv demo opens fixtures and never touches the real AH.",
    "  Every buy/cancel/post asks y/n so the modal flow can be tested.",
    "",
    "CURRENT BUILD",
    "  Buy, Sell, Owned, and Bids are live; Deal Finder adds Flip and Vendor.",
    "  ActionHouse auto-opens on Buy; :blizzard returns to Blizzard.",
    "  Buy, bid, buyout, and cancel ask y/n first.",
    "  Sell posts immediately on Enter or Space; Blizzard may ask for confirmation.",
    "  Posts are one keypress; confirm Blizzard's dialog if it appears.",
    "  Sell prices auto-fill when auto-price is on (lowest listing minus 1c).",
}

function Help:New(parent)
    local self = setmetatable({}, Help)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -12)
    self.frame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -12, 12)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 70)
    self.frame:EnableMouse(true)
    self.frame:EnableMouseWheel(true)
    self.frame:SetScript("OnMouseWheel", function(_, delta)
        self:Scroll(delta > 0 and -3 or 3)
        if ns.UI then
            ns.UI:FocusKeys()
        end
    end)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])

    self.title = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontNormalLarge")
    self.title:SetPoint("TOPLEFT", 14, -12)
    self.title:SetText("ActionHouse Help")
    self.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])

    self.close = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.close:SetPoint("TOPRIGHT", -14, -14)
    self.close:SetText("q / Esc closes")
    self.close:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])

    self.lines = {}
    for index = 1, MAX_LINES do
        local line = ns.Fonts:Create(self.frame, "ARTWORK", "ChatFontNormal")
        line:SetPoint("TOPLEFT", 16, -40 - ((index - 1) * LINE_HEIGHT))
        line:SetPoint("TOPRIGHT", -16, -40 - ((index - 1) * LINE_HEIGHT))
        line:SetHeight(LINE_HEIGHT)
        line:SetJustifyH("LEFT")
        line:SetJustifyV("TOP")
        line:SetWordWrap(false)
        line:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
        self.lines[index] = line
    end

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", 16, 10)
    self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])

    self.tourButton = CreateFrame("Button", nil, self.frame)
    self.tourButton:SetSize(132, 22)
    self.tourButton:SetPoint("BOTTOMRIGHT", -16, 34)
    self.tourButton:EnableMouse(true)
    self.tourButton.bg = self.tourButton:CreateTexture(nil, "BACKGROUND")
    self.tourButton.bg:SetAllPoints()
    self.tourButton.bg:SetColorTexture(COLORS.tabActiveBg[1], COLORS.tabActiveBg[2], COLORS.tabActiveBg[3], 0.9)
    self.tourButton.label = ns.Fonts:Create(self.tourButton, "ARTWORK", "GameFontNormalSmall")
    self.tourButton.label:SetAllPoints()
    self.tourButton.label:SetJustifyH("CENTER")
    self.tourButton.label:SetText("Take the tour")
    self.tourButton:SetScript("OnClick", function()
        self:Hide()
        if ns.Tutorial then
            ns.Tutorial:OpenHub()
        end
    end)

    self.scroll = 1
    self.visibleLines = MAX_LINES
    self:Layout()
    return self
end

function Help:IsShown()
    return self.frame and self.frame:IsShown()
end

function Help:Layout()
    if not self.frame then
        return
    end
    local scale = function(value)
        return ns.Fonts:Scale(value)
    end
    local lineHeight = scale(LINE_HEIGHT)
    local top = scale(40)
    local bottomReserve = scale(56)
    local height = self.frame:GetHeight() or 0
    local availableLines = 24
    if height and height > 0 then
        availableLines = math.floor((height - top - bottomReserve) / lineHeight)
    end
    self.visibleLines = math.max(1, math.min(MAX_LINES, availableLines))

    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", scale(14), -scale(12))
    self.close:ClearAllPoints()
    self.close:SetPoint("TOPRIGHT", -scale(14), -scale(14))
    for index, line in ipairs(self.lines) do
        local y = -(top + (index - 1) * lineHeight)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", scale(16), y)
        line:SetPoint("TOPRIGHT", -scale(16), y)
        line:SetHeight(lineHeight)
    end
    self.footer:ClearAllPoints()
    self.footer:SetPoint("BOTTOMLEFT", scale(16), scale(10))
    if self.tourButton then
        self.tourButton:SetSize(scale(132), scale(22))
        self.tourButton:ClearAllPoints()
        self.tourButton:SetPoint("BOTTOMRIGHT", -scale(16), scale(34))
    end
end

function Help:Render()
    local visible = self.visibleLines or MAX_LINES
    local maxScroll = math.max(1, #LINES - visible + 1)
    if self.scroll > maxScroll then
        self.scroll = maxScroll
    end
    if self.scroll < 1 then
        self.scroll = 1
    end

    for index = 1, MAX_LINES do
        local line = self.lines[index]
        if index <= visible then
            local text = LINES[self.scroll + index - 1] or ""
            line:SetText(text)
            if text:match("^%u") and not text:match("^ActionHouse") then
                line:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
            elseif text:match("^%s%s") then
                line:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
            else
                line:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
            end
            line:Show()
        else
            line:SetText("")
            line:Hide()
        end
    end

    self.footer:SetText(string.format("%d/%d  j/k/w/s or wheel scroll  q close", self.scroll, maxScroll))
end

function Help:ApplyTheme()
    if not self.frame then
        return
    end
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    self.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    self.close:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
    self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
    if self.tourButton then
        self.tourButton.bg:SetColorTexture(COLORS.tabActiveBg[1], COLORS.tabActiveBg[2], COLORS.tabActiveBg[3], 0.9)
        self.tourButton.label:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    end
    if self.scroll then
        self:Render()
    end
end

function Help:Show()
    self.scroll = 1
    self:Layout()
    self:Render()
    self.frame:Show()
    if ns.UI then
        self.previousMode = ns.UI.state.mode
        ns.UI.state.mode = "HELP"
        ns.UI:UpdateStatus()
    end
    if ns.Tutorial then
        ns.Tutorial:Notify("help_shown")
    end
end

function Help:Hide()
    self.frame:Hide()
    if ns.UI then
        if ns.UI.state.mode == "HELP" then
            local returnMode = self.previousMode
            if returnMode == nil or returnMode == "HELP" then
                returnMode = "NORMAL"
            end
            ns.UI.state.mode = returnMode
        end
        self.previousMode = nil
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
    if ns.Tutorial then
        ns.Tutorial:Notify("help_closed")
    end
end

function Help:Scroll(delta)
    self.scroll = self.scroll + (delta or 1)
    self:Render()
end

function Help:Key(token)
    if token == "Esc" or token == "q" or token == "Q" or token == "?" then
        self:Hide()
    elseif token == "j" or token == "s" or token == "Down" then
        self:Scroll(1)
    elseif token == "k" or token == "w" or token == "Up" then
        self:Scroll(-1)
    elseif token == "C-d" or token == "PageDown" then
        self:Scroll(8)
    elseif token == "C-u" or token == "PageUp" then
        self:Scroll(-8)
    elseif token == "g" then
        self.scroll = 1
        self:Render()
    elseif token == "G" then
        self.scroll = math.max(1, #LINES - (self.visibleLines or MAX_LINES) + 1)
        self:Render()
    elseif token == ":" then
        self:Hide()
        ns.UI:OpenCommand()
    elseif token == "/" then
        self:Hide()
        ns.UI:OpenSearch()
    end
    return true
end
