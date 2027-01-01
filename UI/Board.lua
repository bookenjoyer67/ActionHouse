local ADDON_NAME, ns = ...
local Board = {}
Board.__index = Board

ns.UI = ns.UI or {}
ns.UI.Board = Board

local internal = Board.internal or {}
Board.internal = internal

local PANEL_WIDTH = 760
local PANEL_HEIGHT = 460
local ROW_COUNT = 11

local function S(value)
    return ns.Fonts:Scale(value)
end

local colors = ns.Theme.Current

local setColor = ns.SetTextColor

local function shortMoney(value)
    value = tonumber(value)
    if not value or value <= 0 then
        return "0c"
    end
    return ns.Money.FormatShort(value)
end

local function ageText(observedAt)
    if not observedAt then
        return "never"
    end
    if ns.History and ns.History.FormatAge then
        return ns.History:FormatAge(observedAt)
    end
    return "?"
end

local function rowColor(status, highlighted)
    local theme = colors()
    if highlighted then
        return theme.selectedText or theme.text
    end
    if status == "ready" or status == "have" then
        return theme.green
    elseif status == "cached-ready" or status == "cached-above" then
        return theme.gold
    elseif status == "above" or status == "unavailable" then
        return theme.red
    elseif status == "short" or status == "blocked" then
        return theme.gold
    end
    return theme.text
end

internal.colors = colors
internal.setColor = setColor
internal.shortMoney = shortMoney
internal.ageText = ageText
internal.rowColor = rowColor
internal.ROW_COUNT = ROW_COUNT

function Board:New(parent)
    local self = setmetatable({}, Board)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetSize(PANEL_WIDTH, PANEL_HEIGHT)
    self.frame:SetPoint("CENTER", parent, "CENTER", 0, 8)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 55)
    self.frame:EnableMouse(true)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()

    self.borderTop = self.frame:CreateTexture(nil, "BORDER")
    self.borderTop:SetPoint("TOPLEFT")
    self.borderTop:SetPoint("TOPRIGHT")
    self.borderTop:SetHeight(1)

    self.title = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontNormalLarge")
    self.title:SetPoint("TOPLEFT", S(16), -S(12))
    self.title:SetText("Targets")

    self.close = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.close:SetPoint("TOPRIGHT", -S(16), -S(16))
    self.close:SetText("q closes")

    self.header = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontNormalSmall")
    self.header:SetPoint("TOPLEFT", S(36), -S(38))
    self.header:SetPoint("TOPRIGHT", -S(16), -S(38))
    self.header:SetJustifyH("LEFT")
    self.header:SetWordWrap(false)

    self.note = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.note:SetPoint("TOPLEFT", S(16), -S(58))
    self.note:SetPoint("TOPRIGHT", -S(16), -S(58))
    self.note:SetJustifyH("LEFT")
    self.note:SetWordWrap(true)
    self.note:SetHeight(S(32))

    self.rows = {}
    local firstTop = S(92)
    local rowHeight = S(23)
    for index = 1, ROW_COUNT do
        local row = CreateFrame("Frame", nil, self.frame)
        row:SetPoint("TOPLEFT", S(12), -(firstTop + (index - 1) * rowHeight))
        row:SetPoint("TOPRIGHT", -S(12), -(firstTop + (index - 1) * rowHeight))
        row:SetHeight(rowHeight)
        row:EnableMouse(true)
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta)
            if self.wheelTarget and self.wheelTarget ~= row then
                return
            end
            self:HandleWheel(delta)
        end)
        row:SetScript("OnEnter", function()
            self.wheelTarget = row
            if ns.UI then
                ns.UI.wheelHoverTarget = row
            end
        end)
        row:SetScript("OnLeave", function()
            if self.wheelTarget == row then
                self.wheelTarget = nil
                if ns.UI and ns.UI.wheelHoverTarget == row then
                    ns.UI.wheelHoverTarget = nil
                end
            end
        end)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bar = row:CreateTexture(nil, "BORDER")
        row.bar:SetPoint("TOPLEFT")
        row.bar:SetPoint("BOTTOMLEFT")
        row.bar:SetWidth(3)
        row.gutter = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.gutter:SetPoint("LEFT", S(8), 0)
        row.gutter:SetWidth(S(22))
        row.gutter:SetJustifyH("RIGHT")
        row.gutter:SetJustifyV("MIDDLE")
        row.gutter:SetWordWrap(false)
        row.text = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", S(36), 0)
        row.text:SetPoint("RIGHT", -S(4), 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetJustifyV("MIDDLE")
        row.text:SetWordWrap(false)
        row:SetScript("OnMouseDown", function()
            self.cursor = index
            self.top = math.max(1, math.min(self.top, math.max(1, #self.items - ROW_COUNT + 1)))
            self:Render(true)
        end)
        row:Hide()
        self.rows[index] = row
    end

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", S(16), S(14))
    self.footer:SetPoint("BOTTOMRIGHT", -S(16), S(14))
    self.footer:SetJustifyH("LEFT")
    self.footer:SetWordWrap(false)

    self.frame:SetScript("OnMouseWheel", function(_, delta)
        if self.wheelTarget and self.wheelTarget:IsShown() then
            return
        end
        self:HandleWheel(delta)
    end)
    self.frame:EnableMouseWheel(true)

    self.kind = "targets"
    self.kitName = nil
    self.cursor = 1
    self.top = 1
    self.items = {}
    self.busy = false
    self.noteText = ""
    self.noteError = false
    self.previousMode = nil
    self.pendingG = false
    return self
end

function Board:IsShown()
    return self.frame and self.frame:IsShown()
end

function Board:HandleWheel(delta)
    if ns.UI and ns.UI.HandleZoomWheel and ns.UI:HandleZoomWheel(delta) then
        return
    end
    if self:IsShown() and not self.busy then
        self:Move(delta > 0 and -3 or 3)
    end
end

function Board:SetBusy(busy)
    self.busy = busy and true or false
end

function Board:SetNote(text, isError)
    self.noteText = tostring(text or "")
    self.noteError = isError and true or false
end

function Board:Clamp()
    local total = #self.items
    if total == 0 then
        self.cursor = 1
        self.top = 1
        return
    end
    if self.cursor < 1 then
        self.cursor = 1
    elseif self.cursor > total then
        self.cursor = total
    end
    local maxTop = math.max(1, total - ROW_COUNT + 1)
    local scrolloff = ns.db and ns.db.scrolloff or 10
    local margin = math.min(math.max(0, tonumber(scrolloff) or 0), math.floor((ROW_COUNT - 1) / 2))
    if self.cursor < self.top + margin then
        self.top = self.cursor - margin
    elseif self.cursor >= self.top + ROW_COUNT - margin then
        self.top = self.cursor - ROW_COUNT + margin + 1
    end
    if self.top < 1 then
        self.top = 1
    elseif self.top > maxTop then
        self.top = maxTop
    end
end

function Board:Show(kind, opts)
    opts = opts or {}
    if not self:IsShown() then
        self.previousMode = ns.UI and ns.UI.state and ns.UI.state.mode or nil
        if self.previousMode == "BOARD" then
            self.previousMode = nil
        end
    end
    self.kind = kind or self.kind or "targets"
    self.kitName = opts.kit or (self.kind == "kit" and self.kitName) or nil
    self.busy = opts.busy and true or false
    if opts.note then
        self:SetNote(opts.note, opts.noteError)
    elseif not opts.keepNote then
        self.noteText = ""
        self.noteError = false
    end
    if opts.focus then
        self.cursor = math.max(1, tonumber(opts.focus) or 1)
    elseif opts.resetCursor ~= false then
        self.cursor = 1
        self.top = 1
    end
    self.pendingG = false
    self.frame:Show()
    if ns.UI then
        ns.UI.state.mode = "BOARD"
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
    self:Render()
    if self.kind == "targets" and opts.refresh ~= false then
        self:MaybeAutoRefresh()
    end
end

function Board:Hide()
    if not self.frame or not self:IsShown() then
        return
    end
    if ns.Actions and ns.Actions.CancelBackground and self.busy then
        ns.Actions:CancelBackground()
    end
    self.busy = false
    self.frame:Hide()
    if ns.UI then
        if ns.UI.state.mode == "BOARD" then
            local returnMode = self.previousMode
            if not returnMode or returnMode == "BOARD" then
                returnMode = "NORMAL"
            end
            ns.UI.state.mode = returnMode
        end
        self.previousMode = nil
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end
