local ADDON_NAME, ns = ...

local ProtectedActions = {}
ns.ProtectedActions = ProtectedActions

ProtectedActions.cancelPrompt = nil
ProtectedActions.popupHookInstalled = false

local CANCEL_POPUP_HINT = "|cff7cfc00y / Enter / Space|r confirm    |cffff6060n / Esc|r cancel"
local CANCEL_POPUP_HINT_MARK = "|cff7cfc00y / Enter / Space|r confirm"
local CANCEL_POPUP_PAD_HINT = "Controller: B / Circle cancels; confirming requires y or click."

local function appendPopupHint(dialog)
    if type(dialog) ~= "table" then
        return
    end
    local target
    for _, key in ipairs({ "Text", "text" }) do
        local widget = rawget(dialog, key)
        if widget and type(widget.GetText) == "function" and type(widget.SetText) == "function" then
            target = widget
            break
        end
    end
    if not target and type(dialog.GetText) == "function" and type(dialog.SetText) == "function" then
        target = dialog
    end
    if not target and type(dialog.GetName) == "function" then
        local ok, name = pcall(dialog.GetName, dialog)
        if ok and type(name) == "string" then
            local widget = rawget(_G, name .. "Text")
            if widget and type(widget.GetText) == "function" and type(widget.SetText) == "function" then
                target = widget
            end
        end
    end
    if not target then
        return
    end
    local ok, text = pcall(target.GetText, target)
    if not ok or type(text) ~= "string" then
        text = ""
    end
    if text:find(CANCEL_POPUP_HINT_MARK, 1, true) then
        return
    end
    if text ~= "" then
        text = text .. "\n\n"
    end
    pcall(target.SetText, target, text .. CANCEL_POPUP_HINT .. "\n" .. CANCEL_POPUP_PAD_HINT)
    if type(dialog.Resize) == "function" then
        pcall(dialog.Resize, dialog)
    end
end

local function raisePopup(dialog, context)
    if type(dialog) ~= "table" then
        return
    end
    if type(dialog.GetFrameStrata) == "function" then
        local ok, strata = pcall(dialog.GetFrameStrata, dialog)
        if ok and strata ~= nil then
            context.popupStrata = strata
        end
    end
    if type(dialog.GetFrameLevel) == "function" then
        local ok, level = pcall(dialog.GetFrameLevel, dialog)
        if ok and tonumber(level) then
            context.popupLevel = level
        end
    end
    local targetLevel = context.popupLevel
    local frame = ns.UI and ns.UI.frame
    if frame and type(frame.GetFrameLevel) == "function" then
        local ok, level = pcall(frame.GetFrameLevel, frame)
        if ok and tonumber(level) then
            local wanted = math.floor(level) + 250
            if not targetLevel or wanted > targetLevel then
                targetLevel = wanted
            end
        end
    end
    if type(dialog.SetFrameStrata) == "function" then
        pcall(dialog.SetFrameStrata, dialog, "FULLSCREEN_DIALOG")
    end
    if targetLevel and type(dialog.SetFrameLevel) == "function" then
        pcall(dialog.SetFrameLevel, dialog, targetLevel)
    end
end

local function restorePopup(context)
    local dialog = context and context.popup
    if not dialog then
        return
    end
    if context.popupStrata ~= nil and type(dialog.SetFrameStrata) == "function" then
        pcall(dialog.SetFrameStrata, dialog, context.popupStrata)
    end
    if context.popupLevel ~= nil and type(dialog.SetFrameLevel) == "function" then
        pcall(dialog.SetFrameLevel, dialog, context.popupLevel)
    end
    context.popupStrata = nil
    context.popupLevel = nil
end

local function restoreMode(context)
    if not ns.UI or not ns.UI.state then
        return
    end
    if ns.UI.state.mode == "CONFIRM" then
        ns.UI.state.mode = context and context.returnMode or "NORMAL"
        if ns.UI.UpdateStatus then
            ns.UI:UpdateStatus()
        end
        if ns.UI.FocusKeys then
            ns.UI:FocusKeys()
        end
    end
end

function ProtectedActions:Init()
    if not self.popupHookInstalled then
        local hook = rawget(_G, "hooksecurefunc")
        if type(hook) == "function" and type(rawget(_G, "StaticPopup_OnClick")) == "function" then
            local ok = pcall(hook, "StaticPopup_OnClick", function(dialog, which)
                self:OnStaticPopupClick(dialog, which)
            end)
            self.popupHookInstalled = ok and true or false
        end
    end
    return self
end

function ProtectedActions:IsBlockedAuctionAction(addonName, functionName)
    local addonText = tostring(addonName or ""):lower()
    local functionText = tostring(functionName or ""):lower()
    if addonText:find("actionhouse", 1, true) then
        return true
    end
    for _, name in ipairs({
        "cancelauction",
        "placebid",
        "postitem",
        "postcommodity",
        "startcommoditiespurchase",
        "confirmcommoditiespurchase",
    }) do
        if functionText:find(name, 1, true) then
            return true
        end
    end
    return false
end

function ProtectedActions:DispatchCancel(auctionID)
    local api = ns.Compat.GetAuctionHouseAPI()
    if not api or type(api.CancelAuction) ~= "function" then
        return false, "missing CancelAuction"
    end
    local ok, err = pcall(api.CancelAuction, auctionID)
    if not ok then
        return false, tostring(err)
    end
    return true
end

function ProtectedActions:HideCancelPopup()
    local hide = rawget(_G, "StaticPopup_Hide")
    if type(hide) == "function" then
        pcall(hide, "CANCEL_AUCTION")
    end
end

function ProtectedActions:InstallPopupHideHook(dialog)
    if type(dialog) ~= "table" or not dialog.HookScript then
        return
    end
    if dialog.__ahCancelPopupHooked then
        return
    end
    dialog.__ahCancelPopupHooked = true
    dialog:HookScript("OnHide", function()
        self:OnCancelPopupHidden(dialog)
    end)
end

function ProtectedActions:ShowCancelPrompt(auctionID, callbacks, returnMode)
    self:Init()
    if self.cancelPrompt then
        self:ClearCancel()
    end
    local show = rawget(_G, "StaticPopup_Show")
    if type(show) ~= "function" or auctionID == nil then
        if callbacks and callbacks.onFailed then
            callbacks.onFailed("Blizzard cancel confirmation is unavailable.")
        end
        return false
    end
    local ok, dialog = pcall(show, "CANCEL_AUCTION", nil, nil, { auctionID = auctionID })
    if not ok or type(dialog) ~= "table" then
        if callbacks and callbacks.onFailed then
            callbacks.onFailed("Blizzard cancel confirmation is unavailable.")
        end
        return false
    end
    local state = ns.UI and ns.UI.state
    local previousMode = state and state.mode or "NORMAL"
    if previousMode == "CONFIRM" then
        previousMode = "NORMAL"
    end
    local context = {
        auctionID = auctionID,
        popup = dialog,
        callbacks = callbacks or {},
        returnMode = returnMode or previousMode,
    }
    self.cancelPrompt = context
    self:InstallPopupHideHook(dialog)
    raisePopup(dialog, context)
    appendPopupHint(dialog)
    if state then
        state.mode = "CONFIRM"
        if ns.UI.UpdateStatus then
            ns.UI:UpdateStatus()
        end
        if ns.UI.FocusKeys then
            ns.UI:FocusKeys()
        end
    end
    return true
end

function ProtectedActions:FinalizeCancelPrompt(result, viaKeyboard, detail)
    local context = self.cancelPrompt
    if not context or context.resolved then
        return false
    end
    context.resolved = result or "cancelled"
    self.cancelPrompt = nil
    restorePopup(context)
    local callbacks = context.callbacks or {}
    if result == "accepted" then
        if callbacks.onAccepted then
            callbacks.onAccepted(context.auctionID, viaKeyboard == true)
        end
    elseif result == "failed" then
        if callbacks.onFailed then
            callbacks.onFailed(detail or context.auctionID)
        end
    else
        if callbacks.onCancelled then
            callbacks.onCancelled(context.auctionID)
        end
    end
    restoreMode(context)
    return true
end

function ProtectedActions:OnStaticPopupClick(dialog, which)
    local context = self.cancelPrompt
    if not context or context.popup ~= dialog or context.resolved then
        return false
    end
    local result = which == 1 and "accepted" or "cancelled"
    return self:FinalizeCancelPrompt(result, false)
end

function ProtectedActions:OnCancelPopupHidden(dialog)
    local context = self.cancelPrompt
    if not context or context.popup ~= dialog or context.resolved then
        return
    end
    restorePopup(context)
    C_Timer.After(0, function()
        local current = self.cancelPrompt
        if current == context and not context.resolved then
            self:FinalizeCancelPrompt("cancelled")
        end
    end)
end

function ProtectedActions:HasCancelPrompt()
    return self.cancelPrompt ~= nil
end

function ProtectedActions:ClearCancel()
    local context = self.cancelPrompt
    if context then
        context.resolved = "cleanup"
        self.cancelPrompt = nil
        self:HideCancelPopup()
        restorePopup(context)
        restoreMode(context)
    end
end

function ProtectedActions:ConfirmCancelPromptWithKey()
    local context = self.cancelPrompt
    if not context or context.resolved then
        return false
    end
    local sent, err = self:DispatchCancel(context.auctionID)
    if not sent then
        local message = "Cancel failed: " .. tostring(err or "unknown error")
        self:HideCancelPopup()
        return self:FinalizeCancelPrompt("failed", false, message)
    end
    self:HideCancelPopup()
    return self:FinalizeCancelPrompt("accepted", true)
end

function ProtectedActions:CancelCancelPromptWithKey()
    local context = self.cancelPrompt
    if not context or context.resolved then
        return false
    end
    self:HideCancelPopup()
    return self:FinalizeCancelPrompt("cancelled", true)
end

function ProtectedActions:HandleCancelKey(token, isRepeat)
    if not self.cancelPrompt then
        return false
    end
    if isRepeat then
        return true
    end
    if token == "y" or token == "Y" or token == "Enter" or token == "Space" then
        self:ConfirmCancelPromptWithKey()
    elseif token == "n" or token == "N" or token == "Esc" then
        self:CancelCancelPromptWithKey()
    end
    return true
end
