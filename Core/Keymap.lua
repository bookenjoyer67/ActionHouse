local ADDON_NAME, ns = ...
local Keymap = {}

ns.Keymap = Keymap

local function message(text)
    ns.UI:SetMessage(text)
end

local function refresh()
    ns.UI:Refresh()
end

local function move_rows(state, delta)
    state:Move(delta)
end

local function handle_zoom(token)
    local delta
    if token == "C-=" or token == "C-+" then
        delta = 1
    elseif token == "C--" or token == "C-_" then
        delta = -1
    else
        return false
    end
    ns.UI:AdjustTextScale(delta)
    return true
end

local function handle_pending(token)
    local ui = ns.UI
    local state = ui.state
    local sequence = state.pending .. token
    state:ClearPending()
    local count = state:TakeCount()

    if sequence == "gg" then
        state:SetCursor(count > 1 and count or 1)
    elseif sequence == "gt" then
        local tabs = ui.GetTabs and ui:GetTabs() or ns.State.TABS
        if count > 1 and count <= #tabs then
            ui:SetTab(tabs[count])
        else
            ui:NextTab(1)
        end
        return true
    elseif sequence == "gT" then
        ui:NextTab(-1)
        return true
    elseif sequence == "g?" then
        ui:ShowHelp()
        return true
    elseif sequence == "gv" then
        state:StartVisual()
    else
        message("Unknown command sequence: " .. sequence)
    end

    refresh()
    return true
end

function Keymap:OnKey(token, raw, isRepeat)
    local ui = ns.UI
    local state = ui and ui.state
    if not state or not ui:IsShown() then
        return false
    end

    if ui:IsScanLocked() then
        if token == "Esc" then
            ui:DismissScanLock()
        else
            ui:SyncScanState()
        end
        return true
    end

    if state.keytest then
        return ui:KeytestKey(token, raw)
    end

    if state.paused then
        return false
    end

    if ui:IsPromptOpen() then
        if token == "Esc" then
            if ui.prompt then
                ui.prompt:Close(true)
            end
            return true
        end
        if token == "Backspace" or raw == "BACKSPACE" or raw == "Backspace" then
            if raw == "MIDDLE" then
                if ui.prompt then
                    ui.prompt:Close(true)
                end
            elseif ui.prompt and ui.prompt.NoteQtyBackspace then
                ui.prompt:NoteQtyBackspace("key")
            elseif ui.prompt and ui.prompt.HandleQtyBackspace then
                ui.prompt:HandleQtyBackspace()
            end
            return true
        end
        if token == "Space" and ui.prompt and ui.prompt.historyKey == "qty" then
            ui.prompt:Submit()
        end
        return true
    end

    if ui.filtersPanel and ui.filtersPanel.IsEditingText and ui.filtersPanel:IsEditingText() then
        return ui.filtersPanel:EditingKey(token, raw, isRepeat)
    end
    if ui.settingsPanel and ui.settingsPanel.EditingPage then
        local editingPage = ui.settingsPanel:EditingPage()
        if editingPage then
            return editingPage:EditingKey(token, raw, isRepeat)
        end
    end

    if ns.ProtectedActions then
        if ns.ProtectedActions:HasCancelPrompt() then
            if ns.ProtectedActions:HandleCancelKey(token, isRepeat) then
                return true
            end
        elseif ns.ProtectedActions:HasBuyoutPrompt() then
            if ns.ProtectedActions:HandleBuyoutKey(token, isRepeat) then
                return true
            end
        elseif ns.ProtectedActions:HasBidPrompt() then
            if ns.ProtectedActions:HandleBidKey(token, isRepeat) then
                return true
            end
        end
    end

    if handle_zoom(token) then
        return true
    end

    if state.mode == "CONFIRM" then
        return ui.confirm:Key(token, isRepeat)
    end

    if state.mode == "HELP" then
        return ui.help:Key(token)
    end

    if state.mode == "TUTORIAL" then
        if ui.tutorialPanel then
            return ui.tutorialPanel:Key(token)
        end
        return true
    end

    if state.mode == "SELLFORM" then
        return ui.sellForm:Key(token)
    end

    if state.mode == "THEME" then
        return ui.themePicker:Key(token)
    end

    if state.mode == "HISTORY" then
        return ui.historyPanel:Key(token)
    end

    if state.mode == "BOARD" then
        if ui.board then
            return ui.board:Key(token)
        end
        return true
    end

    if state.mode == "FILTERS" then
        if ui.filtersPanel then
            return ui.filtersPanel:Key(token, isRepeat)
        end
        return true
    end

    if state.mode == "SETTINGS" then
        if ui.settingsPanel then
            return ui.settingsPanel:Key(token, isRepeat)
        end
        return true
    end

    if state.mode == "PLUGINS" then
        if ui.pluginsPanel then
            return ui.pluginsPanel:Key(token, isRepeat)
        end
        return true
    end

    if ns.Actions and ns.Actions.CapturesKeys and ns.Actions:CapturesKeys() and not state.demo then
        return ns.Actions:HandleCapturedKey(token)
    end

    if token == "" then
        return true
    end

    if
        ns.Plugins
        and type(ns.Plugins.MainTabKey) == "function"
        and ns.Plugins:MainTabKey(state.tab, token, isRepeat)
    then
        return true
    end

    if token == "Esc" then
        -- Esc only backs out of transient pending input or visual mode. It
        -- never closes ActionHouse or backs out of anything further; Q/:q quit.
        local hadPending = state.pending ~= "" or state.count ~= ""
        local hadVisual = state.visualAnchor ~= nil or state.mode == "VISUAL"
        if not hadPending and not hadVisual then
            return true
        end
        state:ClearTransient()
        state:StopVisual()
        ui:SetMessage("")
        ui:UpdateStatus()
        refresh()
        return true
    end

    if state.pending ~= "" then
        return handle_pending(token)
    end

    if token:match("^%d$") then
        if token == "0" and state.count == "" then
            state:Home()
            refresh()
            return true
        end
        state:PushCount(token)
        ui:UpdateStatus()
        return true
    end

    if token == "g" then
        state.pending = "g"
        ui:UpdateStatus()
        return true
    end

    local explicitCount = state.count ~= "" and tonumber(state.count) or nil
    local count = state:TakeCount()
    local visible = ui:GetRowsVisible()
    local navigation = ns.Keys.Navigation(token)

    if navigation == "Down" then
        move_rows(state, count)
        refresh()
        return true
    elseif navigation == "Up" then
        move_rows(state, -count)
        refresh()
        return true
    elseif token == "C-d" then
        state:Page(count > 1 and count or 1, math.max(1, math.floor(visible / 2)))
        refresh()
        return true
    elseif token == "C-u" then
        state:Page(-(count > 1 and count or 1), math.max(1, math.floor(visible / 2)))
        refresh()
        return true
    elseif token == "C-f" or token == "PageDown" then
        state:Page(count, visible)
        refresh()
        return true
    elseif token == "C-b" or token == "PageUp" then
        state:Page(-count, visible)
        refresh()
        return true
    elseif token == "Home" then
        state:Home()
        refresh()
        return true
    elseif token == "End" then
        state:End()
        refresh()
        return true
    elseif token == "H" then
        state:SetCursor(state.top)
        refresh()
        return true
    elseif token == "M" then
        state:SetCursor(state.top + math.floor(visible / 2))
        refresh()
        return true
    elseif token == "L" then
        state:SetCursor(math.min(state:GetRowCount(), state.top + visible - 1))
        refresh()
        return true
    elseif token == "G" then
        if count > 1 then
            state:SetCursor(count)
        else
            state:End()
        end
        refresh()
        return true
    elseif navigation == "Tab" then
        ui:NextTab(1)
        return true
    elseif navigation == "S-Tab" then
        ui:NextTab(-1)
        return true
    elseif token == ":" then
        ui:OpenCommand()
        return true
    elseif token == "/" then
        ui:OpenSearch()
        return true
    elseif token == "?" then
        ui:ShowHelp()
        return true
    elseif token == "*" or token == "#" then
        ui:SearchSelected()
        return true
    elseif token == "v" or token == "V" then
        if state.mode == "VISUAL" then
            state:StopVisual()
        else
            state:StartVisual()
        end
        refresh()
        return true
    elseif token == "n" or token == "N" then
        message("No separate match set. / filters the list; Esc clears pending keys.")
        ui:UpdateStatus()
        return true
    elseif token == "m" then
        ui:RequestMore()
        return true
    elseif token == "r" or token == "R" then
        ui:RefreshAll()
        return true
    elseif token == "Backspace" then
        ui:Back()
        return true
    elseif token == "Enter" or token == "o" or token == "Space" then
        if state.mode == "VISUAL" then
            if state.tab == "buy" then
                if state.demo then
                    ui:DemoVisualAction("buy")
                else
                    ui:PrimaryAction("buyout")
                end
                return true
            elseif state.tab == "sell" then
                if state.demo then
                    ui:DemoVisualAction("post")
                else
                    ui:PrimaryAction("post", count)
                end
                return true
            elseif state.tab == "owned" then
                if state.demo then
                    ui:DemoVisualAction("cancel")
                else
                    ui:PrimaryAction("cancel", count)
                end
                return true
            elseif ui.GetPluginTab and ui:GetPluginTab(state.tab) and not state.demo then
                ui:PrimaryAction("buyout")
                return true
            end
            message("Leave visual mode before buying or opening a row.")
            return true
        end
        ui:PrimaryAction()
        return true
    elseif token == "b" then
        if state.mode == "VISUAL" then
            if state.tab == "buy" then
                if state.demo then
                    ui:DemoVisualAction("buy")
                else
                    ui:PrimaryAction("buyout")
                end
                return true
            elseif ui.GetPluginTab and ui:GetPluginTab(state.tab) and not state.demo then
                ui:PrimaryAction("buyout")
                return true
            end
            message("Buying is single-target only. Esc leaves visual mode.")
            return true
        end
        if state.demo then
            ui:DemoAction("bid", count)
        else
            ui:PrimaryAction("bid", count)
        end
        return true
    elseif token == "B" then
        if state.mode == "VISUAL" then
            if state.tab == "buy" then
                if state.demo then
                    ui:DemoVisualAction("buy")
                else
                    ui:PrimaryAction("buyout")
                end
                return true
            elseif ui.GetPluginTab and ui:GetPluginTab(state.tab) and not state.demo then
                ui:PrimaryAction("buyout")
                return true
            end
            message("Buying is single-target only. Esc leaves visual mode.")
            return true
        end
        if state.demo then
            local row = state:GetSelected()
            if state.tab == "buy" and row and row.kind == "commodity" then
                ui:DemoAction("buy", count)
            else
                ui:DemoAction("buyout", count)
            end
        else
            ui:PrimaryAction("buyout", explicitCount)
        end
        return true
    elseif token == "A" then
        if state.mode == "VISUAL" then
            message("Leave visual mode to open Auctionator.")
            ui:UpdateStatus()
            return true
        end
        local row = state:GetSelected()
        if not row or not row.name then
            message("No row selected.")
            ui:UpdateStatus()
            return true
        end
        if ui.ShowAuctionatorSearch then
            ui:ShowAuctionatorSearch(row.name, true)
        end
        return true
    elseif token == "F" then
        ui:OpenFilters()
        return true
    elseif token == "f" then
        if state.demo then
            message("Favorites are unavailable in demo mode.")
            return true
        end
        if state.mode == "VISUAL" then
            message("Leave visual mode to toggle a favorite.")
            return true
        end
        if state.tab ~= "buy" then
            message("Select an item in Buy to favorite it.")
            return true
        end
        local row = state:GetSelected()
        if not row then
            message("No row selected.")
            return true
        end
        if ns.Auction and ns.Auction.ToggleFavorite then
            ns.Auction:ToggleFavorite(row)
            refresh()
        end
        return true
    elseif token == "p" then
        if state.demo then
            if state.mode == "VISUAL" then
                ui:DemoVisualAction("post")
            else
                ui:DemoAction("post", count)
            end
        else
            ui:PrimaryAction("post", count)
        end
        return true
    elseif token == "x" or token == "Delete" then
        if state.demo then
            if state.mode == "VISUAL" then
                ui:DemoVisualAction("cancel")
            else
                ui:DemoAction("cancel", count)
            end
        else
            ui:PrimaryAction("cancel", count)
        end
        return true
    elseif token == "." then
        ui:RepeatLast(explicitCount)
        return true
    elseif token == "q" then
        if state.mode == "VISUAL" then
            state:StopVisual()
            refresh()
        else
            ui:RequestClose()
        end
        return true
    elseif token == "Q" then
        ui:CloseAH()
        return true
    end

    if token:match("^%a$") or token:match("^%d$") or #token == 1 then
        message("Unknown key: " .. token .. "  (press ? for help)")
        ui:UpdateStatus()
    end
    return true
end
