local ADDON_NAME, ns = ...
local HistoryPanel = {}
HistoryPanel.__index = HistoryPanel

ns.UI = ns.UI or {}
ns.UI.HistoryPanel = HistoryPanel

local COLORS = ns.Theme:Current()
local WINDOW_SECONDS = 30 * 86400
local MAX_BARS = 48
local SAMPLE_ROWS = 10
local CHART_WIDTH = 620
local CHART_HEIGHT = 108
local BAR_GAP = 2
local COLUMN_SPECS = {
    { key = "age", header = "AGE", width = 80, gap = 0, justify = "LEFT" },
    { key = "market", header = "MARKET", width = 120, gap = 8, justify = "RIGHT" },
    { key = "low", header = "LOW", width = 120, gap = 12, justify = "RIGHT" },
    { key = "qty", header = "QTY", width = 70, gap = 12, justify = "RIGHT" },
    { key = "src", header = "SOURCE", width = 80, gap = 12, justify = "LEFT" },
    { key = "change", header = "CHANGE", width = 100, gap = 8, justify = "RIGHT" },
}
local COLUMN_KEYS = {}
for index, column in ipairs(COLUMN_SPECS) do
    COLUMN_KEYS[index] = column.key
end

local SUMMARY_CACHE_LIMIT = 500
local summaryCache = {}
local summaryCacheCount = 0
local summaryCacheStore = nil
local summaryCacheRevision = nil
local summaryCacheBucket = nil

local function S(value)
    return ns.Fonts:Scale(value)
end

local function money(value)
    return ns.Money.FormatShort(tonumber(value) or 0)
end

local setColor = ns.SetTextColor

local function W(value, widthFactor)
    return S(value) * widthFactor
end

local function signedPercent(value)
    value = tonumber(value) or 0
    if value >= 0 then
        return string.format("+%.1f%%", value)
    end
    return string.format("%.1f%%", value)
end

local function trendColor(trend)
    if trend == "rising" then
        return COLORS.green
    elseif trend == "falling" then
        return COLORS.red
    end
    return COLORS.gold
end

function HistoryPanel.FormatInline(summary)
    if not summary then
        return ""
    end
    return string.format(
        "hist %s %s %s (%d)",
        money(summary.current),
        signedPercent(summary.changePct),
        tostring(summary.trend),
        summary.count
    )
end

function HistoryPanel.FormatSummary(summary)
    if not summary then
        return ""
    end
    return string.format(
        "Current %s   Change %s   Last %s   Trend %s   Samples %d",
        money(summary.current),
        signedPercent(summary.changePct),
        signedPercent(summary.prevPct),
        tostring(summary.trend),
        summary.count
    ),
        string.format(
            "Low %s   High %s   Avg %s   Median %s   Volatility %.1f%%   EMA %s",
            money(summary.min),
            money(summary.max),
            money(summary.average),
            money(summary.median),
            summary.volatility,
            money(summary.ema)
        )
end

function HistoryPanel:New(parent)
    local self = setmetatable({}, HistoryPanel)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetSize(680, 470)
    self.frame:SetPoint("CENTER", parent, "CENTER", 0, 10)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 70)
    self.frame:EnableMouse(true)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])

    self.borderTop = self.frame:CreateTexture(nil, "BORDER")
    self.borderTop:SetPoint("TOPLEFT")
    self.borderTop:SetPoint("TOPRIGHT")
    self.borderTop:SetHeight(1)
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])

    self.title = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontNormalLarge")
    self.title:SetPoint("TOPLEFT", 16, -14)
    self.title:SetText("Price history")
    setColor(self.title, COLORS.gold)

    self.close = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.close:SetPoint("TOPRIGHT", -16, -16)
    self.close:SetText("q / Esc closes")
    setColor(self.close, COLORS.dim)

    self.summaryLine1 = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.summaryLine1:SetPoint("TOPLEFT", 16, -42)
    self.summaryLine1:SetPoint("TOPRIGHT", -16, -42)
    self.summaryLine1:SetJustifyH("LEFT")
    self.summaryLine1:SetWordWrap(false)
    setColor(self.summaryLine1, COLORS.text)

    self.summaryLine2 = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.summaryLine2:SetPoint("TOPLEFT", 16, -60)
    self.summaryLine2:SetPoint("TOPRIGHT", -16, -60)
    self.summaryLine2:SetJustifyH("LEFT")
    self.summaryLine2:SetWordWrap(false)
    setColor(self.summaryLine2, COLORS.dim)

    self.chart = CreateFrame("Frame", nil, self.frame)
    self.chart:SetSize(CHART_WIDTH, CHART_HEIGHT)
    self.chart:SetPoint("TOPLEFT", 30, -86)
    self.chartBg = self.chart:CreateTexture(nil, "BACKGROUND")
    self.chartBg:SetAllPoints()
    self.chartBg:SetColorTexture(COLORS.rowStripe1[1], COLORS.rowStripe1[2], COLORS.rowStripe1[3], 1)

    self.bars = {}
    for index = 1, MAX_BARS do
        local bar = self.chart:CreateTexture(nil, "ARTWORK")
        bar:Hide()
        self.bars[index] = bar
    end
    self.chartMin = ns.Fonts:Create(self.chart, "ARTWORK", "GameFontHighlightSmall")
    self.chartMin:SetPoint("LEFT", self.chart, "RIGHT", 6, -40)
    self.chartMin:SetJustifyH("LEFT")
    setColor(self.chartMin, COLORS.dim)

    self.chartMax = ns.Fonts:Create(self.chart, "ARTWORK", "GameFontHighlightSmall")
    self.chartMax:SetPoint("LEFT", self.chart, "RIGHT", 6, 40)
    self.chartMax:SetJustifyH("LEFT")
    setColor(self.chartMax, COLORS.dim)

    self.empty = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlight")
    self.empty:SetPoint("TOPLEFT", 16, -120)
    self.empty:SetPoint("TOPRIGHT", -16, -120)
    self.empty:SetJustifyH("LEFT")
    self.empty:SetWordWrap(true)
    self.empty:SetText("")
    setColor(self.empty, COLORS.dim)

    self.headerFields = {}
    for index, column in ipairs(COLUMN_SPECS) do
        local label = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
        label:SetJustifyH(column.justify)
        label:SetWordWrap(false)
        label:SetText(column.header)
        setColor(label, COLORS.dim)
        self.headerFields[index] = label
    end

    self.rows = {}
    for index = 1, SAMPLE_ROWS do
        local row = {}
        row.bg = self.frame:CreateTexture(nil, "BACKGROUND")
        row.bg:SetHeight(17)
        row.bg:Hide()

        for _, column in ipairs(COLUMN_SPECS) do
            local label = ns.Fonts:Create(self.frame, "ARTWORK", "ChatFontNormal")
            label:SetJustifyH(column.justify)
            label:SetWordWrap(false)
            setColor(label, COLORS.text)
            label:Hide()
            row[column.key] = label
        end
        self.rows[index] = row
    end

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", 16, 12)
    self.footer:SetText("j/k/w/s scroll   Esc close")
    setColor(self.footer, COLORS.dim)

    self.name = "Price history"
    self.samples = {}
    self.summary = nil
    self.now = 0
    self.scroll = 0
    self.chartWidth = S(CHART_WIDTH)
    self.chartHeight = S(CHART_HEIGHT)
    self:Layout()
    return self
end

function HistoryPanel:Layout()
    if not self.frame then
        return
    end
    local parent = self.frame:GetParent()
    local parentWidth = parent and parent.GetWidth and parent:GetWidth() or 0
    local parentHeight = parent and parent.GetHeight and parent:GetHeight() or 0
    local width = S(680)
    local height = S(470)
    if parentWidth and parentWidth > 0 then
        width = math.min(width, math.max(1, parentWidth - S(20)))
    end
    if parentHeight and parentHeight > 0 then
        height = math.min(height, math.max(1, parentHeight - S(20)))
    end
    self.frame:SetSize(width, height)

    local baseWidth = math.max(1, S(680))
    local widthFactor = width / baseWidth

    local chartTop = S(86)
    local chartLeft = S(30)
    local chartGap = S(6)
    local labelGutter = S(72)
    local rightMargin = S(12)
    local chartHeight = S(CHART_HEIGHT)
    local chartWidth = math.max(S(40), width - chartLeft - chartGap - labelGutter - rightMargin)
    local chartLabelWidth = math.max(S(24), labelGutter - chartGap)
    self.chartWidth = chartWidth
    self.chartHeight = chartHeight
    -- Retained as stable geometry seams for layout regression tests.
    self.chartLabelWidth = chartLabelWidth
    self.chartLabelLeft = chartLeft + chartWidth + chartGap

    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", S(16), -S(14))
    self.title:SetPoint("TOPRIGHT", -S(108), -S(14))
    self.title:SetWordWrap(false)
    self.title:SetJustifyH("LEFT")
    self.close:ClearAllPoints()
    self.close:SetPoint("TOPRIGHT", -S(16), -S(16))
    self.summaryLine1:ClearAllPoints()
    self.summaryLine1:SetPoint("TOPLEFT", S(16), -S(42))
    self.summaryLine1:SetPoint("TOPRIGHT", -S(16), -S(42))
    self.summaryLine2:ClearAllPoints()
    self.summaryLine2:SetPoint("TOPLEFT", S(16), -S(60))
    self.summaryLine2:SetPoint("TOPRIGHT", -S(16), -S(60))
    self.chart:ClearAllPoints()
    self.chart:SetPoint("TOPLEFT", chartLeft, -chartTop)
    self.chart:SetSize(chartWidth, chartHeight)
    self.chartMin:ClearAllPoints()
    self.chartMin:SetPoint("LEFT", self.chart, "RIGHT", chartGap, -S(40))
    self.chartMin:SetWidth(chartLabelWidth)
    self.chartMin:SetJustifyH("LEFT")
    self.chartMax:ClearAllPoints()
    self.chartMax:SetPoint("LEFT", self.chart, "RIGHT", chartGap, S(40))
    self.chartMax:SetWidth(chartLabelWidth)
    self.chartMax:SetJustifyH("LEFT")
    self.empty:ClearAllPoints()
    self.empty:SetPoint("TOPLEFT", S(16), -S(120))
    self.empty:SetPoint("TOPRIGHT", -S(16), -S(120))

    local columnLayout = {}
    local cursor = S(16)
    for _, column in ipairs(COLUMN_SPECS) do
        local columnWidth = W(column.width, widthFactor)
        columnLayout[#columnLayout + 1] = {
            key = column.key,
            x = cursor,
            width = columnWidth,
            justify = column.justify,
        }
        cursor = cursor + columnWidth + W(column.gap, widthFactor)
    end
    -- Retained for column alignment tests.
    self.columnLayout = columnLayout

    local rowHeight = S(18)
    local rowTop = S(228)
    local headerTop = S(206)
    local headerCenterY = -(headerTop + rowHeight / 2)
    for index, label in ipairs(self.headerFields) do
        local column = columnLayout[index]
        label:ClearAllPoints()
        label:SetPoint("LEFT", self.frame, "TOPLEFT", column.x, headerCenterY)
        label:SetWidth(column.width)
        label:SetJustifyH(column.justify)
    end

    local bgHeight = math.max(S(12), rowHeight - S(1))
    for index, row in ipairs(self.rows) do
        local offset = (index - 1) * rowHeight
        local top = rowTop + offset
        row.bg:ClearAllPoints()
        row.bg:SetPoint("TOPLEFT", S(12), -top)
        row.bg:SetPoint("TOPRIGHT", -S(12), -top)
        row.bg:SetHeight(bgHeight)
        local centerY = -(top + bgHeight / 2)
        for columnIndex, column in ipairs(COLUMN_SPECS) do
            local label = row[column.key]
            local layout = columnLayout[columnIndex]
            label:ClearAllPoints()
            label:SetPoint("LEFT", self.frame, "TOPLEFT", layout.x, centerY)
            label:SetWidth(layout.width)
            label:SetJustifyH(layout.justify)
        end
    end

    local footerReserve = S(34)
    local visibleRows = math.floor((height - footerReserve - rowTop) / rowHeight)
    if visibleRows < 1 then
        visibleRows = 1
    elseif visibleRows > SAMPLE_ROWS then
        visibleRows = SAMPLE_ROWS
    end
    self.visibleRows = visibleRows

    self.footer:ClearAllPoints()
    self.footer:SetPoint("BOTTOMLEFT", S(16), S(12))
end

function HistoryPanel:IsShown()
    return self.frame and self.frame:IsShown()
end

function HistoryPanel:ApplyTheme()
    if not self.frame then
        return
    end
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    setColor(self.title, COLORS.gold)
    setColor(self.close, COLORS.dim)
    setColor(self.summaryLine1, COLORS.text)
    setColor(self.summaryLine2, COLORS.dim)
    setColor(self.chartMin, COLORS.dim)
    setColor(self.chartMax, COLORS.dim)
    setColor(self.empty, COLORS.dim)
    for _, label in ipairs(self.headerFields) do
        setColor(label, COLORS.dim)
    end
    setColor(self.footer, COLORS.dim)
    self.chartBg:SetColorTexture(COLORS.rowStripe1[1], COLORS.rowStripe1[2], COLORS.rowStripe1[3], 1)
    self.chartCacheValid = false
    for _, row in ipairs(self.rows) do
        for _, key in ipairs(COLUMN_KEYS) do
            setColor(row[key], COLORS.text)
        end
    end
    if self.frame:IsShown() then
        self:Render()
    end
end

function HistoryPanel:SetData(name, samples, summary, now, emptyText)
    self.name = name or "Price history"
    self.samples = samples or {}
    self.summary = summary
    self.now = now or (ns.History and ns.History:Now()) or 0
    self.emptyText = emptyText
    self.scroll = 0
end

function HistoryPanel:Render()
    self.title:SetText(self.name)

    if not self.summary or self.summary.count == 0 then
        self.summaryLine1:SetText("")
        self.summaryLine2:SetText("")
        self.chart:Hide()
        for _, label in ipairs(self.headerFields) do
            label:Hide()
        end
        self.footer:SetText("Esc close")
        self.empty:SetText(
            self.emptyText
                or "No price history yet. Open an item in Buy or complete an Auctionator scan to record samples."
        )
        self.empty:Show()
        for _, row in ipairs(self.rows) do
            row.bg:Hide()
            for _, key in ipairs(COLUMN_KEYS) do
                row[key]:Hide()
            end
        end
        return
    end

    self.empty:Hide()
    local line1, line2 = HistoryPanel.FormatSummary(self.summary)
    self.summaryLine1:SetText(line1)
    self.summaryLine2:SetText(line2)
    setColor(self.summaryLine1, trendColor(self.summary.trend))

    self.chart:Show()
    self.chartMin:SetText(money(self.summary.min))
    self.chartMax:SetText(money(self.summary.max))

    local values = self.summary.values or {}
    local total = #values
    local barCount = math.min(MAX_BARS, total)
    local chartWidth = self.chartWidth or S(CHART_WIDTH)
    local chartHeight = self.chartHeight or S(CHART_HEIGHT)
    local cacheValid = self.chartCacheValid
        and self.chartCacheSummary == self.summary
        and self.chartCacheWidth == chartWidth
        and self.chartCacheHeight == chartHeight
    if not cacheValid then
        local color = trendColor(self.summary.trend)
        local barGap = S(BAR_GAP)
        local slotWidth = chartWidth / math.max(1, barCount)
        local barWidth = math.max(1, math.floor(slotWidth) - barGap)
        local range = (self.summary.max or 0) - (self.summary.min or 0)
        for index = 1, MAX_BARS do
            local bar = self.bars[index]
            if index <= barCount then
                local valueIndex = index
                if total > MAX_BARS then
                    valueIndex = math.floor(((index - 1) * (total - 1)) / (MAX_BARS - 1)) + 1
                end
                local value = values[valueIndex] or self.summary.min
                local normalized = 0.5
                if range > 0 then
                    normalized = (value - self.summary.min) / range
                end
                local height = math.max(2, math.floor(S(4) + normalized * (chartHeight - S(8))))
                local x = math.floor((index - 1) * slotWidth) + math.floor(barGap / 2)
                bar:ClearAllPoints()
                bar:SetPoint("BOTTOMLEFT", self.chart, "BOTTOMLEFT", x, S(2))
                bar:SetSize(barWidth, height)
                local alpha = (index == barCount) and 1 or 0.82
                bar:SetColorTexture(color[1], color[2], color[3], alpha)
                bar:Show()
            else
                bar:Hide()
            end
        end
        self.chartCacheValid = true
        self.chartCacheSummary = self.summary
        self.chartCacheWidth = chartWidth
        self.chartCacheHeight = chartHeight
    end

    for _, label in ipairs(self.headerFields) do
        label:Show()
    end
    local visibleRows = self.visibleRows or SAMPLE_ROWS
    local sampleCount = #self.samples
    local maxScroll = math.max(0, sampleCount - visibleRows)
    if self.scroll > maxScroll then
        self.scroll = maxScroll
    end
    if self.scroll < 0 then
        self.scroll = 0
    end
    for slot = 1, SAMPLE_ROWS do
        local row = self.rows[slot]
        local render = rawget(row, "render")
        if not render then
            render = {}
            row.render = render
        end
        local sample
        if slot <= visibleRows then
            local sampleIndex = sampleCount - self.scroll - slot + 1
            sample = self.samples[sampleIndex]
        end
        if sample then
            if slot % 2 == 0 then
                ns.SetTextureColor(row.bg, COLORS.rowStripe1, 1)
                if render.stripeShown ~= true then
                    row.bg:Show()
                    render.stripeShown = true
                end
            elseif render.stripeShown ~= false then
                row.bg:Hide()
                render.stripeShown = false
            end
            if render.sample ~= sample or render.now ~= self.now then
                local sampleIndex = sampleCount - self.scroll - slot + 1
                local previous = self.samples[sampleIndex - 1]
                local currentPrice = tonumber(sample.market) or tonumber(sample.min) or 0
                local previousPrice = previous and (tonumber(previous.market) or tonumber(previous.min)) or nil
                local changeText = ""
                if previousPrice and previousPrice > 0 then
                    changeText = signedPercent(((currentPrice - previousPrice) / previousPrice) * 100)
                end
                render.sample = sample
                render.now = self.now
                row.age:SetText(ns.History:FormatAge(sample.t, self.now))
                row.market:SetText(money(currentPrice))
                row.low:SetText(money(sample.min))
                row.qty:SetText(tostring(sample.qty or 0))
                row.src:SetText(tostring(sample.src or "view"))
                row.change:SetText(changeText)
                render.changeText = changeText
            end
            local changeText = render.changeText or ""
            if changeText ~= "" and changeText:sub(1, 1) == "+" then
                setColor(row.change, COLORS.green)
            elseif changeText ~= "" then
                setColor(row.change, COLORS.red)
            else
                setColor(row.change, COLORS.text)
            end
            if render.shown ~= true then
                for _, key in ipairs(COLUMN_KEYS) do
                    row[key]:Show()
                end
                render.shown = true
            end
        else
            if render.stripeShown ~= false then
                row.bg:Hide()
                render.stripeShown = false
            end
            if render.shown ~= false then
                for _, key in ipairs(COLUMN_KEYS) do
                    row[key]:Hide()
                end
                render.shown = false
            end
        end
    end
    local footerText = string.format(
        "j/k/w/s scroll   Esc close   %d/%d",
        math.min(sampleCount, self.scroll + visibleRows),
        sampleCount
    )
    if self.footerText ~= footerText then
        self.footerText = footerText
        self.footer:SetText(footerText)
    end
end

function HistoryPanel:Show()
    self:Layout()
    self:Render()
    self.frame:Show()
    if ns.UI then
        self.previousMode = ns.UI.state.mode
        ns.UI.state.mode = "HISTORY"
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end

function HistoryPanel:Hide()
    if not self.frame then
        return
    end
    self.frame:Hide()
    if ns.UI then
        if ns.UI.state.mode == "HISTORY" then
            local returnMode = self.previousMode
            if returnMode == nil or returnMode == "HISTORY" then
                returnMode = "NORMAL"
            end
            ns.UI.state.mode = returnMode
        end
        self.previousMode = nil
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
    if ns.Tutorial then
        ns.Tutorial:Notify("history_closed")
    end
end

function HistoryPanel:ShowForRow(row)
    if not row then
        if ns.UI and ns.UI.SetMessage then
            ns.UI:SetMessage("No row selected.", true)
        end
        return false
    end
    local name = row.name or "Item"
    local samples = {}
    local summary
    if ns.UI and ns.UI.state and ns.UI.state.demo then
        samples = ns.Demo and ns.Demo.GetHistory and ns.Demo.GetHistory(row) or {}
        summary = ns.History:SummarizeSamples(samples, {
            windowSeconds = 0,
            now = ns.History:Now(),
        })
    else
        local key, record = ns.History:FindRecord(row.itemID, row.itemKey)
        if key then
            summary, samples = ns.History:SummarizeKey(key, WINDOW_SECONDS)
            name = (record and record.name) or name
        end
    end
    self:SetData(name .. " - price history", samples, summary, ns.History:Now())
    self:Show()
    return true
end

function HistoryPanel:ShowForKey(key)
    local record = ns.History:GetRecordByKey(key)
    if not record then
        ns.UI:SetMessage("No price history for that item.", true)
        return false
    end
    local summary, samples = ns.History:SummarizeKey(key, WINDOW_SECONDS)
    self:SetData(tostring(record.name or "Item") .. " - price history", samples, summary, ns.History:Now())
    self:Show()
    return true
end

function HistoryPanel:ShowForItemID(itemID, name)
    local key, record = ns.History:FindRecord(itemID)
    if not key then
        local title = tostring(name or ("Item " .. tostring(itemID)))
        self:SetData(title .. " - price history", {}, nil, ns.History:Now())
        self:Show()
        return false
    end
    local summary, samples = ns.History:SummarizeKey(key, WINDOW_SECONDS)
    self:SetData(
        tostring((record and record.name) or name or "Item") .. " - price history",
        samples,
        summary,
        ns.History:Now()
    )
    self:Show()
    return true
end

function HistoryPanel:Scroll(delta)
    local visibleRows = self.visibleRows or SAMPLE_ROWS
    local maxScroll = math.max(0, #self.samples - visibleRows)
    local nextScroll = math.max(0, math.min(maxScroll, (self.scroll or 0) + (delta or 1)))
    if nextScroll == self.scroll then
        return
    end
    self.scroll = nextScroll
    self:Render()
end

function HistoryPanel:Key(token)
    local visibleRows = self.visibleRows or SAMPLE_ROWS
    local navigation = ns.Keys.Navigation(token)
    if token == "Esc" or token == "q" or token == "Q" then
        self:Hide()
    elseif navigation == "Down" then
        self:Scroll(1)
    elseif navigation == "Up" then
        self:Scroll(-1)
    elseif token == "g" then
        if self.scroll ~= 0 then
            self.scroll = 0
            self:Render()
        end
    elseif token == "G" then
        local maxScroll = math.max(0, #self.samples - visibleRows)
        if self.scroll ~= maxScroll then
            self.scroll = maxScroll
            self:Render()
        end
    elseif token == "C-d" or token == "PageDown" then
        self:Scroll(visibleRows)
    elseif token == "C-u" or token == "PageUp" then
        self:Scroll(-visibleRows)
    end
    return true
end

function HistoryPanel.SummaryForRow(row, revision, bucket)
    if not row or not ns.History then
        return ""
    end
    if ns.UI and ns.UI.state and ns.UI.state.demo then
        local samples = ns.Demo and ns.Demo.GetHistory and ns.Demo.GetHistory(row) or {}
        local summary = ns.History:SummarizeSamples(samples, {
            windowSeconds = 0,
            now = ns.History:Now(),
        })
        return HistoryPanel.FormatInline(summary)
    end
    local store = ns.db and ns.db.priceHistory
    revision = revision or ns.History:Revision()
    bucket = bucket or math.floor(ns.History:Now() / 60)
    if
        store ~= summaryCacheStore
        or revision ~= summaryCacheRevision
        or bucket ~= summaryCacheBucket
    then
        summaryCache = {}
        summaryCacheCount = 0
        summaryCacheStore = store
        summaryCacheRevision = revision
        summaryCacheBucket = bucket
    end
    local cacheKey = ns.History:KeyFor(row.itemID, row.itemKey) or ("item:" .. tostring(row.itemID))
    local cached = summaryCache[cacheKey]
    if cached ~= nil then
        return cached or ""
    end
    local key = ns.History:FindRecord(row.itemID, row.itemKey)
    local text = ""
    if key then
        local summary = ns.History:SummarizeKey(key, WINDOW_SECONDS)
        text = HistoryPanel.FormatInline(summary)
    end
    if summaryCacheCount >= SUMMARY_CACHE_LIMIT then
        summaryCache = {}
        summaryCacheCount = 0
    end
    summaryCacheCount = summaryCacheCount + 1
    summaryCache[cacheKey] = text ~= "" and text or false
    return text
end
