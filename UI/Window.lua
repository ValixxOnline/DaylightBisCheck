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
local slots = {}
local dressKey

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

local function showItemTip(owner, itemId, slot, wornOnly)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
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
        button.edge:SetColorTexture(0.22, 0.2, 0.16, 1)
        button.mark:Hide()
    end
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
    end, 180)
end

local function makeSlot(parent, info)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(SLOT, SLOT)
    button.slot = info.slot
    button.inv = info.inv
    button.wornOnly = info.wornOnly
    button.edge = button:CreateTexture(nil, "BACKGROUND")
    button.edge:SetPoint("TOPLEFT", -1, 1)
    button.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 2, -2)
    button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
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
        refresh(true)
    end)
    frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    frame:SetScript("OnEvent", function()
        refresh(true)
    end)

    local me = API.For(ADDON)
    if me and me.RegisterMover then
        me.RegisterMover(frame, "window", ns.L("TITLE"), { "CENTER", UIParent, "CENTER", 0, 0 })
    end
    return frame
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
