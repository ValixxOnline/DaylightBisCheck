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

local function hasProfession(skillLine, rank)
    if not skillLine or skillLine == 0 then
        return true
    end
    local prof1, prof2 = GetProfessions()
    for _, index in ipairs({ prof1, prof2 }) do
        if index then
            local _, _, skill, _, _, _, line = GetProfessionInfo(index)
            if plainNumber(line) == skillLine and (plainNumber(skill) or 0) >= (rank or 0) then
                return true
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
