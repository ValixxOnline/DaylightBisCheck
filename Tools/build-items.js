// Builds Data/Items.lua from the Forever client tables on wago.tools.
// Game data (c) Blizzard Entertainment, stored as facts: slot, level, class, stats, armor, weapon DPS.

const fs = require("fs");
const path = require("path");

const BUILD = "1.60.1.71542";
const CACHE = path.join(process.env.TEMP || "/tmp", "bischeck-cache", BUILD);
const OUT = path.join(__dirname, "..", "Data", "Items.lua");

const GEAR = new Set([1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 20, 21, 22, 23, 25, 26, 28]);
const SLOT_INDEX = { 1: 0, 4: 0, 5: 0, 7: 0, 17: 0, 20: 0, 3: 1, 6: 1, 8: 1, 10: 1, 12: 1, 2: 2, 9: 2, 11: 2, 14: 2, 16: 2, 23: 2, 13: 3, 21: 3, 22: 3, 15: 4, 25: 4, 26: 4 };
const TWO_HAND = new Set([1, 5, 6, 8, 10, 20]);
const RANGED = new Set([2, 3, 18]);
const SKIP_NAME = /^(deprecated|test |qa |monster |npc |unused|old |\[ph\]|ph )/i;

function parseCsv(text) {
    const rows = [];
    let row = [];
    let field = "";
    let quoted = false;
    for (let i = 0; i < text.length; i++) {
        const c = text[i];
        if (quoted) {
            if (c === '"') {
                if (text[i + 1] === '"') {
                    field += '"';
                    i++;
                } else {
                    quoted = false;
                }
            } else {
                field += c;
            }
            continue;
        }
        if (c === '"') {
            quoted = true;
        } else if (c === ",") {
            row.push(field);
            field = "";
        } else if (c === "\n") {
            row.push(field);
            rows.push(row);
            row = [];
            field = "";
        } else if (c !== "\r") {
            field += c;
        }
    }
    if (field.length || row.length) {
        row.push(field);
        rows.push(row);
    }
    const header = rows.shift();
    return rows.filter((r) => r.length > 1).map((r) => {
        const obj = {};
        for (let i = 0; i < header.length; i++) obj[header[i]] = r[i] ?? "";
        return obj;
    });
}

async function table(name) {
    fs.mkdirSync(CACHE, { recursive: true });
    const file = path.join(CACHE, name + ".csv");
    if (!fs.existsSync(file) || fs.statSync(file).size === 0) {
        const res = await fetch("https://wago.tools/db2/" + name + "/csv?build=" + BUILD, {
            headers: { "User-Agent": "Mozilla/5.0" },
        });
        if (!res.ok) throw new Error(name + " " + res.status);
        fs.writeFileSync(file, Buffer.from(await res.arrayBuffer()));
    }
    return parseCsv(fs.readFileSync(file, "utf8"));
}

function num(v) {
    const n = Number(v);
    return Number.isFinite(n) ? n : 0;
}

function byId(rows) {
    const map = new Map();
    for (const row of rows) map.set(num(row.ID), row);
    return map;
}

function byLevel(rows) {
    const map = new Map();
    for (const row of rows) map.set(num(row.ItemLevel || row.ID), row);
    return map;
}

function randPoints(rpp, ilvl, quality, inv) {
    const slot = SLOT_INDEX[inv];
    const row = rpp.get(ilvl);
    if (slot == null || !row) return 0;
    const col = quality >= 4 ? "EpicF" : quality === 3 ? "SuperiorF" : "GoodF";
    return num(row[col + "_" + slot]);
}

function statsOf(sp, quality, inv, rpp) {
    const pts = randPoints(rpp, num(sp.ItemLevel), quality, inv);
    const out = [];
    for (let i = 0; i < 10; i++) {
        const st = num(sp["StatModifier_bonusStat_" + i]);
        if (st < 0) continue;
        const pct = num(sp["StatPercentEditor_" + i]);
        const val = Math.floor(pts * pct / 10000 + 0.5);
        if (val) out.push(st + ":" + val);
    }
    return out.join(",");
}

function armorOf(cls, sub, inv, ilvl, quality, total, qual, loc, shield) {
    if (cls !== 4 || quality > 6) return 0;
    const q = Math.min(quality, 6);
    if (sub === 6) {
        const row = shield.get(ilvl);
        return row ? Math.floor(num(row["Quality_" + q]) + 0.5) : 0;
    }
    if (sub < 1 || sub > 4) return 0;
    if (inv === 20) inv = 5;
    const t = total.get(ilvl);
    const aq = qual.get(ilvl);
    const place = loc.get(inv);
    if (!t || !aq || !place) return 0;
    const cols = { 1: ["Cloth", "Clothmodifier"], 2: ["Leather", "Leathermodifier"], 3: ["Mail", "Chainmodifier"], 4: ["Plate", "Platemodifier"] };
    const pair = cols[sub];
    return Math.floor(num(aq["Qualitymod_" + q]) * num(t[pair[0]]) * num(place[pair[1]]) + 0.5);
}

function dpsOf(cls, sub, sp, quality, dmg) {
    if (cls !== 2) return 0;
    const ilvl = num(sp.ItemLevel);
    const q = quality === 7 ? 3 : Math.min(quality, 6);
    const caster = (num(sp.Flags_1) & 0x200) !== 0;
    let key;
    if (TWO_HAND.has(sub) || RANGED.has(sub)) key = caster ? "twoCaster" : "two";
    else if (sub === 16) key = "thrown";
    else if (sub === 19) key = "wand";
    else key = caster ? "oneCaster" : "one";
    const row = dmg[key].get(ilvl);
    const delay = num(sp.ItemDelay);
    if (!row || delay <= 0) return 0;
    const base = num(row["Quality_" + q]);
    const variance = num(sp.DmgVariance);
    const avg = base * delay / 1000;
    const lo = Math.floor((1 - variance / 2) * avg);
    const hi = Math.floor((1 + variance / 2) * avg + 0.5);
    const speed = delay / 1000;
    return Math.round(((lo + hi) / 2 / speed) * 100) / 100;
}

function luaString(s) {
    return '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
}

(async () => {
    const [sparse, items, rppRows, one, two, oneC, twoC, thrown, wand, armorTotal, armorQual, armorLoc, armorShield] = await Promise.all([
        table("ItemSparse"),
        table("Item"),
        table("RandPropPoints"),
        table("ItemDamageOneHand"),
        table("ItemDamageTwoHand"),
        table("ItemDamageOneHandCaster"),
        table("ItemDamageTwoHandCaster"),
        table("ItemDamageThrown"),
        table("ItemDamageWand"),
        table("ItemArmorTotal"),
        table("ItemArmorQuality"),
        table("ArmorLocation"),
        table("ItemArmorShield"),
    ]);

    const itemById = byId(items);
    const rpp = byId(rppRows);
    const dmg = {
        one: byLevel(one),
        two: byLevel(two),
        oneCaster: byLevel(oneC),
        twoCaster: byLevel(twoC),
        thrown: byLevel(thrown),
        wand: byLevel(wand),
    };
    const total = byLevel(armorTotal);
    const qual = byLevel(armorQual);
    const loc = byId(armorLoc);
    const shield = byLevel(armorShield);

    const lines = [];
    for (const sp of sparse) {
        const id = num(sp.ID);
        const it = itemById.get(id);
        if (!it) continue;
        const cls = num(it.ClassID);
        const sub = num(it.SubclassID);
        const inv = num(sp.InventoryType) || num(it.InventoryType);
        if (cls !== 2 && cls !== 4) continue;
        if (!GEAR.has(inv)) continue;
        const quality = num(sp.OverallQualityID);
        if (quality < 2 || quality > 5) continue;
        const req = num(sp.RequiredLevel);
        const ilvl = num(sp.ItemLevel);
        if (req > 63 || ilvl <= 1 || ilvl > 92) continue;
        const name = sp.Display_lang || "";
        if (!name || SKIP_NAME.test(name)) continue;
        const allow = num(sp.AllowableClass);
        if (allow === 0) continue;
        const raceLo = num(sp.AllowableRace_0);
        const raceHi = num(sp.AllowableRace_1);
        const stats = statsOf(sp, quality, inv, rpp);
        const armor = armorOf(cls, sub, inv, ilvl, quality, total, qual, loc, shield);
        const dps = dpsOf(cls, sub, sp, quality, dmg);
        const skill = num(sp.RequiredSkill);
        const skillRank = num(sp.RequiredSkillRank);
        const unique = num(sp.MaxCount) === 1 ? 1 : 0;
        lines.push(
            "    [" + id + "] = { " +
            [inv, ilvl, req, quality, cls, sub, allow, raceLo, raceHi, unique, armor, dps, skill, skillRank].join(", ") +
            (stats ? ", " + luaString(stats) : "") +
            " },"
        );
    }
    lines.sort((a, b) => {
        const ida = Number(a.match(/\[(\d+)\]/)[1]);
        const idb = Number(b.match(/\[(\d+)\]/)[1]);
        return ida - idb;
    });

    const body = [
        "-- Generated by Tools/build-items.js from Forever client tables, build " + BUILD + ".",
        "-- Game data (c) Blizzard Entertainment, used as facts.",
        "-- [id] = { inv, ilvl, req, quality, class, subclass, allowClass, raceLo, raceHi, unique, armor, dps, skill, skillRank, stats }",
        "-- stats is \"stat:value,...\" with the client's item-mod ids.",
        "",
        "local _, ns = ...",
        "",
        "ns.ItemFacts = {",
        "    build = " + luaString(BUILD) + ",",
        "    count = " + lines.length + ",",
        "}",
        "",
        "ns.Items = {",
        lines.join("\n"),
        "}",
        "",
    ].join("\n");

    fs.writeFileSync(OUT, body);
    console.log("wrote", lines.length, "items to", OUT);
})().catch((err) => {
    console.error(err);
    process.exit(1);
});
