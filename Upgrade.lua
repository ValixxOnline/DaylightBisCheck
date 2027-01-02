local ADDON, ns = ...

local Upgrade = {}
ns.Upgrade = Upgrade

local SLOT_FOR_INV = {
    [1] = { 1 },
    [2] = { 2 },
    [3] = { 3 },
    [5] = { 5 },
    [6] = { 6 },
    [7] = { 7 },
    [8] = { 8 },
    [9] = { 9 },
    [10] = { 10 },
    [11] = { 11, 12 },
    [12] = { 13, 14 },
    [13] = { 16, 17 },
    [14] = { 17 },
    [15] = { 18 },
    [16] = { 15 },
    [17] = { 16 },
    [20] = { 5 },
    [21] = { 16 },
    [22] = { 17 },
    [23] = { 17 },
    [25] = { 18 },
    [26] = { 18 },
    [28] = { 18 },
}

local function suffixOf(value)
    if type(value) ~= "string" then
        return 0
    end
    return tonumber(value:match("item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([^:|]*)")) or 0
end

local function wornItem(slot)
    local link = GetInventoryItemLink("player", slot)
    if issecretvalue and issecretvalue(link) then
        link = nil
    end
    local id = ns.Generate.Worn(slot)
    if not id then
        return nil, nil, nil
    end
    if type(link) == "string" and link:find("item:%d+") then
        local item = ns.Catalog.Get(link)
        if item then
            return item, id, link
        end
    end
    return ns.Catalog.Get(id), id, nil
end

local function wornScore(slot, spec)
    local item, id = wornItem(slot)
    if id and not item then
        return nil
    end
    return item and ns.Score.Of(item, spec, slot == 17 and item.classID == 2) or 0
end

local function weaponSetScore(spec)
    local main = wornItem(16)
    local off = wornItem(17)
    if main and main.inv == 17 then
        return ns.Score.Of(main, spec)
    end
    local total = main and ns.Score.Hand(main, spec, false) or 0
    if off then
        total = total + ns.Score.Hand(off, spec, true)
    end
    return total
end

function Upgrade.Is(itemKey)
    if issecretvalue and issecretvalue(itemKey) then
        return false
    end
    if type(itemKey) == "number" then
        if itemKey <= 0 then
            return false
        end
    elseif type(itemKey) ~= "string" or not itemKey:find("item:%d+") then
        return false
    end
    if not ns.db or ns.db.enabled == false or ns.db.upgradeMarks == false then
        return false
    end
    local item = ns.Catalog.Get(itemKey)
    if not item then
        return false
    end
    local ctx = ns.Spec.Context()
    if not ns.Spec.CanWear(item, ctx) then
        return false
    end
    local spec = ctx.spec
    local score = ns.Score.Of(item, spec)
    if item.inv == 17 then
        local current = weaponSetScore(spec)
        return current ~= nil and score > current
    end
    local slots = SLOT_FOR_INV[item.inv]
    if not slots then
        return false
    end
    if (item.inv == 13 or item.inv == 17) and not ctx.dual then
        slots = { 16 }
    end
    for i = 1, #slots do
        local slot = slots[i]
        local current = wornScore(slot, spec)
        local slotScore = slot == 17 and item.classID == 2 and ns.Score.Of(item, spec, true) or score
        if current and slotScore > current then
            return true
        end
    end
    return false
end

local function sourceLabel()
    local source = ns.Score.Source()
    if source == "pawn" then
        return ns.L("SCORE_PAWN")
    end
    if source == "glowey" then
        return ns.L("SCORE_GLOWEY")
    end
    if source == "sharpie" then
        return ns.L("SCORE_SHARPIE")
    end
    return ns.L("SCORE_BUILTIN")
end

local function gainOf(score, worn)
    if type(score) ~= "number" or type(worn) ~= "number" or worn <= 0 then
        return nil
    end
    return ((score - worn) / worn) * 100
end

function Upgrade.Compare(itemKey)
    if issecretvalue and issecretvalue(itemKey) then
        return nil
    end
    if not itemKey or (type(itemKey) ~= "number" and type(itemKey) ~= "string") then
        return nil
    end
    if not ns.db or ns.db.enabled == false then
        return nil
    end
    local item = ns.Catalog.Get(itemKey)
    if not item then
        return nil
    end
    local rawId = item.id
    local ctx = ns.Spec.Context()
    local spec = ctx.spec
    local result = {
        spec = ctx.specLabel or spec,
        source = sourceLabel(),
        canWear = ns.Spec.CanWear(item, ctx),
    }
    if ns.Score.Pending and ns.Score.Pending() and ns.Score.Source() == "sharpie" then
        result.pending = true
        return result
    end
    local score = ns.Score.Of(item, spec)
    result.score = score

    local slots = SLOT_FOR_INV[item.inv]
    if item.inv == 17 then
        slots = { 16 }
    elseif (item.inv == 13 or item.inv == 17) and not ctx.dual then
        slots = { 16 }
    end
    if not slots then
        return nil
    end

    for i = 1, #slots do
        local _, wornId, wornLink = wornItem(slots[i])
        if wornId == rawId and suffixOf(itemKey) == suffixOf(wornLink) then
            result.verdict = "worn"
            result.slot = slots[i]
            result.wornId = wornId
            result.wornScore = score
            return result
        end
    end

    if item.inv == 17 then
        local mainId = ns.Generate.Worn(16)
        local offId = ns.Generate.Worn(17)
        if (mainId and not ns.Catalog.Get(mainId)) or (offId and not ns.Catalog.Get(offId)) then
            result.verdict = "missing"
            return result
        end
        local current = weaponSetScore(spec)
        result.slot = 16
        result.wornScore = current
        result.wornSet = true
        result.wornId = mainId
        result.gain = gainOf(score, current)
        if current <= 0 then
            result.verdict = "empty"
        elseif score > current then
            result.verdict = "upgrade"
        elseif score < current then
            result.verdict = "downgrade"
        else
            result.verdict = "same"
        end
        return result
    end

    local bestSlot, bestWorn, bestId, bestScore
    for i = 1, #slots do
        local slot = slots[i]
        local worn, wornId = wornItem(slot)
        if wornId and not worn then
            result.verdict = "missing"
            return result
        end
        local current = worn and ns.Score.Of(worn, spec, slot == 17 and worn.classID == 2) or 0
        local slotScore = slot == 17 and item.classID == 2 and ns.Score.Of(item, spec, true) or score
        if not bestSlot or current < bestWorn then
            bestSlot = slot
            bestWorn = current
            bestId = wornId
            bestScore = slotScore
        end
    end
    result.slot = bestSlot
    result.wornId = bestId
    result.wornScore = bestWorn
    result.score = bestScore
    result.gain = gainOf(bestScore, bestWorn)
    if not bestId or bestWorn <= 0 then
        result.verdict = "empty"
    elseif bestScore > bestWorn then
        result.verdict = "upgrade"
    elseif bestScore < bestWorn then
        result.verdict = "downgrade"
    else
        result.verdict = "same"
    end
    return result
end
