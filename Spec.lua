local ADDON, ns = ...

local Spec = {}
ns.Spec = Spec

local CLASS_BIT = {
    WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16,
    SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024,
}

local RACE_BIT = {
    [1] = 1, [2] = 2, [3] = 4, [4] = 8, [5] = 16, [6] = 32, [7] = 64, [8] = 128,
    [9] = 256, [10] = 512, [11] = 1024, [22] = 2097152, [24] = 8388608,
    [25] = 16777216, [26] = 33554432,
}

local SPECS = {
    WARRIOR = {
        { key = "arms", label = "Arms" },
        { key = "fury", label = "Fury" },
        { key = "protection", label = "Protection" },
    },
    PALADIN = {
        { key = "holy", label = "Holy" },
        { key = "protection", label = "Protection" },
        { key = "retribution", label = "Retribution" },
    },
    HUNTER = {
        { key = "beastmastery", label = "Beast Mastery" },
        { key = "marksmanship", label = "Marksmanship" },
        { key = "survival", label = "Survival" },
    },
    ROGUE = {
        { key = "assassination", label = "Assassination" },
        { key = "combat", label = "Combat" },
        { key = "subtlety", label = "Subtlety" },
    },
    PRIEST = {
        { key = "discipline", label = "Discipline" },
        { key = "holy", label = "Holy" },
        { key = "shadow", label = "Shadow" },
    },
    SHAMAN = {
        { key = "elemental", label = "Elemental" },
        { key = "enhancement", label = "Enhancement" },
        { key = "restoration", label = "Restoration" },
    },
    MAGE = {
        { key = "arcane", label = "Arcane" },
        { key = "fire", label = "Fire" },
        { key = "frost", label = "Frost" },
    },
    WARLOCK = {
        { key = "affliction", label = "Affliction" },
        { key = "demonology", label = "Demonology" },
        { key = "destruction", label = "Destruction" },
    },
    DRUID = {
        { key = "balance", label = "Balance" },
        { key = "feral", label = "Feral" },
        { key = "restoration", label = "Restoration" },
    },
}

local PROF = {
    WARRIOR = { armor = 3, armorAt40 = 4, shield = true, dual = 20, weapons = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true } },
    PALADIN = { armor = 3, armorAt40 = 4, shield = true, relic = 7, weapons = { [0] = true, [1] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true } },
    HUNTER = { armor = 2, armorAt40 = 3, dual = 20, weapons = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true, [7] = true, [8] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true } },
    ROGUE = { armor = 2, dual = 10, weapons = { [0] = true, [2] = true, [3] = true, [4] = true, [7] = true, [13] = true, [15] = true, [16] = true, [18] = true } },
    PRIEST = { armor = 1, weapons = { [4] = true, [10] = true, [15] = true, [19] = true } },
    SHAMAN = { armor = 2, armorAt40 = 3, shield = true, relic = 9, weapons = { [0] = true, [1] = true, [4] = true, [5] = true, [10] = true, [13] = true, [15] = true } },
    MAGE = { armor = 1, weapons = { [7] = true, [10] = true, [15] = true, [19] = true } },
    WARLOCK = { armor = 1, weapons = { [7] = true, [10] = true, [15] = true, [19] = true } },
    DRUID = { armor = 2, relic = 8, weapons = { [4] = true, [5] = true, [6] = true, [10] = true, [13] = true, [15] = true } },
}

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function plainNumber(v)
    if secret(v) or type(v) ~= "number" then
        return nil
    end
    return v
end

local function plainString(v)
    if secret(v) or type(v) ~= "string" or v == "" then
        return nil
    end
    return v
end

function Spec.List(class)
    return SPECS[class] or {}
end

function Spec.ClassToken()
    local _, token = UnitClass("player")
    return plainString(token)
end

function Spec.Level()
    return plainNumber(UnitLevel("player")) or 1
end

function Spec.MaxLevel()
    local cap = GetMaxPlayerLevel and plainNumber(GetMaxPlayerLevel())
    return cap or 60
end

local function talentSpec(class)
    local list = SPECS[class]
    if not list then
        return nil
    end
    if C_SpecializationInfo and C_SpecializationInfo.GetSpecialization then
        local index = plainNumber(C_SpecializationInfo.GetSpecialization())
        if index and list[index] then
            return list[index].key, list[index].label, index
        end
    end
    local bestIndex, bestPoints = nil, -1
    if C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo then
        for i = 1, #list do
            local _, _, _, _, _, _, points = C_SpecializationInfo.GetSpecializationInfo(i)
            points = plainNumber(points) or 0
            if points > bestPoints then
                bestPoints = points
                bestIndex = i
            end
        end
    end
    if bestIndex and bestPoints > 0 then
        return list[bestIndex].key, list[bestIndex].label, bestIndex
    end
    return list[1].key, list[1].label, 1
end

function Spec.Detect()
    local class = Spec.ClassToken()
    local key, label, index = talentSpec(class)
    local override = ns.db and ns.db.specOverride
    if type(override) == "string" and override ~= "" then
        if override == "feralbear" and class == "DRUID" then
            return "feralbear", "Feral Bear", class
        end
        for _, spec in ipairs(SPECS[class] or {}) do
            if spec.key == override then
                if spec.key == "feral" and ns.db.bear then
                    return "feralbear", "Feral Bear", class
                end
                return spec.key, spec.label, class
            end
        end
    end
    if key == "feral" and ns.db and ns.db.bear then
        return "feralbear", "Feral Bear", class
    end
    return key, label, class, index
end

local function knows(spell)
    if C_SpellBook and C_SpellBook.IsSpellInSpellBook then
        local ok, known = pcall(C_SpellBook.IsSpellInSpellBook, spell)
        return ok and known and not secret(known)
    end
    return false
end

-- Forever stores some wear requirements on the profession tier line, not the parent skill.
local CHILD_SKILL = {
    [2937] = 171,
    [2938] = 164,
    [2939] = 185,
    [2940] = 333,
    [2941] = 202,
    [2942] = 129,
    [2943] = 356,
}

local function skillMeets(level, modifier, maxLevel, rank)
    if not level or not maxLevel or maxLevel <= 0 then
        return false
    end
    return level + (modifier or 0) >= (rank or 0)
end

local function professionByLine(skillLine)
    if not skillLine or not C_TradeSkillUI or not C_TradeSkillUI.GetProfessionInfoBySkillLineID then
        return nil
    end
    local ok, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, skillLine)
    if not ok or type(info) ~= "table" or secret(info) then
        return nil
    end
    return info
end

local function hasProfession(skillLine, rank)
    if not skillLine or skillLine == 0 then
        return true
    end
    rank = rank or 0
    local wanted = CHILD_SKILL[skillLine] or skillLine
    local info = professionByLine(skillLine) or (wanted ~= skillLine and professionByLine(wanted)) or nil
    if info and skillMeets(plainNumber(info.skillLevel), plainNumber(info.skillModifier), plainNumber(info.maxSkillLevel), rank) then
        return true
    end
    if not GetProfessions or not GetProfessionInfo then
        return false
    end
    local prof1, prof2, archaeology, fishing, cooking = GetProfessions()
    for _, index in ipairs({ prof1, prof2, archaeology, fishing, cooking }) do
        if index then
            local _, _, skill, maxSkill, _, _, line, modifier = GetProfessionInfo(index)
            line = plainNumber(line)
            if line and (line == skillLine or line == wanted or CHILD_SKILL[line] == wanted) then
                if skillMeets(plainNumber(skill), plainNumber(modifier), plainNumber(maxSkill), rank) then
                    return true
                end
            end
        end
    end
    return false
end

local function raceAllowed(item, raceId)
    local lo, hi = item.raceLo, item.raceHi
    if (lo == -1 or lo == 4294967295) and (hi == -1 or hi == 0 or hi == 4294967295) then
        return true
    end
    if raceId == 95 or raceId == 96 then
        return hi ~= 0 and hi ~= -1
    end
    local bit = RACE_BIT[raceId]
    if not bit then
        return true
    end
    if lo == -1 then
        return true
    end
    return math.floor(lo / bit) % 2 == 1
end

function Spec.Faction()
    if not UnitFactionGroup then
        return nil
    end
    local tag = UnitFactionGroup("player")
    if secret(tag) or (tag ~= "Alliance" and tag ~= "Horde") then
        return nil
    end
    return tag
end

local function standingOf(factionId)
    if not C_Reputation or not C_Reputation.GetFactionDataByID then
        return nil
    end
    local ok, data = pcall(C_Reputation.GetFactionDataByID, factionId)
    if not ok or type(data) ~= "table" then
        return nil
    end
    local reaction = data.reaction
    if secret(reaction) or type(reaction) ~= "number" then
        return nil
    end
    return reaction
end

local questie
local questieTried = false
local factionCache = {}
local nameCache
local repPending = false

local function questieDb()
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

local function factionIdByName(name)
    if not nameCache or not next(nameCache) then
        nameCache = {}
        if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
            local ok, count = pcall(C_Reputation.GetNumFactions)
            count = ok and plainNumber(count) or nil
            for i = 1, count or 0 do
                local got, data = pcall(C_Reputation.GetFactionDataByIndex, i)
                if got and type(data) == "table" then
                    local factionName = plainString(data.name)
                    local factionId = plainNumber(data.factionID)
                    if factionName and factionId and factionId > 0 then
                        nameCache[factionName] = factionId
                    end
                end
            end
        end
    end
    return nameCache[name]
end

local STANDING_KEY = {
    [4] = "STANDING_NEUTRAL",
    [5] = "STANDING_FRIENDLY",
    [6] = "STANDING_HONORED",
    [7] = "STANDING_REVERED",
    [8] = "STANDING_EXALTED",
}

local function mentionsStanding(text)
    for i = 4, 8 do
        local label = plainString(_G["FACTION_STANDING_LABEL" .. i])
        if label and text:find(label, 1, true) then
            return true
        end
        local fallback = STANDING_KEY[i] and ns.L and ns.L(STANDING_KEY[i])
        if type(fallback) == "string" and fallback ~= "" and text:find(fallback, 1, true) then
            return true
        end
    end
    return false
end

local function tooltipFaction(itemId)
    if not C_TooltipInfo or not C_TooltipInfo.GetItemByID then
        return nil, false
    end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, itemId)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" or #data.lines == 0 then
        return nil, false
    end
    for i = 1, #data.lines do
        local line = data.lines[i]
        local text = line and plainString(line.leftText)
        if text and mentionsStanding(text) then
            local factionName = text:match("%(([^)]+)%)")
            local factionId = factionName and factionIdByName(factionName)
            if factionId then
                return factionId, true
            end
        end
    end
    return nil, true
end

local function vendorIds(itemId)
    local ids = {}
    local src = ns.Sources and ns.Sources[itemId]
    if type(src) == "table" and type(src.v) == "table" then
        for i = 1, #src.v do
            local npc = src.v[i] and src.v[i][1]
            if type(npc) == "number" and npc > 0 then
                ids[#ids + 1] = npc
            end
        end
    end
    if #ids > 0 then
        return ids
    end
    local db = questieDb()
    local vendors = db and db.Item and db.Item.vendors and db.Item.vendors(itemId)
    if type(vendors) == "table" then
        for i = 1, #vendors do
            if type(vendors[i]) == "number" and vendors[i] > 0 then
                ids[#ids + 1] = vendors[i]
            end
        end
    end
    return ids
end

local function questieFaction(itemId)
    local db = questieDb()
    if not db or not db.NPC or not db.NPC.factionID then
        return nil
    end
    local ids = vendorIds(itemId)
    for i = 1, #ids do
        local ok, factionId = pcall(db.NPC.factionID, ids[i])
        factionId = ok and plainNumber(factionId) or nil
        if factionId and factionId > 0 then
            return factionId
        end
    end
    return nil
end

local function resolveFaction(itemId)
    if factionCache[itemId] then
        return factionCache[itemId]
    end
    local factionId, loaded = tooltipFaction(itemId)
    if factionId then
        factionCache[itemId] = factionId
        return factionId
    end
    local cached = true
    if C_Item and C_Item.IsItemDataCachedByID then
        local ok, ready = pcall(C_Item.IsItemDataCachedByID, itemId)
        if ok and ready == false then
            cached = false
        end
    end
    factionId = questieFaction(itemId)
    if not loaded or not cached then
        repPending = true
        if C_Item and C_Item.RequestLoadItemDataByID then
            pcall(C_Item.RequestLoadItemDataByID, itemId)
        end
    end
    return factionId
end

function Spec.ReputationPending()
    return repPending
end

function Spec.ClearReputationPending()
    repPending = false
end

local function factionProgress(factionId)
    if type(GetFactionInfoByID) == "function" then
        local ok, _, _, standing, _, _, barValue = pcall(GetFactionInfoByID, factionId)
        if ok then
            local value = plainNumber(barValue)
            local reaction = plainNumber(standing)
            if value or reaction then
                return value, reaction
            end
        end
    end
    if not C_Reputation or not C_Reputation.GetFactionDataByID then
        return nil, nil
    end
    local ok, data = pcall(C_Reputation.GetFactionDataByID, factionId)
    if not ok or type(data) ~= "table" then
        return nil, nil
    end
    return plainNumber(data.currentStanding), plainNumber(data.reaction)
end

local function meetsRepValue(factionId, need)
    if type(factionId) ~= "number" or type(need) ~= "number" then
        return false
    end
    local value, reaction = factionProgress(factionId)
    if need <= 8 then
        return reaction ~= nil and reaction >= need
    end
    return value ~= nil and value >= need
end

local function questDone(questId)
    if not C_QuestLog or not C_QuestLog.IsQuestFlaggedCompleted then
        return false
    end
    local ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, questId)
    return ok and done == true
end

local function questRepState(questId)
    if type(questId) ~= "number" then
        return nil
    end
    if questDone(questId) then
        return true
    end
    local db = questieDb()
    if not db or not db.Quest or not db.Quest.requiredMinRep then
        return nil
    end
    local okMin, minRep = pcall(db.Quest.requiredMinRep, questId)
    if not okMin then
        return nil
    end
    if type(minRep) == "table" and not meetsRepValue(minRep[1], minRep[2]) then
        return false
    end
    if db.Quest.requiredMaxRep then
        local okMax, maxRep = pcall(db.Quest.requiredMaxRep, questId)
        if okMax and type(maxRep) == "table" and type(maxRep[2]) == "number" then
            local value, reaction = factionProgress(maxRep[1])
            if maxRep[2] <= 8 then
                if reaction and reaction >= maxRep[2] then
                    return false
                end
            elseif value and value >= maxRep[2] then
                return false
            end
        end
    end
    return true
end

function Spec.HasReputation(itemId)
    local src = ns.Sources and ns.Sources[itemId]
    if type(src) == "table" and (src.d or src.c) then
        return true
    end
    local questsBlocked = false
    if type(src) == "table" and type(src.q) == "table" and #src.q > 0 then
        local open = false
        for i = 1, #src.q do
            local quest = src.q[i]
            local state = quest and questRepState(quest[1])
            if state ~= false then
                open = true
                break
            end
        end
        if open then
            return true
        end
        questsBlocked = true
    end
    local needs = {}
    if type(src) == "table" and type(src.r) == "table" then
        for i = 1, #src.r do
            local need = src.r[i]
            if type(need) == "table" and type(need[1]) == "number" and type(need[2]) == "number" then
                needs[#needs + 1] = need
            end
        end
    end
    local row = ns.ItemRep and ns.ItemRep[itemId]
    if type(row) == "table" and type(row[2]) == "number" then
        local faction = type(row[1]) == "number" and row[1] or 0
        local seen = false
        for i = 1, #needs do
            if needs[i][1] == faction and needs[i][2] == row[2] then
                seen = true
                break
            end
        end
        if not seen then
            needs[#needs + 1] = { faction, row[2] }
        end
    end
    if #needs == 0 then
        if questsBlocked and not (type(src) == "table" and src.v) then
            return false
        end
        return true
    end
    for i = 1, #needs do
        local faction = needs[i][1]
        local standing = needs[i][2]
        if faction == 0 then
            faction = resolveFaction(itemId)
        end
        local have = faction and standingOf(faction)
        if have and have >= standing then
            return true
        end
    end
    return false
end

function Spec.CanObtain(itemId, faction)
    if faction ~= "Alliance" and faction ~= "Horde" then
        return true
    end
    local src = ns.Sources and ns.Sources[itemId]
    if type(src) ~= "table" then
        return true
    end
    if src.d or src.v or src.c or src.r or src.p then
        return true
    end
    if type(src.q) ~= "table" or #src.q == 0 then
        return true
    end
    local want = faction == "Alliance" and "A" or "H"
    for i = 1, #src.q do
        local quest = src.q[i]
        local side = ns.Drops and ns.Drops.QuestSide and ns.Drops.QuestSide(quest[1], quest[3])
        if side ~= "A" and side ~= "H" then
            return true
        end
        if side == want then
            return true
        end
    end
    return false
end

function Spec.Context()
    local class = Spec.ClassToken()
    local key, label = Spec.Detect()
    local level = Spec.Level()
    local _, _, raceId = UnitRace("player")
    raceId = plainNumber(raceId)
    local prof = PROF[class] or PROF.WARRIOR
    local armor = prof.armor
    if prof.armorAt40 and level >= 40 then
        armor = prof.armorAt40
    end
    local dual = false
    if prof.dual and level >= prof.dual then
        dual = true
    end
    if CanDualWield and CanDualWield() then
        dual = true
    end
    if knows(674) then
        dual = true
    end
    return {
        class = class,
        classBit = CLASS_BIT[class] or 0,
        spec = key,
        specLabel = label,
        level = level,
        cap = Spec.MaxLevel(),
        raceId = raceId,
        faction = Spec.Faction(),
        armor = armor,
        shield = prof.shield and true or false,
        relic = prof.relic,
        weapons = prof.weapons,
        dual = dual,
        band = (ns.db and ns.db.band) or 3,
    }
end

function Spec.CanWear(item, ctx)
    if not item or not ctx then
        return false
    end
    if item.req > ctx.level then
        return false
    end
    if item.allowClass ~= -1 and ctx.classBit > 0 then
        if math.floor(item.allowClass / ctx.classBit) % 2 ~= 1 then
            return false
        end
    end
    if not raceAllowed(item, ctx.raceId) then
        return false
    end
    if item.skill > 0 and not hasProfession(item.skill, item.skillRank) then
        return false
    end
    if item.classID == 4 then
        local sub = item.subclass
        if sub >= 1 and sub <= 4 and sub > ctx.armor then
            return false
        end
        if sub == 6 and not ctx.shield then
            return false
        end
        if sub >= 7 and sub <= 9 and sub ~= ctx.relic then
            return false
        end
    elseif item.classID == 2 then
        if not ctx.weapons[item.subclass] then
            return false
        end
    end
    return true
end
