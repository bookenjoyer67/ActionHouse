local ADDON_NAME, ns = ...
local SellForm = {}
SellForm.__index = SellForm

ns.UI = ns.UI or {}
ns.UI.SellForm = SellForm

local FIELD_LINE_HEIGHT = 20
local MAX_FIELDS = 6
local MAX_PROGRESS_ROWS = 5
local PROGRESS_ROW_HEIGHT = 17
local PROGRESS_ROW_START = -26
local PROGRESS_BAR_WIDTH = 180
local PROGRESS_PANEL_TOP = -216
local PROGRESS_PANEL_HEIGHT = 116
local DEFAULT_FOOTER = "j/k select   i/e edit   +/- adjust   Enter/p post   Esc back"
local COLORS = ns.Theme:Current()

local function S(value)
    return ns.Fonts:Scale(value)
end
local STATUS_COLORS = {
    pending = COLORS.dim,
    posting = COLORS.gold,
    confirming = COLORS.gold,
    posted = COLORS.green,
    failed = COLORS.red,
    skipped = COLORS.dim,
    cancelled = COLORS.dim,
}

function SellForm:New(parent)
    local self = setmetatable({}, SellForm)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetSize(620, 380)
    self.frame:SetPoint("CENTER", parent, "CENTER", 0, 20)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 50)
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
    self.title:SetText("Post auction")
    self.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])

    self.itemLine = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlight")
    self.itemLine:SetPoint("TOPLEFT", 16, -42)
    self.itemLine:SetPoint("TOPRIGHT", -16, -42)
    self.itemLine:SetJustifyH("LEFT")
    self.itemLine:SetWordWrap(false)
    self.itemLine:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])

    self.fields = {}
    for index = 1, MAX_FIELDS do
        local line = ns.Fonts:Create(self.frame, "ARTWORK", "ChatFontNormal")
        line:SetPoint("TOPLEFT", 22, -70 - ((index - 1) * FIELD_LINE_HEIGHT))
        line:SetPoint("TOPRIGHT", -22, -70 - ((index - 1) * FIELD_LINE_HEIGHT))
        line:SetHeight(FIELD_LINE_HEIGHT)
        line:SetJustifyH("LEFT")
        line:SetWordWrap(false)
        self.fields[index] = line
    end

    self.summary = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.summary:SetPoint("TOPLEFT", 22, -70 - (MAX_FIELDS * FIELD_LINE_HEIGHT) - 4)
    self.summary:SetPoint("TOPRIGHT", -22, -70 - (MAX_FIELDS * FIELD_LINE_HEIGHT) - 4)
    self.summary:SetJustifyH("LEFT")
    self.summary:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])

    self.progress = CreateFrame("Frame", nil, self.frame)
    self.progress:SetPoint("TOPLEFT", 22, PROGRESS_PANEL_TOP)
    self.progress:SetPoint("TOPRIGHT", -22, PROGRESS_PANEL_TOP)
    self.progress:SetHeight(PROGRESS_PANEL_HEIGHT)
    self.progress:Hide()

    self.progressTitle = ns.Fonts:Create(self.progress, "ARTWORK", "GameFontHighlightSmall")
    self.progressTitle:SetPoint("TOPLEFT", 0, 0)
    self.progressTitle:SetPoint("TOPRIGHT", 0, 0)
    self.progressTitle:SetJustifyH("LEFT")
    self.progressTitle:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])

    self.progressBar = CreateFrame("Frame", nil, self.progress)
    self.progressBar:SetPoint("TOPLEFT", 0, -13)
    self.progressBar:SetPoint("TOPRIGHT", 0, -13)
    self.progressBar:SetHeight(6)
    self.progressBarBg = self.progressBar:CreateTexture(nil, "BACKGROUND")
    self.progressBarBg:SetAllPoints()
    self.progressBarBg:SetColorTexture(COLORS.progressBg[1], COLORS.progressBg[2], COLORS.progressBg[3], 1)
    self.progressBarFill = self.progressBar:CreateTexture(nil, "ARTWORK")
    self.progressBarFill:SetPoint("TOPLEFT", self.progressBar, "TOPLEFT", 0, 0)
    self.progressBarFill:SetPoint("BOTTOMLEFT", self.progressBar, "BOTTOMLEFT", 0, 0)
    self.progressBarFill:SetWidth(1)
    self.progressBarFill:SetColorTexture(COLORS.progressFill[1], COLORS.progressFill[2], COLORS.progressFill[3], 1)

    self.progressRows = {}
    for index = 1, MAX_PROGRESS_ROWS do
        local offset = PROGRESS_ROW_START - ((index - 1) * PROGRESS_ROW_HEIGHT)
        local row = CreateFrame("Frame", nil, self.progress)
        row:SetPoint("TOPLEFT", self.progress, "TOPLEFT", 0, offset)
        row:SetPoint("TOPRIGHT", self.progress, "TOPRIGHT", 0, offset)
        row:SetHeight(14)

        row.text = ns.Fonts:Create(row, "ARTWORK", "ChatFontNormal")
        row.text:SetPoint("LEFT", 0, 0)
        row.text:SetWidth(330)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)

        row.bar = CreateFrame("Frame", nil, row)
        row.bar:SetSize(PROGRESS_BAR_WIDTH, 10)
        row.bar:SetPoint("RIGHT", row, "RIGHT", 0, 0)

        row.barBg = row.bar:CreateTexture(nil, "BACKGROUND")
        row.barBg:SetAllPoints()
        row.barBg:SetColorTexture(COLORS.progressBg[1], COLORS.progressBg[2], COLORS.progressBg[3], 1)

        row.barFill = row.bar:CreateTexture(nil, "ARTWORK")
        row.barFill:SetPoint("TOPLEFT", row.bar, "TOPLEFT", 0, 0)
        row.barFill:SetPoint("BOTTOMLEFT", row.bar, "BOTTOMLEFT", 0, 0)
        row.barFill:SetWidth(PROGRESS_BAR_WIDTH)
        row.barFill:SetColorTexture(COLORS.progressFill[1], COLORS.progressFill[2], COLORS.progressFill[3], 1)

        row:Hide()
        self.progressRows[index] = row
    end

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", 16, 14)
    self.footer:SetText(DEFAULT_FOOTER)
    self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])

    self.progressPhase = 0
    self:SetProgressAnimation(false)
    self:Layout()
    return self
end

function SellForm:SetProgressAnimation(enabled)
    if not self.frame then
        return
    end
    enabled = enabled == true
    if self.progressAnimationActive == enabled then
        return
    end
    self.progressAnimationActive = enabled
    if enabled then
        self.frame:SetScript("OnUpdate", function(_, elapsed)
            self:OnUpdate(elapsed)
        end)
    else
        self.frame:SetScript("OnUpdate", nil)
    end
end

function SellForm:Layout()
    if not self.frame then
        return
    end
    local parent = self.frame:GetParent()
    local parentWidth = parent and parent.GetWidth and parent:GetWidth() or 0
    local parentHeight = parent and parent.GetHeight and parent:GetHeight() or 0
    local width = S(620)
    local height = S(380)
    if parentWidth and parentWidth > 0 then
        width = math.min(width, math.max(S(360), parentWidth - S(20)))
    end
    if parentHeight and parentHeight > 0 then
        height = math.min(height, math.max(S(260), parentHeight - S(20)))
    end
    self.frame:SetSize(width, height)

    local side = S(22)
    local innerWidth = math.max(1, width - side * 2)
    local barWidth = math.max(S(80), math.min(S(PROGRESS_BAR_WIDTH), innerWidth * 0.35))
    self.progressBarWidth = barWidth
    local rowTextWidth = math.max(S(120), innerWidth - barWidth - S(8))

    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", S(16), -S(14))
    self.itemLine:ClearAllPoints()
    self.itemLine:SetPoint("TOPLEFT", S(16), -S(42))
    self.itemLine:SetPoint("TOPRIGHT", -S(16), -S(42))

    local fieldLineHeight = S(FIELD_LINE_HEIGHT)
    local fieldsTop = S(70)
    for index, line in ipairs(self.fields) do
        local y = -(fieldsTop + (index - 1) * fieldLineHeight)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", side, y)
        line:SetPoint("TOPRIGHT", -side, y)
        line:SetHeight(fieldLineHeight)
    end
    local summaryY = -(fieldsTop + (MAX_FIELDS * fieldLineHeight) + S(4))
    self.summary:ClearAllPoints()
    self.summary:SetPoint("TOPLEFT", side, summaryY)
    self.summary:SetPoint("TOPRIGHT", -side, summaryY)

    self.progress:ClearAllPoints()
    self.progress:SetPoint("TOPLEFT", side, -S(216))
    self.progress:SetPoint("TOPRIGHT", -side, -S(216))
    self.progress:SetHeight(S(PROGRESS_PANEL_HEIGHT))
    self.progressTitle:ClearAllPoints()
    self.progressTitle:SetPoint("TOPLEFT", 0, 0)
    self.progressTitle:SetPoint("TOPRIGHT", 0, 0)
    self.progressBar:ClearAllPoints()
    self.progressBar:SetPoint("TOPLEFT", 0, -S(13))
    self.progressBar:SetPoint("TOPRIGHT", 0, -S(13))
    self.progressBar:SetHeight(S(6))
    for index, row in ipairs(self.progressRows) do
        local offset = -(S(-PROGRESS_ROW_START) + (index - 1) * S(PROGRESS_ROW_HEIGHT))
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.progress, "TOPLEFT", 0, offset)
        row:SetPoint("TOPRIGHT", self.progress, "TOPRIGHT", 0, offset)
        row:SetHeight(S(15))
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", 0, 0)
        row.text:SetWidth(rowTextWidth)
        row.bar:SetSize(barWidth, S(10))
        row.barFill:SetWidth(barWidth)
    end
    self.footer:ClearAllPoints()
    self.footer:SetPoint("BOTTOMLEFT", S(16), S(14))
end

function SellForm:IsShown()
    return self.frame and self.frame:IsShown()
end

function SellForm:GetForm()
    return self.form
end

function SellForm:Show(form)
    if not form then
        return
    end
    self.form = form
    self.progressPhase = 0
    self:Layout()
    self:Render()
    self.frame:Show()
    if ns.UI then
        ns.UI.state.mode = "SELLFORM"
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end

function SellForm:Hide()
    if not self.frame then
        return
    end
    self.frame:Hide()
    self.form = nil
    self.progressSnapshot = nil
    self.progressState = nil
    self.activeProgressRow = nil
    self.overallAnimated = false
    self:SetProgressAnimation(false)
    if self.progress then
        self.progress:Hide()
    end
    if self.footer then
        self.footer:SetText(DEFAULT_FOOTER)
        self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
    end
    if ns.Sell then
        ns.Sell:CloseForm()
    end
    if ns.UI and ns.UI.state.mode == "SELLFORM" then
        ns.UI.state.mode = "NORMAL"
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end

function SellForm:ApplyTheme()
    if not self.frame then
        return
    end
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    self.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    self.itemLine:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
    self.summary:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
    self.progressTitle:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    self.progressBarBg:SetColorTexture(COLORS.progressBg[1], COLORS.progressBg[2], COLORS.progressBg[3], 1)
    self.progressBarFill:SetColorTexture(COLORS.progressFill[1], COLORS.progressFill[2], COLORS.progressFill[3], 1)
    for _, row in ipairs(self.progressRows or {}) do
        row.barBg:SetColorTexture(COLORS.progressBg[1], COLORS.progressBg[2], COLORS.progressBg[3], 1)
        row.barFill:SetColorTexture(COLORS.progressFill[1], COLORS.progressFill[2], COLORS.progressFill[3], 1)
    end
    self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
    if self.form then
        self:Render()
    end
end

function SellForm:GetProgressSnapshot()
    return self.progressSnapshot or {}
end

function SellForm:GetProgressState()
    return self.progressState or {}
end

function SellForm:PulseFraction()
    local phase = self.progressPhase or 0
    local wave = (math.sin(phase * math.pi * 2) + 1) / 2
    return 0.2 + wave * 0.55
end

function SellForm:OnUpdate(elapsed)
    if not self.progress or not self.progress:IsShown() then
        return
    end
    if not self.activeProgressRow and not self.overallAnimated then
        return
    end
    self.progressPhase = ((self.progressPhase or 0) + (elapsed or 0)) % 1
    local fraction = self:PulseFraction()
    if self.activeProgressRow then
        local barWidth = self.progressBarWidth or S(PROGRESS_BAR_WIDTH)
        local width = math.max(1, math.floor(barWidth * fraction))
        self.activeProgressRow.barFill:Show()
        self.activeProgressRow.barFill:SetWidth(width)
    end
    if self.overallAnimated and self.progressBar then
        local available = self.progressBar:GetWidth() or 0
        if available > 0 then
            self.progressBarFill:Show()
            self.progressBarFill:SetWidth(math.max(1, math.floor(available * fraction)))
        end
    end
end

function SellForm:UpdateProgress()
    local job = ns.Sell and ns.Sell.GetPostJob and ns.Sell:GetPostJob() or nil
    local posting = ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting()
    if not posting or not job or #(job.stacks or {}) == 0 then
        self.progressSnapshot = nil
        self.progressState = nil
        self.activeProgressRow = nil
        self.overallAnimated = false
        self:SetProgressAnimation(false)
        self.progress:Hide()
        self.footer:SetText(DEFAULT_FOOTER)
        self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
        return
    end

    local phase = job.phase or "waiting"
    local total = #job.stacks
    local quantity = tonumber(job.quantity) or 0
    local active = math.max(1, math.min(total, tonumber(job.index) or 1))
    local visible = math.min(total, MAX_PROGRESS_ROWS)
    local start = 1
    if total > visible then
        start = math.max(1, math.min(total - visible + 1, active - math.floor(visible / 2)))
    end
    local stackWord = total == 1 and "stack" or "stacks"

    local overallFraction = 0
    local overallAnimated = false
    local title
    local reportedPosted = tonumber(job.reportedPosted) or 0
    local reportedTotal = tonumber(job.reportedTotal)
    if phase == "queued" then
        title = string.format("Queued for auction house — %d %s, %d items", total, stackWord, quantity)
        overallAnimated = true
    elseif phase == "waiting" then
        title = string.format("Submitting post — %d %s, %d items", total, stackWord, quantity)
        overallAnimated = true
    elseif phase == "confirming" or job.confirmationRequired then
        title = string.format("Confirm in Blizzard's dialog — %d %s, %d items", total, stackWord, quantity)
        overallAnimated = true
    elseif phase == "sending" then
        title = string.format("Sending to auction house — %d %s, %d items", total, stackWord, quantity)
        overallAnimated = true
    elseif phase == "multisell" then
        if reportedTotal and reportedTotal > 0 then
            overallFraction = math.max(0, math.min(1, reportedPosted / reportedTotal))
            title = string.format(
                "Posting — %d / %d  (%d %s, %d items)",
                reportedPosted,
                reportedTotal,
                total,
                stackWord,
                quantity
            )
        else
            title = string.format("Posting multi-sell — %d %s, %d items", total, stackWord, quantity)
            overallAnimated = true
        end
    elseif phase == "posted" then
        overallFraction = 1
        title = string.format("Posted %d %s (%d items)", total, stackWord, quantity)
    elseif phase == "failed" then
        title = string.format("Post failed — %d %s, %d items", total, stackWord, quantity)
    elseif phase == "cancelled" then
        title = string.format("Post cancelled — %d %s, %d items", total, stackWord, quantity)
    else
        title = string.format("Preparing post — %d %s, %d items", total, stackWord, quantity)
    end
    if total > visible then
        title = title .. string.format("   (showing %d-%d)", start, start + visible - 1)
    end

    local snapshot = {}
    self.activeProgressRow = nil
    for slot = 1, MAX_PROGRESS_ROWS do
        local row = self.progressRows[slot]
        local stackIndex = start + slot - 1
        local stack = slot <= visible and job.stacks[stackIndex] or nil
        if stack then
            local status = stack.status or "pending"
            local label = status
            if status == "posting" and stack.confirmationRequired then
                label = "confirming"
            elseif (phase == "queued" or phase == "waiting") and stackIndex == 1 then
                label = "queued"
            elseif
                (job.cancelRequested and stackIndex > active and status == "pending")
                or (phase == "cancelled" and status ~= "posted")
            then
                label = "cancelled"
            end
            row.text:SetText(
                string.format(
                    "Stack %d/%d  slot %s  x%d  %s",
                    stackIndex,
                    total,
                    tostring(stack.slot or "?"),
                    tonumber(stack.quantity) or 0,
                    label
                )
            )
            local color = STATUS_COLORS[label] or STATUS_COLORS[status] or STATUS_COLORS.pending
            row.text:SetTextColor(color[1], color[2], color[3])

            local fraction = 0
            if status == "posted" or status == "failed" then
                fraction = 1
            elseif status == "posting" then
                if phase == "queued" or phase == "waiting" then
                    fraction = 0
                    label = "queued"
                    color = STATUS_COLORS.pending
                else
                    fraction = self:PulseFraction()
                    self.activeProgressRow = row
                end
            elseif job.cancelRequested and stackIndex > active and status == "pending" then
                fraction = 0
            end
            if fraction <= 0 then
                row.barFill:Hide()
            else
                row.barFill:Show()
                local barWidth = self.progressBarWidth or S(PROGRESS_BAR_WIDTH)
                row.barFill:SetWidth(math.max(1, math.floor(barWidth * fraction)))
            end
            row.barFill:SetColorTexture(color[1], color[2], color[3], 1)
            row:Show()
            snapshot[#snapshot + 1] = {
                index = stackIndex,
                total = total,
                quantity = stack.quantity,
                slot = stack.slot,
                status = status,
                label = label,
                confirmationRequired = stack.confirmationRequired and true or false,
            }
        else
            row:Hide()
        end
    end
    self.progressSnapshot = snapshot

    self.overallAnimated = overallAnimated
    if overallAnimated then
        overallFraction = self:PulseFraction()
    end
    if self.progressBar then
        local available = self.progressBar:GetWidth() or 0
        if overallFraction <= 0 or available <= 0 then
            self.progressBarFill:Hide()
        else
            self.progressBarFill:Show()
            self.progressBarFill:SetWidth(math.max(1, math.floor(available * overallFraction)))
        end
        local overallColor = STATUS_COLORS.posting
        if phase == "posted" then
            overallColor = STATUS_COLORS.posted
        elseif phase == "failed" then
            overallColor = STATUS_COLORS.failed
        elseif phase == "cancelled" then
            overallColor = STATUS_COLORS.cancelled
        elseif phase == "queued" or phase == "waiting" then
            overallColor = STATUS_COLORS.pending
        end
        self.progressBarFill:SetColorTexture(overallColor[1], overallColor[2], overallColor[3], 1)
    end
    self.progressTitle:SetText(title)
    self.progress:Show()
    self:SetProgressAnimation(self.activeProgressRow ~= nil or self.overallAnimated)

    local remaining = total - active
    local footer
    if job.cancelRequested then
        footer = "Cancelling remaining stacks..."
    elseif phase == "queued" then
        footer = "Queued for auction house..."
    elseif phase == "waiting" then
        footer = "Submitting post..."
    elseif phase == "confirming" or job.confirmationRequired then
        footer = "Confirm posting in Blizzard's dialog..."
    elseif phase == "sending" then
        footer = "Sending to auction house..."
    elseif phase == "multisell" then
        if job.total > 1 then
            footer = string.format("Posting stack %d of %d...", active, total)
        else
            footer = "Posting auction..."
        end
    else
        footer = string.format("Posting stack %d of %d...", active, total)
    end
    if
        not job.cancelRequested
        and phase ~= "posted"
        and phase ~= "failed"
        and phase ~= "cancelled"
        and remaining > 0
        and total > 1
    then
        footer = footer .. "   Esc cancel remaining"
    end
    self.footer:SetText(footer)
    self.footer:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    self.progressState = {
        phase = phase,
        title = title,
        footer = footer,
        stacks = total,
        quantity = quantity,
        posted = reportedPosted,
        totalReported = reportedTotal,
        fraction = overallFraction,
        cancelRequested = job.cancelRequested and true or false,
    }
end

function SellForm:Render()
    local form = self.form
    if not form then
        return
    end

    if form.stacks then
        self.itemLine:SetText(
            string.format(
                "%s   %d stacks (%d items)   %s",
                tostring(form.name or "?"),
                #ns.Sell:GetFormStacks(form),
                ns.Sell:GetFormQuantity(form),
                form.commodity and "commodity" or "item"
            )
        )
    else
        self.itemLine:SetText(
            string.format(
                "%s   bag %s slot %s   %s available   %s",
                tostring(form.name or "?"),
                tostring(form.bag or "?"),
                tostring(form.slot or "?"),
                tostring(form.available or "?"),
                form.commodity and "commodity" or "item"
            )
        )
    end

    for index = 1, MAX_FIELDS do
        local line = self.fields[index]
        local field = form.fields and form.fields[index]
        if field then
            local prefix = index == form.selected and "> " or "  "
            line:SetText(string.format("%s%-12s %s", prefix, ns.Sell:FieldLabel(field), ns.Sell:FieldDisplay(field)))
            if index == form.selected then
                line:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
            else
                line:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
            end
            line:Show()
        else
            line:Hide()
        end
    end

    local deposit = ns.Sell:GetDeposit(form)
    local total = ns.Sell:GetTotal(form)
    local priceLabel = ns.Sell.GetPriceLabel and ns.Sell:GetPriceLabel(form) or "none"
    self.summary:SetText(
        string.format(
            "Deposit: %s     Expected: %s     Price: %s",
            deposit and ns.Money.Format(deposit) or "unknown",
            ns.Money.Format(total),
            priceLabel
        )
    )
    self:UpdateProgress()
end

function SellForm:Select(delta)
    local form = self.form
    if not form or not form.fields or #form.fields == 0 then
        return
    end
    form.selected = form.selected + (delta or 0)
    while form.selected < 1 do
        form.selected = form.selected + #form.fields
    end
    while form.selected > #form.fields do
        form.selected = form.selected - #form.fields
    end
    self:Render()
end

function SellForm:EditSelected()
    local form = self.form
    if not form then
        return
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return
    end
    local field = form.fields and form.fields[form.selected]
    if not field then
        return
    end

    local label = field.label
    local initial
    if field.kind == "money" then
        initial = field.value > 0 and ns.Money.Format(field.value) or ""
    elseif field.kind == "duration" then
        initial = ns.Sell:FieldDisplay(field)
    else
        initial = tostring(field.value)
    end

    ns.UI.prompt:Open(label:sub(1, 3), initial, "sellfield", function(text)
        local ok, err = ns.Sell:SetFieldFromText(form, field.key, text)
        if not ok then
            ns.UI:SetMessage(err or "Invalid value.", true)
        end
        self:Render()
    end)
end

function SellForm:Adjust(delta)
    local form = self.form
    if not form then
        return
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return
    end
    local field = form.fields and form.fields[form.selected]
    if not field then
        return
    end
    local ok, err = ns.Sell:AdjustField(form, field.key, delta)
    if not ok and err then
        ns.UI:SetMessage(err, true)
    end
    self:Render()
end

function SellForm:Post()
    local form = self.form
    if not form then
        return
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return
    end
    if ns.Sell:IsPriceQueryPending() and not form.priceTouched then
        ns.UI:SetMessage("Looking up the auction price; wait a moment.", true)
        return
    end
    local err = ns.Sell:Validate(form)
    if err then
        ns.UI:SetMessage(err, true)
        return
    end

    ns.Sell:PostForm(form)
    if self.form then
        self:Render()
    end
end

function SellForm:Key(token)
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        if token == "Esc" then
            ns.Sell:CancelPendingPost()
        end
        return true
    end
    if token == "Esc" or token == "q" or token == "Backspace" then
        self:Hide()
    elseif token == "j" or token == "Down" or token == "Tab" then
        self:Select(1)
    elseif token == "k" or token == "Up" or token == "S-Tab" then
        self:Select(-1)
    elseif token == "i" or token == "e" then
        self:EditSelected()
    elseif token == "+" or token == "=" then
        self:Adjust(1)
    elseif token == "-" then
        self:Adjust(-1)
    elseif token == "Enter" or token == "p" or token == "P" then
        self:Post()
    elseif token == "?" then
        ns.UI:ShowHelp()
    elseif token == ":" then
        ns.UI:OpenCommand()
    elseif token == "Q" then
        ns.UI:CloseAH()
    end
    return true
end
