local ADDON, ns = ...

local Tooltip = {}
ns.Tooltip = Tooltip

local function enabled()
    return ns.db and ns.db.enabled ~= false and ns.db.tooltip ~= false
end

local function isBis(itemId)
    local picks = ns.result and ns.result.picks
    if type(picks) ~= "table" then
        return false
    end
    for _, id in pairs(picks) do
        if id == itemId then
            return true
        end
    end
    return false
end

function Tooltip.Fill(lines, itemId)
    if not enabled() or type(itemId) ~= "number" then
        return
    end
    if not ns.Window or not ns.Window.Shown or not ns.Window.Shown() then
        return
    end
    if not ns.Catalog.Get(itemId) and not isBis(itemId) then
        return
    end
    local rows = ns.Drops.For(itemId)
    lines.Section(ns.L("TITLE"))
    if isBis(itemId) then
        lines.Tag(ns.L("BIS"))
    end
    if not rows then
        lines.Hint(ns.L("NEED_QUESTIEDB"))
        return
    end
    if #rows == 0 then
        lines.Text(ns.L("UNKNOWN_DROP"))
        return
    end
    local function addRow(label, value)
        if type(value) ~= "string" or value == "" then
            return
        end
        lines.Row(label, value)
    end
    local function addOrigin(rowData)
        if rowData.kind == "quest" then
            local questName = rowData.npc
            if rowData.side == "A" or rowData.side == "H" then
                questName = "[" .. rowData.side .. "] " .. questName
            end
            addRow(ns.L("QUEST"), questName)
            addRow(ns.L("ZONE"), rowData.place)
            addRow(ns.L("FROM"), rowData.who)
        elseif rowData.kind == "vendor" then
            addRow(ns.L("VENDOR"), rowData.npc)
        elseif rowData.kind == "note" then
            lines.Text(rowData.npc)
        else
            local chance = rowData.chance and string.format("%.1f%%", rowData.chance) or ""
            local who = rowData.boss and (ns.L("BOSS") .. ": " .. rowData.npc) or rowData.npc
            addRow(ns.L("DROP"), who .. (chance ~= "" and ("  " .. chance) or ""))
            addRow(ns.L("ZONE"), rowData.place)
        end
    end
    local shown = 0
    for i = 1, #rows do
        local row = rows[i]
        if shown >= 8 then
            break
        end
        if row.kind == "craft" then
            local prof = row.npc
            if row.rank then
                prof = prof .. " " .. row.rank
            end
            addRow(ns.L("CRAFTED"), prof)
            shown = shown + 1
            if row.recipe then
                addRow(ns.L("RECIPE"), row.recipe)
                shown = shown + 1
            end
            if row.trainer then
                lines.Text(row.trainer)
                shown = shown + 1
            end
            for j = 1, #(row.from or {}) do
                if shown >= 8 then
                    break
                end
                addOrigin(row.from[j])
                shown = shown + 1
            end
        elseif row.kind == "quest" then
            addOrigin(row)
            shown = shown + 1
        elseif row.kind == "vendor" then
            addOrigin(row)
            shown = shown + 1
        elseif row.kind == "rep" then
            addRow(ns.L("REPUTATION"), row.npc)
            shown = shown + 1
        elseif row.kind == "pvp" then
            lines.Text(row.npc)
            shown = shown + 1
        else
            addOrigin(row)
            shown = shown + 1
        end
    end
end

function Tooltip.Init()
    local API = DaylightUI and DaylightUI.API
    if not API or not API.For then
        return
    end
    local me = API.For(ADDON)
    if not me or not me.AddTooltipLines then
        return
    end
    me.AddTooltipLines("item", function(lines, data)
        local itemId = data and data.itemID
        if issecretvalue and issecretvalue(itemId) then
            return
        end
        Tooltip.Fill(lines, itemId)
    end)
end
