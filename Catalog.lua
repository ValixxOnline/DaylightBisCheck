local ADDON, ns = ...

local Catalog = {}
ns.Catalog = Catalog

local parsed = {}

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

function Catalog.Get(id)
    if secret(id) or type(id) ~= "number" then
        return nil
    end
    local hit = parsed[id]
    if hit then
        return hit
    end
    local raw = ns.Items and ns.Items[id]
    if type(raw) ~= "table" then
        return nil
    end
    local stats = {}
    local packed = raw[15]
    if type(packed) == "string" then
        for stat, value in packed:gmatch("(%d+):(%d+)") do
            stats[tonumber(stat)] = tonumber(value)
        end
    end
    hit = {
        id = id,
        inv = raw[1],
        ilvl = raw[2],
        req = raw[3],
        quality = raw[4],
        classID = raw[5],
        subclass = raw[6],
        allowClass = raw[7],
        raceLo = raw[8],
        raceHi = raw[9],
        unique = raw[10] == 1,
        armor = raw[11] or 0,
        dps = raw[12] or 0,
        skill = raw[13] or 0,
        skillRank = raw[14] or 0,
        stats = stats,
    }
    parsed[id] = hit
    return hit
end

function Catalog.Each(fn)
    if type(ns.Items) ~= "table" or type(fn) ~= "function" then
        return
    end
    for id in pairs(ns.Items) do
        local item = Catalog.Get(id)
        if item then
            fn(item)
        end
    end
end

function Catalog.Name(id)
    if not C_Item or not C_Item.GetItemInfo then
        return nil
    end
    local name = C_Item.GetItemInfo(id)
    if secret(name) or type(name) ~= "string" or name == "" then
        if C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(id)
        end
        return nil
    end
    return name
end

function Catalog.Icon(id)
    if C_Item and C_Item.GetItemIconByID then
        local icon = C_Item.GetItemIconByID(id)
        if not secret(icon) and icon then
            return icon
        end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end
