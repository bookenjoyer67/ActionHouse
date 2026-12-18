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

local function money(value)
    value = tonumber(value) or 0
    if ns.Money and ns.Money.FormatShort then
        return ns.Money.FormatShort(value)
    end
    return tostring(value)
end

local function setColor(fontString, color)
    fontString:SetTextColor(color[1], color[2], color[3])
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

    self.title = self.frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    self.title:SetPoint("TOPLEFT", 16, -14)
    self.title:SetText("Price history")
    setColor(self.title, COLORS.gold)

    self.close = self.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    self.close:SetPoint("TOPRIGHT", -16, -16)
    self.close:SetText("q / Esc closes")
    setColor(self.close, COLORS.dim)

    self.summaryLine1 = self.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    self.summaryLine1:SetPoint("TOPLEFT", 16, -42)
    self.summaryLine1:SetPoint("TOPRIGHT", -16, -42)
    self.summaryLine1:SetJustifyH("LEFT")
    self.summaryLine1:SetWordWrap(false)
    setColor(self.summaryLine1, COLORS.text)

    self.summaryLine2 = self.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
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
    self.chartMin = self.chart:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    self.chartMin:SetPoint("LEFT", self.chart, "RIGHT", 6, -40)
    self.chartMin:SetJustifyH("LEFT")
    setColor(self.chartMin, COLORS.dim)

    self.chartMax = self.chart:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    self.chartMax:SetPoint("LEFT", self.chart, "RIGHT", 6, 40)
    self.chartMax:SetJustifyH("LEFT")
    setColor(self.chartMax, COLORS.dim)

    self.empty = self.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    self.empty:SetPoint("TOPLEFT", 16, -120)
    self.empty:SetPoint("TOPRIGHT", -16, -120)
    self.empty:SetJustifyH("LEFT")
    self.empty:SetWordWrap(true)
    self.empty:SetText("")
    setColor(self.empty, COLORS.dim)

    self.header = self.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    self.header:SetPoint("TOPLEFT", 16, -206)
    self.header:SetPoint("TOPRIGHT", -16, -206)
    self.header:SetJustifyH("LEFT")
    self.header:SetWordWrap(false)
    setColor(self.header, COLORS.dim)

    self.rows = {}
    for index = 1, SAMPLE_ROWS do
        local row = {}
        row.bg = self.frame:CreateTexture(nil, "BACKGROUND")
        row.bg:SetPoint("TOPLEFT", 12, -228 - ((index - 1) * 18))
        row.bg:SetPoint("TOPRIGHT", -12, -228 - ((index - 1) * 18))
        row.bg:SetHeight(17)
        row.bg:Hide()

        row.age = self.frame:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
        row.age:SetPoint("LEFT", 16, -236 - ((index - 1) * 18))
        row.age:SetWidth(80)
        row.age:SetJustifyH("LEFT")

        row.market = self.frame:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
        row.market:SetPoint("LEFT", row.age, "RIGHT", 8, 0)
        row.market:SetWidth(120)
        row.market:SetJustifyH("RIGHT")

        row.low = self.frame:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
        row.low:SetPoint("LEFT", row.market, "RIGHT", 12, 0)
        row.low:SetWidth(120)
        row.low:SetJustifyH("RIGHT")

        row.qty = self.frame:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
        row.qty:SetPoint("LEFT", row.low, "RIGHT", 12, 0)
        row.qty:SetWidth(70)
        row.qty:SetJustifyH("RIGHT")

        row.src = self.frame:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
        row.src:SetPoint("LEFT", row.qty, "RIGHT", 12, 0)
        row.src:SetWidth(80)
        row.src:SetJustifyH("LEFT")

        row.change = self.frame:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
        row.change:SetPoint("LEFT", row.src, "RIGHT", 8, 0)
        row.change:SetWidth(100)
        row.change:SetJustifyH("RIGHT")

        for _, key in ipairs({ "age", "market", "low", "qty", "src", "change" }) do
            setColor(row[key], COLORS.text)
            row[key]:Hide()
        end
        self.rows[index] = row
    end

    self.footer = self.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", 16, 12)
    self.footer:SetText("j/k scroll   Esc close")
    setColor(self.footer, COLORS.dim)

    self.name = "Price history"
    self.samples = {}
    self.summary = nil
    self.now = 0
    self.scroll = 0
    return self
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
    setColor(self.header, COLORS.dim)
    setColor(self.footer, COLORS.dim)
    self.chartBg:SetColorTexture(COLORS.rowStripe1[1], COLORS.rowStripe1[2], COLORS.rowStripe1[3], 1)
    for _, row in ipairs(self.rows) do
        for _, key in ipairs({ "age", "market", "low", "qty", "src", "change" }) do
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
        self.header:SetText("")
        self.footer:SetText("Esc close")
        self.empty:SetText(
            self.emptyText
                or "No price history yet. Open an item in Buy or complete an Auctionator scan to record samples."
        )
        self.empty:Show()
        for _, row in ipairs(self.rows) do
            row.bg:Hide()
            for _, key in ipairs({ "age", "market", "low", "qty", "src", "change" }) do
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
    local color = trendColor(self.summary.trend)
    local slotWidth = CHART_WIDTH / math.max(1, barCount)
    local barWidth = math.max(1, math.floor(slotWidth) - BAR_GAP)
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
            local height = math.max(2, math.floor(4 + normalized * (CHART_HEIGHT - 8)))
            local x = math.floor((index - 1) * slotWidth) + math.floor(BAR_GAP / 2)
            bar:ClearAllPoints()
            bar:SetPoint("BOTTOMLEFT", self.chart, "BOTTOMLEFT", x, 2)
            bar:SetSize(barWidth, height)
            local alpha = (index == barCount) and 1 or 0.82
            bar:SetColorTexture(color[1], color[2], color[3], alpha)
            bar:Show()
        else
            bar:Hide()
        end
    end

    self.header:SetText(
        string.format("%-10s %10s %10s %6s %-8s %10s", "AGE", "MARKET", "LOW", "QTY", "SOURCE", "CHANGE")
    )
    local maxScroll = math.max(0, #self.samples - SAMPLE_ROWS)
    if self.scroll > maxScroll then
        self.scroll = maxScroll
    end
    if self.scroll < 0 then
        self.scroll = 0
    end
    local sampleCount = #self.samples
    for slot = 1, SAMPLE_ROWS do
        local row = self.rows[slot]
        local sampleIndex = sampleCount - self.scroll - slot + 1
        local sample = self.samples[sampleIndex]
        if sample then
            local previous = self.samples[sampleIndex - 1]
            local currentPrice = tonumber(sample.market) or tonumber(sample.min) or 0
            local previousPrice = previous and (tonumber(previous.market) or tonumber(previous.min)) or nil
            local changeText = ""
            if previousPrice and previousPrice > 0 then
                changeText = signedPercent(((currentPrice - previousPrice) / previousPrice) * 100)
            end
            if slot % 2 == 0 then
                row.bg:SetColorTexture(COLORS.rowStripe1[1], COLORS.rowStripe1[2], COLORS.rowStripe1[3], 1)
                row.bg:Show()
            else
                row.bg:Hide()
            end
            row.age:SetText(ns.History:FormatAge(sample.t, self.now))
            row.market:SetText(money(currentPrice))
            row.low:SetText(money(sample.min))
            row.qty:SetText(tostring(sample.qty or 0))
            row.src:SetText(tostring(sample.src or "view"))
            row.change:SetText(changeText)
            if changeText ~= "" and changeText:sub(1, 1) == "+" then
                setColor(row.change, COLORS.green)
            elseif changeText ~= "" then
                setColor(row.change, COLORS.red)
            else
                setColor(row.change, COLORS.text)
            end
            for _, key in ipairs({ "age", "market", "low", "qty", "src", "change" }) do
                row[key]:Show()
            end
        else
            row.bg:Hide()
            for _, key in ipairs({ "age", "market", "low", "qty", "src", "change" }) do
                row[key]:Hide()
            end
        end
    end
    self.footer:SetText(
        string.format("j/k scroll   Esc close   %d/%d", math.min(sampleCount, self.scroll + SAMPLE_ROWS), sampleCount)
    )
end

function HistoryPanel:Show()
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
    self.scroll = self.scroll + (delta or 1)
    self:Render()
end

function HistoryPanel:Key(token)
    if token == "Esc" or token == "q" or token == "Q" then
        self:Hide()
    elseif token == "j" or token == "Down" then
        self:Scroll(1)
    elseif token == "k" or token == "Up" then
        self:Scroll(-1)
    elseif token == "g" then
        self.scroll = 0
        self:Render()
    elseif token == "G" then
        self.scroll = math.max(0, #self.samples - SAMPLE_ROWS)
        self:Render()
    elseif token == "C-d" or token == "PageDown" then
        self:Scroll(SAMPLE_ROWS)
    elseif token == "C-u" or token == "PageUp" then
        self:Scroll(-SAMPLE_ROWS)
    end
    return true
end

function HistoryPanel.SummaryForRow(row)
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
    local key = ns.History:FindRecord(row.itemID, row.itemKey)
    if not key then
        return ""
    end
    local summary = ns.History:SummarizeKey(key, WINDOW_SECONDS)
    return HistoryPanel.FormatInline(summary)
end
