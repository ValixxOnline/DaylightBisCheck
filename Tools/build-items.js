// Builds Data/Items.lua from the Forever client tables on wago.tools.
// Game data (c) Blizzard Entertainment, stored as facts: slot, level, class, stats, armor, weapon DPS.

const fs = require("fs");
const path = require("path");

const BUILD = "1.60.1.71619";
const CACHE = path.join(process.env.TEMP || "/tmp", "bischeck-cache", BUILD);
const DB = path.join(process.env.TEMP || "/tmp", "bischeck-cache", "wowsims-db.json");
const DB_URL = "https://raw.githubusercontent.com/wowsims/forever/master/assets/database/db.json";
const OUT = path.join(__dirname, "..", "Data", "Items.lua");

const GEAR = new Set([1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 20, 21, 22, 23, 25, 26, 28]);
const SLOT_INDEX = { 1: 0, 4: 0, 5: 0, 7: 0, 17: 0, 20: 0, 3: 1, 6: 1, 8: 1, 10: 1, 12: 1, 2: 2, 9: 2, 11: 2, 14: 2, 16: 2, 23: 2, 13: 3, 21: 3, 22: 3, 15: 4, 25: 4, 26: 4 };
const TWO_HAND = new Set([1, 5, 6, 8, 10, 20]);
const RANGED = new Set([2, 3, 18]);
const SKIP_NAME = /^(deprecated|test |qa |monster |npc |unused|old |\[ph\]|ph )/i;
// wowsims Stat enum -> client item-mod ids used by Score.lua. Armor stays on the armor field.
const SIM_STAT = {
    0: 4, 1: 3, 2: 7, 3: 5, 4: 41, 5: 42, 6: 89, 7: 85, 8: 87, 9: 84, 10: 86, 11: 88,
    12: 47, 13: 6, 14: 38, 15: 39, 16: 40, 17: 31, 18: 32, 19: 36, 20: 44, 21: 37,
    22: 12, 23: 15, 24: 48, 25: 13, 26: 14, 28: 50, 29: 1, 30: 0, 31: 43, 39: 46,
};
const ARMOR_INV = { 1: 1, 2: 2, 3: 3, 4: 16, 5: 5, 6: 9, 7: 10, 8: 6, 9: 7, 10: 8, 11: 11, 12: 12 };
const HAND_INV = { 1: 21, 2: 13, 3: 22, 4: 17 };
const WEAPON_SUB = { 1: [0, 1], 2: [15, 15], 3: [13, 13], 4: [4, 5], 6: [6, 6], 8: [10, 10], 9: [7, 8] };
const RANGED_SUB = { 1: 2, 2: 18, 3: 3, 4: 16, 5: 19 };
const RANGED_INV = { 1: 15, 2: 26, 3: 26, 4: 25, 5: 26, 6: 28, 7: 28, 8: 28, 9: 28 };
const RELIC_SUB = { 6: 8, 7: 7, 8: 9 };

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

async function loadDb() {
    fs.mkdirSync(path.dirname(DB), { recursive: true });
    if (!fs.existsSync(DB) || fs.statSync(DB).size === 0) {
        const res = await fetch(DB_URL);
        if (!res.ok) throw new Error("wowsims db " + res.status);
        fs.writeFileSync(DB, await res.text());
    }
    return JSON.parse(fs.readFileSync(DB, "utf8"));
}

function classMask(list) {
    if (!Array.isArray(list) || list.length === 0) return -1;
    let mask = 0;
    for (const classId of list) {
        const id = num(classId);
        if (id > 0) mask += 2 ** (id - 1);
    }
    return mask || -1;
}

function simFacts(item, it) {
    const scale = item.scalingOptions && (item.scalingOptions["0"] || item.scalingOptions[0]);
    if (!scale) return null;
    const quality = num(item.quality);
    if (quality < 2 || quality > 5) return null;
    const req = num(item.reqLvl);
    const ilvl = num(scale.ilvl);
    if (req > 63 || ilvl <= 1 || ilvl > 92) return null;
    const name = item.name || "";
    if (!name || SKIP_NAME.test(name)) return null;

    let cls = it ? num(it.ClassID) : 0;
    let sub = it ? num(it.SubclassID) : 0;
    let inv = it ? num(it.InventoryType) : 0;
    if (!GEAR.has(inv)) {
        const type = num(item.type);
        if (ARMOR_INV[type]) {
            inv = ARMOR_INV[type];
            cls = 4;
            sub = num(item.armorType);
        } else if (type === 13 && num(item.weaponType) === 7) {
            inv = 14;
            cls = 4;
            sub = 6;
        } else if (type === 13 && num(item.weaponType) === 5) {
            inv = 23;
            cls = 4;
            sub = 0;
        } else if (type === 13) {
            inv = HAND_INV[num(item.handType)] || 0;
            cls = 2;
            const pair = WEAPON_SUB[num(item.weaponType)];
            sub = pair ? pair[num(item.handType) === 4 ? 1 : 0] : 0;
        } else if (type === 14) {
            const ranged = num(item.rangedWeaponType);
            inv = RANGED_INV[ranged] || 0;
            if (RELIC_SUB[ranged]) {
                cls = 4;
                sub = RELIC_SUB[ranged];
            } else {
                cls = 2;
                sub = RANGED_SUB[ranged] || 0;
            }
        }
    }
    if ((cls !== 2 && cls !== 4) || !GEAR.has(inv)) return null;

    const stats = [];
    let armor = 0;
    const rawStats = scale.stats || {};
    for (const key of Object.keys(rawStats)) {
        const sim = num(key);
        const value = Math.round(Number(rawStats[key]));
        if (!value) continue;
        if (sim === 27) {
            armor = value;
            continue;
        }
        const stat = SIM_STAT[sim];
        if (stat == null) continue;
        stats.push(stat + ":" + value);
    }
    stats.sort((a, b) => Number(a.split(":")[0]) - Number(b.split(":")[0]));
    const dps = cls === 2 ? Math.round(num(scale.unroundedDps) * 100) / 100 : 0;
    return {
        inv, ilvl, req, quality, cls, sub,
        allow: classMask(item.classAllowlist),
        raceLo: -1,
        raceHi: -1,
        unique: item.unique ? 1 : 0,
        armor,
        dps,
        skill: 0,
        skillRank: 0,
        bind: num(item.bindType),
        stats: stats.join(","),
    };
}

function itemLine(id, row) {
    return "    [" + id + "] = { " +
        [row.inv, row.ilvl, row.req, row.quality, row.cls, row.sub, row.allow, row.raceLo, row.raceHi, row.unique, row.armor, row.dps, row.skill, row.skillRank, row.bind].join(", ") +
        (row.stats ? ", " + luaString(row.stats) : "") +
        " },";
}

(async () => {
    const [sparse, items, rppRows, one, two, oneC, twoC, thrown, wand, armorTotal, armorQual, armorLoc, armorShield, db] = await Promise.all([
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
        loadDb(),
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
    const seen = new Set();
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
        const bind = num(sp.Bonding);
        lines.push(itemLine(id, { inv, ilvl, req, quality, cls, sub, allow, raceLo, raceHi, unique, armor, dps, skill, skillRank, bind, stats }));
        seen.add(id);
    }
    // Forever ItemSparse omits many bind-on-pickup rows. wowsims Forever (MIT) still has those facts.
    let filled = 0;
    for (const item of db.items || []) {
        const id = num(item.id);
        if (!id || seen.has(id)) continue;
        const row = simFacts(item, itemById.get(id));
        if (!row) continue;
        lines.push(itemLine(id, row));
        seen.add(id);
        filled++;
    }
    lines.sort((a, b) => {
        const ida = Number(a.match(/\[(\d+)\]/)[1]);
        const idb = Number(b.match(/\[(\d+)\]/)[1]);
        return ida - idb;
    });

    const body = [
        "-- Generated by Tools/build-items.js from Forever client tables, build " + BUILD + ".",
        "-- Rows missing from ItemSparse are filled from the wowsims Forever database (MIT).",
        "-- https://github.com/wowsims/forever",
        "-- Game data (c) Blizzard Entertainment, used as facts.",
        "-- [id] = { inv, ilvl, req, quality, class, subclass, allowClass, raceLo, raceHi, unique, armor, dps, skill, skillRank, bind, stats }",
        "-- bind is the client's Bonding value. 2 is bind on equip. stats is \"stat:value,...\" with the client's item-mod ids.",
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
    console.log("wrote", lines.length, "items to", OUT, "(" + filled + " filled from wowsims)");
})().catch((err) => {
    console.error(err);
    process.exit(1);
});
