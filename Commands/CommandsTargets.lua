local ADDON_NAME, ns = ...

ns.CommandTables = ns.CommandTables or {}

ns.CommandTables.targets = {
    {
        name = "want",
        usage = "want <item> <= <unit-price>",
        desc = "Add or update a price flag on the target board.",
        run = function(rest)
            if rest == "" then
                ns.UI:OpenBoard("targets")
                return
            end
            local spec, err = ns.Actions:ParseWant(rest)
            if not spec then
                ns.UI:SetMessage(err or "Invalid target.", true)
                return
            end
            ns.Actions:Start(spec, { kind = "want", source = "want", allowBoard = true })
        end,
    },
    {
        name = "wants",
        aliases = { "targets" },
        usage = "wants",
        desc = "Open the target board.",
        run = function()
            ns.UI:OpenBoard("targets")
        end,
    },
    {
        name = "unwant",
        usage = "unwant <item|itemID>",
        desc = "Remove an item from the target board.",
        run = function(rest)
            local target = ns.Targets:Find(rest)
            if not target then
                ns.UI:SetMessage("No target matches: " .. tostring(rest), true)
                return
            end
            ns.Targets:Remove(target.key or ns.Targets:KeyFor(target.itemID))
            ns.UI:SetMessage("Removed target " .. tostring(target.name) .. ".")
        end,
    },
    {
        name = "kits",
        usage = "kits",
        desc = "Open the kit list.",
        run = function()
            ns.UI:OpenBoard("kits")
        end,
    },
    {
        name = "kit",
        usage = "kit [add <name> <qty> <item> <= <price>|run <name>|stop [name]|budget <name> <money>|bags <name> on|off|remove <name> <item>|delete <name>|<name>]",
        desc = "Manage kits or open a kit board.",
        complete = function()
            local values = { "add", "run", "stop", "budget", "bags", "remove", "delete" }
            for _, kit in ipairs(ns.Kits and ns.Kits:List() or {}) do
                values[#values + 1] = kit.name
            end
            return values
        end,
        run = function(rest)
            rest = ns.Compat.Trim(rest)
            if rest == "" or rest:lower() == "list" then
                ns.UI:OpenBoard("kits")
                return
            end
            local sub, tail = rest:match("^(%S+)%s*(.*)$")
            local lower = (sub or ""):lower()
            if lower == "add" then
                local parsed, err = ns.Actions:ParseKitAdd(tail)
                if not parsed then
                    ns.UI:SetMessage(err or "Invalid kit component.", true)
                    return
                end
                ns.Actions:ResolveKitAdd(parsed)
            elseif lower == "run" or lower == "resume" then
                if tail == "" then
                    ns.UI:SetMessage("Usage: :kit run <name>", true)
                    return
                end
                ns.Actions:RunKit(tail)
            elseif lower == "stop" then
                ns.Actions:StopKit(tail ~= "" and tail or nil)
            elseif lower == "budget" then
                local name, amountText = tail:match("^(%S+)%s+(%S+)$")
                local amount = amountText and ns.Money.Parse(amountText) or nil
                if not name or not amount or amount < 0 then
                    ns.UI:SetMessage("Usage: :kit budget <name> <money>", true)
                    return
                end
                if not ns.Kits:SetBudget(name, amount) then
                    ns.UI:SetMessage("No kit named " .. tostring(name) .. ".", true)
                    return
                end
                ns.UI:SetMessage(
                    string.format("Kit %s budget = %s.", name, amount > 0 and ns.Money.Format(amount) or "none")
                )
                if ns.UI.board and ns.UI.board:IsShown() then
                    ns.UI.board:Render()
                end
            elseif lower == "bags" then
                local name, mode = tail:match("^(%S+)%s+(%S+)$")
                mode = (mode or ""):lower()
                if not name or (mode ~= "on" and mode ~= "off") then
                    ns.UI:SetMessage("Usage: :kit bags <name> on|off", true)
                    return
                end
                if not ns.Kits:SetUseBags(name, mode == "on") then
                    ns.UI:SetMessage("No kit named " .. tostring(name) .. ".", true)
                    return
                end
                ns.UI:SetMessage("Kit " .. name .. " bag subtraction = " .. mode .. ".")
                if ns.UI.board and ns.UI.board:IsShown() then
                    ns.UI.board:Render()
                end
            elseif lower == "remove" then
                local name, itemText = tail:match("^(%S+)%s+(.+)$")
                if not name or not ns.Kits:RemoveComponent(name, itemText) then
                    ns.UI:SetMessage("Kit component not found.", true)
                    return
                end
                ns.UI:SetMessage("Removed " .. itemText .. " from " .. name .. ".")
                if ns.UI.board and ns.UI.board:IsShown() then
                    ns.UI.board:Render()
                end
            elseif lower == "delete" then
                if not ns.Kits:Delete(tail) then
                    ns.UI:SetMessage("No kit named " .. tail .. ".", true)
                    return
                end
                ns.UI:SetMessage("Deleted kit " .. tail .. ".")
                if ns.UI.board and ns.UI.board:IsShown() then
                    ns.UI.board:Render()
                end
            else
                if not ns.Kits:Get(rest) then
                    ns.UI:SetMessage("No kit named " .. rest .. ".", true)
                    return
                end
                ns.UI:OpenBoard("kit", { kit = rest })
            end
        end,
    },
    {
        name = "rules",
        usage = "rules [forget <item|itemID>|clear]",
        desc = "List or forget remembered posting rules.",
        complete = function()
            return { "forget", "clear" }
        end,
        run = function(rest)
            rest = ns.Compat.Trim(rest)
            if rest == "" then
                local rules = ns.Actions:ListRules()
                if #rules == 0 then
                    ns.UI:SetMessage("No posting rules saved.")
                    return
                end
                for _, entry in ipairs(rules) do
                    ns:Print(
                        string.format(
                            "rule: %s (%d) · %s · %s",
                            tostring(entry.name),
                            entry.itemID,
                            ns.Actions:FormatPricing(entry.rule.pricing),
                            ns.Sell and ns.Sell.DurationLabel and ns.Sell:DurationLabel(entry.rule.duration)
                                or tostring(entry.rule.duration)
                        )
                    )
                end
                ns.UI:SetMessage(string.format("%d posting rule%s printed to chat.", #rules, #rules == 1 and "" or "s"))
                return
            end
            if rest:lower() == "clear" then
                local function clearAll()
                    local count = ns.Actions:ClearRules()
                    ns.UI:SetMessage(string.format("Cleared %d posting rule%s.", count, count == 1 and "" or "s"))
                end
                if ns.UI:ConfirmRequired() then
                    ns.UI:OpenConfirm("Clear all remembered posting rules?", clearAll, nil)
                else
                    clearAll()
                end
                return
            end
            local target = rest:match("^[Ff][Oo][Rr][Gg][Ee][Tt]%s+(.+)$")
            if not target then
                ns.UI:SetMessage("Usage: :rules [forget <item|itemID>|clear]", true)
                return
            end
            local itemID = tonumber(target)
            if not itemID then
                local needle = target:lower()
                for _, entry in ipairs(ns.Actions:ListRules()) do
                    if tostring(entry.name or ""):lower() == needle then
                        itemID = tonumber(entry.itemID)
                        break
                    end
                end
            end
            if not itemID and ns.History and ns.History.FindByName then
                local record = ns.History:FindByName(target)
                if record then
                    itemID = tonumber(record.itemID)
                end
            end
            if not itemID or not ns.Actions:ForgetRule(itemID) then
                ns.UI:SetMessage("No posting rule matches: " .. target, true)
                return
            end
            ns.UI:SetMessage("Posting rule forgotten for " .. target .. ".")
        end,
    },
}
