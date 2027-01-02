local ADDON, ns = ...

local AuctionUI = {}
ns.AuctionUI = AuctionUI

local API = DaylightUI and DaylightUI.API
local ROWS = 10
local ROW = 42
local WIDTH = 468
local PAD = 16
local HEAD = 102
local frame
local rows = {}
local offset = 0
local shownProgress = 0
local shownKey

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
        GOOD = { 0.35, 0.82, 0.42 },
        MONEY = { 1, 0.82, 0.28 },
    }
end

local function paint(fs, key)
    local c = colors()
    local rgb = c[key] or c.TEXT
    fs:SetTextColor(rgb[1], rgb[2], rgb[3])
end

local function qualityColor(id)
    local item = ns.Catalog.Get(id)
    local quality = item and item.quality
    if C_Item and C_Item.GetItemQualityColor and quality then
        local r, g, b = C_Item.GetItemQualityColor(quality)
        if not secret(r) then
            return r, g, b
        end
    end
    return 0.86, 0.84, 0.78
end

local function coin(amount)
    if not amount then
        return ""
    end
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        local text = C_CurrencyInfo.GetCoinTextureString(amount)
        if not secret(text) and type(text) == "string" then
            return text
        end
    end
    return tostring(amount)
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

local function showRow(row, entry, rank, bestGain)
    row.entry = entry
    if not entry then
        row:Hide()
        return
    end
    row:Show()
    row.rank:SetText(tostring(rank))
    row.icon:SetTexture(ns.Catalog.Icon(entry.id))
    local r, g, b = qualityColor(entry.id)
    row.edge:SetColorTexture(r, g, b, 1)
    row.name:SetText(ns.Catalog.Name(entry.id) or ("#" .. entry.id))
    row.name:SetTextColor(r, g, b)
    local slot = ns.L("SLOT_" .. entry.slot)
    if entry.count and entry.count > 1 then
        slot = slot .. "  ·  x" .. entry.count
    end
    row.slot:SetText(slot)
    row.gain:SetText(string.format("+%.0f%%", entry.gain))
    row.price:SetText(coin(entry.buyout))
    local share = 0
    if bestGain and bestGain > 0 then
        share = math.min(1, entry.gain / bestGain)
    end
    local trackWidth = row.track:GetWidth() or 0
    if trackWidth < 8 then
        trackWidth = WIDTH - PAD * 2 - 74
    end
    row.fill:SetWidth(math.max(6, trackWidth * share))
    if rank == 1 then
        row.wash:SetColorTexture(r, g, b, 0.10)
    else
        row.wash:SetColorTexture(1, 1, 1, 0.03)
    end
end

local function scoreLabel()
    local source = ns.Score and ns.Score.Source and ns.Score.Source() or "builtin"
    local _, values = ns.Score.Sources()
    return values[source] or ns.L("SCORE_BUILTIN")
end

local function levelText()
    local level = ns.Spec.Level()
    local band = ns.db and ns.db.band or 3
    if type(band) ~= "number" then
        band = 3
    end
    if not ns.db or ns.db.levelLimit == false then
        return ns.L("AH_ANY_LEVEL")
    end
    local cap = ns.Spec.MaxLevel()
    if level >= cap then
        return string.format(ns.L("AH_LEVELS_UP"), math.max(1, cap - band))
    end
    local low = math.max(1, level - band)
    return string.format(ns.L("AH_LEVELS"), low, level)
end

local function paintMeta()
    if not frame or not frame.meta then
        return
    end
    local _, specLabel = ns.Spec.Detect()
    local rep = (not ns.db or ns.db.skipRep ~= false) and ns.L("AH_REP_SKIP") or ns.L("AH_REP_KEEP")
    frame.meta:SetText(string.format("%s  ·  %s %d  ·  %s  ·  %s  ·  %s",
        specLabel or ns.L("NO_SPEC"),
        ns.L("LEVEL"), ns.Spec.Level(),
        levelText(),
        scoreLabel(),
        rep))
end

local function fit(list)
    local shown = #list - offset
    if shown < 1 then
        shown = 1
    elseif shown > ROWS then
        shown = ROWS
    end
    frame:SetHeight(HEAD + shown * ROW + 14)
    if API.Skin then
        API.Skin(frame, { window = true })
    end
    if ns.PaintAccentLine then
        ns.PaintAccentLine(frame)
    end
end

function AuctionUI.Refresh()
    if not frame then
        return
    end
    local list = ns.Auction.Upgrades()
    paintMeta()
    if offset > math.max(0, #list - ROWS) then
        offset = math.max(0, #list - ROWS)
    end
    if ns.Auction.Scanning() then
        if (ns.Auction.Progress() or 0) <= 0 then
            shownProgress = 0
            frame.bar:SetValue(0)
        end
        local pct = math.floor(shownProgress * 100 + 0.5)
        frame.status:SetText(string.format(ns.L("AH_SCANNING_PCT"), pct))
        frame.bar:Show()
    else
        if #list == 0 then
            frame.status:SetText(ns.L("AH_NONE"))
        elseif ns.Auction.Cached() then
            frame.status:SetText(string.format(ns.L("AH_CACHED"), #list))
        else
            frame.status:SetText(string.format(ns.L("AH_COUNT"), #list))
        end
        if not frame.bar:IsShown() or shownProgress >= 0.999 then
            frame.bar:Hide()
            shownProgress = 0
            frame.bar:SetValue(0)
        end
    end
    local bestGain = list[1] and list[1].gain or 0
    for i = 1, ROWS do
        showRow(rows[i], list[offset + i], offset + i, bestGain)
    end
    fit(list)
    local key = tostring(#list) .. ":" .. (list[1] and list[1].id or 0) .. ":" .. offset
    if key ~= shownKey and API.SlideIn then
        shownKey = key
        for i = 1, ROWS do
            if rows[i]:IsShown() then
                API.SlideIn(rows[i], 14, 0, nil, (i - 1) * 0.035)
            end
        end
    else
        shownKey = key
    end
end

local function moveBar(elapsed)
    if not frame or not frame.bar or not frame.bar:IsShown() then
        return
    end
    local target = ns.Auction.Progress() or 0
    if target < 0 then
        target = 0
    elseif target > 1 then
        target = 1
    end
    local step = elapsed * 2.4
    if shownProgress < target then
        shownProgress = math.min(target, shownProgress + step)
    elseif shownProgress > target then
        shownProgress = math.max(target, shownProgress - step)
    end
    frame.bar:SetValue(shownProgress)
    if ns.Auction.Scanning() then
        local pct = math.floor(shownProgress * 100 + 0.5)
        frame.status:SetText(string.format(ns.L("AH_SCANNING_PCT"), pct))
        return
    end
    if shownProgress >= 0.999 then
        frame.bar:Hide()
        shownProgress = 0
        frame.bar:SetValue(0)
    end
end

local function build()
    if frame then
        return frame
    end
    frame = CreateFrame("Frame", "DaylightBisCheckAuction", UIParent)
    frame:SetSize(WIDTH, HEAD + 4 * ROW + 14)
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
    frame.title:SetPoint("TOPLEFT", PAD, -14)
    frame.title:SetText(ns.L("AH_TITLE"))
    paint(frame.title, "TITLE")

    frame.close = API.Close(frame, function()
        frame:Hide()
    end)
    frame.close:SetPoint("TOPRIGHT", -10, -10)

    frame.keep = CreateFrame("CheckButton", nil, frame)
    frame.keep:SetSize(24, 24)
    frame.keep:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    frame.keep:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    frame.keep:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight")
    frame.keep:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    frame.keep:SetChecked(true)
    frame.keep:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        local view = API and API.For and API.For(ADDON)
        if view and view.Set and view.Set("DaylightBisCheck", "ahWindow", on) then
            if API.RefreshOptions then
                API.RefreshOptions()
            end
        elseif ns.db then
            ns.db.ahWindow = on
        end
        if not on then
            frame:Hide()
        end
    end)
    frame.keep:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L("AH_WINDOW"))
        GameTooltip:Show()
    end)
    frame.keep:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    frame.scan = API.Button(frame, ns.L("AH_SCAN"), 22)
    frame.scan:SetSize(78, 22)
    frame.scan:SetPoint("TOPRIGHT", frame.close, "TOPLEFT", -8, 0)
    frame.keep:SetPoint("RIGHT", frame.scan, "LEFT", -6, 0)
    if API.MainButton then
        API.MainButton(frame.scan, true)
    end
    frame.scan:SetScript("OnClick", function()
        shownKey = nil
        ns.Auction.Scan()
    end)

    frame.rule = API.Rule and API.Rule(frame) or frame:CreateTexture(nil, "ARTWORK")
    frame.rule:SetPoint("TOPLEFT", PAD, -42)
    frame.rule:SetPoint("TOPRIGHT", -PAD, -42)
    if not API.Rule then
        frame.rule:SetHeight(1)
        frame.rule:SetColorTexture(1, 1, 1, 0.08)
    end

    frame.status = API.Text(frame, "small")
    frame.status:SetPoint("TOPLEFT", PAD, -50)
    frame.status:SetPoint("TOPRIGHT", -PAD, -50)
    frame.status:SetJustifyH("LEFT")
    paint(frame.status, "LABEL")

    frame.meta = API.Text(frame, "tiny")
    frame.meta:SetPoint("TOPLEFT", PAD, -66)
    frame.meta:SetPoint("TOPRIGHT", -PAD, -66)
    frame.meta:SetJustifyH("LEFT")
    frame.meta:SetWordWrap(false)
    paint(frame.meta, "TEXT")

    frame.bar = API.ProgressBar(frame, 6)
    frame.bar:SetPoint("TOPLEFT", PAD, -86)
    frame.bar:SetPoint("TOPRIGHT", -PAD, -86)
    frame.bar:SetMinMaxValues(0, 1)
    frame.bar:SetValue(0)
    if API.BarAccent then
        API.BarAccent(frame.bar)
    end
    frame.bar:Hide()

    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, frame)
        row:SetSize(WIDTH - PAD * 2, ROW - 4)
        row:SetPoint("TOPLEFT", PAD, -HEAD - (i - 1) * ROW)
        row.wash = row:CreateTexture(nil, "BACKGROUND")
        row.wash:SetAllPoints()
        row.wash:SetColorTexture(1, 1, 1, 0.03)
        row.glow = row:CreateTexture(nil, "HIGHLIGHT")
        row.glow:SetAllPoints()
        row.glow:SetColorTexture(1, 1, 1, 0.06)
        row.rank = API.Text(row, "small")
        row.rank:SetPoint("LEFT", 6, 0)
        row.rank:SetWidth(16)
        paint(row.rank, "LABEL")
        row.edge = row:CreateTexture(nil, "ARTWORK")
        row.edge:SetSize(34, 34)
        row.edge:SetPoint("LEFT", 24, 0)
        row.icon = row:CreateTexture(nil, "OVERLAY")
        row.icon:SetSize(30, 30)
        row.icon:SetPoint("CENTER", row.edge, "CENTER")
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.name = API.Text(row, "body")
        row.name:SetPoint("TOPLEFT", row.edge, "TOPRIGHT", 8, -1)
        row.name:SetWidth(196)
        row.name:SetJustifyH("LEFT")
        row.slot = API.Text(row, "tiny")
        row.slot:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
        paint(row.slot, "LABEL")
        row.gain = API.Text(row, "small")
        row.gain:SetPoint("RIGHT", -108, 6)
        paint(row.gain, "GOOD")
        row.price = API.Text(row, "small", "RIGHT")
        row.price:SetPoint("RIGHT", -8, 6)
        row.price:SetWidth(96)
        paint(row.price, "MONEY")
        row.track = row:CreateTexture(nil, "ARTWORK")
        row.track:SetPoint("BOTTOMLEFT", row.edge, "BOTTOMRIGHT", 8, 1)
        row.track:SetPoint("BOTTOMRIGHT", -8, 1)
        row.track:SetHeight(4)
        row.track:SetColorTexture(1, 1, 1, 0.10)
        row.fill = row:CreateTexture(nil, "OVERLAY")
        row.fill:SetPoint("TOPLEFT", row.track, "TOPLEFT")
        row.fill:SetPoint("BOTTOMLEFT", row.track, "BOTTOMLEFT")
        row.fill:SetHeight(4)
        row.fill:SetColorTexture(1, 1, 1, 1)
        if API.PaintAccent then
            API.PaintAccent(row.fill, 1)
        else
            row.fill:SetColorTexture(0.35, 0.82, 0.42, 1)
        end
        row:SetScript("OnEnter", function(self)
            if API.Light then
                API.Light(self.glow, true)
            end
            if not self.entry then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if type(GameTooltip.SetItemByID) == "function" then
                GameTooltip:SetItemByID(self.entry.id)
            else
                GameTooltip:SetHyperlink(itemLink(self.entry.id))
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self)
            if API.Light then
                API.Light(self.glow, false)
            end
            GameTooltip:Hide()
        end)
        row:SetScript("OnClick", function(self)
            if not self.entry or not C_AuctionHouse or not C_AuctionHouse.SendSearchQuery or not C_AuctionHouse.MakeItemKey then
                return
            end
            local key = C_AuctionHouse.MakeItemKey(self.entry.id)
            C_AuctionHouse.SendSearchQuery(key, {}, false)
        end)
        rows[i] = row
    end

    frame:SetScript("OnUpdate", function(_, elapsed)
        moveBar(elapsed or 0)
    end)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        local list = ns.Auction.Upgrades()
        offset = offset - delta
        if offset < 0 then
            offset = 0
        end
        local maxOffset = math.max(0, #list - ROWS)
        if offset > maxOffset then
            offset = maxOffset
        end
        AuctionUI.Refresh()
    end)
    return frame
end

function AuctionUI.PaintAccent()
    if ns.PaintAccentLine then
        ns.PaintAccentLine(frame)
    end
end

function AuctionUI.Shown()
    return frame and frame:IsShown() and true or false
end

local function shownHost(host)
    if not host or not host.IsShown or not host:IsShown() then
        return false
    end
    local width = host.GetWidth and host:GetWidth() or 0
    return type(width) ~= "number" or width > 200
end

local function hostFrame()
    local names = { "DaylightMogulMain", "DaylightUIAuctionHouse" }
    for i = 1, #names do
        local host = _G[names[i]]
        if shownHost(host) then
            return host
        end
    end
    if shownHost(AuctionHouseFrame) then
        return AuctionHouseFrame
    end
    return nil
end

local function place(f)
    local host = hostFrame()
    f:ClearAllPoints()
    if host then
        f:SetPoint("TOPLEFT", host, "TOPRIGHT", 8, 0)
        return
    end
    f:SetPoint("CENTER")
end

local function dockSoon(f, tries)
    if not f or not f:IsShown() then
        return
    end
    place(f)
    if hostFrame() or tries <= 0 or not (C_Timer and C_Timer.After) then
        return
    end
    C_Timer.After(0.2, function()
        dockSoon(f, tries - 1)
    end)
end

local function ahWanted()
    return ns.db and ns.db.enabled ~= false and ns.db.ahWindow ~= false
end

function AuctionUI.Show()
    if not ahWanted() then
        return
    end
    local f = build()
    if f.keep then
        f.keep:SetChecked(true)
    end
    shownKey = nil
    f:Show()
    dockSoon(f, 15)
    AuctionUI.Refresh()
    if API.SlideIn then
        API.SlideIn(f, 22, 0)
    end
end

function AuctionUI.Hide()
    if frame then
        frame:Hide()
    end
end

function AuctionUI.Sync()
    if not ahWanted() then
        AuctionUI.Hide()
        return
    end
    if hostFrame() then
        AuctionUI.Show()
        if ns.Auction and ns.Auction.Scan then
            ns.Auction.Scan()
        end
    end
end

function AuctionUI.Init()
    local events = CreateFrame("Frame")
    events:RegisterEvent("AUCTION_HOUSE_SHOW")
    events:RegisterEvent("AUCTION_HOUSE_CLOSED")
    events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    local repWait = false
    events:SetScript("OnEvent", function(_, event)
        if event == "AUCTION_HOUSE_SHOW" then
            if not ahWanted() then
                return
            end
            AuctionUI.Show()
            ns.Auction.Scan()
            return
        end
        if event == "AUCTION_HOUSE_CLOSED" then
            ns.Auction.OnClosed()
            AuctionUI.Hide()
            return
        end
        local waiting = (ns.Spec and ns.Spec.ReputationPending and ns.Spec.ReputationPending())
            or (ns.Score and ns.Score.Pending and ns.Score.Pending())
        if event == "GET_ITEM_INFO_RECEIVED" and AuctionUI.Shown() and waiting then
            if not repWait then
                repWait = true
                C_Timer.After(0.25, function()
                    repWait = false
                    local still = (ns.Spec and ns.Spec.ReputationPending and ns.Spec.ReputationPending())
                        or (ns.Score and ns.Score.Pending and ns.Score.Pending())
                    if AuctionUI.Shown() and still and ns.Auction and ns.Auction.Rebuild then
                        ns.Auction.Rebuild()
                    end
                end)
            end
        end
    end)
end
