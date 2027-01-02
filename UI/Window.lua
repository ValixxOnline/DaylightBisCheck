local ADDON, ns = ...

local Window = {}
ns.Window = Window

local API = DaylightUI and DaylightUI.API
local WIDTH, HEIGHT = 448, 512
local SLOT, GAP = 37, 4
local TOP = -68

local LEFT = {
    { slot = 1, inv = "HeadSlot" },
    { slot = 2, inv = "NeckSlot" },
    { slot = 3, inv = "ShoulderSlot" },
    { slot = 15, inv = "BackSlot" },
    { slot = 5, inv = "ChestSlot" },
    { slot = 4, inv = "ShirtSlot", wornOnly = true },
    { slot = 19, inv = "TabardSlot", wornOnly = true },
    { slot = 9, inv = "WristSlot" },
}
local RIGHT = {
    { slot = 10, inv = "HandsSlot" },
    { slot = 6, inv = "WaistSlot" },
    { slot = 7, inv = "LegsSlot" },
    { slot = 8, inv = "FeetSlot" },
    { slot = 11, inv = "Finger0Slot" },
    { slot = 12, inv = "Finger1Slot" },
    { slot = 13, inv = "Trinket0Slot" },
    { slot = 14, inv = "Trinket1Slot" },
}
local BOTTOM = {
    { slot = 16, inv = "MainHandSlot" },
    { slot = 17, inv = "SecondaryHandSlot" },
    { slot = 18, inv = "RangedSlot" },
}

local frame
local filters
local sources
local slots = {}
local dressKey
local filterRows = {}
local bandSlider
local sourceHeaders = {}
local sourceRows = {}

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function colors()
    if API and API.Colors then
        return API.Colors()
    end
    return {
        TITLE = { 1, 0.92, 0.75 },
        VALUE = { 1, 1, 1 },
        TEXT = { 0.86, 0.84, 0.78 },
        LABEL = { 0.78, 0.68, 0.48 },
        OFF = { 0.55, 0.52, 0.46 },
        GOOD = { 0.35, 0.82, 0.42 },
        WARN = { 0.95, 0.72, 0.28 },
    }
end

local function paint(fs, key)
    local c = colors()
    local rgb = c[key] or c.TEXT
    fs:SetTextColor(rgb[1], rgb[2], rgb[3])
end

local function qualityColor(quality)
    if C_Item and C_Item.GetItemQualityColor and quality then
        local r, g, b = C_Item.GetItemQualityColor(quality)
        if not secret(r) then
            return r, g, b
        end
    end
    return 0.45, 0.42, 0.36
end

local function itemQuality(id)
    local item = ns.Catalog.Get(id)
    if item and item.quality then
        return item.quality
    end
    if C_Item and C_Item.GetItemInfo then
        local _, _, quality = C_Item.GetItemInfo(id)
        if not secret(quality) and type(quality) == "number" then
            return quality
        end
    end
end

local function itemLink(id)
    if C_Item and C_Item.GetItemInfo then
        local _, link = C_Item.GetItemInfo(id)
        if not secret(link) and type(link) == "string" and link ~= "" then
            return link
        end
    end
    if C_Item and C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(id)
    end
    return "item:" .. id
end

local function emptyTexture(invName, slot)
    if slot == 18 then
        local class = ns.Spec.ClassToken()
        if class == "PALADIN" or class == "DRUID" or class == "SHAMAN" then
            local ok, _, texture = pcall(GetInventorySlotInfo, "RelicSlot")
            if ok and texture then
                return texture
            end
        end
    end
    local ok, _, texture = pcall(GetInventorySlotInfo, invName)
    if ok and texture then
        return texture
    end
    return "Interface\\PaperDoll\\UI-PaperDoll-Slot-Chest"
end

local function showItemTip(owner, itemId, slot, wornOnly, anchor)
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    if itemId then
        if type(GameTooltip.SetItemByID) == "function" then
            GameTooltip:SetItemByID(itemId)
        else
            GameTooltip:SetHyperlink(itemLink(itemId))
        end
        if not wornOnly then
            local worn = ns.Generate.Worn(slot)
            if worn == itemId then
                GameTooltip:AddLine(ns.L("WORN"), 0.35, 0.82, 0.42)
            else
                GameTooltip:AddLine(ns.L("UPGRADE"), 0.95, 0.72, 0.28)
            end
        end
    else
        GameTooltip:SetText(ns.L("SLOT_" .. slot))
        GameTooltip:AddLine(ns.L("EMPTY_SLOT"), 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end

local function picksKey(picks)
    local parts = {}
    for _, row in ipairs(ns.Generate.SLOTS) do
        parts[#parts + 1] = tostring(picks and picks[row.slot] or 0)
    end
    return table.concat(parts, ",")
end

local function dress(model, picks, force)
    if not model then
        return
    end
    local key = picksKey(picks)
    if not force and key == dressKey then
        return
    end
    dressKey = key
    local facing = model.GetFacing and model:GetFacing() or 0
    model:SetUnit("player")
    model:Undress()
    for _, row in ipairs(ns.Generate.SLOTS) do
        local id = picks and picks[row.slot]
        if id then
            local link = itemLink(id)
            if row.slot == 16 then
                model:TryOn(link, "MainHandSlot")
            elseif row.slot == 17 then
                model:TryOn(link, "SecondaryHandSlot")
            else
                model:TryOn(link)
            end
        end
    end
    if model.SetRotation then
        model:SetRotation(facing)
    elseif model.SetFacing then
        model:SetFacing(facing)
    end
end

local function shownId(button)
    if button.wornOnly then
        return ns.Generate.Worn(button.slot)
    end
    local picks = ns.result and ns.result.picks
    return picks and picks[button.slot]
end

local BORDER_PX = 1
local EMPTY_BORDER_PX = 1

local function setBorder(button, width)
    button.icon:ClearAllPoints()
    button.icon:SetPoint("TOPLEFT", width, -width)
    button.icon:SetPoint("BOTTOMRIGHT", -width, width)
end

local function paintSlot(button)
    local id = shownId(button)
    button.itemId = id
    if id then
        if C_Item and C_Item.RequestLoadItemDataByID and not ns.Catalog.Name(id) then
            C_Item.RequestLoadItemDataByID(id)
        end
        button.icon:SetTexture(ns.Catalog.Icon(id))
        button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        button.icon:SetDesaturated(false)
        setBorder(button, BORDER_PX)
        local r, g, b = qualityColor(itemQuality(id))
        button.edge:SetColorTexture(r, g, b, 1)
        if button.wornOnly then
            button.mark:Hide()
        else
            local worn = ns.Generate.Worn(button.slot)
            if worn == id then
                button.mark:SetColorTexture(0.35, 0.82, 0.42, 1)
            else
                button.mark:SetColorTexture(0.95, 0.72, 0.28, 1)
            end
            button.mark:Show()
        end
    else
        button.icon:SetTexture(emptyTexture(button.inv, button.slot))
        button.icon:SetTexCoord(0, 1, 0, 1)
        button.icon:SetDesaturated(false)
        setBorder(button, EMPTY_BORDER_PX)
        button.edge:SetColorTexture(0.22, 0.2, 0.16, 1)
        button.mark:Hide()
    end
end

local SOURCE_WIDTH = 304
local SOURCE_ROW_H = 36
local SOURCE_HDR_H = 22
local SOURCE_ICON = 24

local function levelSuffix(minLvl, maxLvl)
    minLvl = (type(minLvl) == "number" and minLvl > 0) and minLvl or nil
    maxLvl = (type(maxLvl) == "number" and maxLvl > 0) and maxLvl or nil
    if not minLvl and not maxLvl then
        return ""
    end
    if minLvl and maxLvl and minLvl ~= maxLvl then
        return string.format(" (%d–%d)", minLvl, maxLvl)
    end
    return string.format(" (%d)", minLvl or maxLvl)
end

local function formatDropDetail(row, skipPlace)
    local bits = {}
    if row.npc and row.npc ~= "" then
        bits[#bits + 1] = row.npc
    end
    if not skipPlace and row.place and row.place ~= "" then
        bits[#bits + 1] = row.place
    end
    if type(row.chance) == "number" then
        bits[#bits + 1] = string.format("%.1f%%", row.chance)
    end
    return table.concat(bits, " · ")
end

local function formatCraftDetail(row, itemName)
    local bits = {}
    if row.recipe and row.recipe ~= "" then
        local same = type(itemName) == "string" and row.recipe:lower() == itemName:lower()
        if not same then
            bits[#bits + 1] = row.recipe
        end
    end
    if row.trainer and row.trainer ~= "" then
        bits[#bits + 1] = row.trainer
    elseif type(row.from) == "table" and row.from[1] then
        local origin = row.from[1]
        if origin.kind == "drop" then
            bits[#bits + 1] = formatDropDetail(origin, false)
        elseif origin.npc and origin.npc ~= "" then
            bits[#bits + 1] = origin.npc
        end
    end
    return table.concat(bits, " · ")
end

local function formatQuestDetail(row)
    local bits = {}
    if row.npc and row.npc ~= "" then
        bits[#bits + 1] = row.npc
    end
    if row.who and row.who ~= "" then
        bits[#bits + 1] = row.who
    end
    if row.place and row.place ~= "" then
        bits[#bits + 1] = row.place
    end
    if row.side == "A" or row.side == "H" then
        bits[#bits + 1] = "[" .. row.side .. "]"
    end
    return table.concat(bits, " · ")
end

local function sourceDetail(row, slot, muted, itemName)
    if muted then
        return ns.L("SLOT_" .. slot)
    end
    if not row then
        return ns.L("SLOT_" .. slot)
    end
    if row.dungeon and row.place then
        return formatDropDetail(row, true)
    end
    if row.kind == "craft" then
        return formatCraftDetail(row, itemName)
    end
    if row.kind == "quest" then
        return formatQuestDetail(row)
    end
    if row.kind == "vendor" then
        local bits = { row.npc }
        if row.place and row.place ~= "" then
            bits[#bits + 1] = row.place
        end
        return table.concat(bits, " · ")
    end
    if row.kind == "rep" or row.kind == "pvp" then
        return row.npc or ""
    end
    return formatDropDetail(row, false)
end

local function classifySource(rows)
    if not rows then
        return "unknown", ns.L("NEED_QUESTIEDB"), 8
    end
    local row = rows[1]
    if not row then
        return "unknown", ns.L("UNKNOWN_DROP"), 8
    end
    if row.dungeon and row.place then
        return "d:" .. row.place, row.place, 1, row
    end
    if row.kind == "craft" then
        local rank = type(row.rank) == "number" and row.rank > 0 and row.rank or nil
        local label = rank and string.format("%s (%d)", row.npc or ns.L("CRAFTED"), rank) or (row.npc or ns.L("CRAFTED"))
        return "c:" .. label, label, 2, row
    end
    if row.kind == "drop" then
        return "drop", ns.L("DROP"), 3, row
    end
    if row.kind == "quest" then
        return "quest", ns.L("QUEST"), 4, row
    end
    if row.kind == "vendor" then
        return "vendor", ns.L("VENDOR"), 5, row
    end
    if row.kind == "rep" then
        return "rep", ns.L("REPUTATION"), 6, row
    end
    if row.kind == "pvp" then
        return "pvp", ns.L("PVP"), 7, row
    end
    return "unknown", ns.L("UNKNOWN_DROP"), 8, row
end

local function buildSourceGroups(result)
    local picks = result and result.picks
    if type(picks) ~= "table" then
        return {}, 0
    end
    local byKey = {}
    local groups = {}
    local todo = 0
    local function add(key, title, order, muted, entry)
        local group = byKey[key]
        if not group then
            group = { title = title, order = order, muted = muted, items = {} }
            byKey[key] = group
            groups[#groups + 1] = group
        end
        if entry.row and entry.row.minLevel then
            group.minLvl = group.minLvl and math.min(group.minLvl, entry.row.minLevel) or entry.row.minLevel
        end
        if entry.row and entry.row.maxLevel then
            group.maxLvl = group.maxLvl and math.max(group.maxLvl, entry.row.maxLevel) or entry.row.maxLevel
        end
        group.items[#group.items + 1] = entry
    end
    local showWorn = not ns.db or ns.db.sourcesWorn ~= false
    for _, slotInfo in ipairs(ns.Generate.SLOTS) do
        local slot = slotInfo.slot
        local itemId = picks[slot]
        if itemId then
            if ns.Generate.Worn(slot) == itemId then
                if showWorn then
                    add("worn", ns.L("WORN"), 9, true, { itemId = itemId, slot = slot, muted = true })
                end
            else
                todo = todo + 1
                local rows = ns.Drops and ns.Drops.For and ns.Drops.For(itemId) or nil
                local key, title, order, row = classifySource(rows)
                add(key, title, order, false, { itemId = itemId, slot = slot, row = row })
            end
        end
    end
    table.sort(groups, function(a, b)
        if a.order ~= b.order then
            return a.order < b.order
        end
        return (a.title or "") < (b.title or "")
    end)
    return groups, todo
end

local function acquireSourceHeader(index, parent)
    local hdr = sourceHeaders[index]
    if hdr then
        return hdr
    end
    hdr = CreateFrame("Frame", nil, parent)
    hdr:SetHeight(SOURCE_HDR_H)
    hdr.text = API.Text(hdr, "small")
    hdr.text:SetPoint("BOTTOMLEFT", 2, 4)
    hdr.text:SetPoint("BOTTOMRIGHT", -2, 4)
    hdr.text:SetJustifyH("LEFT")
    hdr.text:SetWordWrap(false)
    paint(hdr.text, "LABEL")
    hdr.line = hdr:CreateTexture(nil, "BACKGROUND")
    hdr.line:SetPoint("BOTTOMLEFT", 0, 1)
    hdr.line:SetPoint("BOTTOMRIGHT", 0, 1)
    hdr.line:SetHeight(1)
    hdr.line:SetColorTexture(0.78, 0.68, 0.48, 0.25)
    sourceHeaders[index] = hdr
    return hdr
end

local function acquireSourceRow(index, parent)
    local row = sourceRows[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, parent)
    row:SetHeight(SOURCE_ROW_H)
    row.hl = row:CreateTexture(nil, "BACKGROUND")
    row.hl:SetAllPoints(row)
    row.hl:SetColorTexture(1, 1, 1, 0.06)
    row.hl:Hide()
    row.edge = row:CreateTexture(nil, "BORDER")
    row.edge:SetSize(SOURCE_ICON, SOURCE_ICON)
    row.edge:SetPoint("LEFT", 2, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT", row.edge, "TOPLEFT", 1, -1)
    row.icon:SetPoint("BOTTOMRIGHT", row.edge, "BOTTOMRIGHT", -1, 1)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.gain = API.Text(row, "small")
    row.gain:SetPoint("TOPRIGHT", -4, -5)
    row.gain:SetJustifyH("RIGHT")
    row.gain:SetWordWrap(false)
    row.price = API.Text(row, "small")
    row.price:SetPoint("BOTTOMRIGHT", -4, 4)
    row.price:SetJustifyH("RIGHT")
    row.price:SetWordWrap(false)
    row.name = API.Text(row, "small")
    row.name:SetPoint("TOPLEFT", row.edge, "TOPRIGHT", 8, 1)
    row.name:SetPoint("RIGHT", row.gain, "LEFT", -6, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.sub = API.Text(row, "small")
    row.sub:SetPoint("BOTTOMLEFT", row.edge, "BOTTOMRIGHT", 8, -1)
    row.sub:SetPoint("RIGHT", row.price, "LEFT", -6, 0)
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(false)
    paint(row.sub, "OFF")
    row:SetScript("OnEnter", function(self)
        self.hl:Show()
        showItemTip(self, self.itemId, self.slot, false, "ANCHOR_LEFT")
    end)
    row:SetScript("OnLeave", function(self)
        self.hl:Hide()
        GameTooltip:Hide()
    end)
    sourceRows[index] = row
    return row
end

local function updateSourceScroll(scroll, content, totalHeight)
    local viewH = scroll:GetHeight() or 1
    local contentH = math.max(totalHeight, viewH)
    content:SetSize(scroll:GetWidth() or (SOURCE_WIDTH - 28), contentH)
    local maxScroll = math.max(0, totalHeight - viewH)
    scroll.maxScroll = maxScroll
    local cur = math.min(scroll:GetVerticalScroll() or 0, maxScroll)
    scroll:SetVerticalScroll(cur)
    if not sources or not sources.thumb then
        return
    end
    if maxScroll <= 0 then
        sources.track:Hide()
        sources.thumb:Hide()
        return
    end
    sources.track:Show()
    sources.thumb:Show()
    local trackH = sources.track:GetHeight() or viewH
    local thumbH = math.max(24, math.floor(trackH * (viewH / totalHeight)))
    sources.thumb:SetHeight(thumbH)
    local ratio = cur / maxScroll
    sources.thumb:ClearAllPoints()
    sources.thumb:SetPoint("TOP", sources.track, "TOP", 0, -math.floor(ratio * (trackH - thumbH)))
end

local function setRowGain(row, itemId, muted)
    local show = not muted and (not ns.db or ns.db.sourcesGain ~= false)
    if not show or not ns.Upgrade or not ns.Upgrade.Compare then
        row.gain:SetText("")
        return false
    end
    local info = ns.Upgrade.Compare(itemId)
    if not info or info.pending then
        row.gain:SetText("")
        return false
    end
    local c = colors()
    if info.verdict == "empty" then
        row.gain:SetText(ns.L("EMPTY_SLOT"))
        local rgb = c.GOOD or { 0.35, 0.82, 0.42 }
        row.gain:SetTextColor(rgb[1], rgb[2], rgb[3])
        return true
    end
    if type(info.gain) ~= "number" then
        row.gain:SetText("")
        return false
    end
    row.gain:SetText(string.format("%+.0f%%", info.gain))
    local rgb = info.gain > 0 and (c.GOOD or { 0.35, 0.82, 0.42 })
        or (info.gain < 0 and (c.BAD or { 0.9, 0.35, 0.35 }) or (c.TEXT or { 0.86, 0.84, 0.78 }))
    row.gain:SetTextColor(rgb[1], rgb[2], rgb[3])
    return true
end

local function compactCoin(amount)
    if type(amount) ~= "number" or amount <= 0 then
        return ""
    end
    local rounded = amount >= 10000 and (math.floor(amount / 100) * 100) or amount
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        local text = C_CurrencyInfo.GetCoinTextureString(rounded, 10)
        if not secret(text) and type(text) == "string" then
            return text
        end
    end
    return tostring(math.floor(amount / 10000)) .. "g"
end

local function setRowPrice(row, itemId, muted)
    local show = not muted and (not ns.db or ns.db.sourcesPrice ~= false)
    if not show or not ns.Auction or not ns.Auction.Price then
        row.price:SetText("")
        return false
    end
    local price = ns.Auction.Price(itemId)
    if not price then
        row.price:SetText("")
        return false
    end
    row.price:SetText(compactCoin(price))
    local rgb = colors().MONEY or { 1, 0.82, 0.28 }
    row.price:SetTextColor(rgb[1], rgb[2], rgb[3])
    return true
end

local function refreshSources()
    if not sources or not sources:IsShown() then
        return
    end
    local groups, todo = buildSourceGroups(ns.result)
    for i = 1, #sourceHeaders do
        sourceHeaders[i]:Hide()
    end
    for i = 1, #sourceRows do
        sourceRows[i]:Hide()
    end
    if #groups == 0 then
        sources.count:SetText("")
        sources.empty:Show()
        updateSourceScroll(sources.scroll, sources.content, 0)
        return
    end
    sources.empty:Hide()
    sources.count:SetText(string.format(ns.L("SOURCES_COUNT"), todo))
    local width = sources.scroll:GetWidth()
    if not width or width <= 0 then
        width = SOURCE_WIDTH - 28
    end
    local showLevels = not ns.db or ns.db.sourcesLevels ~= false
    local y = 0
    local hi = 0
    local ri = 0
    for _, group in ipairs(groups) do
        if y > 0 then
            y = y + 6
        end
        hi = hi + 1
        local hdr = acquireSourceHeader(hi, sources.content)
        hdr:ClearAllPoints()
        hdr:SetPoint("TOPLEFT", 0, -y)
        hdr:SetWidth(width)
        local suffix = showLevels and levelSuffix(group.minLvl, group.maxLvl) or ""
        local title = group.order == 1 and (group.title .. suffix) or group.title
        hdr.text:SetText(title)
        hdr:SetAlpha(group.muted and 0.65 or 1)
        hdr:Show()
        y = y + SOURCE_HDR_H + 2
        for _, entry in ipairs(group.items) do
            ri = ri + 1
            local row = acquireSourceRow(ri, sources.content)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            row:SetWidth(width)
            row.itemId = entry.itemId
            row.slot = entry.slot
            if C_Item and C_Item.RequestLoadItemDataByID and not ns.Catalog.Name(entry.itemId) then
                C_Item.RequestLoadItemDataByID(entry.itemId)
            end
            row.icon:SetTexture(ns.Catalog.Icon(entry.itemId))
            local r, g, b = qualityColor(itemQuality(entry.itemId))
            row.edge:SetColorTexture(r, g, b, 1)
            local itemName = ns.Catalog.Name(entry.itemId)
            row.name:SetText(itemName or ("#" .. tostring(entry.itemId)))
            row.name:SetTextColor(r, g, b)
            local hasGain = setRowGain(row, entry.itemId, entry.muted)
            local hasPrice = setRowPrice(row, entry.itemId, entry.muted)
            row.name:ClearAllPoints()
            row.name:SetPoint("TOPLEFT", row.edge, "TOPRIGHT", 8, 1)
            if hasGain then
                row.name:SetPoint("RIGHT", row.gain, "LEFT", -6, 0)
            else
                row.name:SetPoint("RIGHT", -4, 0)
            end
            row.sub:ClearAllPoints()
            row.sub:SetPoint("BOTTOMLEFT", row.edge, "BOTTOMRIGHT", 8, -1)
            if hasPrice then
                row.sub:SetPoint("RIGHT", row.price, "LEFT", -6, 0)
            else
                row.sub:SetPoint("RIGHT", -4, 0)
            end
            local detail = sourceDetail(entry.row, entry.slot, entry.muted, itemName)
            row.sub:SetText(detail)
            row:SetAlpha(entry.muted and 0.55 or 1)
            row:Show()
            y = y + SOURCE_ROW_H
        end
    end
    updateSourceScroll(sources.scroll, sources.content, y)
end

local function refresh(forceDress)
    if not frame or not frame:IsShown() then
        return
    end
    local result = ns.result
    local picks = result and result.picks or {}
    local label
    if result then
        label = string.format("%s  ·  %s %d  ·  %s %d",
            result.specLabel or ns.L("NO_SPEC"),
            ns.L("LEVEL"), result.level or 0,
            ns.L("BAND"), result.band or 3)
    else
        local _, specLabel = ns.Spec.Detect()
        label = string.format("%s  ·  %s %d", specLabel or ns.L("NO_SPEC"), ns.L("LEVEL"), ns.Spec.Level())
    end
    frame.meta:SetText(label)
    if frame.spec and frame.spec.text then
        local _, specLabel = ns.Spec.Detect()
        frame.spec.text:SetText(specLabel or ns.L("SPEC"))
    end
    dress(frame.model, picks, forceDress)
    for _, button in pairs(slots) do
        paintSlot(button)
    end
    refreshSources()
end

local function specMenu()
    local class = ns.Spec.ClassToken()
    local keys, values = {}, {}
    for _, spec in ipairs(ns.Spec.List(class)) do
        keys[#keys + 1] = spec.key
        values[spec.key] = spec.label
    end
    if class == "DRUID" then
        keys[#keys + 1] = "feralbear"
        values.feralbear = ns.L("BEAR")
    end
    local current = ns.Spec.Detect()
    API.Menu(frame.spec, keys, values, current, function(key)
        ns.db.specOverride = key
        ns.db.bear = key == "feralbear"
        refresh(true)
        if ns.Auction and ns.Auction.Rebuild then
            ns.Auction.Rebuild()
        end
    end, 180)
end

local function makeSlot(parent, info)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(SLOT, SLOT)
    button.slot = info.slot
    button.inv = info.inv
    button.wornOnly = info.wornOnly
    button.edge = button:CreateTexture(nil, "BACKGROUND")
    button.edge:SetAllPoints(button)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    setBorder(button, BORDER_PX)
    button.mark = button:CreateTexture(nil, "OVERLAY")
    button.mark:SetSize(7, 7)
    button.mark:SetPoint("TOPRIGHT", -2, -2)
    button.mark:Hide()
    button:SetScript("OnEnter", function(self)
        showItemTip(self, self.itemId, self.slot, self.wornOnly)
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    slots[info.slot] = button
    return button
end

local function placeColumn(parent, list, point, x)
    for i, info in ipairs(list) do
        local button = makeSlot(parent, info)
        button:SetPoint(point, x, TOP - (i - 1) * (SLOT + GAP))
    end
end

local function build()
    if frame then
        return frame
    end
    frame = CreateFrame("Frame", "DaylightBisCheckWindow", UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetFrameStrata("HIGH")
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    API.Skin(frame, { window = true })
    if ns.PaintAccentLine then
        ns.PaintAccentLine(frame)
    end

    frame.title = API.Text(frame, "title")
    frame.title:SetPoint("TOPLEFT", 16, -14)
    frame.title:SetText(ns.L("TITLE"))
    paint(frame.title, "TITLE")

    frame.meta = API.Text(frame, "small")
    frame.meta:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -4)
    paint(frame.meta, "LABEL")

    frame.close = API.Close(frame, function()
        frame:Hide()
    end)
    frame.close:SetPoint("TOPRIGHT", -10, -10)

    frame.spec = API.Button(frame, ns.L("SPEC"), 22)
    frame.spec:SetSize(148, 22)
    frame.spec:SetPoint("TOPRIGHT", frame.close, "TOPLEFT", -8, 0)
    frame.spec:SetScript("OnClick", specMenu)

    placeColumn(frame, LEFT, "TOPLEFT", 16)
    placeColumn(frame, RIGHT, "TOPRIGHT", -16)

    frame.model = CreateFrame("DressUpModel", nil, frame)
    frame.model:SetPoint("TOPLEFT", 60, TOP)
    frame.model:SetPoint("BOTTOMRIGHT", -60, 108)
    frame.model:EnableMouse(true)
    frame.model:SetScript("OnMouseDown", function(self)
        self.rotating = true
        self.lastX = GetCursorPosition()
    end)
    frame.model:SetScript("OnMouseUp", function(self)
        self.rotating = false
    end)
    frame.model:SetScript("OnHide", function(self)
        self.rotating = false
    end)
    frame.model:SetScript("OnUpdate", function(self)
        if not self.rotating then
            return
        end
        local x = GetCursorPosition()
        local scale = self:GetEffectiveScale()
        local dx = (x - (self.lastX or x)) / scale
        self.lastX = x
        local facing = self.GetFacing and self:GetFacing() or 0
        if self.SetRotation then
            self:SetRotation(facing + dx * 0.01)
        elseif self.SetFacing then
            self:SetFacing(facing + dx * 0.01)
        end
    end)

    for i, info in ipairs(BOTTOM) do
        local button = makeSlot(frame, info)
        button:SetPoint("BOTTOM", (i - 2) * (SLOT + 10), 58)
    end

    frame.go = API.Button(frame, ns.L("GENERATE"), 26)
    frame.go:SetSize(140, 26)
    frame.go:SetPoint("BOTTOM", 0, 16)
    API.MainButton(frame.go, true)
    frame.go:SetScript("OnClick", function()
        frame.go.text:SetText(ns.L("GENERATING"))
        ns.Generate.Run()
        frame.go.text:SetText(ns.L("GENERATE"))
        refresh(true)
    end)

    frame:SetScript("OnShow", function()
        local level = ns.Spec and ns.Spec.Level and ns.Spec.Level()
        if ns.result and level and ns.result.level ~= level and ns.Score and ns.Score.Source() == "builtin" and ns.Generate and ns.Generate.Run then
            ns.Generate.Run()
        end
        refresh(true)
        if filters then
            filters:Show()
        end
        Window.SyncFilters()
        Window.SyncSources()
    end)
    frame:SetScript("OnHide", function()
        if filters then
            filters:Hide()
        end
        if sources then
            sources:Hide()
        end
    end)
    frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    local repWait = false
    frame:SetScript("OnEvent", function()
        local waiting = (ns.Spec and ns.Spec.ReputationPending and ns.Spec.ReputationPending())
            or (ns.Score and ns.Score.Pending and ns.Score.Pending())
        if waiting and ns.result and frame:IsShown() then
            if not repWait then
                repWait = true
                C_Timer.After(0.25, function()
                    repWait = false
                    local still = (ns.Spec and ns.Spec.ReputationPending and ns.Spec.ReputationPending())
                        or (ns.Score and ns.Score.Pending and ns.Score.Pending())
                    if frame:IsShown() and still then
                        ns.Generate.Run()
                        refresh(true)
                    end
                end)
            end
            return
        end
        refresh(false)
    end)

    local me = API.For(ADDON)
    if me and me.RegisterMover then
        me.RegisterMover(frame, "window", ns.L("TITLE"), { "CENTER", UIParent, "CENTER", 0, 0 })
    end

    filters = CreateFrame("Frame", "DaylightBisCheckFilters", frame)
    filters:SetSize(304, 228)
    filters:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, 0)
    filters:SetFrameStrata("HIGH")
    filters:Hide()
    API.Skin(filters, { window = true })
    if ns.PaintAccentLine then
        ns.PaintAccentLine(filters)
    end
    filters.title = API.Text(filters, "small")
    filters.title:SetPoint("TOPLEFT", 12, -12)
    filters.title:SetText(ns.L("FILTERS"))
    paint(filters.title, "TITLE")

    local function writeSetting(key, value)
        local view = API.For(ADDON)
        if view and view.Set and view.Set("DaylightBisCheck", key, value) then
            if API.RefreshOptions then
                API.RefreshOptions()
            end
            return
        end
        if ns.db then
            ns.db[key] = value
        end
        if key == "upgradeMarks" then
            if ns.Marks and ns.Marks.Refresh then
                ns.Marks.Refresh()
            end
        elseif frame:IsShown() and ns.result then
            ns.Generate.Run()
            refresh(true)
        end
        if key ~= "upgradeMarks" and ns.Auction and ns.Auction.Rebuild then
            ns.Auction.Rebuild()
        end
        Window.SyncFilters()
    end

    local function addFilter(index, key, label, defaultOn)
        local row = CreateFrame("Frame", nil, filters)
        row:SetSize(280, 24)
        row:SetPoint("TOPLEFT", 12, -36 - (index - 1) * 32)
        row.text = API.Text(row, "small")
        row.text:SetPoint("LEFT", 0, 0)
        row.text:SetText(label)
        paint(row.text, "TEXT")
        row.sw = API.Switch(row)
        row.sw:SetPoint("RIGHT", 0, 0)
        row.sw:SetScript("OnClick", function(self)
            writeSetting(key, not self.on)
        end)
        row.key = key
        row.defaultOn = defaultOn
        filterRows[#filterRows + 1] = row
    end

    addFilter(1, "skipRep", ns.L("SKIP_REP"), true)
    addFilter(2, "boeOnly", ns.L("BOE_ONLY"), false)
    addFilter(3, "levelLimit", ns.L("LEVEL_LIMIT"), true)
    addFilter(4, "upgradeMarks", ns.L("UPGRADE_MARKS"), true)

    filters.scoreLabel = API.Text(filters, "small")
    filters.scoreLabel:SetPoint("TOPLEFT", 12, -164)
    filters.scoreLabel:SetText(ns.L("SCORE_SOURCE"))
    paint(filters.scoreLabel, "TEXT")
    filters.scoreLabel:Hide()

    filters.score = API.Button(filters, ns.L("SCORE_BUILTIN"), 22)
    filters.score:SetSize(280, 22)
    filters.score:SetPoint("TOPLEFT", 12, -182)
    filters.score:SetScript("OnClick", function()
        local keys, values = ns.Score.Sources()
        API.Menu(filters.score, keys, values, ns.Score.Source(), function(key)
            writeSetting("scoreSource", key)
        end, 280)
    end)
    filters.score:Hide()

    bandSlider = CreateFrame("Frame", nil, filters)
    bandSlider:SetSize(280, 40)
    bandSlider:SetPoint("TOPLEFT", 12, -164)
    bandSlider.label = API.Text(bandSlider, "small")
    bandSlider.label:SetPoint("TOPLEFT", 0, 0)
    bandSlider.label:SetText(ns.L("BAND_SETTING"))
    paint(bandSlider.label, "TEXT")
    bandSlider.value = API.Text(bandSlider, "small")
    bandSlider.value:SetPoint("TOPRIGHT", 0, 0)
    paint(bandSlider.value, "VALUE")

    local slider = CreateFrame("Slider", nil, bandSlider)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(1, 8)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)
    slider:SetHeight(16)
    slider:SetPoint("BOTTOMLEFT", 0, 2)
    slider:SetPoint("BOTTOMRIGHT", 0, 2)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)
    track:SetHeight(4)
    track:SetColorTexture(0.22, 0.18, 0.12, 1)
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local thumb = slider:GetThumbTexture()
    if thumb then
        thumb:SetSize(16, 16)
    end
    local function shownBand(value)
        local band = math.floor((value or 3) + 0.5)
        if band < 1 then
            band = 1
        elseif band > 8 then
            band = 8
        end
        return band
    end
    slider:SetScript("OnValueChanged", function(self, value)
        bandSlider.value:SetText(tostring(shownBand(value)))
    end)
    slider:SetScript("OnMouseUp", function(self)
        local band = shownBand(self:GetValue())
        if ns.db and ns.db.band == band then
            return
        end
        writeSetting("band", band)
    end)
    bandSlider.slider = slider

    sources = CreateFrame("Frame", "DaylightBisCheckSources", frame)
    sources:SetSize(SOURCE_WIDTH, HEIGHT)
    sources:SetPoint("TOPRIGHT", frame, "TOPLEFT", -6, 0)
    sources:SetFrameStrata("HIGH")
    sources:Hide()
    API.Skin(sources, { window = true })
    if ns.PaintAccentLine then
        ns.PaintAccentLine(sources)
    end
    sources.title = API.Text(sources, "small")
    sources.title:SetPoint("TOPLEFT", 12, -12)
    sources.title:SetText(ns.L("SOURCES_TITLE"))
    paint(sources.title, "TITLE")
    sources.count = API.Text(sources, "small")
    sources.count:SetPoint("TOPRIGHT", -12, -12)
    paint(sources.count, "LABEL")

    sources.empty = API.Text(sources, "small")
    sources.empty:SetPoint("TOPLEFT", 12, -40)
    sources.empty:SetPoint("RIGHT", -12, 0)
    sources.empty:SetJustifyH("LEFT")
    sources.empty:SetText(ns.L("EMPTY"))
    paint(sources.empty, "OFF")
    sources.empty:Hide()

    local scroll = CreateFrame("ScrollFrame", nil, sources)
    scroll:SetPoint("TOPLEFT", 10, -34)
    scroll:SetPoint("BOTTOMRIGHT", -18, 10)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = self.maxScroll or 0
        if maxScroll <= 0 then
            return
        end
        local cur = self:GetVerticalScroll() or 0
        local nextPos = math.max(0, math.min(maxScroll, cur - delta * SOURCE_ROW_H))
        self:SetVerticalScroll(nextPos)
        if sources.track and sources.thumb and sources.track:IsShown() then
            local trackH = sources.track:GetHeight() or 1
            local thumbH = sources.thumb:GetHeight() or 24
            local ratio = nextPos / maxScroll
            sources.thumb:ClearAllPoints()
            sources.thumb:SetPoint("TOP", sources.track, "TOP", 0, -math.floor(ratio * (trackH - thumbH)))
        end
    end)
    local content = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(content)
    sources.scroll = scroll
    sources.content = content

    sources.track = sources:CreateTexture(nil, "BACKGROUND")
    sources.track:SetWidth(4)
    sources.track:SetPoint("TOPRIGHT", -7, -34)
    sources.track:SetPoint("BOTTOMRIGHT", -7, 10)
    sources.track:SetColorTexture(1, 1, 1, 0.08)
    sources.track:Hide()
    sources.thumb = sources:CreateTexture(nil, "OVERLAY")
    sources.thumb:SetWidth(4)
    sources.thumb:SetColorTexture(0.78, 0.68, 0.48, 0.55)
    sources.thumb:Hide()
    return frame
end

function Window.SyncFilters()
    for i = 1, #filterRows do
        local row = filterRows[i]
        local value = ns.db and ns.db[row.key]
        local on = value == nil and row.defaultOn or value and true or false
        row.sw.SetOn(on)
    end
    if bandSlider and bandSlider.slider then
        local band = ns.db and ns.db.band or 3
        if type(band) ~= "number" then
            band = 3
        end
        if band < 1 then
            band = 1
        elseif band > 8 then
            band = 8
        end
        bandSlider.slider:SetValue(band)
        bandSlider.value:SetText(tostring(band))
        local enabled = not ns.db or ns.db.levelLimit ~= false
        bandSlider.slider:SetEnabled(enabled)
        bandSlider:SetAlpha(enabled and 1 or 0.45)
    end
    if filters and filters.score and bandSlider then
        local keys, values = ns.Score.Sources()
        local extra = #keys > 1
        if extra then
            filters:SetSize(304, 288)
            filters.scoreLabel:Show()
            filters.score:Show()
            filters.score.text:SetText(values[ns.Score.Source()] or ns.L("SCORE_BUILTIN"))
            bandSlider:ClearAllPoints()
            bandSlider:SetPoint("TOPLEFT", 12, -216)
        else
            filters:SetSize(304, 228)
            filters.scoreLabel:Hide()
            filters.score:Hide()
            bandSlider:ClearAllPoints()
            bandSlider:SetPoint("TOPLEFT", 12, -164)
        end
        if API.Skin then
            API.Skin(filters, { window = true })
        end
        if ns.PaintAccentLine then
            ns.PaintAccentLine(filters)
        end
    end
end

function Window.SyncSources()
    if not sources then
        return
    end
    local show = frame and frame:IsShown() and (not ns.db or ns.db.sourcesList ~= false)
    if show then
        sources:Show()
        refreshSources()
    else
        sources:Hide()
    end
end

function Window.PaintAccent()
    if ns.PaintAccentLine then
        ns.PaintAccentLine(frame)
        ns.PaintAccentLine(filters)
        ns.PaintAccentLine(sources)
    end
end

function Window.Shown()
    return frame and frame:IsShown() and true or false
end

function Window.Toggle()
    if ns.db and ns.db.enabled == false then
        return
    end
    local f = build()
    if f:IsShown() then
        f:Hide()
    else
        if not ns.result and ns.db and ns.db.last then
            ns.result = ns.db.last
        end
        f:Show()
    end
end

function Window.Show()
    if ns.db and ns.db.enabled == false then
        return
    end
    build():Show()
end

function Window.Refresh()
    refresh(true)
end
