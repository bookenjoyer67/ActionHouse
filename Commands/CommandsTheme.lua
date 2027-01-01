local ADDON_NAME, ns = ...

ns.CommandTables = ns.CommandTables or {}

ns.CommandTables.theme = {
    {
        name = "theme",
        usage = "theme [name]",
        desc = "Open the theme picker, or switch directly to a named theme.",
        complete = function()
            local results = { "create", "set", "delete", "slots" }
            for _, name in ipairs(ns.Theme and ns.Theme:GetNames() or {}) do
                results[#results + 1] = name
            end
            return results
        end,
        run = function(rest)
            local text = ns.Compat.Trim(rest)
            if text == "" then
                ns.UI:OpenThemePicker()
                return
            end
            if ns.Theme:IsValid(text) then
                local ok, err = ns.Theme:Set(text, true)
                if not ok then
                    ns.UI:SetMessage(err or "Unknown theme.", true)
                    return
                end
                ns.UI:SetMessage("theme = " .. ns.Theme:Name())
                return
            end

            local sub, tail = text:match("^(%S+)%s*(.*)$")
            sub = (sub or ""):lower()
            tail = tail or ""
            if sub == "slots" then
                ns.UI:SetMessage("slots: " .. table.concat(ns.Theme:GetEditableSlots(), ", "))
                return
            elseif sub == "create" then
                local name, base = tail:match("^(%S+)%s+from%s+(%S+)$")
                if not name then
                    name = tail:match("^(%S+)$")
                end
                if not name then
                    ns.UI:SetMessage("Usage: theme create <name> [from <base>]", true)
                    return
                end
                local ok, result = ns.Theme:CreateCustom(name, base)
                if not ok then
                    ns.UI:SetMessage(result or "Could not create theme.", true)
                    return
                end
                ns.Theme:Set(result, true)
                ns.UI:SetMessage("created custom theme = " .. result)
                return
            elseif sub == "delete" then
                local ok, err = ns.Theme:DeleteCustom(tail)
                if not ok then
                    ns.UI:SetMessage(err or "Could not delete theme.", true)
                    return
                end
                ns.UI:SetMessage("deleted custom theme = " .. tail)
                return
            elseif sub == "set" then
                local name, slot, value = tail:match("^(%S+)%s+(%S+)%s+(%S+)$")
                if not name then
                    ns.UI:SetMessage("Usage: theme set <name> <slot> <#rrggbb[aa]>", true)
                    return
                end
                local ok, result = ns.Theme:SetCustomColor(name, slot, value)
                if not ok then
                    ns.UI:SetMessage(result or "Could not set color.", true)
                    return
                end
                ns.UI:SetMessage(slot .. " = " .. tostring(result))
                return
            end

            local ok, err = ns.Theme:Set(text, true)
            if not ok then
                ns.UI:SetMessage(err or "Unknown theme.", true)
                return
            end
            ns.UI:SetMessage("theme = " .. ns.Theme:Name())
        end,
    },
}
