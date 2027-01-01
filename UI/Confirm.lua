local ADDON_NAME, ns = ...
local Confirm = {}
Confirm.__index = Confirm

ns.UI = ns.UI or {}
ns.UI.Confirm = Confirm

local COLORS = ns.Theme:Current()
local KEYBOARD_HINT = "|cff7cfc00y / Enter / Space|r confirm    |cffff6060n / Esc|r cancel"
local GAMEPAD_HINT = "|cff7cfc00A / Cross|r confirm    |cffff6060B / Circle|r cancel"

local function defaultHint()
    if ns.Gamepad and ns.Gamepad:IsActive() then
        return GAMEPAD_HINT
    end
    return KEYBOARD_HINT
end

function Confirm:StyleButton(button)
    local color = button.kind == "confirm" and COLORS.green or COLORS.red
    local alpha = button.hover and 0.34 or 0.18
    if button.kind == "confirm" and self.confirmBusy then
        color = COLORS.dim
        alpha = button.hover and 0.18 or 0.1
    end
    button.bg:SetColorTexture(color[1], color[2], color[3], alpha)
    button.label:SetTextColor(color[1], color[2], color[3])
end

function Confirm:CreateButton(kind, label, onClick)
    local template = kind == "confirm" and "InsecureActionButtonTemplate" or nil
    local button = CreateFrame("Button", nil, self.frame, template)
    button.kind = kind
    button:EnableMouse(true)
    if button.RegisterForClicks then
        button:RegisterForClicks("LeftButtonUp")
    end
    if button.SetFrameLevel then
        button:SetFrameLevel(self.frame:GetFrameLevel() + 2)
    end
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetAllPoints()
    button.label = ns.Fonts:Create(button, "ARTWORK", "GameFontNormalSmall")
    button.label:SetAllPoints()
    button.label:SetJustifyH("CENTER")
    button.label:SetJustifyV("MIDDLE")
    button.label:SetText(label)
    if kind == "confirm" then
        if button.SetAttribute then
            button:SetAttribute("useOnKeyDown", false)
            button:SetAttribute("type", "macro")
            button:SetAttribute("macrotext", '/run ActionHouseVimFrame:ProtectedClick("confirm")')
        end
    else
        button:SetScript("OnClick", function(_, mouseButton)
            if mouseButton == "RightButton" or mouseButton == 2 then
                return
            end
            onClick()
        end)
    end
    button:SetScript("OnMouseDown", function()
        button.hover = true
        self:StyleButton(button)
    end)
    button:SetScript("OnMouseUp", function()
        self:StyleButton(button)
    end)
    button:SetScript("OnEnter", function()
        button.hover = true
        self:StyleButton(button)
    end)
    button:SetScript("OnLeave", function()
        button.hover = nil
        self:StyleButton(button)
    end)
    self:StyleButton(button)
    if ns.UI and ns.UI.BindKeyFocus then
        ns.UI:BindKeyFocus(button)
    end
    return button
end

function Confirm:SetConfirmBusy(busy)
    self.confirmBusy = busy == true
    if not self.confirmButton then
        return
    end
    self.confirmButton.label:SetText(self.confirmBusy and "Waiting..." or "Confirm")
    self:StyleButton(self.confirmButton)
end

function Confirm:New(parent)
    local self = setmetatable({}, Confirm)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetSize(460, 164)
    self.frame:SetPoint("CENTER", parent, "CENTER", 0, 40)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 80)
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
    self.title:SetText("Confirm")
    self.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])

    self.text = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlight")
    self.text:SetPoint("TOPLEFT", 16, -44)
    self.text:SetPoint("TOPRIGHT", -16, -44)
    self.text:SetHeight(48)
    self.text:SetJustifyH("LEFT")
    self.text:SetJustifyV("TOP")
    self.text:SetWordWrap(true)
    self.text:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])

    self.hint = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.hint:SetPoint("BOTTOMLEFT", 16, 52)
    self.hint:SetText(defaultHint())
    self.hint:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])

    self.cancelButton = self:CreateButton("cancel", "Cancel", function()
        self:Resolve(false)
    end)
    self.confirmButton = self:CreateButton("confirm", "Confirm", function()
        self:Accept(true)
    end)
    if ns.UI and ns.UI.BindKeyFocus then
        ns.UI:BindKeyFocus(self.frame)
    end

    self:Layout()
    return self
end

function Confirm:Layout()
    if not self.frame then
        return
    end
    local scale = function(value)
        return ns.Fonts:Scale(value)
    end
    local parent = self.frame:GetParent()
    local parentWidth = parent and parent.GetWidth and parent:GetWidth() or 0
    local width = scale(460)
    if parentWidth and parentWidth > 0 then
        width = math.min(width, math.max(1, parentWidth - scale(20)))
    end
    self.frame:SetSize(width, scale(164))
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", scale(16), -scale(14))
    self.text:ClearAllPoints()
    self.text:SetPoint("TOPLEFT", scale(16), -scale(44))
    self.text:SetPoint("TOPRIGHT", -scale(16), -scale(44))
    self.text:SetHeight(scale(48))
    self.hint:ClearAllPoints()
    self.hint:SetPoint("BOTTOMLEFT", scale(16), scale(52))
    local buttonWidth = scale(92)
    local buttonHeight = scale(26)
    local buttonGap = scale(8)
    self.confirmButton:SetSize(buttonWidth, buttonHeight)
    self.confirmButton:ClearAllPoints()
    self.confirmButton:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -scale(16), scale(14))
    self.cancelButton:SetSize(buttonWidth, buttonHeight)
    self.cancelButton:ClearAllPoints()
    self.cancelButton:SetPoint("BOTTOMRIGHT", self.confirmButton, "BOTTOMLEFT", -buttonGap, 0)
end

function Confirm:ApplyTheme()
    if not self.frame then
        return
    end
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    self.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    self.text:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
    self.hint:SetTextColor(COLORS.dim[1], COLORS.dim[2], COLORS.dim[3])
    self:StyleButton(self.confirmButton)
    self:StyleButton(self.cancelButton)
end

function Confirm:IsShown()
    return self.frame and self.frame:IsShown()
end

function Confirm:SetHint(text)
    self.hintCustom = text ~= nil
    if self.hint then
        self.hint:SetText(text or defaultHint())
    end
end

function Confirm:ResetHint()
    self.hintCustom = false
    if self.hint then
        self.hint:SetText(defaultHint())
    end
end

function Confirm:RefreshInputHint()
    if self.hint and not self.hintCustom then
        self.hint:SetText(defaultHint())
    end
end

function Confirm:Open(text, onYes, onNo, returnMode, meta)
    self.onYes = onYes
    self.onNo = onNo
    self.returnMode = returnMode or "NORMAL"
    self.meta = type(meta) == "table" and meta or nil
    self.openedAt = type(GetTime) == "function" and GetTime() or 0
    if self.confirmButton and self.confirmButton.SetAttribute then
        self.confirmButton:SetAttribute("macrotext", '/run ActionHouseVimFrame:ProtectedClick("confirm")')
    end
    self:SetConfirmBusy(false)
    self:Layout()
    self:ResetHint()
    self.text:SetText(text or "")
    self.frame:Show()
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    if ns.UI then
        ns.UI.state.mode = "CONFIRM"
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end

function Confirm:Close()
    if self.frame:IsShown() then
        self.frame:Hide()
    end
    self.onYes = nil
    self.onNo = nil
    self.meta = nil
    self.confirmBusy = false
    local returnMode = self.returnMode or "NORMAL"
    self.returnMode = nil
    if ns.UI and ns.UI.state.mode == "CONFIRM" then
        ns.UI.state.mode = returnMode
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end

function Confirm:Resolve(accepted)
    if self.resolving then
        return
    end
    if not self.frame or not self.frame:IsShown() then
        return
    end
    local meta = self.meta or {}
    if accepted and type(meta.canResolve) == "function" then
        local ok, allowed = pcall(meta.canResolve)
        if not ok or not allowed then
            if type(meta.onBlocked) == "function" then
                pcall(meta.onBlocked)
            end
            return
        end
    end
    self.resolving = true
    local callback = accepted and self.onYes or self.onNo
    local returnMode = self.returnMode or "NORMAL"
    self.frame:Hide()
    self.onYes = nil
    self.onNo = nil
    self.meta = nil
    self.returnMode = nil
    if ns.UI and ns.UI.state.mode == "CONFIRM" then
        ns.UI.state.mode = returnMode
        ns.UI:UpdateStatus()
    end
    if callback then
        callback()
    end
    if ns.Tutorial then
        ns.Tutorial:Notify("confirm_resolved", {
            accepted = accepted == true,
            action = meta.action,
            visual = meta.visual == true,
            lots = meta.lots,
            source = meta.source,
        })
    end
    if ns.UI then
        ns.UI:FocusKeys()
    end
    self.resolving = false
end

function Confirm:Accept(skipCooldown)
    local meta = self.meta
    if not skipCooldown and meta and meta.cooldown and type(GetTime) == "function" then
        local now = GetTime()
        if self.openedAt and (now - self.openedAt) < meta.cooldown then
            return
        end
    end
    self:Resolve(true)
end

function Confirm:Key(token, isRepeat)
    if isRepeat then
        return true
    end
    if token == "y" or token == "Y" or token == "Enter" or token == "Space" then
        self:Accept(false)
    elseif token == "n" or token == "N" or token == "Esc" then
        self:Resolve(false)
    end
    return true
end
