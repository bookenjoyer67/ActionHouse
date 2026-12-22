local ADDON_NAME, ns = ...

local CancelService = {}
ns.CancelService = CancelService

-- Shared queue state machine for Owned auction cancels and own-lot cancels.
-- Callers own the single active job pointer; these helpers centralize all
-- queue/pending/prompt transitions so every terminal path clears consistently.

function CancelService.NewJob(rows, skipped, extra)
    local queue = rows or {}
    local job = {
        rows = queue,
        total = #queue,
        index = 1,
        completed = 0,
        failed = 0,
        skipped = skipped or 0,
        pending = {},
        pendingOrder = {},
        sentCount = 0,
        awaitingConfirm = false,
        promptToken = 0,
        token = 0,
        state = "ready",
    }
    for key, value in pairs(extra or {}) do
        if job[key] == nil then
            job[key] = value
        end
    end
    return job
end

function CancelService.PendingCount(job)
    local count = 0
    for _ in pairs((job and job.pending) or {}) do
        count = count + 1
    end
    return count
end

function CancelService.TakePending(job, key)
    if not job or not job.pending or next(job.pending) == nil then
        return nil
    end
    local chosen
    if key ~= nil and job.pending[key] ~= nil then
        chosen = key
    else
        for _, pendingKey in ipairs(job.pendingOrder or {}) do
            if job.pending[pendingKey] ~= nil then
                chosen = pendingKey
                break
            end
        end
    end
    if chosen == nil then
        return nil
    end
    local row = job.pending[chosen]
    job.pending[chosen] = nil
    return chosen, row
end

function CancelService.NextRow(job, isEligible)
    if not job then
        return nil
    end
    while (job.index or 1) <= (job.total or 0) do
        local row = job.rows and job.rows[job.index]
        if row and (not isEligible or isEligible(row)) then
            if not job.awaitingConfirm then
                job.state = "ready"
            end
            return row
        end
        job.skipped = (job.skipped or 0) + 1
        job.index = (job.index or 1) + 1
    end
    job.state = job.awaitingConfirm and "awaiting-confirm" or "exhausted"
    return nil
end

function CancelService.RecordPending(job, key, row)
    if not job or key == nil then
        return nil
    end
    if job.pending[key] == nil then
        job.pending[key] = row
        job.pendingOrder[#job.pendingOrder + 1] = key
        job.sentCount = (job.sentCount or 0) + 1
    end
    job.index = (job.index or 1) + 1
    job.awaitingConfirm = false
    job.promptAuctionID = nil
    job.state = "awaiting-server"
    return key
end

function CancelService.BeginPrompt(job, auctionID)
    if not job then
        return nil
    end
    job.awaitingConfirm = true
    job.promptAuctionID = auctionID
    job.promptToken = (job.promptToken or 0) + 1
    job.state = "awaiting-confirm"
    return job.promptToken
end

function CancelService.ClearPrompt(job)
    if not job then
        return
    end
    job.awaitingConfirm = false
    job.promptAuctionID = nil
    job.promptToken = (job.promptToken or 0) + 1
    if job.state == "awaiting-confirm" then
        job.state = "active"
    end
end

function CancelService.StopRemaining(job)
    if not job then
        return 0
    end
    local unsent = 0
    for index = job.index or 1, job.total or 0 do
        if job.rows[index] then
            unsent = unsent + 1
        end
    end
    job.skipped = (job.skipped or 0) + unsent
    job.index = (job.total or 0) + 1
    job.awaitingConfirm = false
    job.state = CancelService.PendingCount(job) > 0 and "stopping" or "stopped"
    return unsent
end

function CancelService.DropPending(job)
    if not job then
        return 0
    end
    local remaining = CancelService.PendingCount(job)
    job.failed = (job.failed or 0) + remaining
    job.pending = {}
    job.pendingOrder = {}
    job.state = "failed"
    return remaining
end

function CancelService.Clear(job, state)
    if not job then
        return nil
    end
    job.token = (job.token or 0) + 1
    job.promptToken = (job.promptToken or 0) + 1
    job.pending = {}
    job.pendingOrder = {}
    job.awaitingConfirm = false
    job.promptAuctionID = nil
    job.state = state or "done"
    return job
end

function CancelService.IsComplete(job)
    if not job then
        return true
    end
    return (job.index or 1) > (job.total or 0) and CancelService.PendingCount(job) == 0 and not job.awaitingConfirm
end
