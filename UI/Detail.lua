local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local internal = UI.internal or {}
UI.internal = internal

local COLORS = ns.Theme:Current()

local buttonStyleCache = setmetatable({}, { __mode = "k" })

local DETAIL_FIELDS = {
    "name",
    "level",
    "qty",
    "kind",
    "price",
    "buyout",
    "seller",
    "status",
    "marketDetail",
    "view",
    "bag",
    "slot",
    "available",
    "cancelCost",
    "bidder",
    "minBid",
    "specFullText",
    "upgradeText",
    "reqLevel",
    "cost",
    "sell",
    "valueDetail",
    "itemID",
    "itemLink",
    "itemKey",
}

local MODE_COLORS = {
    NORMAL = COLORS.text,
    VISUAL = COLORS.purple,
    INSERT = COLORS.green,
    SELLFORM = COLORS.green,
    CONFIRM = COLORS.gold,
    HELP = COLORS.green,
    THEME = COLORS.gold,
    HISTORY = COLORS.gold,
    BOARD = COLORS.gold,
    FILTERS = COLORS.gold,
    SETTINGS = COLORS.gold,
    PLUGINS = COLORS.gold,
    TUTORIAL = COLORS.gold,
}

local setColor = ns.SetTextColor

local function styleToggleButton(button, active)
    if not button or not button.bg or not button.text then
        return
    end
    local bg = active and COLORS.tabActiveBg or COLORS.tabInactiveBg
    local textColor = active and COLORS.gold or COLORS.dim
    local cache = buttonStyleCache[button]
    if not cache then
        cache = {}
        buttonStyleCache[button] = cache
    end
    if
        cache.active ~= active
        or cache[1] ~= bg[1]
        or cache[2] ~= bg[2]
        or cache[3] ~= bg[3]
        or cache[4] ~= bg[4]
        or cache.tr ~= textColor[1]
        or cache.tg ~= textColor[2]
        or cache.tb ~= textColor[3]
    then
        button.bg:SetColorTexture(bg[1], bg[2], bg[3], bg[4])
        setColor(button.text, textColor)
        cache.active = active
        cache[1], cache[2], cache[3], cache[4] = bg[1], bg[2], bg[3], bg[4]
        cache.tr, cache.tg, cache.tb = textColor[1], textColor[2], textColor[3]
    end
end

local function safeMoney()
    local ok, money = pcall(GetMoney)
    if ok and type(money) == "number" then
        return money
    end
    return 0
end

internal.styleToggleButton = styleToggleButton

function UI:RefreshDetails()
    if self.shiftCompareState then
        self:UpdateShiftComparison()
    end
    if not self.detail then
        return
    end
    local row = self.state:GetSelected()
    if not row then
        self.detailMemo = nil
        local pluginTab = self:GetPluginTab(self.state.tab)
        local noRows = pluginTab and pluginTab.emptyText ~= "" and pluginTab.emptyText or "No rows."
        if self.detailText ~= noRows then
            self.detailText = noRows
            self.detail:SetText(noRows)
        end
        setColor(self.detail, COLORS.dim)
        return
    end
    if row.view == "owned" and ns.Manage and ns.Manage.EnsureCancelInfo then
        ns.Manage:EnsureCancelInfo(row)
    end
    local demo = self.state.demo and true or false
    local historyRevision = ns.History and type(ns.History.Revision) == "function" and ns.History:Revision() or 0
    local historyBucket = ns.History and type(ns.History.Now) == "function"
            and math.floor(ns.History:Now() / 60)
        or 0
    local auctionatorRevision = ns.Market and type(ns.Market.Revision) == "function" and ns.Market:Revision() or 0
    local memo = self.detailMemo
    local sameDetail = memo
        and memo.row == row
        and memo.demo == demo
        and memo.historyRevision == historyRevision
        and memo.historyBucket == historyBucket
        and memo.auctionatorRevision == auctionatorRevision
    if sameDetail then
        local values = memo.values
        for index, field in ipairs(DETAIL_FIELDS) do
            if values[index] ~= row[field] then
                sameDetail = false
                break
            end
        end
    end
    if sameDetail then
        setColor(self.detail, COLORS.text)
        return
    end

    local bits = {}
    bits[#bits + 1] = row.name or "?"
    if row.level and row.level > 0 then
        bits[#bits + 1] = "lvl " .. row.level
    end
    if row.qty and row.qty > 0 then
        bits[#bits + 1] = "qty " .. row.qty
    end
    if row.kind then
        bits[#bits + 1] = row.kind
    end
    if row.price and row.price > 0 then
        bits[#bits + 1] = "price " .. ns.Money.Format(row.price)
    end
    if row.buyout and row.buyout > 0 then
        bits[#bits + 1] = "buyout " .. ns.Money.Format(row.buyout)
    end
    if row.seller and row.seller ~= "" then
        bits[#bits + 1] = row.seller
    end
    if row.status and row.status ~= "active" then
        bits[#bits + 1] = row.status
    end
    if row.marketDetail and row.marketDetail ~= "" then
        bits[#bits + 1] = row.marketDetail
    end
    if row.view == "sell" then
        bits[#bits + 1] = string.format("bag %s slot %s", tostring(row.bag), tostring(row.slot))
        if row.available then
            bits[#bits + 1] = "available " .. tostring(row.available)
        end
    elseif row.view == "owned" then
        if row.cancelCost then
            bits[#bits + 1] = "cancel fee " .. ns.Money.Format(row.cancelCost)
        end
        if row.bidder and row.bidder ~= "" then
            bits[#bits + 1] = "bidder " .. tostring(row.bidder)
        end
    elseif row.view == "bids" then
        if row.minBid and row.minBid > 0 then
            bits[#bits + 1] = "next bid " .. ns.Money.Format(row.minBid)
        end
    elseif row.view == "upgrade" then
        if row.specFullText and row.specFullText ~= "" then
            bits[#bits + 1] = "spec " .. row.specFullText
        end
        if row.slot and row.slot ~= "" then
            bits[#bits + 1] = row.slot
        end
        if row.upgradeText and row.upgradeText ~= "" then
            bits[#bits + 1] = row.upgradeText
        end
        if row.reqLevel and row.reqLevel > 0 then
            bits[#bits + 1] = "req " .. tostring(row.reqLevel)
        end
        if row.cost and row.price and row.cost ~= row.price then
            bits[#bits + 1] = "cost " .. ns.Money.Format(row.cost)
        end
        if row.sell and row.sell > 0 then
            bits[#bits + 1] = "vendor " .. ns.Money.Format(row.sell)
        end
    end
    if row.valueDetail and row.valueDetail ~= "" then
        bits[#bits + 1] = row.valueDetail
    end
    if ns.UI.HistoryPanel and type(ns.UI.HistoryPanel.SummaryForRow) == "function" then
        local historyText = ns.UI.HistoryPanel.SummaryForRow(row, historyRevision, historyBucket)
        if historyText ~= "" then
            bits[#bits + 1] = historyText
        end
    end
    if
        not self.state.demo
        and row.itemID
        and ns.Market
        and type(ns.Market.Price) == "function"
    then
        local revision = ns.Market:Revision()
        if
            row.__detailAuctionatorRevision ~= revision
            or row.__detailAuctionatorID ~= row.itemID
            or row.__detailAuctionatorLink ~= row.itemLink
            or row.__detailAuctionatorKey ~= row.itemKey
        then
            local info = ns.Market:Price(row.itemID, {
                itemKey = row.itemKey,
                itemLink = row.itemLink,
                name = row.name,
            })
            row.__detailAuctionatorLabel = info and ns.Market:Label(info) or false
            row.__detailAuctionatorRevision = revision
            row.__detailAuctionatorID = row.itemID
            row.__detailAuctionatorLink = row.itemLink
            row.__detailAuctionatorKey = row.itemKey
        end
        local label = row.__detailAuctionatorLabel
        if label then
            bits[#bits + 1] = label
        end
    end
    local detailText = table.concat(bits, "  ·  ")
    if self.detailText ~= detailText then
        self.detailText = detailText
        self.detail:SetText(detailText)
    end
    local values = memo and memo.values or {}
    for index, field in ipairs(DETAIL_FIELDS) do
        values[index] = row[field]
    end
    if memo then
        memo.row = row
        memo.demo = demo
        memo.historyRevision = historyRevision
        memo.historyBucket = historyBucket
        memo.auctionatorRevision = auctionatorRevision
    else
        self.detailMemo = {
            row = row,
            values = values,
            demo = demo,
            historyRevision = historyRevision,
            historyBucket = historyBucket,
            auctionatorRevision = auctionatorRevision,
        }
    end
    setColor(self.detail, COLORS.text)
end

local function throttleLabel()
    return ns.Throttle:GetLabel()
end

function UI:UpdateStatus()
    if not self.statusBar then
        return
    end

    if self.titleBar and self.titleBar.hint then
        local tab = self.state.tab
        local mouseHint
        if tab == "buy" then
            mouseHint = "right click opens/buys"
        elseif tab == "sell" then
            mouseHint = "right click posts"
        elseif tab == "owned" then
            mouseHint = "right click cancels"
        elseif self:GetPluginTab(tab) then
            mouseHint = "right click opens in Buy"
        end
        local hint = mouseHint and (mouseHint .. "    ? help    :q quit") or "? help    :q quit"
        if self.titleHintText ~= hint then
            self.titleHintText = hint
            self.titleBar.hint:SetText(hint)
        end
    end

    local mode = self.state.mode
    if self.prompt and self.prompt:IsShown() then
        mode = "INSERT"
    end
    local modeColor = MODE_COLORS[mode] or COLORS.text
    local cursor = self.state.cursor
    local rowCount = self.state:GetRowCount()
    if mode == "FILTERS" and self.filtersPanel then
        cursor = self.filtersPanel.cursor
        rowCount = #(self.filtersPanel.items or {})
    end
    local visualFrom, visualTo
    if self.state.visualAnchor then
        visualFrom, visualTo = self.state:GetVisualRange()
    end
    local scanProgress = ns.Manage
            and not self.state.demo
            and type(ns.Manage.GetMarketScanProgress) == "function"
            and ns.Manage:GetMarketScanProgress()
        or nil
    local scanPaused = scanProgress and scanProgress.paused and true or false
    local scanComplete = scanProgress and scanProgress.complete and true or false
    local scanCompleted = scanProgress and tonumber(scanProgress.completed) or 0
    local scanTotal = scanProgress and tonumber(scanProgress.total) or 0
    local leftKey = self.statusLeftKey
    if not leftKey then
        leftKey = {}
        self.statusLeftKey = leftKey
    end
    if
        leftKey.mode ~= mode
        or leftKey.count ~= self.state.count
        or leftKey.pending ~= self.state.pending
        or leftKey.paused ~= self.state.paused
        or leftKey.cursor ~= cursor
        or leftKey.rowCount ~= rowCount
        or leftKey.visualFrom ~= visualFrom
        or leftKey.visualTo ~= visualTo
        or leftKey.scan ~= (scanProgress ~= nil)
        or leftKey.scanCompleted ~= scanCompleted
        or leftKey.scanTotal ~= scanTotal
        or leftKey.scanPaused ~= scanPaused
        or leftKey.scanComplete ~= scanComplete
    then
        local left = string.format("-- %s --", mode)
        if self.state.count ~= "" then
            left = left .. "  count:" .. self.state.count
        end
        if self.state.pending ~= "" then
            left = left .. "  pending:" .. self.state.pending
        end
        if self.state.paused then
            left = left .. "  [combat paused]"
        end
        left = left .. string.format("  %d/%d", cursor, rowCount)
        if self.state.visualAnchor then
            left = left .. string.format("  sel:%d-%d", visualFrom, visualTo)
        end
        if scanProgress then
            local total = math.max(1, scanTotal)
            local completed = math.max(0, math.min(total, scanCompleted))
            local width = 12
            local filled = math.floor(width * completed / total + 0.5)
            local bar = string.rep("#", filled) .. string.rep("-", width - filled)
            local state = "checking"
            if scanComplete then
                state = "complete"
            elseif scanPaused then
                state = "paused"
            end
            left = left .. string.format("  market scan %d/%d [%s] %s", completed, total, bar, state)
        end
        leftKey.mode = mode
        leftKey.count = self.state.count
        leftKey.pending = self.state.pending
        leftKey.paused = self.state.paused
        leftKey.cursor = cursor
        leftKey.rowCount = rowCount
        leftKey.visualFrom = visualFrom
        leftKey.visualTo = visualTo
        leftKey.scan = scanProgress ~= nil
        leftKey.scanCompleted = scanCompleted
        leftKey.scanTotal = scanTotal
        leftKey.scanPaused = scanPaused
        leftKey.scanComplete = scanComplete
        self.statusLeftText = left
        self.statusBar.left:SetText(left)
    end
    local leftColor = modeColor
    if scanProgress then
        leftColor = scanPaused and COLORS.gold or COLORS.text
    end
    setColor(self.statusBar.left, leftColor)

    local live = self:IsLive()
    local tab = self.state.tab
    ns.Throttle:RefreshReady()
    if ns.Auction then
        ns.Auction.throttleDownFor = ns.Throttle.downFor or 0
        ns.Auction.throttleStuck = ns.Throttle:IsStuck()
    end
    local throttle
    if self.settingsPanel and self.settingsPanel:IsShown() then
        throttle = "settings"
    elseif self.pluginsPanel and self.pluginsPanel:IsShown() then
        throttle = "plugins"
    elseif not self.state.demo and tab == "buy" then
        throttle = ns.Auction:GetThrottleLabel()
    elseif not self.state.demo and (tab == "owned" or tab == "bids") then
        throttle = ns.Manage:GetThrottleLabel()
    elseif not self.state.demo and tab == "sell" then
        throttle = throttleLabel()
        if ns.Sell:IsPriceQueryPending() and throttle == "thr: OK" then
            throttle = "thr: price"
        end
    else
        throttle = throttleLabel()
    end
    if not self.state.demo and (ns.Throttle:IsStuck() or (ns.Auction and ns.Auction.throttleStuck)) then
        throttle = "thr: STUCK"
    end
    local money = safeMoney()
    if self.statusMoneyRaw ~= money then
        self.statusMoneyRaw = money
        self.statusMoneyText = ns.Money.FormatShort(money)
    end
    local rightKey = self.statusRightKey
    if not rightKey then
        rightKey = {}
        self.statusRightKey = rightKey
    end
    if
        rightKey.throttle ~= throttle
        or rightKey.money ~= money
        or rightKey.demo ~= self.state.demo
    then
        local right = string.format("%s   %s", throttle, self.statusMoneyText or "")
        if self.state.demo then
            right = "demo   " .. right
        end
        rightKey.throttle = throttle
        rightKey.money = money
        rightKey.demo = self.state.demo
        self.statusRightText = right
        self.statusBar.right:SetText(right)
    end
    setColor(self.statusBar.right, throttle == "thr: STUCK" and COLORS.red or COLORS.text)

    local badge = ""
    local badgeColor = COLORS.dim
    local scanRunning = ns.Scan and type(ns.Scan.IsRunning) == "function" and ns.Scan:IsRunning() or false
    local scanSnapshot = scanRunning and self.scanSnapshot or nil
    if scanRunning and not scanSnapshot then
        scanSnapshot = ns.Scan:GetSnapshot()
    end
    local badgeKey = self.statusBadgeKey
    if not badgeKey then
        badgeKey = {}
        self.statusBadgeKey = badgeKey
    end
    local snapshotRunning = scanSnapshot and scanSnapshot.running == true or false
    local snapshotProgress = scanSnapshot and tonumber(scanSnapshot.progress) or 0
    local snapshotHasProgress = scanSnapshot and scanSnapshot.hasProgress and true or false
    local snapshotSession = scanSnapshot and scanSnapshot.session or 0
    if
        badgeKey.keytest ~= self.state.keytest
        or badgeKey.demo ~= self.state.demo
        or badgeKey.running ~= snapshotRunning
        or badgeKey.progress ~= snapshotProgress
        or badgeKey.hasProgress ~= snapshotHasProgress
        or badgeKey.session ~= snapshotSession
        or badgeKey.dismissed ~= self.scanDismissedSession
    then
        if self.state.keytest then
            badge = "KEY TEST"
            badgeColor = COLORS.green
        elseif self.state.demo then
            badge = "DEMO"
            badgeColor = COLORS.gold
        end
        if scanSnapshot and scanSnapshot.running and not self.state.demo then
            local percent = scanSnapshot.hasProgress
                    and string.format(" %d%%", math.floor(scanSnapshot.progress * 100 + 0.5))
                or ""
            badge = "SCANNING" .. percent
            if scanSnapshot.session == self.scanDismissedSession then
                badge = badge .. " (UNLOCKED)"
            end
            badgeColor = COLORS.gold
        end
        badgeKey.keytest = self.state.keytest
        badgeKey.demo = self.state.demo
        badgeKey.running = snapshotRunning
        badgeKey.progress = snapshotProgress
        badgeKey.hasProgress = snapshotHasProgress
        badgeKey.session = snapshotSession
        badgeKey.dismissed = self.scanDismissedSession
        badgeKey.text = badge
        badgeKey.color = badgeColor
        self.statusBadgeText = badge
        self.titleBar.badge:SetText(badge)
    else
        badge = badgeKey.text or ""
        badgeColor = badgeKey.color or COLORS.dim
    end
    local badgeShown = badge ~= ""
    if self.statusBadgeShown ~= badgeShown then
        self.statusBadgeShown = badgeShown
        self.titleBar.badge:SetShown(badgeShown)
    end
    setColor(self.titleBar.badge, badgeColor)

    if self.message then
        local messageText = self.messageText or ""
        if self.statusMessageText ~= messageText then
            self.statusMessageText = messageText
            self.message:SetText(messageText)
        end
        setColor(self.message, self.messageIsError and COLORS.red or COLORS.dim)
    end

    if self.searchBar then
        local statsKey = self.statusStatsKey
        if not statsKey then
            statsKey = {}
            self.statusStatsKey = statsKey
        end
        local query, stats
        local changed = false
        if live then
            local queryLabel = ns.Auction:GetQueryLabel()
            local resultLabel = ns.Auction:GetResultLabel()
            local sortLabel = ns.Auction:GetSortLabel()
            local filterSummary = ns.Auction.GetFilterSummary and ns.Auction:GetFilterSummary() or nil
            if
                statsKey.live ~= true
                or statsKey.queryLabel ~= queryLabel
                or statsKey.resultLabel ~= resultLabel
                or statsKey.sortLabel ~= sortLabel
                or statsKey.filterSummary ~= filterSummary
            then
                query = queryLabel
                stats = resultLabel .. "   sort: " .. sortLabel
                if filterSummary then
                    stats = stats .. "   filters: " .. filterSummary
                end
                statsKey.live = true
                statsKey.queryLabel = queryLabel
                statsKey.resultLabel = resultLabel
                statsKey.sortLabel = sortLabel
                statsKey.filterSummary = filterSummary
                changed = true
            end
        else
            local search = self.state.search or ""
            local filter = self.state.filter or ""
            local sortField = self.state.sort.field
            local sortAsc = self.state.sort.asc and true or false
            local visibleRows = self.state:GetRowCount()
            if
                statsKey.live ~= false
                or statsKey.search ~= search
                or statsKey.filter ~= filter
                or statsKey.sortField ~= sortField
                or statsKey.sortAsc ~= sortAsc
                or statsKey.visibleRows ~= visibleRows
                or statsKey.tab ~= tab
            then
                query = "—"
                if search ~= "" then
                    query = "/" .. search
                elseif filter ~= "" then
                    query = ":filter " .. filter
                end
                local label = tab == "sell" and "bags" or tab
                stats = string.format(
                    "%s: %d   sort: %s %s",
                    label,
                    visibleRows,
                    sortField,
                    sortAsc and "asc" or "desc"
                )
                statsKey.live = false
                statsKey.search = search
                statsKey.filter = filter
                statsKey.sortField = sortField
                statsKey.sortAsc = sortAsc
                statsKey.visibleRows = visibleRows
                statsKey.tab = tab
                changed = true
            end
        end
        if changed then
            self.statusQueryText = query
            self.statusStatsText = stats
            self.searchBar.query:SetText(query)
            self.searchBar.stats:SetText(stats)
        end
        setColor(self.searchBar.query, COLORS.text)
    end
end

function UI:ApplyTheme()
    if not self.frame then
        return
    end
    if self.blocker and self.blocker.bg then
        self.blocker.bg:SetColorTexture(
            COLORS.blockerBg[1],
            COLORS.blockerBg[2],
            COLORS.blockerBg[3],
            COLORS.blockerBg[4]
        )
    end
    self.frame.bg:SetColorTexture(COLORS.bg[1], COLORS.bg[2], COLORS.bg[3], COLORS.bg[4])
    for _, tex in ipairs(self.frame.edgeTextures or {}) do
        tex:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    end
    if self.titleBar then
        self.titleBar.bg:SetColorTexture(COLORS.titleBg[1], COLORS.titleBg[2], COLORS.titleBg[3], COLORS.titleBg[4])
        setColor(self.titleBar.title, COLORS.gold)
        setColor(self.titleBar.badge, COLORS.dim)
        setColor(self.titleBar.hint, COLORS.dim)
    end
    if self.closeButton and self.closeButton.text then
        setColor(self.closeButton.text, COLORS.dim)
    end
    for _, panel in ipairs({ self.settingsPanel, self.pluginsPanel }) do
        if panel then
            panel:ApplyTheme()
        end
    end
    if self.settingsButton and self.pluginsButton then
        styleToggleButton(self.settingsButton, self.settingsPanel and self.settingsPanel:IsShown())
        styleToggleButton(self.pluginsButton, self.pluginsPanel and self.pluginsPanel:IsShown())
    end
    if self.searchBar then
        setColor(self.searchBar.label, COLORS.dim)
        setColor(self.searchBar.stats, COLORS.dim)
    end
    if self.detail then
        setColor(self.detail, COLORS.text)
    end
    if self.message then
        setColor(self.message, COLORS.dim)
    end
    if self.statusBar then
        self.statusBar.bg:SetColorTexture(
            COLORS.statusBg[1],
            COLORS.statusBg[2],
            COLORS.statusBg[3],
            COLORS.statusBg[4]
        )
        setColor(self.statusBar.left, COLORS.text)
        setColor(self.statusBar.right, COLORS.text)
    end
    if self.list and self.list.ApplyTheme then
        self.list:ApplyTheme()
    end
    if self.prompt and self.prompt.ApplyTheme then
        self.prompt:ApplyTheme()
    end
    if self.help and self.help.ApplyTheme then
        self.help:ApplyTheme()
    end
    if self.categorySheet and self.categorySheet.ApplyTheme then
        self.categorySheet:ApplyTheme()
    end
    if self.confirm and self.confirm.ApplyTheme then
        self.confirm:ApplyTheme()
    end
    if self.sellForm and self.sellForm.ApplyTheme then
        self.sellForm:ApplyTheme()
    end
    if self.themePicker and self.themePicker.ApplyTheme then
        self.themePicker:ApplyTheme()
    end
    if self.historyPanel and self.historyPanel.ApplyTheme then
        self.historyPanel:ApplyTheme()
    end
    if self.filtersPanel and self.filtersPanel.ApplyTheme then
        self.filtersPanel:ApplyTheme()
    end
    if self.board and self.board:IsShown() then
        self.board:Render()
    end
    if self.tutorialPanel and self.tutorialPanel.ApplyTheme then
        self.tutorialPanel:ApplyTheme()
    end
    self:Refresh()
    self:UpdateStatus()
end
