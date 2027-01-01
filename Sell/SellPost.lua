local ADDON_NAME, ns = ...
local Sell = ns.Sell or {}

ns.Sell = Sell

local call = ns.Compat.CallAuction
local scanLocked = ns.Compat.ScanLocked

local function cachePendingPost(commodity, ...)
    local frame = rawget(_G, "AuctionHouseFrame")
    local sellFrame
    if frame then
        sellFrame = commodity and frame.CommoditiesSellFrame or frame.ItemSellFrame
    end
    if not sellFrame or type(sellFrame.CachePendingPost) ~= "function" then
        return false
    end
    local ok = pcall(sellFrame.CachePendingPost, sellFrame, ...)
    return ok
end

function Sell:GetPostJob()
    return self.postJob
end

function Sell:BuildPostJob(form)
    local duration = self:GetField(form, "duration")
    local stacks = self:GetFormStacks(form)
    for index, stack in ipairs(stacks) do
        stack.status = "pending"
        stack.confirmationRequired = false
    end
    local job = {
        form = form,
        stacks = stacks,
        duration = duration.value,
        quantity = self:GetFormQuantity(form, stacks),
        index = 1,
        total = #stacks,
        completed = 0,
        waitToken = 0,
        confirmationRequired = false,
        cancelRequested = false,
        phase = "waiting",
        waitingForSend = false,
        reportedPosted = 0,
        reportedTotal = nil,
    }
    local normalized = false
    if form.commodity then
        local unit = self:GetField(form, "unitPrice")
        local value, changed = self:NormalizePrice(unit.value)
        unit.value = value
        job.unitPrice = value
        normalized = changed
    else
        local bidField = self:GetField(form, "bid")
        local buyoutField = self:GetField(form, "buyout")
        local bid, bidChanged = 0, false
        if bidField.value > 0 then
            bid, bidChanged = self:NormalizePrice(bidField.value)
        end
        local buyout, buyoutChanged = 0, false
        if buyoutField.value > 0 then
            buyout, buyoutChanged = self:NormalizePrice(buyoutField.value)
        end
        bidField.value = bid
        buyoutField.value = buyout
        job.bidParam = bid > 0 and bid or nil
        job.buyoutParam = buyout > 0 and buyout or nil
        normalized = bidChanged or buyoutChanged
    end
    job.normalized = normalized
    return job
end

function Sell:FailPostJob(job, message, closeAlways)
    local completed = job.completed or 0
    local total = job.total or 1
    for index, stack in ipairs(job.stacks or {}) do
        if index == job.index then
            stack.status = "failed"
            stack.confirmationRequired = false
        elseif index > job.index then
            stack.status = "skipped"
            stack.confirmationRequired = false
        end
    end
    job.confirmationRequired = false
    job.phase = "failed"
    local text = message or "Auction post failed."
    if total > 1 and completed > 0 then
        text = string.format("%s (%d of %d stacks posted.)", text, completed, total)
    end
    local closeForm = closeAlways or (total > 1 and completed > 0)
    self.posting = false
    self.postJob = nil
    self.postForm = nil
    self.lastError = text
    self:RenderForm()
    self:Notify(text, true)
    if closeForm then
        self:CloseForm()
        if ns.UI and ns.UI.HideSellForm then
            ns.UI:HideSellForm()
        end
    end
    self:RefreshBags()
    return false
end

function Sell:CompletePostJob(job, cancelled)
    local total = job.total or 1
    local completed = job.completed or 0
    job.confirmationRequired = false
    self.posting = false
    self.postJob = nil
    self.postForm = nil
    self.lastError = nil
    if job.form and ns.Actions and ns.Actions.OnPostSucceeded and (not cancelled or (job.completed or 0) > 0) then
        ns.Actions:OnPostSucceeded(job.form)
    end
    self:CloseForm()
    if ns.UI and ns.UI.HideSellForm then
        ns.UI:HideSellForm()
    end
    if cancelled then
        self:Notify(string.format("Posted %d of %d stacks; remaining cancelled.", completed, total))
    elseif total > 1 then
        self:Notify(string.format("%d stacks posted.", total))
    else
        self:Notify("Auction posted.")
    end
    if (not cancelled or completed > 0) and ns.Scan and ns.Scan.NotifyAuctionAction then
        ns.Scan:NotifyAuctionAction()
    end
    C_Timer.After(0.2, function()
        if self.active then
            self:RefreshBags()
        end
    end)
end

function Sell:ArmPostTimeout(job, timeout)
    job.waitToken = (job.waitToken or 0) + 1
    local token = job.waitToken
    C_Timer.After(timeout, function()
        if self.posting and self.postJob == job and job.waitToken == token then
            self:FailPostJob(job, "Post status unknown; returning to bags.", true)
        end
    end)
end

function Sell:SetPostProgress(job, completedUnits, confirming)
    local cumulative = 0
    local posted = 0
    local active = false
    for index, stack in ipairs(job.stacks or {}) do
        local quantity = tonumber(stack.quantity) or 0
        cumulative = cumulative + quantity
        stack.confirmationRequired = false
        if quantity > 0 and completedUnits >= cumulative then
            stack.status = "posted"
            posted = index
        elseif not active then
            stack.status = "posting"
            stack.confirmationRequired = confirming and true or false
            job.index = index
            active = true
        else
            stack.status = "pending"
        end
    end
    job.completed = posted
    if not active and #(job.stacks or {}) > 0 then
        job.index = #job.stacks
    end
    job.confirmationRequired = confirming and true or false
end

function Sell:CancelPendingPost()
    local job = self.postJob
    if not self.posting or not job then
        return false
    end
    if job.cancelRequested or (job.total or 1) <= 1 then
        return false
    end
    job.cancelRequested = true
    job.phase = "cancelled"
    call("CancelSell")
    for _, stack in ipairs(job.stacks or {}) do
        if stack.status ~= "posted" then
            stack.status = "skipped"
            stack.confirmationRequired = false
        end
    end
    job.confirmationRequired = false
    self:Notify("Cancelling remaining stacks...")
    self:RenderForm()
    self:CompletePostJob(job, true)
    return true
end

function Sell:SendPostRequest(job)
    if scanLocked() then
        return false
    end
    local anchor = job.stacks[1]
    if not anchor then
        self:CompletePostJob(job)
        return false
    end

    job.phase = "waiting"
    job.waitingForSend = false
    job.reportedPosted = 0
    job.reportedTotal = nil
    self:SetPostProgress(job, 0, false)
    local confirmationRequired = false
    local quantity = job.quantity or 0
    if job.form.commodity then
        local sent, result = call("PostCommodity", anchor.location, job.duration, quantity, job.unitPrice)
        if not sent then
            return self:FailPostJob(job, "Post failed: " .. tostring(result))
        end
        if result == true then
            if not cachePendingPost(true, anchor.location, job.duration, quantity, job.unitPrice) then
                return self:FailPostJob(
                    job,
                    "Post needs Blizzard's confirmation, but the AH confirmation frame is unavailable."
                )
            end
            confirmationRequired = true
        end
    else
        local sent, result = call("PostItem", anchor.location, job.duration, quantity, job.bidParam, job.buyoutParam)
        if not sent then
            return self:FailPostJob(job, "Post failed: " .. tostring(result))
        end
        if result == true then
            if not cachePendingPost(false, anchor.location, job.duration, quantity, job.bidParam, job.buyoutParam) then
                return self:FailPostJob(
                    job,
                    "Post needs Blizzard's confirmation, but the AH confirmation frame is unavailable."
                )
            end
            confirmationRequired = true
        end
    end

    if confirmationRequired then
        self:SetPostProgress(job, 0, true)
    end
    job.confirmationRequired = confirmationRequired

    if ns.Throttle and ns.Throttle:IsQueued() then
        job.phase = "queued"
        job.waitingForSend = true
        self:Notify("Queued for auction house...")
    else
        job.phase = confirmationRequired and "confirming" or "sending"
        job.waitingForSend = false
        self:ArmPostTimeout(job, confirmationRequired and 30 or 10)
        if job.total > 1 then
            if confirmationRequired then
                self:Notify(
                    string.format("Confirm stack %d of %d in Blizzard's confirmation dialog.", job.index, job.total)
                )
            else
                self:Notify(string.format("Posting stack %d of %d...", job.index, job.total))
            end
        elseif confirmationRequired then
            self:Notify("Confirm the post in Blizzard's confirmation dialog.")
        else
            self:Notify("Posting auction...")
        end
    end
    self:RenderForm()
    return true
end

function Sell:HandleMultisellStart()
    if not self.posting or not self.postJob then
        return
    end
    local job = self.postJob
    job.phase = "multisell"
    job.waitingForSend = false
    job.confirmationRequired = false
    self:RenderForm()
end

function Sell:HandleMultisellUpdate(numPosted, total)
    if not self.posting or not self.postJob then
        return
    end
    local job = self.postJob
    numPosted = tonumber(numPosted) or 0
    total = tonumber(total) or 0
    if total <= 0 then
        return
    end
    job.phase = "multisell"
    job.waitingForSend = false
    job.reportedPosted = numPosted
    job.reportedTotal = total
    local fraction = math.max(0, math.min(1, numPosted / total))
    local completedUnits = math.floor((job.quantity or 0) * fraction + 0.5)
    self:SetPostProgress(job, completedUnits, false)
    job.confirmationRequired = false
    if numPosted >= total then
        job.phase = "posted"
        self:SetPostProgress(job, job.quantity or 0, false)
        self:RenderForm()
        self:CompletePostJob(job)
        return
    end
    self:ArmPostTimeout(job, 10)
    if job.total > 1 then
        self:Notify(string.format("Posting stack %d of %d...", job.index, job.total))
    else
        self:Notify("Posting auction...")
    end
    self:RenderForm()
end

function Sell:PostForm(form, confirmed)
    if scanLocked() then
        return false
    end
    if not form or form ~= self.form then
        return false
    end
    if self.posting then
        return false
    end

    local err = self:Validate(form)
    if err then
        self:Notify(err, true)
        return false
    end

    if not confirmed and ns.UI and type(ns.UI.OpenConfirm) == "function" and not (ns.UI.state and ns.UI.state.demo) then
        local warn, text = self:GetVendorWarning(form)
        if warn then
            ns.UI:OpenConfirm(text, function()
                self:PostForm(form, true)
            end, function()
                self:Notify("Listing cancelled.")
            end, "SELLFORM")
            return false
        end
    end

    local job = self:BuildPostJob(form)
    if job.normalized then
        self:Notify("Prices were rounded up to silver for this post.")
    end

    self:SaveDefaults(form)
    self.posting = true
    self.postForm = form
    self.postJob = job
    self.lastError = nil
    return self:SendPostRequest(job)
end

function Sell:HandlePostSuccess()
    if not self.posting then
        return
    end
    local job = self.postJob
    if not job then
        self.posting = false
        self.postForm = nil
        self.lastError = nil
        if ns.Actions and ns.Actions.OnPostSucceeded and self.form then
            ns.Actions:OnPostSucceeded(self.form)
        end
        self:CloseForm()
        if ns.UI and ns.UI.HideSellForm then
            ns.UI:HideSellForm()
        end
        self:Notify("Auction posted.")
        C_Timer.After(0.2, function()
            if self.active then
                self:RefreshBags()
            end
        end)
        return
    end

    job.phase = "posted"
    job.reportedPosted = job.quantity or 0
    job.reportedTotal = job.quantity or 0
    self:SetPostProgress(job, job.quantity or 0, false)
    job.confirmationRequired = false
    self:RenderForm()
    self:CompletePostJob(job)
end

function Sell:HandlePostFailure(message)
    if not self.posting then
        return
    end
    if self.postJob then
        self:FailPostJob(self.postJob, message or "Auction post failed.")
        return
    end
    self.posting = false
    self.postForm = nil
    self.lastError = message or "Auction post failed."
    self:Notify(self.lastError, true)
    self:RefreshBags()
end
