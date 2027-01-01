local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local SellForm = ns.UI.SellForm or {}
ns.UI.SellForm = SellForm

local internal = SellForm.internal or {}
SellForm.internal = internal

local MAX_FIELDS = internal.MAX_FIELDS
local MAX_PROGRESS_ROWS = internal.MAX_PROGRESS_ROWS
local DEFAULT_FOOTER = internal.DEFAULT_FOOTER
local COLORS = internal.COLORS
local firstPricePart = internal.firstPricePart

local STATUS_COLORS = {
    pending = COLORS.dim,
    posting = COLORS.gold,
    confirming = COLORS.gold,
    posted = COLORS.green,
    failed = COLORS.red,
    skipped = COLORS.dim,
    cancelled = COLORS.dim,
}

function SellForm:UpdateButtons(posting, job)
    if not self.postButton or not self.cancelButton then
        return
    end
    posting = posting == true and job ~= nil
    local total = 0
    local active = 0
    local phase = nil
    local canCancel = false
    if posting then
        total = #((job and job.stacks) or {})
        active = math.max(1, math.min(total, tonumber(job.index) or 1))
        phase = job.phase or "waiting"
        canCancel = total > 1
            and not job.cancelRequested
            and active < total
            and phase ~= "posted"
            and phase ~= "failed"
            and phase ~= "cancelled"
    end
    local cancelRequested = posting and job.cancelRequested and true or false
    if
        self.buttonPosting == posting
        and self.buttonTotal == total
        and self.buttonActive == active
        and self.buttonPhase == phase
        and self.buttonCanCancel == canCancel
        and self.buttonCancelRequested == cancelRequested
    then
        return
    end
    self.buttonPosting = posting
    self.buttonTotal = total
    self.buttonActive = active
    self.buttonPhase = phase
    self.buttonCanCancel = canCancel
    self.buttonCancelRequested = cancelRequested
    if posting then
        self.postButton.disabled = true
        self.postButton.label:SetText("Posting...")
        self.cancelButton.disabled = not canCancel
        self.cancelButton.label:SetText(canCancel and "Cancel Remaining" or "Cancel")
    else
        self.postButton.disabled = false
        self.postButton.label:SetText("Post Auction")
        self.cancelButton.disabled = false
        self.cancelButton.label:SetText("Close")
    end
    self:StyleButton(self.postButton)
    self:StyleButton(self.cancelButton)
end

function SellForm:CancelOrClose()
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        if ns.Sell.CancelPendingPost then
            ns.Sell:CancelPendingPost()
        end
        return
    end
    self:Hide()
end

function SellForm:UpdateProgress()
    local job = ns.Sell and ns.Sell.GetPostJob and ns.Sell:GetPostJob() or nil
    local posting = ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting()
    if not posting or not job or #(job.stacks or {}) == 0 then
        local wasActive = self.progressActive
        self.progressActive = false
        if self.progressSnapshot ~= nil then
            self.progressSnapshot = nil
        end
        if self.progressState ~= nil then
            self.progressState = nil
        end
        if wasActive or not self.progressInitialized then
            self.progressInitialized = true
            self.progressBar:Hide()
            self.progress:Hide()
            self.footer:SetText(DEFAULT_FOOTER)
            self.footer:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
        end
        self:UpdateButtons(false)
        return
    end
    self.progressInitialized = true
    self.progressActive = true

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
    local itemWord = quantity == 1 and "item" or "items"

    local overallFraction = 0
    local hasOverallBar = false
    local title
    local reportedPosted = tonumber(job.reportedPosted) or 0
    local reportedTotal = tonumber(job.reportedTotal)
    if reportedTotal and reportedTotal > 0 then
        overallFraction = math.max(0, math.min(1, reportedPosted / reportedTotal))
        hasOverallBar = true
    end
    if phase == "queued" then
        title = string.format("Queued for auction house — %d %s, %d %s", total, stackWord, quantity, itemWord)
    elseif phase == "waiting" then
        title = string.format("Submitting post — %d %s, %d %s", total, stackWord, quantity, itemWord)
    elseif phase == "confirming" or job.confirmationRequired then
        title = string.format("Confirm in Blizzard's dialog — %d %s, %d %s", total, stackWord, quantity, itemWord)
    elseif phase == "sending" then
        title = string.format("Sending to auction house — %d %s, %d %s", total, stackWord, quantity, itemWord)
    elseif phase == "multisell" then
        if reportedTotal and reportedTotal > 0 then
            title = string.format(
                "Posting — %d / %d  (%d %s, %d %s)",
                reportedPosted,
                reportedTotal,
                total,
                stackWord,
                quantity,
                itemWord
            )
        else
            title = string.format("Posting multi-sell — %d %s, %d %s", total, stackWord, quantity, itemWord)
        end
    elseif phase == "posted" then
        overallFraction = 1
        hasOverallBar = true
        title = string.format("Posted %d %s (%d %s)", total, stackWord, quantity, itemWord)
    elseif phase == "failed" then
        title = string.format("Post failed — %d %s, %d %s", total, stackWord, quantity, itemWord)
    elseif phase == "cancelled" then
        title = string.format("Post cancelled — %d %s, %d %s", total, stackWord, quantity, itemWord)
    else
        title = string.format("Preparing post — %d %s, %d %s", total, stackWord, quantity, itemWord)
    end
    if total > visible then
        title = title .. string.format("   (showing %d-%d)", start, start + visible - 1)
    end

    local previousState = self.progressState
    local previousSnapshot = self.progressSnapshot
    local barWidth = self.progressBar:GetWidth() or 0
    local cancelRequested = job.cancelRequested and true or false
    local same = previousState
        and previousSnapshot
        and previousState.phase == phase
        and previousState.stacks == total
        and previousState.quantity == quantity
        and previousState.posted == reportedPosted
        and previousState.totalReported == reportedTotal
        and previousState.cancelRequested == cancelRequested
        and previousState.active == active
        and previousState.jobTotal == job.total
        and previousState.confirmationRequired == (job.confirmationRequired and true or false)
        and previousState.barWidth == barWidth
        and #previousSnapshot == visible
    if same then
        for slot = 1, visible do
            local stackIndex = start + slot - 1
            local stack = job.stacks[stackIndex]
            local old = previousSnapshot[slot]
            if
                not stack
                or not old
                or old.index ~= stackIndex
                or old.total ~= total
                or old.quantity ~= stack.quantity
                or old.slot ~= stack.slot
                or old.status ~= stack.status
                or old.confirmationRequired ~= (stack.confirmationRequired and true or false)
            then
                same = false
                break
            end
        end
    end
    if same then
        self:UpdateButtons(true, job)
        return
    end

    local snapshot = {}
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

    if hasOverallBar then
        self.progressBar:Show()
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
        end
        self.progressBarFill:SetColorTexture(overallColor[1], overallColor[2], overallColor[3], 1)
    else
        self.progressBar:Hide()
        self.progressBarFill:Hide()
    end
    self.progressTitle:SetText(title)
    self.progress:Show()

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
        hasProgress = hasOverallBar,
        cancelRequested = cancelRequested,
        active = active,
        jobTotal = job.total,
        confirmationRequired = job.confirmationRequired and true or false,
        barWidth = barWidth,
    }
    self:UpdateButtons(true, job)
end

function SellForm:StyleFieldRow(row, index)
    local form = self.form
    if not row or not row.label then
        return
    end
    local selected = form and form.selected == index
    if row.hover and not selected then
        row.bg:SetColorTexture(
            COLORS.cursorFill[1],
            COLORS.cursorFill[2],
            COLORS.cursorFill[3],
            math.min(0.18, COLORS.cursorFill[4] or 0.18)
        )
    else
        row.bg:SetColorTexture(0, 0, 0, 0)
    end
    local color = selected and COLORS.gold or COLORS.text
    row.label:SetTextColor(color[1], color[2], color[3])
end

function SellForm:Render()
    local form = self.form
    if not form then
        return
    end
    local parent = self.frame:GetParent()
    local parentWidth = parent and parent.GetWidth and parent:GetWidth() or 0
    local parentHeight = parent and parent.GetHeight and parent:GetHeight() or 0
    local selected = form.fields and tonumber(form.selected) or 0
    local fieldCount = form.fields and #form.fields or 0
    if
        self.ensureSelected
        or self.layoutParentWidth ~= parentWidth
        or self.layoutParentHeight ~= parentHeight
        or self.layoutScale ~= ns.Fonts:GetPercent()
        or self.layoutScroll ~= (self.scroll or 0)
        or self.layoutSelected ~= selected
        or self.layoutFieldCount ~= fieldCount
    then
        self:Layout()
    end

    local quantityField = ns.Sell:GetField(form, "quantity")
    local quantityKey = quantityField and quantityField.value or nil
    local stacks
    if
        self.stacksCacheForm == form
        and self.stacksCacheQuantity == quantityKey
        and self.stacksCacheRef == form.stacks
        and self.stacksCacheValue
    then
        stacks = self.stacksCacheValue
    else
        stacks = ns.Sell:GetFormStacks(form)
        self.stacksCacheForm = form
        self.stacksCacheQuantity = quantityKey
        self.stacksCacheRef = form.stacks
        self.stacksCacheValue = stacks
    end
    local quantity = ns.Sell:GetFormQuantity(form, stacks)
    if form.stacks then
        self.itemLine:SetText(
            string.format(
                "%s   %d stacks (%d items)   %s",
                tostring(form.name or "?"),
                #stacks,
                quantity,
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

    if not self.input and not self.priceFocusManual then
        local selectedField = form.fields and form.fields[form.selected]
        if selectedField and selectedField.kind == "money" then
            self.priceFocus = firstPricePart(selectedField.value)
        end
    end

    for index = 1, MAX_FIELDS do
        local row = self.fields[index]
        local field = form.fields and form.fields[index]
        if field then
            local prefix = index == form.selected and "> " or "  "
            if field.kind == "money" then
                row.label:SetText(prefix .. ns.Sell:FieldLabel(field))
                local copper = math.max(0, math.floor(tonumber(field.value) or 0))
                local gold = math.floor(copper / 10000)
                local silver = math.floor((copper % 10000) / 100)
                local rest = copper % 100
                for _, part in ipairs(self.priceParts[index] or {}) do
                    if self.input and self.input.row == index and self.input.part == part.key then
                        if self.input.replace then
                            part.label:SetText(self.input.text ~= "" and self.input.text or "0")
                        else
                            part.label:SetText(self.input.text ~= "" and (self.input.text .. "_") or "_")
                        end
                    else
                        local value
                        if part.key == "gold" then
                            value = gold
                        elseif part.key == "silver" then
                            value = silver
                        else
                            value = rest
                        end
                        part.label:SetText(value > 0 and tostring(value) or "")
                    end
                    part:Show()
                    self:StylePricePart(part, index)
                end
            else
                for _, part in ipairs(self.priceParts[index] or {}) do
                    part.hover = nil
                    part:Hide()
                end
                if field.kind == "duration" then
                    row.label:SetText(prefix .. ns.Sell:FieldLabel(field))
                else
                    row.label:SetText(
                        string.format("%s%-12s %s", prefix, ns.Sell:FieldLabel(field), ns.Sell:FieldDisplay(field))
                    )
                end
            end
            self:StyleFieldRow(row, index)
            row:Show()
        else
            for _, part in ipairs(self.priceParts[index] or {}) do
                part.hover = nil
                part:Hide()
            end
            row.hover = nil
            row:Hide()
        end
    end

    local durationField = form.fields and form.fields[2]
    local durationShown = durationField and durationField.kind == "duration"
    local durationLabels = ns.Sell:DurationLabels()
    for value, option in ipairs(self.durationOptions or {}) do
        if durationShown then
            option.label:SetText(durationLabels[value] or "")
            option:Show()
            self:StyleDurationOption(option)
        else
            option:Hide()
        end
    end

    if self.input then
        self.priceHint:Show()
    else
        self.priceHint:Hide()
    end

    local durationValue = form.fields and form.fields[2] and form.fields[2].value or nil
    local deposit
    if
        self.depositCacheForm == form
        and self.depositCacheQuantity == quantity
        and self.depositCacheDuration == durationValue
        and self.depositCacheItem == form.itemID
        and self.depositCacheLocation == form.location
    then
        deposit = self.depositCacheValue
    else
        deposit = ns.Sell:GetDeposit(form, stacks)
        self.depositCacheForm = form
        self.depositCacheQuantity = quantity
        self.depositCacheDuration = durationValue
        self.depositCacheItem = form.itemID
        self.depositCacheLocation = form.location
        self.depositCacheValue = deposit
    end
    local total = ns.Sell:GetTotal(form, stacks)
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
