local ADDON_NAME, ns = ...
local Prompt = {}
Prompt.__index = Prompt

ns.UI = ns.UI or {}
ns.UI.Prompt = Prompt

local MAX_HISTORY = 100
local GHOST_INSET = 2
local QTY_BACKSPACE_WINDOW = 0.5
local QTY_BACKSPACE_DEDUPE = 0.12
local QTY_BACKSPACE_SAME_DEDUPE = 0.05
local QTY_BACKSPACE_HINT = "Press Backspace again to cancel quantity."
local COLORS = ns.Theme:Current()

local trim = ns.Compat.Trim

local function historyTable(key)
    if not ns.db then
        return {}
    end
    ns.db.history = ns.db.history or {}
    ns.db.history[key] = ns.db.history[key] or {}
    return ns.db.history[key]
end

local shiftDown = ns.Compat.IsShiftDown

local function consumeKeyboard(edit)
    if edit.SetPropagateKeyboardInput then
        edit:SetPropagateKeyboardInput(false)
    end
end

-- Restore keyboard propagation only after the current key event has finished,
-- and only while the prompt is not shown/focused again. Restoring it inside
-- OnEscapePressed makes the client's default Escape handler close Blizzard's
-- auction house behind the prompt.
local function releaseKeyboardLater(prompt, edit)
    local function release()
        if not prompt.frame or prompt.frame:IsShown() then
            return
        end
        if edit.HasFocus then
            local ok, focused = pcall(edit.HasFocus, edit)
            if ok and focused then
                return
            end
        end
        if edit.SetPropagateKeyboardInput then
            pcall(edit.SetPropagateKeyboardInput, edit, true)
        end
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, 0, release)
        if ok then
            return
        end
    end
    release()
end

function Prompt.GetHistory(key)
    return historyTable(key or "cmd")
end

function Prompt.AppendHistory(key, text)
    text = trim(text)
    if text == "" then
        return
    end
    local history = historyTable(key or "cmd")
    if history[#history] ~= text then
        history[#history + 1] = text
        if #history > MAX_HISTORY then
            table.remove(history, 1)
        end
    end
end

function Prompt:New(parent)
    local self = setmetatable({}, Prompt)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetHeight(26)
    self.frame:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 10, 46)
    self.frame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, 46)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 60)
    self.frame:EnableMouse(true)
    self.frame:SetScript("OnMouseUp", function(_, button)
        if ns.Keys and ns.Keys.IsMiddleClick and ns.Keys.IsMiddleClick(button) and self.frame:IsShown() then
            self:Close(true)
        end
    end)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])

    self.borderTop = self.frame:CreateTexture(nil, "BORDER")
    self.borderTop:SetPoint("TOPLEFT")
    self.borderTop:SetPoint("TOPRIGHT")
    self.borderTop:SetHeight(1)
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])

    self.prefix = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontNormal")
    self.prefix:SetPoint("LEFT", 8, 0)
    self.prefix:SetWidth(22)
    self.prefix:SetJustifyH("LEFT")
    self.prefix:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])

    self.edit = CreateFrame("EditBox", nil, self.frame)
    self.edit:SetPoint("LEFT", self.prefix, "RIGHT", 2, 0)
    self.edit:SetPoint("RIGHT", self.frame, "RIGHT", -8, 0)
    self.edit:SetHeight(20)
    self.edit:SetAutoFocus(false)
    self.edit:SetMaxLetters(255)
    self.edit:SetFontObject(ChatFontNormal)
    ns.Fonts:Attach(self.edit)
    self.edit:SetTextInsets(2, 2, 0, 0)
    self.edit:SetScript("OnEnterPressed", function()
        consumeKeyboard(self.edit)
        self:Submit()
    end)
    self.edit:SetScript("OnEscapePressed", function()
        consumeKeyboard(self.edit)
        self:Close(true)
    end)
    self.edit:EnableMouse(true)
    self.edit:SetScript("OnMouseUp", function(_, button)
        if ns.Keys and ns.Keys.IsMiddleClick and ns.Keys.IsMiddleClick(button) and self.frame:IsShown() then
            self:Close(true)
        end
    end)
    self.ghost = ns.Fonts:Create(self.frame, "ARTWORK", "ChatFontNormal")
    self.ghost:SetHeight(20)
    self.ghost:SetJustifyH("LEFT")
    self.ghost:SetWordWrap(false)
    self.ghost:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
    self.ghost:Hide()

    self.measure = ns.Fonts:Create(self.frame, "ARTWORK", "ChatFontNormal")
    self.measure:SetPoint("TOPLEFT", self.frame, "TOPLEFT", -1000, 0)
    self.measure:SetAlpha(0)

    self.edit:SetScript("OnTabPressed", function()
        consumeKeyboard(self.edit)
        self:Complete(shiftDown() and -1 or 1)
    end)
    self.edit:SetScript("OnCursorChanged", function()
        self:RefreshSuggestion()
    end)
    self.edit:SetScript("OnTextChanged", function(_, userInput)
        local text = self.edit:GetText() or ""
        local previousLength = self.lastTextLength
        if
            self.historyKey == "qty"
            and userInput
            and previousLength
            and #text < previousLength
        then
            self:NoteQtyBackspace("text")
        end
        self.lastTextLength = #text
        if userInput then
            self:ResetCompletion()
            self.suggestStack = {}
        end
        self:RefreshSuggestion()
        if self.onChange then
            self.onChange(self.edit:GetText(), userInput)
        end
        self:EnsureFocus()
    end)
    self.edit:SetScript("OnKeyDown", function(_, key)
        consumeKeyboard(self.edit)
        if ns.Gamepad then
            ns.Gamepad:SetActive(false)
        end
        self:EnsureFocus()
        if (key == "BACKSPACE" or key == "Backspace") and self.historyKey == "qty" then
            self:NoteQtyBackspace("key")
        elseif key == "SPACE" and self.historyKey == "qty" then
            self:Submit()
        elseif key == "UP" then
            self:History(-1)
        elseif key == "DOWN" then
            self:History(1)
        end
    end)
    self.edit:SetScript("OnEditFocusGained", function()
        consumeKeyboard(self.edit)
        if ns.UI then
            ns.UI:UpdateStatus()
        end
    end)
    self.edit:SetScript("OnEditFocusLost", function()
        releaseKeyboardLater(self, self.edit)
        if ns.UI then
            ns.UI:UpdateStatus()
        end
    end)

    if ns.Gamepad then
        ns.Gamepad:Attach(self.edit)
    end

    self.historyIndex = nil
    self.suggest = false
    self.suggestStack = {}
    self:Layout()
    return self
end

function Prompt:Layout()
    if not self.frame then
        return
    end
    local scale = function(value)
        return ns.Fonts:Scale(value)
    end
    self.frame:SetHeight(scale(26))
    self.prefix:ClearAllPoints()
    self.prefix:SetPoint("LEFT", scale(8), 0)
    self.prefix:SetWidth(scale(22))
    self.edit:ClearAllPoints()
    self.edit:SetPoint("LEFT", self.prefix, "RIGHT", scale(2), 0)
    self.edit:SetPoint("RIGHT", self.frame, "RIGHT", -scale(8), 0)
    self.edit:SetHeight(scale(20))
    self.edit:SetTextInsets(scale(2), scale(2), 0, 0)
    self.ghost:SetHeight(scale(20))
end

function Prompt:ApplyTheme()
    if not self.frame then
        return
    end
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    self.prefix:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    self.ghost:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
end

function Prompt:IsShown()
    return self.frame and self.frame:IsShown()
end

function Prompt:HasFocus()
    return self.edit and self.edit:HasFocus()
end

function Prompt:FocusInput()
    if not self.frame or not self.frame:IsShown() then
        return
    end
    self.edit:SetFocus()
    self.inputReady = true
    local openSeq = self.openSeq
    C_Timer.After(0, function()
        if self.openSeq ~= openSeq or not self.frame:IsShown() then
            return
        end
        self.edit:SetFocus()
    end)
end

function Prompt:EnsureFocus()
    if not self.frame or not self.frame:IsShown() or not self.inputReady then
        return
    end
    if self.edit:HasFocus() then
        return
    end
    local openSeq = self.openSeq
    C_Timer.After(0, function()
        if self.openSeq ~= openSeq or not self.frame:IsShown() then
            return
        end
        if not self.edit:HasFocus() then
            self.edit:SetFocus()
        end
    end)
end

function Prompt:Open(prefix, initialText, historyKey, onSubmit, completion, selectAll, suggest, onChange, onClosed)
    self.openSeq = (self.openSeq or 0) + 1
    self.inputReady = false
    self.qtyBackspaceAt = nil
    self.qtyBackspaceSignalAt = nil
    self.qtyBackspaceSignalSource = nil
    local openSeq = self.openSeq

    self.prefix:SetText(prefix or ":")
    self.historyKey = historyKey or "cmd"
    self.onSubmit = onSubmit
    self.completion = completion
    self.selectAll = selectAll
    self.suggest = suggest and true or false
    self.onChange = onChange
    self.onClosed = onClosed
    if ns.UI and ns.UI.categorySheet and not onChange then
        ns.UI.categorySheet:HideSearchHint()
    end
    self.suggestStack = {}
    self.historyIndex = nil
    self:ResetCompletion()
    self:ClearSuggestion()
    self.frame:Show()
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
        ns.Gamepad:SetFrameEnabled(self.edit, true)
    end
    self.edit:SetText(initialText or "")
    self.lastTextLength = #(self.edit:GetText() or "")
    self.edit:SetCursorPosition(#self.edit:GetText())
    self:RefreshSuggestion()
    if ns.UI then
        ns.UI:UpdateStatus()
    end

    -- Focus after the opening keystroke has finished. Focusing inside the
    -- same OnKeyDown makes the key's OnChar land in this EditBox and inserts
    -- the ":" or "/" that opened the prompt.
    C_Timer.After(0.05, function()
        if self.openSeq ~= openSeq or not self.frame:IsShown() then
            return
        end
        self.edit:SetFocus()
        self.inputReady = true
        if self.selectAll then
            self.edit:HighlightText()
        else
            self.edit:SetCursorPosition(#self.edit:GetText())
        end
    end)
end

function Prompt:Close(restoreFocus)
    local onClosed = self.onClosed
    local wasQty = self.historyKey == "qty"
    self.inputReady = false
    self.qtyBackspaceAt = nil
    self.qtyBackspaceSignalAt = nil
    self.qtyBackspaceSignalSource = nil
    self.lastTextLength = nil
    if wasQty and ns.UI and ns.UI.SetMessage and ns.UI.messageText == QTY_BACKSPACE_HINT then
        ns.UI:SetMessage("")
    end
    if self.frame:IsShown() then
        self.frame:Hide()
    end
    if self.edit then
        if self.edit.ClearFocus then
            self.edit:ClearFocus()
        end
        if ns.Gamepad then
            ns.Gamepad:SetFrameEnabled(self.edit, false)
        end
        releaseKeyboardLater(self, self.edit)
    end
    self.onSubmit = nil
    self.completion = nil
    self.selectAll = nil
    self.suggest = false
    self.onChange = nil
    self.onClosed = nil
    self.suggestStack = {}
    self.historyIndex = nil
    self:ClearSuggestion()
    if onClosed then
        onClosed()
    end
    if restoreFocus ~= false and ns.UI then
        if ns.UI.RestoreInputFocus then
            ns.UI:RestoreInputFocus()
        else
            ns.UI:FocusKeys()
        end
    end
end

function Prompt:ResetCompletion()
    self.completionCandidates = nil
    self.completionIndex = 1
end

function Prompt:ClearSuggestion()
    self.suggestionCandidate = nil
    if self.ghost then
        self.ghost:Hide()
    end
end

function Prompt:SuggestionFor(text)
    if not self.completion then
        return nil
    end
    text = tostring(text or "")
    local candidates = self.completion(text) or {}
    local candidate = candidates[1]
    if type(candidate) ~= "string" or #candidate <= #text then
        return nil
    end
    if candidate:sub(1, #text):lower() ~= text:lower() then
        return nil
    end
    return candidate
end

function Prompt:RefreshSuggestion()
    if not self.ghost or not self.suggest or not self.frame:IsShown() then
        self:ClearSuggestion()
        return
    end

    local text = self.edit:GetText()
    local cursor = self.edit:GetCursorPosition()
    if cursor ~= #text then
        self:ClearSuggestion()
        return
    end

    local candidate = self:SuggestionFor(text)
    if not candidate then
        self:ClearSuggestion()
        return
    end

    local suffix = candidate:sub(#text + 1)
    if suffix == "" then
        self:ClearSuggestion()
        return
    end

    self.measure:SetText(text)
    local used = self.measure:GetStringWidth() or 0
    self.measure:SetText(suffix)
    local suffixWidth = self.measure:GetStringWidth() or 0
    local inset = ns.Fonts:Scale(GHOST_INSET)
    local available = (self.edit:GetWidth() or 0) - (inset * 2)
    if used + suffixWidth > available then
        self:ClearSuggestion()
        return
    end

    self.suggestionCandidate = candidate
    self.ghost:SetText(suffix)
    self.ghost:ClearAllPoints()
    self.ghost:SetPoint("LEFT", self.edit, "LEFT", inset + used, 0)
    self.ghost:Show()
end

function Prompt:AcceptSuggestion()
    local candidate = self.suggestionCandidate
    if not candidate then
        return false
    end
    local text = self.edit:GetText()
    if candidate == text then
        return false
    end
    self.suggestStack[#self.suggestStack + 1] = text
    self.edit:SetText(candidate)
    self.edit:SetCursorPosition(#candidate)
    self:ResetCompletion()
    self:RefreshSuggestion()
    return true
end

function Prompt:UndoSuggestion()
    local stack = self.suggestStack
    if not stack or #stack == 0 then
        return false
    end
    local previous = stack[#stack]
    stack[#stack] = nil
    self.edit:SetText(previous)
    self.edit:SetCursorPosition(#previous)
    self:ResetCompletion()
    self:RefreshSuggestion()
    return true
end

function Prompt:AddHistory(text)
    Prompt.AppendHistory(self.historyKey or "cmd", text)
end

function Prompt:Submit()
    local text = self.edit:GetText()
    self:AddHistory(text)
    local callback = self.onSubmit
    self:Close(false)
    if callback then
        callback(text)
    end
    if ns.UI then
        if ns.UI.RestoreInputFocus then
            ns.UI:RestoreInputFocus()
        else
            ns.UI:FocusKeys()
        end
    end
end

function Prompt:NoteQtyBackspace(source)
    if self.historyKey ~= "qty" or not self:IsShown() then
        return false
    end
    local now = ns.Compat.Now()
    source = source or "key"
    local signalAt = self.qtyBackspaceSignalAt
    if signalAt then
        local delta = now - signalAt
        local lastSource = self.qtyBackspaceSignalSource
        local duplicate = false
        if source == "text" and lastSource ~= "text" then
            -- OnKeyDown/Catcher followed by the text shrink from the same key.
            duplicate = delta >= 0 and delta <= QTY_BACKSPACE_DEDUPE
        elseif source ~= "text" and lastSource == "text" then
            duplicate = delta >= 0 and delta <= QTY_BACKSPACE_DEDUPE
        elseif source ~= "text" then
            -- Same-frame duplicate delivery of a keyboard signal.
            duplicate = delta >= 0 and delta <= QTY_BACKSPACE_SAME_DEDUPE
        end
        if duplicate then
            return false
        end
    end
    self.qtyBackspaceSignalAt = now
    self.qtyBackspaceSignalSource = source
    local last = self.qtyBackspaceAt
    if last and now - last <= QTY_BACKSPACE_WINDOW then
        self.qtyBackspaceAt = nil
        self.qtyBackspaceSignalAt = nil
        self.qtyBackspaceSignalSource = nil
        self:Close(true)
        return true
    end
    self.qtyBackspaceAt = now
    if ns.UI and ns.UI.SetMessage then
        ns.UI:SetMessage(QTY_BACKSPACE_HINT)
    end
    return false
end

function Prompt:HandleQtyBackspace()
    return self:NoteQtyBackspace("key")
end

function Prompt:AdjustQuantity(delta)
    local text = self.edit:GetText() or ""
    local current = tonumber(text:match("^%d+$")) or 1
    local nextValue = math.max(1, current + (tonumber(delta) or 0))
    text = tostring(nextValue)
    self.edit:SetText(text)
    if self.edit.SetCursorPosition then
        self.edit:SetCursorPosition(#text)
    end
end

function Prompt:GamepadButton(button, isRepeat)
    if isRepeat then
        return true
    end
    if button == "PAD1" then
        self:Submit()
    elseif button == "PAD2" or button == "PADBACK" then
        self:Close(true)
    elseif button == "PADDLEFT" or button == "PADDRIGHT" then
        local text = self.edit:GetText() or ""
        if text:match("^%s*%d+%s*$") then
            self:AdjustQuantity(button == "PADDRIGHT" and 1 or -1)
        end
    elseif self.historyKey == "qty" then
        if button == "PADDUP" then
            self:History(-1)
        elseif button == "PADDDOWN" then
            self:History(1)
        end
    end
    return true
end

function Prompt:History(direction)
    local history = Prompt.GetHistory(self.historyKey or "cmd")
    if #history == 0 then
        return
    end

    local index = self.historyIndex or (#history + 1)
    index = index + direction
    if index < 1 then
        index = 1
    elseif index > #history + 1 then
        index = #history + 1
    end
    self.historyIndex = index
    self:ResetCompletion()
    self.suggestStack = {}
    self.edit:SetText(index == #history + 1 and "" or (history[index] or ""))
    self.edit:SetCursorPosition(#self.edit:GetText())
    self:RefreshSuggestion()
end

function Prompt:Complete(direction)
    if not self.completion then
        return
    end

    direction = direction or 1
    if self.suggest then
        if direction < 0 then
            if self.suggestStack and #self.suggestStack > 0 then
                self:UndoSuggestion()
                return
            end
        elseif self.suggestionCandidate then
            self:AcceptSuggestion()
            return
        end
    end
    local text = self.edit:GetText()

    if not self.completionCandidates then
        local candidates = self.completion(text) or {}
        if #candidates == 0 then
            return
        end
        self.completionCandidates = candidates
        if direction < 0 then
            self.completionIndex = #candidates
        else
            self.completionIndex = 1
        end
    else
        self.completionIndex = self.completionIndex + direction
        if self.completionIndex > #self.completionCandidates then
            self.completionIndex = 1
        elseif self.completionIndex < 1 then
            self.completionIndex = #self.completionCandidates
        end
    end

    local candidate = self.completionCandidates[self.completionIndex]
    if candidate then
        self.edit:SetText(candidate)
        self.edit:SetCursorPosition(#candidate)
    end
end
