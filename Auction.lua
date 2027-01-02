local ADDON, ns = ...

local Auction = {}
ns.Auction = Auction

local listings = {}
local upgrades = {}
local scanning = false
local fromCache = false
local scanToken = 0
local progress = 0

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

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function money(v)
    if secret(v) or type(v) ~= "number" or v <= 0 then
        return nil
    end
    return v
end

local function wornItem(slot)
    local id = ns.Generate.Worn(slot)
    return id and ns.Catalog.Get(id) or nil, id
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

local function betterThan(item, ctx)
    local spec = ctx.spec
    local score = ns.Score.Of(item, spec)
    if item.inv == 17 then
        local current = weaponSetScore(spec)
        if score > current then
            return 16, score, current
        end
        return nil
    end
    local slots = SLOT_FOR_INV[item.inv]
    if not slots then
        return nil
    end
    if (item.inv == 13 or item.inv == 17) and not ctx.dual then
        slots = { 16 }
    end
    local bestSlot, bestGain, bestWorn, bestScore
    for i = 1, #slots do
        local slot = slots[i]
        local current = wornScore(slot, spec)
        local slotScore = slot == 17 and item.classID == 2 and ns.Score.Of(item, spec, true) or score
        if current and slotScore > current then
            local gain = slotScore - current
            if not bestGain or gain > bestGain then
                bestSlot = slot
                bestGain = gain
                bestWorn = current
                bestScore = slotScore
            end
        end
    end
    if not bestSlot then
        return nil
    end
    return bestSlot, bestScore, bestWorn
end

local function allowed(item, ctx)
    if item.bind ~= 2 then
        return false
    end
    if not ns.Spec.CanWear(item, ctx) or not ns.Spec.CanObtain(item.id, ctx.faction) then
        return false
    end
    if (not ns.db or ns.db.skipRep ~= false) and not ns.Spec.HasReputation(item.id) then
        return false
    end
    return ns.Generate.Relevant(item, ctx, ctx.band)
end

function Auction.Upgrades()
    return upgrades
end

function Auction.Scanning()
    return scanning
end

function Auction.Cached()
    return fromCache
end

function Auction.Progress()
    return progress
end

local function refresh()
    if ns.AuctionUI and ns.AuctionUI.Refresh then
        ns.AuctionUI.Refresh()
    end
end

local function number(v)
    if secret(v) then
        local ok, n = pcall(tonumber, v)
        return ok and n or nil
    end
    if type(v) == "number" then
        return v
    end
    return tonumber(v)
end

local function mogulPrice(itemId)
    local root = DaylightMogulPricesDB
    if type(root) ~= "table" or type(root.rulesets) ~= "table" then
        return nil
    end
    local key = tostring(itemId)
    local bestPrice, bestQty, bestAt
    for _, data in pairs(root.rulesets) do
        local items = type(data) == "table" and data.items
        local row = type(items) == "table" and (items[key] or items[itemId])
        if type(row) == "table" then
            local price = money(row.m)
            local at = number(row.t) or 0
            if price and (not bestAt or at >= bestAt) then
                bestPrice = price
                bestQty = number(row.q)
                bestAt = at
            end
        end
    end
    if not bestPrice then
        return nil
    end
    if not bestQty or bestQty < 1 then
        bestQty = 1
    end
    return bestPrice, bestQty
end

local function cachedPrice(itemId)
    local price, stack = mogulPrice(itemId)
    if price then
        return price, stack
    end
    local prices = DaylightUI and DaylightUI.AuctionPrices
    if prices and prices.Offer then
        price, _, stack = prices.Offer(itemId)
        price = money(price)
        if price then
            stack = number(stack)
            if not stack or stack < 1 then
                stack = 1
            end
            return price, stack
        end
    end
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetAuctionPriceByItemID then
        local ok, listed = pcall(api.GetAuctionPriceByItemID, "DaylightBisCheck", itemId)
        listed = ok and money(listed) or nil
        if listed then
            return listed, 1
        end
    end
    return nil
end

function Auction.Price(itemId)
    if type(itemId) ~= "number" then
        return nil
    end
    local listing = listings[itemId]
    if listing and listing.buyout then
        return listing.buyout
    end
    local item = ns.Catalog and ns.Catalog.Get and ns.Catalog.Get(itemId)
    if item and item.bind ~= 2 then
        return nil
    end
    local price = cachedPrice(itemId)
    return price
end

local function readCache()
    local found = {}
    if ns.Catalog and ns.Catalog.Each then
        ns.Catalog.Each(function(item)
            if item.bind == 2 then
                local price, stack = cachedPrice(item.id)
                if price then
                    found[item.id] = { buyout = price, count = stack }
                end
            end
        end)
    end
    if not next(found) then
        return false
    end
    listings = found
    fromCache = true
    return true
end

function Auction.Rebuild()
    if ns.Spec.ClearReputationPending then
        ns.Spec.ClearReputationPending()
    end
    if ns.Score and ns.Score.ClearPending then
        ns.Score.ClearPending()
    end
    local ctx = ns.Spec.Context()
    ctx.levelLimit = not ns.db or ns.db.levelLimit ~= false
    local found = {}
    for itemId, listing in pairs(listings) do
        local item = ns.Catalog.Get(itemId)
        if item and allowed(item, ctx) then
            local slot, score, worn = betterThan(item, ctx)
            if slot then
                local gain = worn and worn > 0 and ((score - worn) / worn) * 100 or 100
                found[#found + 1] = {
                    id = itemId,
                    slot = slot,
                    score = score,
                    gain = gain,
                    buyout = listing.buyout,
                    count = listing.count,
                }
            end
        end
    end
    table.sort(found, function(a, b)
        if a.gain ~= b.gain then
            return a.gain > b.gain
        end
        return (a.buyout or 0) < (b.buyout or 0)
    end)
    upgrades = found
    if ns.AuctionUI and ns.AuctionUI.Refresh then
        ns.AuctionUI.Refresh()
    end
end

function Auction.Scan()
    scanToken = scanToken + 1
    scanning = true
    fromCache = false
    progress = 0
    listings = {}
    refresh()
    readCache()
    progress = 1
    scanning = false
    Auction.Rebuild()
end

function Auction.OnClosed()
    scanToken = scanToken + 1
    scanning = false
    progress = 0
end
