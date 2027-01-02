local ADDON, ns = ...

local Generate = {}
ns.Generate = Generate

local SLOTS = {
    { slot = 1, inv = { [1] = true } },
    { slot = 2, inv = { [2] = true } },
    { slot = 3, inv = { [3] = true } },
    { slot = 15, inv = { [16] = true } },
    { slot = 5, inv = { [5] = true, [20] = true } },
    { slot = 9, inv = { [9] = true } },
    { slot = 10, inv = { [10] = true } },
    { slot = 6, inv = { [6] = true } },
    { slot = 7, inv = { [7] = true } },
    { slot = 8, inv = { [8] = true } },
    { slot = 11, inv = { [11] = true } },
    { slot = 12, inv = { [11] = true } },
    { slot = 13, inv = { [12] = true } },
    { slot = 14, inv = { [12] = true } },
    { slot = 16, inv = { [13] = true, [17] = true, [21] = true } },
    { slot = 17, inv = { [14] = true, [22] = true, [23] = true } },
    { slot = 18, inv = { [15] = true, [25] = true, [26] = true, [28] = true } },
}

Generate.SLOTS = SLOTS

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function wornId(slot)
    local id = GetInventoryItemID("player", slot)
    if secret(id) or type(id) ~= "number" then
        return nil
    end
    return id
end

local function relevant(item, ctx, band)
    if ctx.levelLimit == false then
        return true
    end
    local mark = item.req > 0 and item.req or item.ilvl
    if ctx.level >= ctx.cap then
        return mark >= ctx.cap - band or item.ilvl >= ctx.cap - band
    end
    if item.req > 0 then
        return item.req >= ctx.level - band and item.req <= ctx.level
    end
    return item.ilvl >= ctx.level - band and item.ilvl <= ctx.level + band + 6
end

local function better(a, b)
    if not a then
        return b
    end
    if not b then
        return a
    end
    if b.score ~= a.score then
        return b.score > a.score and b or a
    end
    return b.item.id < a.item.id and b or a
end

local function consider(best, item, score, taken)
    if taken[item.id] then
        return best
    end
    return better(best, { item = item, score = score })
end

local TANK = { protection = true, feralbear = true }

local function wantsDual(ctx)
    if not ctx.dual or TANK[ctx.spec] then
        return false
    end
    return ctx.class == "ROGUE" or ctx.class == "WARRIOR" or ctx.class == "HUNTER" or ctx.spec == "enhancement"
end

function Generate.Run()
    local ctx = ns.Spec.Context()
    ctx.levelLimit = not ns.db or ns.db.levelLimit ~= false
    local band = ctx.band
    local pool = {}
    local skipRep = not ns.db or ns.db.skipRep ~= false
    local boeOnly = ns.db and ns.db.boeOnly == true
    if ns.Spec.ClearReputationPending then
        ns.Spec.ClearReputationPending()
    end
    if ns.Score.ClearPending then
        ns.Score.ClearPending()
    end
    ns.Catalog.Each(function(item)
        if boeOnly and item.bind ~= 2 then
            return
        end
        if ns.Spec.CanWear(item, ctx) and ns.Spec.CanObtain(item.id, ctx.faction) and (not skipRep or ns.Spec.HasReputation(item.id)) then
            pool[#pool + 1] = item
        end
    end)

    local function pick(slotInv, taken, allowBand)
        local best
        for i = 1, #pool do
            local item = pool[i]
            if slotInv[item.inv] and relevant(item, ctx, allowBand) then
                best = consider(best, item, ns.Score.Of(item, ctx.spec), taken)
            end
        end
        return best
    end

    local function weaponSetScore(mainId, offId)
        local main = mainId and ns.Catalog.Get(mainId)
        local off = offId and ns.Catalog.Get(offId)
        local total = main and ns.Score.Hand(main, ctx.spec, false) or 0
        if off then
            total = total + ns.Score.Hand(off, ctx.spec, true)
        end
        return total
    end

    local function chooseDualWeapons()
        local useBand = band
        local twoBest, pair
        while useBand <= band + 12 do
            local two, mains, offs = {}, {}, {}
            for i = 1, #pool do
                local item = pool[i]
                if item.classID == 2 and relevant(item, ctx, useBand) then
                    if item.inv == 17 then
                        two[#two + 1] = item
                    end
                    if item.inv == 13 or item.inv == 21 then
                        mains[#mains + 1] = item
                    end
                    if item.inv == 13 or item.inv == 22 then
                        offs[#offs + 1] = item
                    end
                end
            end
            for i = 1, #two do
                twoBest = better(twoBest, { item = two[i], score = ns.Score.Of(two[i], ctx.spec) })
            end
            for i = 1, #mains do
                local main = mains[i]
                local off, offScore
                for j = 1, #offs do
                    local other = offs[j]
                    if other.id ~= main.id then
                        local score = ns.Score.Hand(other, ctx.spec, true)
                        if not off or score > offScore or (score == offScore and other.id < off.id) then
                            off = other
                            offScore = score
                        end
                    end
                end
                local score = ns.Score.Hand(main, ctx.spec, false) + (offScore or 0)
                if not pair or score > pair.score or (score == pair.score and main.id < pair.main.id) then
                    pair = { main = main, off = off, score = score }
                end
            end
            if twoBest or pair then
                break
            end
            useBand = useBand + 3
        end
        if pair and pair.off and pair.main.inv == 13 and pair.off.inv == 13 and (pair.off.dps or 0) > (pair.main.dps or 0) then
            pair.main, pair.off = pair.off, pair.main
            pair.score = weaponSetScore(pair.main.id, pair.off.id)
        end
        if pair and (not twoBest or pair.score > twoBest.score) then
            return pair.main.id, pair.off and pair.off.id or nil
        end
        if twoBest then
            return twoBest.item.id, nil
        end
        return nil, nil
    end

    local picks = {}
    local taken = {}
    local dualWeapons = wantsDual(ctx)
    for _, row in ipairs(SLOTS) do
        if row.slot == 16 and dualWeapons then
            picks[16], picks[17] = chooseDualWeapons()
        elseif row.slot == 17 and not dualWeapons then
            local main = picks[16]
            local mainItem = main and ns.Catalog.Get(main)
            if mainItem and mainItem.inv == 17 then
                picks[17] = nil
            else
                local best
                local useBand = band
                while not best and useBand <= band + 12 do
                    for i = 1, #pool do
                        local item = pool[i]
                        if row.inv[item.inv] and relevant(item, ctx, useBand) then
                            local weapon = item.classID == 2
                            local dual = wantsDual(ctx)
                            local ok = dual and weapon or (not dual and (not weapon or ctx.dual))
                            if ok and not taken[item.id] then
                                best = consider(best, item, ns.Score.Of(item, ctx.spec, item.classID == 2), taken)
                            end
                        end
                    end
                    useBand = useBand + 3
                end
                if best then
                    picks[17] = best.item.id
                    if best.item.unique then
                        taken[best.item.id] = true
                    end
                end
            end
        elseif row.slot == 18 and ctx.relic then
            local relicInv = { [28] = true }
            local best
            local useBand = band
            while not best and useBand <= band + 12 do
                best = pick(relicInv, taken, useBand)
                useBand = useBand + 3
            end
            if not best then
                useBand = band
                while not best and useBand <= band + 12 do
                    best = pick(row.inv, taken, useBand)
                    useBand = useBand + 3
                end
            end
            if best then
                picks[18] = best.item.id
            end
        elseif row.slot == 12 or row.slot == 14 then
            local best
            local useBand = band
            while not best and useBand <= band + 12 do
                best = pick(row.inv, taken, useBand)
                useBand = useBand + 3
            end
            if best then
                picks[row.slot] = best.item.id
                taken[best.item.id] = true
            end
        else
            local best
            local useBand = band
            while not best and useBand <= band + 12 do
                best = pick(row.inv, taken, useBand)
                useBand = useBand + 3
            end
            if best then
                picks[row.slot] = best.item.id
                if best.item.unique or row.slot == 11 or row.slot == 13 then
                    taken[best.item.id] = true
                end
            end
        end

        local worn = wornId(row.slot)
        local chosen = picks[row.slot]
        if (not dualWeapons or (row.slot ~= 16 and row.slot ~= 17)) and worn and worn ~= chosen then
            local wornItem = ns.Catalog.Get(worn)
            local chosenItem = chosen and ns.Catalog.Get(chosen)
            if wornItem and ns.Spec.CanWear(wornItem, ctx) and ns.Spec.CanObtain(worn, ctx.faction) then
                local off = row.slot == 17
                local wornScore = ns.Score.Of(wornItem, ctx.spec, off and wornItem.classID == 2)
                local chosenScore = chosenItem and ns.Score.Of(chosenItem, ctx.spec, off and chosenItem.classID == 2) or -1
                if wornScore >= chosenScore then
                    picks[row.slot] = worn
                end
            end
        end
    end

    if dualWeapons then
        local wornMain = wornId(16)
        local wornOff = wornId(17)
        local wornMainItem = wornMain and ns.Catalog.Get(wornMain)
        local wornOffItem = wornOff and ns.Catalog.Get(wornOff)
        if wornMainItem and wornMainItem.inv == 17 then
            wornOff = nil
            wornOffItem = nil
        end
        local wornOk = wornMainItem and ns.Spec.CanWear(wornMainItem, ctx) and ns.Spec.CanObtain(wornMain, ctx.faction)
        if wornOk and wornOff and (not wornOffItem or not ns.Spec.CanWear(wornOffItem, ctx) or not ns.Spec.CanObtain(wornOff, ctx.faction)) then
            wornOk = false
        end
        if wornOk and weaponSetScore(wornMain, wornOff) >= weaponSetScore(picks[16], picks[17]) then
            picks[16] = wornMain
            picks[17] = wornOff
        end
    end

    local main = picks[16] and ns.Catalog.Get(picks[16])
    if main and main.inv == 17 then
        picks[17] = nil
    end

    ns.result = {
        picks = picks,
        class = ctx.class,
        spec = ctx.spec,
        specLabel = ctx.specLabel,
        level = ctx.level,
        band = band,
        at = time and time() or 0,
    }
    if ns.db then
        ns.db.last = ns.result
    end
    return ns.result
end

function Generate.Worn(slot)
    return wornId(slot)
end

function Generate.Relevant(item, ctx, band)
    return relevant(item, ctx, band or (ctx and ctx.band) or 3)
end
