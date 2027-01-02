local ADDON, ns = ...

local Score = {}
ns.Score = Score

-- Hit, crit, haste, expertise, dodge, parry, and block are stored as rating.
-- The weights below are per 1%, so rating is converted before scoring.
local RATE = { [13] = 12, [14] = 15, [15] = 5, [31] = 10, [32] = 14, [36] = 10, [37] = 10 }
local CR = { [13] = 3, [14] = 4, [15] = 5, [31] = 6, [32] = 9, [36] = 18, [37] = 24 }
local CASTER = {
    holy = true, discipline = true, shadow = true, elemental = true, restoration = true,
    arcane = true, fire = true, frost = true, affliction = true, demonology = true,
    destruction = true, balance = true,
}
local SCHOOL = { [84] = true, [85] = true, [86] = true, [87] = true, [88] = true, [89] = true }
local RANGED_SUB = { [2] = true, [3] = true, [18] = true, [19] = true }

local function itemLink(item)
    if type(item) == "table" and type(item.link) == "string" and item.link ~= "" then
        return item.link
    end
    local id = type(item) == "table" and item.id or item
    if not id or not C_Item or not C_Item.GetItemInfo then
        return id and ("item:" .. id) or nil
    end
    local _, link = C_Item.GetItemInfo(id)
    if issecretvalue and issecretvalue(link) then
        link = nil
    end
    if type(link) == "string" and link ~= "" then
        return link
    end
    if C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(id)
    end
    return "item:" .. id
end

local function number(v)
    if issecretvalue and issecretvalue(v) then
        return nil
    end
    if type(v) == "number" then
        return v
    end
    return tonumber(v)
end

local function pawnReady()
    return type(rawget(_G, "PawnGetItemData")) == "function"
        and type(rawget(_G, "PawnGetSingleValueFromItem")) == "function"
end

local function gloweyReady()
    local api = rawget(_G, "GloweyGearAPI")
    return type(api) == "table" and type(api.Upgrade) == "function"
end

local function sharpieApi()
    local api = rawget(_G, "SharpiesGearJudgeAPI")
    if type(api) == "table" and type(api.ScoreItem) == "function" then
        return api
    end
    return nil
end

local function sharpieReady()
    return sharpieApi() ~= nil
end

local scorePending = false
local sharpieHooked = false
local sharpieRetry = false

function Score.Pending()
    return scorePending
end

function Score.ClearPending()
    scorePending = false
end

local function refreshSharpie()
    if Score.Source() ~= "sharpie" then
        return
    end
    if ns.Window and ns.Window.Shown and ns.Window.Shown() and ns.result and ns.Generate and ns.Generate.Run then
        ns.Generate.Run()
        if ns.Window.Refresh then
            ns.Window.Refresh()
        end
    end
    if ns.Auction and ns.Auction.Rebuild then
        ns.Auction.Rebuild()
    end
end

local function armSharpieRetry()
    if sharpieRetry or not C_Timer or not C_Timer.After then
        return
    end
    sharpieRetry = true
    C_Timer.After(1, function()
        sharpieRetry = false
        local api = sharpieApi()
        if not api then
            return
        end
        if type(api.IsReady) == "function" then
            local ok, ready = pcall(api.IsReady)
            if not ok or ready ~= true then
                scorePending = true
                armSharpieRetry()
                return
            end
        end
        refreshSharpie()
    end)
end

local function hookSharpie()
    if sharpieHooked then
        return
    end
    local api = sharpieApi()
    if not api or type(api.RegisterCallback) ~= "function" then
        return
    end
    sharpieHooked = true
    pcall(api.RegisterCallback, "SCORES_CHANGED", refreshSharpie)
end

local function pawnScore(item)
    if not pawnReady() then
        return nil
    end
    local link = itemLink(item)
    if not link then
        return nil
    end
    local getData = rawget(_G, "PawnGetItemData")
    local getSingle = rawget(_G, "PawnGetSingleValueFromItem")
    local common = rawget(_G, "PawnCommon")
    local visible = rawget(_G, "PawnIsScaleVisible")
    if type(common) ~= "table" or type(common.Scales) ~= "table" then
        return nil
    end
    local okData, data = pcall(getData, link)
    if not okData or type(data) ~= "table" then
        return nil
    end
    local best
    for scaleName in pairs(common.Scales) do
        local shown = true
        if type(visible) == "function" then
            local okVisible, isVisible = pcall(visible, scaleName)
            shown = okVisible and isVisible == true
        end
        if shown then
            local ok, total, base = pcall(getSingle, data, scaleName)
            local value = ok and (number(base) or number(total)) or nil
            if value and (not best or value > best) then
                best = value
            end
        end
    end
    return best
end

local function gloweyScore(item)
    if not gloweyReady() then
        return nil
    end
    if InCombatLockdown and InCombatLockdown() then
        return nil
    end
    local api = rawget(_G, "GloweyGearAPI")
    local link = itemLink(item)
    local ok, up, text = pcall(api.Upgrade, link)
    if not ok or up == nil then
        return nil
    end
    if up ~= true then
        return 0
    end
    if type(text) == "string" then
        local pct = tonumber(text:match("(%d+%.?%d*)%%"))
        if pct then
            return pct
        end
    end
    return 1
end

local function sharpieScore(item)
    local api = sharpieApi()
    if not api then
        return nil
    end
    hookSharpie()
    if type(api.IsReady) == "function" then
        local okReady, ready = pcall(api.IsReady)
        if not okReady or ready ~= true then
            scorePending = true
            armSharpieRetry()
            return nil
        end
    end
    local link = itemLink(item)
    if not link then
        scorePending = true
        return nil
    end
    local ok, result, reason = pcall(api.ScoreItem, link)
    if not ok then
        return nil
    end
    if type(result) ~= "table" then
        if reason == "NOT_CACHED" or reason == "NOT_READY" then
            scorePending = true
            if reason == "NOT_READY" then
                armSharpieRetry()
            end
        end
        return nil
    end
    return number(result.itemScore)
end

function Score.Sources()
    local keys = { "builtin" }
    local values = { builtin = ns.L("SCORE_BUILTIN") }
    if pawnReady() then
        keys[#keys + 1] = "pawn"
        values.pawn = ns.L("SCORE_PAWN")
    end
    if gloweyReady() then
        keys[#keys + 1] = "glowey"
        values.glowey = ns.L("SCORE_GLOWEY")
    end
    if sharpieReady() then
        keys[#keys + 1] = "sharpie"
        values.sharpie = ns.L("SCORE_SHARPIE")
        hookSharpie()
    end
    return keys, values
end

function Score.HasChoice()
    local keys = Score.Sources()
    return #keys > 1
end

function Score.Source()
    local source = ns.db and ns.db.scoreSource or "builtin"
    local _, values = Score.Sources()
    if values[source] then
        return source
    end
    return "builtin"
end

local function weightKey(spec)
    local class = ns.Spec and ns.Spec.ClassToken and ns.Spec.ClassToken()
    if type(class) == "string" and class ~= "" then
        local packed = spec .. "_" .. class:lower()
        local curves = ns.Weights and ns.Weights.curves
        if curves and curves[packed] then
            return packed
        end
    end
    return spec
end

local function blend(curve, level)
    local first, last = curve[1], curve[#curve]
    if level <= first[1] then
        return first[2]
    end
    if level >= last[1] then
        return last[2]
    end
    for i = 1, #curve - 1 do
        local a, b = curve[i], curve[i + 1]
        if level >= a[1] and level <= b[1] then
            local span = b[1] - a[1]
            local t = span > 0 and (level - a[1]) / span or 0
            local out = {}
            local function put(key)
                if out[key] ~= nil then
                    return
                end
                local va, vb = a[2][key] or 0, b[2][key] or 0
                local value = va + (vb - va) * t
                if value > 0 and value < 0.02 then
                    value = 0
                end
                out[key] = value
            end
            for key in pairs(a[2]) do
                put(key)
            end
            for key in pairs(b[2]) do
                put(key)
            end
            return out
        end
    end
    return last[2]
end

local function weightsFor(spec)
    local data = ns.Weights
    if type(data) ~= "table" then
        return nil
    end
    local key = weightKey(spec)
    local level = ns.Spec and ns.Spec.Level and ns.Spec.Level() or 1
    if level >= 60 then
        return data.raid and data.raid[key]
    end
    local curve = data.curves and data.curves[key]
    if type(curve) ~= "table" then
        return nil
    end
    return blend(curve, level)
end

local function amount(stat, value)
    local rate = RATE[stat]
    if not rate or not value then
        return value or 0
    end
    local cr = CR[stat]
    if cr and GetCombatRatingBonusForCombatRatingValue then
        local ok, pct = pcall(GetCombatRatingBonusForCombatRatingValue, cr, value)
        if ok and not (issecretvalue and issecretvalue(pct)) and type(pct) == "number" and pct > 0 then
            return pct
        end
    end
    return value / rate
end

local function dpsWeight(item, weights, offhand)
    if item.classID ~= 2 then
        return 0
    end
    if offhand then
        if weights.oh ~= nil then
            return weights.oh
        end
        return (weights.melee or weights.dps or 0) * 0.5
    end
    local sub = item.subclass
    local class = ns.Spec and ns.Spec.ClassToken and ns.Spec.ClassToken()
    if sub == 16 and class == "HUNTER" then
        return 0
    end
    if RANGED_SUB[sub] or item.inv == 15 or item.inv == 25 or item.inv == 26 then
        return weights.dps or 0
    end
    if weights.melee ~= nil then
        return weights.melee
    end
    return weights.dps or 0
end

local function builtIn(item, spec, offhand)
    if not item then
        return 0
    end
    local weights = weightsFor(spec)
    if not weights then
        return 0
    end
    local caster = CASTER[spec] == true
    local total = (item.armor or 0) * (weights.armor or 0)
    total = total + (item.dps or 0) * dpsWeight(item, weights, offhand)
    for stat, value in pairs(item.stats or {}) do
        local weight
        if stat == 31 then
            weight = caster and (weights.spellHit or weights.hit) or (weights.hit or weights.spellHit)
        elseif stat == 32 then
            weight = caster and (weights.spellCrit or weights.crit) or (weights.crit or weights.spellCrit)
        elseif stat == 50 then
            weight = weights.armor
        elseif stat == 42 then
            weight = weights[42] or weights[45]
        elseif SCHOOL[stat] then
            weight = weights[stat]
            if weight == nil then
                weight = weights[45]
            end
        else
            weight = weights[stat]
        end
        if weight and weight ~= 0 then
            total = total + amount(stat, value) * weight
        end
    end
    return total
end

function Score.Of(item, spec, offhand)
    if not item then
        return 0
    end
    local source = Score.Source()
    if source == "pawn" then
        local value = pawnScore(item)
        if value then
            return value
        end
    elseif source == "glowey" then
        local value = gloweyScore(item)
        if value then
            return value
        end
    elseif source == "sharpie" then
        local value = sharpieScore(item)
        if value then
            return value
        end
        if scorePending then
            return 0
        end
    end
    return builtIn(item, spec, offhand)
end

function Score.Hand(item, spec, offhand)
    if Score.Source() ~= "builtin" then
        return Score.Of(item, spec)
    end
    return builtIn(item, spec, offhand)
end
