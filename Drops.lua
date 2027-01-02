local ADDON, ns = ...

local Drops = {}
ns.Drops = Drops

local lib
local rates
local tried = false
local cache = {}

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function loadDb()
    if lib then
        return lib
    end
    if tried then
        return nil
    end
    tried = true
    if not GetLibQuestieDB and C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded("QuestieDB") then
        if C_AddOns.LoadAddOn then
            pcall(C_AddOns.LoadAddOn, "QuestieDB")
        end
    end
    if type(GetLibQuestieDB) ~= "function" then
        tried = false
        return nil
    end
    local ok, db = pcall(GetLibQuestieDB, 6, ADDON)
    if ok and type(db) == "table" then
        lib = db
        return lib
    end
    return nil
end

local function parseRates()
    if rates then
        return rates
    end
    local db = loadDb()
    if not db or not db.Support or not db.Support.Get then
        return nil
    end
    local merged = {}
    local drops = db.Support.Get("QuestieClassicItemDrops")
    local function absorb(text)
        if type(text) ~= "string" then
            return
        end
        local loader = loadstring or load
        local chunk = loader(text)
        if type(chunk) ~= "function" then
            return
        end
        local ok, data = pcall(chunk)
        if not ok or type(data) ~= "table" then
            return
        end
        for itemId, npcs in pairs(data) do
            if type(npcs) == "table" then
                merged[itemId] = merged[itemId] or {}
                for npcId, chance in pairs(npcs) do
                    if merged[itemId][npcId] == nil then
                        merged[itemId][npcId] = chance
                    end
                end
            end
        end
    end
    if type(drops) == "table" then
        absorb(drops.wowheadData)
        absorb(drops.cmangosData)
    end
    local corrections = db.Support.Get("QuestieItemDropCorrections")
    local era = corrections and corrections.Era
    if type(era) == "table" then
        for itemId, npcs in pairs(era) do
            if type(npcs) == "table" then
                merged[itemId] = merged[itemId] or {}
                for npcId, chance in pairs(npcs) do
                    if type(chance) == "number" and chance > 0 then
                        merged[itemId][npcId] = chance
                    end
                end
            end
        end
    end
    rates = merged
    return rates
end

local function dungeonName(zoneId)
    local db = loadDb()
    local zone = db and db.Support and db.Support.Get and db.Support.Get("ZoneDB")
    local dungeons = zone and zone.private and zone.private.dungeons
    if type(dungeons) == "table" and dungeons[zoneId] then
        local area = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(zoneId)
        if not secret(area) and type(area) == "string" and area ~= "" then
            return area, true
        end
        return dungeons[zoneId][1], true
    end
    local area = zoneId and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(zoneId)
    if not secret(area) and type(area) == "string" and area ~= "" then
        return area, false
    end
    return nil, false
end

local function npcLine(npcId, chance)
    local db = loadDb()
    if not db or not db.Npc then
        return nil
    end
    local name = db.Npc.name(npcId)
    if secret(name) or type(name) ~= "string" then
        name = "#" .. tostring(npcId)
    end
    local rank = db.Npc.rank(npcId)
    rank = secret(rank) and 0 or (rank or 0)
    local zoneId = db.Npc.zoneID(npcId)
    zoneId = secret(zoneId) and nil or zoneId
    local minLevel = db.Npc.minLevel and db.Npc.minLevel(npcId)
    minLevel = (secret(minLevel) or type(minLevel) ~= "number" or minLevel <= 0) and nil or minLevel
    local maxLevel = db.Npc.maxLevel and db.Npc.maxLevel(npcId)
    maxLevel = (secret(maxLevel) or type(maxLevel) ~= "number" or maxLevel <= 0) and nil or maxLevel
    local place, dungeon = dungeonName(zoneId)
    return {
        npc = name,
        boss = rank >= 1,
        place = place,
        dungeon = dungeon,
        minLevel = minLevel,
        maxLevel = maxLevel,
        chance = type(chance) == "number" and chance or nil,
        kind = "drop",
    }
end

function Drops.Ready()
    return loadDb() ~= nil
end

local PROFESSION = {
    [1] = "PROF_ALCHEMY",
    [2] = "PROF_BLACKSMITHING",
    [3] = "PROF_ENCHANTING",
    [4] = "PROF_ENGINEERING",
    [8] = "PROF_LEATHERWORKING",
    [11] = "PROF_TAILORING",
}

local STANDING = {
    [4] = "STANDING_NEUTRAL",
    [5] = "STANDING_FRIENDLY",
    [6] = "STANDING_HONORED",
    [7] = "STANDING_REVERED",
    [8] = "STANDING_EXALTED",
}

local function hasKind(rows, kind)
    for i = 1, #rows do
        if rows[i].kind == kind then
            return true
        end
    end
    return false
end

local function areaName(zoneId)
    if type(zoneId) ~= "number" or zoneId <= 0 then
        return nil
    end
    local place = dungeonName(zoneId)
    return place
end

local function questName(db, questId)
    if db and db.Quest and db.Quest.name then
        local name = db.Quest.name(questId)
        if not secret(name) and type(name) == "string" and name ~= "" then
            return name
        end
    end
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local title = C_QuestLog.GetTitleForQuestID(questId)
        if not secret(title) and type(title) == "string" and title ~= "" then
            return title
        end
    end
    if C_QuestLog and C_QuestLog.RequestLoadQuestByID then
        C_QuestLog.RequestLoadQuestByID(questId)
    end
    return nil
end

local function questFinisher(db, questId)
    if not db or not db.Quest or not db.Quest.finishedBy then
        return nil
    end
    local finished = db.Quest.finishedBy(questId)
    local npcId = type(finished) == "table" and finished[1] and finished[1][1]
    if type(npcId) ~= "number" or not db.Npc or not db.Npc.name then
        return nil
    end
    local name = db.Npc.name(npcId)
    if secret(name) or type(name) ~= "string" or name == "" then
        return nil
    end
    return name
end

local function overlaps(mask, factionMask)
    while mask > 0 and factionMask > 0 do
        if mask % 2 == 1 and factionMask % 2 == 1 then
            return true
        end
        mask = math.floor(mask / 2)
        factionMask = math.floor(factionMask / 2)
    end
    return false
end

local storedSide

local function sideFromSources(questId)
    if not storedSide then
        storedSide = {}
        for _, src in pairs(ns.Sources or {}) do
            if type(src) == "table" and type(src.q) == "table" then
                for i = 1, #src.q do
                    local quest = src.q[i]
                    if type(quest) == "table" and (quest[3] == 1 or quest[3] == 2) then
                        storedSide[quest[1]] = quest[3]
                    end
                end
            end
        end
    end
    return storedSide[questId]
end

-- Questie race masks include Forever bits above 32, so the overlap is counted by hand.
local function questSide(db, questId, stored)
    if db and db.Quest and db.Quest.requiredRaces then
        local mask = db.Quest.requiredRaces(questId)
        local masks = db.Enum and db.Enum.factionRaceMasks
        if not secret(mask) and type(mask) == "number" and mask > 0 and type(masks) == "table" then
            local alliance = masks.Alliance
            local horde = masks.Horde
            if type(alliance) == "number" and type(horde) == "number" then
                local forAlliance = overlaps(mask, alliance)
                local forHorde = overlaps(mask, horde)
                if forAlliance and not forHorde then
                    return "A"
                end
                if forHorde and not forAlliance then
                    return "H"
                end
                if forAlliance and forHorde then
                    return nil
                end
            end
        end
    end
    stored = stored or sideFromSources(questId)
    if stored == 1 then
        return "A"
    end
    if stored == 2 then
        return "H"
    end
    return nil
end

local function questRow(db, questId, zoneId, stored)
    local name = questName(db, questId)
    if not name then
        return nil, true
    end
    if (type(zoneId) ~= "number" or zoneId <= 0) and db and db.Quest and db.Quest.zoneOrSort then
        local zone = db.Quest.zoneOrSort(questId)
        if not secret(zone) and type(zone) == "number" and zone > 0 then
            zoneId = zone
        end
    end
    return {
        kind = "quest",
        npc = name,
        who = questFinisher(db, questId),
        place = areaName(zoneId),
        side = questSide(db, questId, stored),
    }
end

local function dropLabel(other)
    if other == "World Drop" then
        return ns.L("WORLD_DROP")
    end
    if other == "Trash" then
        return ns.L("TRASH")
    end
    return other
end

local function factionName(factionId)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local data = C_Reputation.GetFactionDataByID(factionId)
        local name = data and data.name
        if not secret(name) and type(name) == "string" and name ~= "" then
            return name
        end
    end
    return nil
end

local function objectLine(objectId)
    local db = loadDb()
    if not db or not db.Object or not db.Object.name then
        return nil
    end
    local name = db.Object.name(objectId)
    if secret(name) or type(name) ~= "string" or name == "" then
        return nil
    end
    local zoneId = db.Object.zoneID and db.Object.zoneID(objectId)
    zoneId = secret(zoneId) and nil or zoneId
    return {
        kind = "drop",
        npc = name,
        place = areaName(zoneId),
        boss = false,
        dungeon = false,
    }
end

local function recipeOrigins(recipeId, db)
    local rows = {}
    if not db or not recipeId then
        return rows, false
    end
    local rates = parseRates()
    local byNpc = rates and rates[recipeId]
    local npcIds = db.Item and db.Item.npcDrops and db.Item.npcDrops(recipeId)
    if type(npcIds) == "table" then
        for i = 1, math.min(#npcIds, 3) do
            local row = npcLine(npcIds[i], byNpc and byNpc[npcIds[i]])
            if row then
                rows[#rows + 1] = row
            end
        end
    end
    local objectIds = db.Item and db.Item.objectDrops and db.Item.objectDrops(recipeId)
    if type(objectIds) == "table" then
        for i = 1, math.min(#objectIds, 2) do
            local row = objectLine(objectIds[i])
            if row then
                rows[#rows + 1] = row
            end
        end
    end
    local waiting = false
    local quests = db.Item and db.Item.questRewards and db.Item.questRewards(recipeId)
    if type(quests) == "table" then
        for i = 1, math.min(#quests, 2) do
            local row, pending = questRow(db, quests[i])
            if pending then
                waiting = true
            elseif row then
                rows[#rows + 1] = row
            end
        end
    end
    local vendors = db.Item and db.Item.vendors and db.Item.vendors(recipeId)
    if type(vendors) == "table" then
        for i = 1, math.min(#vendors, 2) do
            local row = npcLine(vendors[i])
            if row then
                row.kind = "vendor"
                rows[#rows + 1] = row
            end
        end
    end
    return rows, waiting
end

local function recipeSourceText(spellId)
    if not spellId or not C_TradeSkillUI or type(C_TradeSkillUI.GetRecipeSourceText) ~= "function" then
        return nil
    end
    local ok, text = pcall(C_TradeSkillUI.GetRecipeSourceText, spellId)
    if not ok or secret(text) or type(text) ~= "string" or text == "" then
        return nil
    end
    return text
end

local function addLocal(itemId, rows, db)
    local src = ns.Sources and ns.Sources[itemId]
    if type(src) ~= "table" then
        return false
    end
    local waiting = false
    local rates = db and parseRates()
    local byNpc = rates and rates[itemId]
    if not hasKind(rows, "drop") and type(src.d) == "table" then
        for i = 1, #src.d do
            local drop = src.d[i]
            local npcId, zoneId, other = drop[1], drop[2], drop[3]
            if type(npcId) == "number" and npcId > 0 and db then
                local row = npcLine(npcId, byNpc and byNpc[npcId])
                if row then
                    if not row.place then
                        row.place = areaName(zoneId)
                    end
                    rows[#rows + 1] = row
                end
            elseif type(other) == "string" and other ~= "" then
                rows[#rows + 1] = {
                    kind = "drop",
                    npc = dropLabel(other),
                    place = areaName(zoneId),
                    dungeon = false,
                    boss = false,
                }
            end
        end
    end
    if not hasKind(rows, "quest") and type(src.q) == "table" then
        for i = 1, #src.q do
            local quest = src.q[i]
            local row, pending = questRow(db, quest[1], quest[2], quest[3])
            if pending then
                waiting = true
            elseif row then
                rows[#rows + 1] = row
            end
        end
    end
    if #rows == 0 and type(src.v) == "table" then
        for i = 1, math.min(#src.v, 3) do
            local vendor = src.v[i]
            if db then
                local row = npcLine(vendor[1])
                if row then
                    row.kind = "vendor"
                    if not row.place then
                        row.place = areaName(vendor[2])
                    end
                    rows[#rows + 1] = row
                end
            end
        end
    end
    if #rows == 0 and src.c then
        local craft = {
            kind = "craft",
            npc = ns.L(PROFESSION[src.c] or "CRAFTED"),
            rank = src.k,
        }
        if src.rcp then
            craft.recipe = ns.Catalog.Name(src.rcp)
            if not craft.recipe and src.sp and C_Spell and C_Spell.GetSpellName then
                local spellName = C_Spell.GetSpellName(src.sp)
                if not secret(spellName) and type(spellName) == "string" and spellName ~= "" then
                    craft.recipe = spellName
                end
            end
            if not craft.recipe then
                waiting = true
            end
            local origins, pending = recipeOrigins(src.rcp, db)
            craft.from = origins
            if pending then
                waiting = true
            end
        elseif src.sp and C_Spell and C_Spell.GetSpellName then
            local spellName = C_Spell.GetSpellName(src.sp)
            if not secret(spellName) and type(spellName) == "string" and spellName ~= "" then
                craft.recipe = spellName
            end
        end
        if not craft.from or #craft.from == 0 then
            local text = recipeSourceText(src.sp)
            if text then
                craft.from = { { kind = "note", npc = text } }
            elseif src.a == 0 and not src.rcp then
                craft.trainer = ns.L("TRAINER")
            end
        end
        rows[1] = craft
    end
    if #rows == 0 and type(src.r) == "table" and src.r[1] then
        local rep = src.r[1]
        local name = factionName(rep[1])
        if name then
            local standing = STANDING[rep[2]] and ns.L(STANDING[rep[2]])
            rows[1] = { kind = "rep", npc = standing and (name .. " · " .. standing) or name }
        end
    end
    if #rows == 0 and src.p then
        rows[1] = { kind = "pvp", npc = ns.L("PVP") }
    end
    return waiting
end

function Drops.For(itemId)
    if type(itemId) ~= "number" then
        return nil
    end
    if cache[itemId] then
        return cache[itemId]
    end
    local db = loadDb()
    local rows = {}
    local waitingQuest = false
    if db then
        local tableRates = parseRates()
        local byNpc = tableRates and tableRates[itemId]
        local npcIds = db.Item and db.Item.npcDrops and db.Item.npcDrops(itemId)
        if type(npcIds) == "table" then
            for i = 1, #npcIds do
                local npcId = npcIds[i]
                local chance = byNpc and byNpc[npcId]
                local row = npcLine(npcId, chance)
                if row then
                    rows[#rows + 1] = row
                end
            end
        elseif type(byNpc) == "table" then
            for npcId, chance in pairs(byNpc) do
                local row = npcLine(npcId, chance)
                if row then
                    rows[#rows + 1] = row
                end
            end
        end
        table.sort(rows, function(a, b)
            if a.dungeon ~= b.dungeon then
                return a.dungeon
            end
            if a.boss ~= b.boss then
                return a.boss
            end
            return (a.chance or 0) > (b.chance or 0)
        end)
        if #rows == 0 and db.Item and db.Item.questRewards then
            local quests = db.Item.questRewards(itemId)
            if type(quests) == "table" then
                for i = 1, math.min(#quests, 3) do
                    local row, pending = questRow(db, quests[i])
                    if row then
                        rows[#rows + 1] = row
                    elseif pending then
                        waitingQuest = true
                    end
                end
            end
        end
        if #rows == 0 and db.Item and db.Item.vendors then
            local vendors = db.Item.vendors(itemId)
            if type(vendors) == "table" and vendors[1] then
                local row = npcLine(vendors[1])
                if row then
                    row.kind = "vendor"
                    rows[1] = row
                end
            end
        end
    end
    local waiting = addLocal(itemId, rows, db) or waitingQuest
    if not db and #rows == 0 and not (ns.Sources and ns.Sources[itemId]) then
        return nil
    end
    if not waiting then
        cache[itemId] = rows
    end
    return rows
end

function Drops.Summary(itemId)
    local rows = Drops.For(itemId)
    if not rows then
        return ns.L("NEED_QUESTIEDB")
    end
    local row = rows[1]
    if not row then
        return ns.L("UNKNOWN_DROP")
    end
    if row.kind == "quest" then
        local text = ns.L("QUEST") .. ": " .. row.npc
        if row.who then
            text = text .. " · " .. row.who
        end
        if row.place then
            text = text .. " · " .. row.place
        end
        return text
    end
    if row.kind == "vendor" then
        return ns.L("VENDOR") .. ": " .. row.npc
    end
    if row.kind == "craft" or row.kind == "rep" or row.kind == "pvp" then
        return row.npc
    end
    local bits = {}
    if row.place then
        bits[#bits + 1] = row.place
    end
    bits[#bits + 1] = row.npc
    if row.chance then
        bits[#bits + 1] = string.format("%.1f%%", row.chance)
    end
    return table.concat(bits, " · ")
end

function Drops.QuestSide(questId, stored)
    return questSide(loadDb(), questId, stored)
end

function Drops.Reset()
    tried = false
    lib = nil
    rates = nil
    wipe(cache)
    storedSide = nil
end
