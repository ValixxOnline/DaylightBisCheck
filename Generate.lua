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
    local band = ctx.band
    local pool = {}
    ns.Catalog.Each(function(item)
        if ns.Spec.CanWear(item, ctx) then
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

    local picks = {}
    local taken = {}
    local widen = band
    for _, row in ipairs(SLOTS) do
        if row.slot == 17 then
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
                                best = consider(best, item, ns.Score.Of(item, ctx.spec), taken)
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
        if worn and worn ~= chosen then
            local wornItem = ns.Catalog.Get(worn)
            local chosenItem = chosen and ns.Catalog.Get(chosen)
            if wornItem and ns.Spec.CanWear(wornItem, ctx) then
                local wornScore = ns.Score.Of(wornItem, ctx.spec)
                local chosenScore = chosenItem and ns.Score.Of(chosenItem, ctx.spec) or -1
                if wornScore >= chosenScore then
                    picks[row.slot] = worn
                end
            end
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
