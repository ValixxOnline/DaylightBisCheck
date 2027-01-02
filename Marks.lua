local ADDON, ns = ...

local Marks = {}
ns.Marks = Marks

local API = DaylightUI and DaylightUI.API
local seen = {}

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function number(v)
    if secret(v) then
        return nil
    end
    if type(v) == "number" then
        return v
    end
    return nil
end

local function paint(frame, icon, itemId)
    if not frame or not API or not API.Attach then
        return
    end
    local holder = API.Attach(frame)
    if not holder then
        return
    end
    local bar = holder.bisUpgrade
    if not bar then
        bar = holder:CreateTexture(nil, "OVERLAY", nil, 7)
        holder.bisUpgrade = bar
    end
    local anchor = icon or holder
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", anchor, "TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -1, -1)
    bar:SetHeight(3)
    bar:SetColorTexture(1, 1, 1, 1)
    if API.PaintAccent then
        API.PaintAccent(bar, 1)
    elseif API.Accent then
        local r, g, b = API.Accent()
        if not secret(r) and type(r) == "number" then
            bar:SetColorTexture(r, g, b, 1)
        end
    end
    local show = ns.Upgrade and ns.Upgrade.Is(itemId)
    bar:SetShown(show and true or false)
    seen[frame] = { icon = icon, id = itemId }
end

local function itemFrom(kind, frame, info)
    if kind == "bagslot" then
        local link = info and not secret(info.link) and type(info.link) == "string" and info.link:find("item:%d+") and info.link or nil
        if link then
            return link, info
        end
        local bag = info and number(info.bag)
        local slot = info and number(info.slot)
        if bag and slot and C_Container and C_Container.GetContainerItemLink then
            local bagLink = C_Container.GetContainerItemLink(bag, slot)
            if not secret(bagLink) and type(bagLink) == "string" and bagLink:find("item:%d+") then
                return bagLink, info
            end
        end
        local id = info and number(info.itemID)
        if id then
            return id, info
        end
        if bag and slot and C_Container and C_Container.GetContainerItemID then
            return number(C_Container.GetContainerItemID(bag, slot)), info
        end
        return nil, info
    end
    if kind == "auctionrow" and API.AuctionItem then
        local _, _, itemID = API.AuctionItem(frame)
        return number(itemID)
    end
    if kind == "shoptile" and API.ShopItem then
        local _, _, itemID = API.ShopItem(frame)
        return number(itemID)
    end
    if kind == "questitem" and API.QuestItem then
        local _, _, _, link = API.QuestItem(frame)
        if type(link) == "string" and not secret(link) then
            local id = link:match("item:(%d+)")
            return tonumber(id)
        end
        return info and number(info.id)
    end
    if kind == "mailrow" then
        local letter = info and number(info.letter)
        if letter and GetInboxItem then
            local _, itemID = GetInboxItem(letter, 1)
            return number(itemID)
        end
        return nil
    end
    if kind == "senditem" then
        local slot = info and number(info.slot)
        if slot and GetSendMailItem then
            local _, itemID = GetSendMailItem(slot)
            return number(itemID)
        end
        return info and number(info.id)
    end
    if kind == "rollcard" then
        return info and number(info.itemID)
    end
    return info and number(info.id or info.itemID)
end

local KINDS = {
    "bagslot",
    "shoptile",
    "auctionrow",
    "mailrow",
    "mailitem",
    "senditem",
    "questitem",
    "craftresult",
    "rollcard",
}

function Marks.Refresh()
    for frame, row in pairs(seen) do
        paint(frame, row.icon, row.id)
    end
end

function Marks.Init()
    local me = API and API.For and API.For(ADDON)
    if not me or not me.Paint then
        return
    end
    for i = 1, #KINDS do
        local kind = KINDS[i]
        me.Paint(kind, function(frame, parts, info)
            local icon = parts and parts.icon
            if not icon and API.GetPart then
                icon = API.GetPart(frame, "icon")
            end
            paint(frame, icon, itemFrom(kind, frame, info))
        end)
    end
    if API.On then
        API.On("FrameRemoved", function(_, frame)
            local row = seen[frame]
            if row and frame then
                local holder = API.Attach and API.Attach(frame)
                if holder and holder.bisUpgrade then
                    holder.bisUpgrade:Hide()
                end
            end
            seen[frame] = nil
        end, ADDON)
        API.On("StyleChanged", function()
            Marks.Refresh()
        end, ADDON)
    end
end
