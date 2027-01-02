local ADDON, ns = ...

local Tooltip = {}
ns.Tooltip = Tooltip

local marked = false
local accents = {}
local panels = {}

local function enabled()
    return ns.db and ns.db.enabled ~= false and ns.db.tooltip ~= false
end

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function keyDown(fn)
    if type(fn) ~= "function" then
        return false
    end
    local down = fn()
    return not secret(down) and down and true or false
end

local function scoreWanted()
    if not ns.db or ns.db.enabled == false then
        return false
    end
    local mode = ns.db.tooltipScore or "always"
    if mode == "off" then
        return false
    end
    if mode == "shift" then
        return keyDown(IsShiftKeyDown)
    end
    if mode == "alt" then
        return keyDown(IsAltKeyDown)
    end
    if mode == "ctrl" then
        return keyDown(IsControlKeyDown)
    end
    return true
end

local function colors()
    local API = DaylightUI and DaylightUI.API
    if API and API.Colors then
        return API.Colors()
    end
    return {
        GOOD = { 0.35, 0.82, 0.42 },
        BAD = { 0.9, 0.3, 0.3 },
        TEXT = { 0.86, 0.84, 0.78 },
    }
end

local function fmt(n)
    if type(n) ~= "number" then
        return "-"
    end
    if math.abs(n) >= 100 or math.abs(n - math.floor(n + 0.05)) < 0.05 then
        return string.format("%.0f", n)
    end
    return string.format("%.1f", n)
end

local function wornText(info)
    if info.wornSet then
        return ns.L("WEAPONS")
    end
    if info.wornId then
        return ns.Catalog.Name(info.wornId) or ns.L("SLOT_" .. tostring(info.slot))
    end
    return ns.L("EMPTY_SLOT")
end

local function tipOn(key)
    return not ns.db or ns.db[key] ~= false
end

local function openBlock(lines)
    lines.Gap()
    lines.Gap()
end

local function sameTitle(text)
    if secret(text) or type(text) ~= "string" then
        return false
    end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
    return text == ns.L("TITLE"):lower()
end

local function findTitle(frame, depth)
    if not frame or depth > 4 or not frame.GetRegions then
        return nil
    end
    local regions = { frame:GetRegions() }
    for i = 1, #regions do
        local region = regions[i]
        if region.GetObjectType and region:GetObjectType() == "FontString" and region:IsShown() and sameTitle(region:GetText()) then
            return region
        end
    end
    if not frame.GetChildren then
        return nil
    end
    local kids = { frame:GetChildren() }
    for i = 1, #kids do
        local hit = findTitle(kids[i], depth + 1)
        if hit then
            return hit
        end
    end
    return nil
end

local function hideAccent()
    for _, line in pairs(accents) do
        line:Hide()
    end
end

local function paintAccent(host)
    if not marked or not host or not host.IsShown or not host:IsShown() then
        hideAccent()
        return
    end
    local title = findTitle(host, 0)
    if not title then
        hideAccent()
        return
    end
    local API = DaylightUI and DaylightUI.API
    local holder = host
    if API and API.Attach then
        local attached = API.Attach(host)
        if attached then
            holder = attached
        end
    end
    local accent = accents[holder]
    if not accent then
        accent = holder:CreateTexture(nil, "OVERLAY")
        accents[holder] = accent
    end
    accent:ClearAllPoints()
    accent:SetPoint("LEFT", host, "LEFT", 10, 0)
    accent:SetPoint("RIGHT", host, "RIGHT", -10, 0)
    accent:SetPoint("BOTTOM", title, "TOP", 0, 4)
    accent:SetHeight(1)
    local label = colors().LABEL or { 0.78, 0.68, 0.48 }
    accent:SetColorTexture(1, 1, 1, 1)
    if accent.SetGradient and CreateColor then
        accent:SetGradient("HORIZONTAL", CreateColor(label[1], label[2], label[3], 0.25), CreateColor(label[1], label[2], label[3], 0))
    else
        accent:SetColorTexture(label[1], label[2], label[3], 0.25)
    end
    accent:Show()
end

local function placeAccent()
    hideAccent()
    if not marked then
        return
    end
    local drew = false
    for panel in pairs(panels) do
        if panel.IsShown and panel:IsShown() and findTitle(panel, 0) then
            paintAccent(panel)
            drew = true
        else
            panels[panel] = nil
        end
    end
    if drew then
        return
    end
    local tips = { GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }
    for i = 1, #tips do
        local tip = tips[i]
        if tip and tip.IsShown and tip:IsShown() and findTitle(tip, 0) then
            paintAccent(tip)
        end
    end
end

local function addScore(lines, itemId, link)
    local showSpec = tipOn("tipSpec")
    local showSource = tipOn("tipSource")
    local showScore = tipOn("tipScore")
    local showWorn = tipOn("tipWorn")
    local showChange = tipOn("tipChange")
    local showWear = tipOn("tipWear")
    if not showSpec and not showSource and not showScore and not showWorn and not showChange and not showWear then
        return false
    end
    local itemKey = link or itemId
    local info = ns.Upgrade and ns.Upgrade.Compare and ns.Upgrade.Compare(itemKey)
    if not info then
        return false
    end
    local c = colors()
    openBlock(lines)
    lines.Section(ns.L("TITLE"))
    if showSpec then
        lines.Row(ns.L("SPEC"), info.spec or ns.L("NO_SPEC"))
    end
    if showSource then
        lines.Row(ns.L("SCORE_SOURCE"), info.source or ns.L("SCORE_BUILTIN"))
    end
    if info.pending then
        lines.Hint(ns.L("SCORE_PENDING"))
        return true
    end
    if showScore then
        lines.Row(ns.L("SCORE"), fmt(info.score))
    end
    if showWear and not info.canWear then
        lines.Hint(ns.L("CANNOT_WEAR"))
    end
    if info.verdict == "missing" then
        if showWorn or showChange then
            lines.Hint(ns.L("WORN_MISSING"))
        end
        return true
    end
    if info.verdict == "worn" then
        if showWorn then
            lines.Row(ns.L("WORN"), wornText(info))
        end
        return true
    end
    if showWorn then
        lines.Row(ns.L("WORN"), wornText(info) .. "  " .. fmt(info.wornScore))
    end
    if not showChange then
        return true
    end
    if info.verdict == "empty" then
        lines.Row(ns.L("CHANGE"), ns.L("EMPTY_SLOT"), c.GOOD)
        return true
    end
    local gain = info.gain or 0
    local color = gain > 0 and c.GOOD or (gain < 0 and c.BAD or c.TEXT)
    lines.Row(ns.L("CHANGE"), string.format("%+.0f%%", gain), color)
    return true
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

function Tooltip.Fill(lines, itemId, link)
    marked = false
    if type(itemId) ~= "number" then
        return
    end
    local scored = scoreWanted() and addScore(lines, itemId, link)
    if scored then
        marked = true
    end
    local function closeBlock()
        if marked then
            lines.Gap()
            lines.Gap()
        end
    end
    if not enabled() then
        closeBlock()
        return
    end
    if not ns.Window or not ns.Window.Shown or not ns.Window.Shown() then
        closeBlock()
        return
    end
    if not ns.Catalog.Get(itemId) and not isBis(itemId) then
        closeBlock()
        return
    end
    local rows = ns.Drops.For(itemId)
    local showBis = tipOn("tipBis")
    local showDrop = tipOn("tipDrop")
    local showZone = tipOn("tipZone")
    local showQuest = tipOn("tipQuest")
    local showFrom = tipOn("tipFrom")
    local showVendor = tipOn("tipVendor")
    local showCraft = tipOn("tipCraft")
    local showRep = tipOn("tipRep")
    local showPvp = tipOn("tipPvp")
    if not showBis and not showDrop and not showZone and not showQuest and not showFrom and not showVendor and not showCraft and not showRep and not showPvp then
        closeBlock()
        return
    end
    if not scored then
        openBlock(lines)
        lines.Section(ns.L("TITLE"))
        marked = true
    end
    if showBis and isBis(itemId) then
        lines.Tag(ns.L("BIS"))
    end
    if not rows then
        lines.Hint(ns.L("NEED_QUESTIEDB"))
        closeBlock()
        return
    end
    if #rows == 0 then
        lines.Text(ns.L("UNKNOWN_DROP"))
        closeBlock()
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
            if showQuest then
                addRow(ns.L("QUEST"), questName)
            end
            if showZone then
                addRow(ns.L("ZONE"), rowData.place)
            end
            if showFrom then
                addRow(ns.L("FROM"), rowData.who)
            end
        elseif rowData.kind == "vendor" then
            if showVendor then
                addRow(ns.L("VENDOR"), rowData.npc)
            end
        elseif rowData.kind == "note" then
            if showDrop then
                lines.Text(rowData.npc)
            end
        else
            if showDrop then
                local chance = rowData.chance and string.format("%.1f%%", rowData.chance) or ""
                local who = rowData.boss and (ns.L("BOSS") .. ": " .. rowData.npc) or rowData.npc
                addRow(ns.L("DROP"), who .. (chance ~= "" and ("  " .. chance) or ""))
            end
            if showZone then
                addRow(ns.L("ZONE"), rowData.place)
            end
        end
    end
    local shown = 0
    for i = 1, #rows do
        local row = rows[i]
        if shown >= 8 then
            break
        end
        if row.kind == "craft" then
            if showCraft then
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
            if showRep then
                addRow(ns.L("REPUTATION"), row.npc)
            end
            shown = shown + 1
        elseif row.kind == "pvp" then
            if showPvp then
                lines.Text(row.npc)
            end
            shown = shown + 1
        else
            addOrigin(row)
            shown = shown + 1
        end
    end
    closeBlock()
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
        local link = data and data.link
        if issecretvalue and issecretvalue(link) then
            link = nil
        end
        Tooltip.Fill(lines, itemId, link)
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                placeAccent()
            end)
        else
            placeAccent()
        end
    end)
    if me.Paint then
        me.Paint("tooltip", function(frame, parts)
            local panel = parts and parts.panel or frame
            if panel then
                panels[panel] = true
            end
            placeAccent()
        end)
    end
end
