local ADDON, ns = ...

local Catalog = {}
ns.Catalog = Catalog

local parsed = {}
local missed = {}
local questie
local questieTried = false
local extraIds
local warming = false
local warmDone = false
local warmQueue
local warmIndex = 1
local resolveIndex = 1
local warmListeners = {}

local GEAR = {
    [1] = true, [2] = true, [3] = true, [5] = true, [6] = true, [7] = true, [8] = true,
    [9] = true, [10] = true, [11] = true, [12] = true, [13] = true, [14] = true, [15] = true,
    [16] = true, [17] = true, [20] = true, [21] = true, [22] = true, [23] = true, [25] = true,
    [26] = true, [28] = true,
}

local EQUIP = {
    INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_BODY = 4, INVTYPE_CHEST = 5,
    INVTYPE_ROBE = 20, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9,
    INVTYPE_HAND = 10, INVTYPE_FINGER = 11, INVTYPE_TRINKET = 12, INVTYPE_CLOAK = 16,
    INVTYPE_WEAPON = 13, INVTYPE_2HWEAPON = 17, INVTYPE_WEAPONMAINHAND = 21, INVTYPE_WEAPONOFFHAND = 22,
    INVTYPE_HOLDABLE = 23, INVTYPE_SHIELD = 14, INVTYPE_RANGED = 15, INVTYPE_THROWN = 25,
    INVTYPE_RANGEDRIGHT = 26, INVTYPE_RELIC = 28,
}

local STAT = {
    ITEM_MOD_MANA = 0, ITEM_MOD_MANA_SHORT = 0,
    ITEM_MOD_HEALTH = 1, ITEM_MOD_HEALTH_SHORT = 1,
    ITEM_MOD_AGILITY = 3, ITEM_MOD_AGILITY_SHORT = 3,
    ITEM_MOD_STRENGTH = 4, ITEM_MOD_STRENGTH_SHORT = 4,
    ITEM_MOD_INTELLECT = 5, ITEM_MOD_INTELLECT_SHORT = 5,
    ITEM_MOD_SPIRIT = 6, ITEM_MOD_SPIRIT_SHORT = 6,
    ITEM_MOD_STAMINA = 7, ITEM_MOD_STAMINA_SHORT = 7,
    ITEM_MOD_DEFENSE_SKILL_RATING = 12, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 12,
    ITEM_MOD_DODGE_RATING = 13, ITEM_MOD_DODGE_RATING_SHORT = 13,
    ITEM_MOD_PARRY_RATING = 14, ITEM_MOD_PARRY_RATING_SHORT = 14,
    ITEM_MOD_BLOCK_RATING = 15, ITEM_MOD_BLOCK_RATING_SHORT = 15,
    ITEM_MOD_HIT_RATING = 31, ITEM_MOD_HIT_RATING_SHORT = 31,
    ITEM_MOD_HIT_MELEE_RATING = 31, ITEM_MOD_HIT_MELEE_RATING_SHORT = 31,
    ITEM_MOD_HIT_SPELL_RATING = 31, ITEM_MOD_HIT_SPELL_RATING_SHORT = 31,
    ITEM_MOD_CRIT_RATING = 32, ITEM_MOD_CRIT_RATING_SHORT = 32,
    ITEM_MOD_CRIT_MELEE_RATING = 32, ITEM_MOD_CRIT_MELEE_RATING_SHORT = 32,
    ITEM_MOD_CRIT_SPELL_RATING = 32, ITEM_MOD_CRIT_SPELL_RATING_SHORT = 32,
    ITEM_MOD_HASTE_RATING = 36, ITEM_MOD_HASTE_RATING_SHORT = 36,
    ITEM_MOD_EXPERTISE_RATING = 37, ITEM_MOD_EXPERTISE_RATING_SHORT = 37,
    ITEM_MOD_ATTACK_POWER = 38, ITEM_MOD_ATTACK_POWER_SHORT = 38,
    ITEM_MOD_RANGED_ATTACK_POWER = 39, ITEM_MOD_RANGED_ATTACK_POWER_SHORT = 39,
    ITEM_MOD_FERAL_ATTACK_POWER = 40, ITEM_MOD_FERAL_ATTACK_POWER_SHORT = 40,
    ITEM_MOD_SPELL_HEALING_DONE = 41, ITEM_MOD_SPELL_HEALING_DONE_SHORT = 41,
    ITEM_MOD_SPELL_DAMAGE_DONE = 42, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 42,
    ITEM_MOD_MANA_REGENERATION = 43, ITEM_MOD_MANA_REGENERATION_SHORT = 43,
    ITEM_MOD_POWER_REGEN0_SHORT = 43,
    ITEM_MOD_ARMOR_PENETRATION_RATING = 44, ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT = 44,
    ITEM_MOD_SPELL_POWER = 45, ITEM_MOD_SPELL_POWER_SHORT = 45,
    ITEM_MOD_HEALTH_REGENERATION = 46, ITEM_MOD_HEALTH_REGENERATION_SHORT = 46,
    ITEM_MOD_HEALTH_REGEN_SHORT = 46,
    ITEM_MOD_SPELL_PENETRATION = 47, ITEM_MOD_SPELL_PENETRATION_SHORT = 47,
    ITEM_MOD_BLOCK_VALUE = 48, ITEM_MOD_BLOCK_VALUE_SHORT = 48,
    ITEM_MOD_BONUS_ARMOR = 50, ITEM_MOD_ARMOR = 50,
    ITEM_MOD_HOLY_DAMAGE = 84, ITEM_MOD_FIRE_DAMAGE = 85, ITEM_MOD_NATURE_DAMAGE = 86,
    ITEM_MOD_FROST_DAMAGE = 87, ITEM_MOD_SHADOW_DAMAGE = 88, ITEM_MOD_ARCANE_DAMAGE = 89,
    ITEM_MOD_HOLY_DAMAGE_SHORT = 84, ITEM_MOD_FIRE_DAMAGE_SHORT = 85, ITEM_MOD_NATURE_DAMAGE_SHORT = 86,
    ITEM_MOD_FROST_DAMAGE_SHORT = 87, ITEM_MOD_SHADOW_DAMAGE_SHORT = 88, ITEM_MOD_ARCANE_DAMAGE_SHORT = 89,
}

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function plain(v)
    if secret(v) then
        return nil
    end
    return v
end

local function loadQuestie()
    if questie then
        return questie
    end
    if questieTried then
        return nil
    end
    questieTried = true
    if not GetLibQuestieDB and C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded("QuestieDB") then
        if C_AddOns.LoadAddOn then
            pcall(C_AddOns.LoadAddOn, "QuestieDB")
        end
    end
    if type(GetLibQuestieDB) ~= "function" then
        questieTried = false
        return nil
    end
    local ok, db = pcall(GetLibQuestieDB, 6, ADDON)
    if ok and type(db) == "table" then
        questie = db
        return questie
    end
    return nil
end

local function requestItem(id)
    if C_Item and C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(id)
    end
end

local function itemReady(id)
    if C_Item and C_Item.IsItemDataCachedByID then
        local ok, ready = pcall(C_Item.IsItemDataCachedByID, id)
        if ok then
            return ready and true or false
        end
    end
    if not C_Item or not C_Item.GetItemInfo then
        return false
    end
    local name = plain(C_Item.GetItemInfo(id))
    return type(name) == "string" and name ~= ""
end

local function itemStats(id, link)
    if not C_Item or not C_Item.GetItemStats then
        return nil, 0
    end
    local ok, raw = pcall(C_Item.GetItemStats, link or ("item:" .. id))
    if not ok or type(raw) ~= "table" then
        return nil, 0
    end
    local stats = {}
    local armor = 0
    for key, value in pairs(raw) do
        value = plain(value)
        if type(value) == "number" and value ~= 0 then
            if key == "RESISTANCE0_NAME" or key == "ITEM_MOD_ARMOR_SHORT" then
                armor = value
            else
                local stat = STAT[key]
                if stat then
                    stats[stat] = value
                end
            end
        end
    end
    return stats, armor
end

local function tooltipDps(id)
    if not C_TooltipInfo or not C_TooltipInfo.GetItemByID then
        return nil
    end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then
        return nil
    end
    for i = 1, #data.lines do
        local text = plain(data.lines[i] and data.lines[i].leftText)
        if type(text) == "string" then
            local dps = text:match("%(([%d%.]+).-[Dd]amage [Pp]er [Ss]econd")
                or text:match("%(([%d%.]+).-[Ss]chaden pro Sekunde")
            if dps then
                return tonumber(dps) or 0
            end
        end
    end
    return 0
end

local function linkId(value)
    if type(value) ~= "string" then
        return nil
    end
    return tonumber(value:match("item:(%d+)"))
end

local function hasRandomSuffix(link)
    if type(link) ~= "string" then
        return false
    end
    local suffix = link:match("item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([^:|]*)")
    local n = tonumber(suffix)
    return n ~= nil and n ~= 0
end

local function fromClient(id, db)
    if not C_Item or not C_Item.GetItemInfo then
        return nil
    end
    local rawId = linkId(id)
    local itemInput = rawId or id
    local name, link, quality, ilvl, req, _, _, _, equipLoc, _, _, infoClass, infoSub, bind = C_Item.GetItemInfo(itemInput)
    name, link, quality, ilvl, req = plain(name), plain(link), plain(quality), plain(ilvl), plain(req)
    equipLoc, infoClass, infoSub, bind = plain(equipLoc), plain(infoClass), plain(infoSub), plain(bind)
    if type(name) ~= "string" or name == "" then
        requestItem(itemInput)
        return nil
    end
    local classID = tonumber(infoClass)
    local subclass = tonumber(infoSub) or 0
    local inv = EQUIP[equipLoc]
    if C_Item.GetItemInfoInstant then
        local _, _, _, instantLoc, _, instantClass, instantSub = C_Item.GetItemInfoInstant(itemInput)
        inv = inv or EQUIP[plain(instantLoc)]
        classID = classID or tonumber(plain(instantClass))
        if subclass == 0 then
            subclass = tonumber(plain(instantSub)) or 0
        end
    end
    if classID ~= 2 and classID ~= 4 then
        return nil
    end
    if not inv or not GEAR[inv] then
        return nil
    end
    quality = tonumber(quality) or 0
    if quality < 2 or quality > 5 then
        return nil
    end
    ilvl = tonumber(ilvl) or (db and plain(db.Item.itemLevel and db.Item.itemLevel(itemInput))) or 0
    req = tonumber(req) or (db and plain(db.Item.requiredLevel and db.Item.requiredLevel(itemInput))) or 0
    if req > 63 or ilvl <= 1 or ilvl > 92 then
        return nil
    end
    local statsLink = rawId and id or link
    local stats, armor = itemStats(itemInput, statsLink)
    if not stats then
        requestItem(itemInput)
        return nil
    end
    local dps = 0
    if classID == 2 then
        dps = tooltipDps(itemInput)
        if dps == nil then
            requestItem(itemInput)
            return nil
        end
    end
    return {
        id = rawId or itemInput,
        link = rawId and id or nil,
        inv = inv,
        ilvl = ilvl,
        req = req,
        quality = quality,
        classID = classID,
        subclass = subclass,
        allowClass = -1,
        raceLo = -1,
        raceHi = -1,
        unique = false,
        armor = armor or 0,
        dps = dps or 0,
        skill = 0,
        skillRank = 0,
        bind = tonumber(bind) or 0,
        stats = stats,
    }
end

local function fromQuestie(id)
    local db = loadQuestie()
    if not db or not db.Item or not db.Item.Exists then
        return fromClient(id)
    end
    local ok, exists = pcall(db.Item.Exists, id)
    if not ok or not exists then
        return fromClient(id)
    end
    local classID = plain(db.Item.class and db.Item.class(id))
    if classID ~= 2 and classID ~= 4 then
        return nil
    end
    return fromClient(id, db)
end

local function fromTable(id, raw)
    local stats = {}
    local packed = raw[16]
    if type(packed) == "string" then
        for stat, value in packed:gmatch("(%d+):(%d+)") do
            stats[tonumber(stat)] = tonumber(value)
        end
    end
    return {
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
        bind = raw[15] or 0,
        stats = stats,
    }
end

function Catalog.Get(id)
    if secret(id) then
        return nil
    end
    if type(id) == "string" then
        local rawId = linkId(id)
        if not rawId then
            return nil
        end
        local hit = parsed[id]
        if hit then
            return hit
        end
        local base = Catalog.Get(rawId)
        if base and not hasRandomSuffix(id) and next(base.stats) ~= nil then
            return base
        end
        if base then
            local stats, armor = itemStats(rawId, id)
            if stats and next(stats) ~= nil then
                local merged = {}
                for k, v in pairs(base) do
                    merged[k] = v
                end
                merged.stats = stats
                merged.link = id
                if armor and armor > 0 then
                    merged.armor = armor
                end
                parsed[id] = merged
                return merged
            end
            return base
        end
        hit = fromClient(id)
        if hit then
            parsed[id] = hit
            return hit
        end
        return nil
    end
    if type(id) ~= "number" then
        return nil
    end
    local hit = parsed[id]
    if hit then
        return hit
    end
    local raw = ns.Items and ns.Items[id]
    if type(raw) == "table" then
        hit = fromTable(id, raw)
        parsed[id] = hit
        return hit
    end
    if missed[id] and not itemReady(id) then
        return nil
    end
    hit = fromQuestie(id)
    if hit then
        missed[id] = nil
        parsed[id] = hit
        return hit
    end
    missed[id] = true
    return nil
end

local function notifyWarm()
    for i = 1, #warmListeners do
        warmListeners[i]()
    end
end

local function warmStep()
    local db = loadQuestie()
    if not warmQueue then
        if not db or not db.Item or not db.Item.GetAllIds then
            extraIds = extraIds or {}
            warmDone = true
            warming = false
            notifyWarm()
            return
        end
        local ok, ids = pcall(db.Item.GetAllIds)
        if not ok or type(ids) ~= "table" then
            extraIds = {}
            warmDone = true
            warming = false
            notifyWarm()
            return
        end
        warmQueue = ids
        warmIndex = 1
        resolveIndex = 1
        extraIds = extraIds or {}
    end
    local scanned = 0
    while warmIndex <= #warmQueue and scanned < 60 do
        local id = warmQueue[warmIndex]
        warmIndex = warmIndex + 1
        scanned = scanned + 1
        if type(id) == "number" and not (ns.Items and ns.Items[id]) then
            local classID = db.Item.class and plain(db.Item.class(id))
            if classID == 2 or classID == 4 then
                extraIds[#extraIds + 1] = id
            end
        end
    end
    if warmIndex <= #warmQueue then
        C_Timer.After(0, warmStep)
        return
    end
    local resolved = 0
    while resolveIndex <= #extraIds and resolved < 20 do
        local id = extraIds[resolveIndex]
        resolveIndex = resolveIndex + 1
        local cached = false
        if C_Item and C_Item.IsItemDataCachedByID then
            local ok, ready = pcall(C_Item.IsItemDataCachedByID, id)
            cached = ok and ready and true or false
        end
        if cached and not parsed[id] then
            Catalog.Get(id)
            resolved = resolved + 1
        end
    end
    if resolveIndex <= #extraIds then
        C_Timer.After(0, warmStep)
        return
    end
    warmDone = true
    warming = false
    notifyWarm()
end

function Catalog.Warm()
    if warming or warmDone then
        return
    end
    warming = true
    warmDone = false
    if C_Timer and C_Timer.After then
        C_Timer.After(0, warmStep)
        return
    end
    warmStep()
end

function Catalog.OnWarm(fn)
    if type(fn) == "function" then
        warmListeners[#warmListeners + 1] = fn
    end
end

function Catalog.Busy()
    return warming
end

function Catalog.Each(fn)
    if type(fn) ~= "function" then
        return
    end
    if type(ns.Items) == "table" then
        for id in pairs(ns.Items) do
            local item = Catalog.Get(id)
            if item then
                fn(item)
            end
        end
    end
    if not extraIds then
        Catalog.Warm()
        return
    end
    for i = 1, #extraIds do
        local item = parsed[extraIds[i]]
        if item then
            fn(item)
        end
    end
end

function Catalog.Forget(id)
    if type(id) == "number" and not (ns.Items and ns.Items[id]) then
        parsed[id] = nil
        missed[id] = nil
    end
end

function Catalog.Reset()
    questie = nil
    questieTried = false
    extraIds = nil
    warming = false
    warmDone = false
    warmQueue = nil
    warmIndex = 1
    resolveIndex = 1
    for id in pairs(missed) do
        missed[id] = nil
    end
    for id in pairs(parsed) do
        if not (ns.Items and ns.Items[id]) then
            parsed[id] = nil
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
