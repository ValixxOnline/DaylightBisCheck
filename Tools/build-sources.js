// Builds Data/Sources.lua from the wowsims Forever item database (MIT).
// https://github.com/wowsims/forever
// Facts only: quest, drop, vendor, craft, reputation, and PvP. Names resolve in game.

const fs = require("fs");
const path = require("path");

const BUILD = "1.60.1.71542";
const CACHE = path.join(process.env.TEMP || "/tmp", "bischeck-cache");
const TABLES = path.join(CACHE, BUILD);
const DB = path.join(CACHE, "wowsims-db.json");
const SKILL = { 1: 171, 2: 164, 3: 333, 4: 202, 8: 165, 11: 197 };
const ITEMS = path.join(__dirname, "..", "Data", "Items.lua");
const OUT = path.join(__dirname, "..", "Data", "Sources.lua");
const URL = "https://raw.githubusercontent.com/wowsims/forever/master/assets/database/db.json";

function luaString(value) {
    return '"' + String(value).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
}

function catalogIds() {
    const text = fs.readFileSync(ITEMS, "utf8");
    const ids = new Set();
    for (const match of text.matchAll(/\[(\d+)\]\s*=/g)) {
        ids.add(Number(match[1]));
    }
    return ids;
}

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
        if (c === '"') quoted = true;
        else if (c === ",") {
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
    fs.mkdirSync(TABLES, { recursive: true });
    const file = path.join(TABLES, name + ".csv");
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

async function craftIndex() {
    const sparse = await table("ItemSparse");
    const effects = await table("ItemEffect");
    const links = await table("ItemXItemEffect");
    const abilities = await table("SkillLineAbility");
    const rankByItem = new Map();
    const skillByItem = new Map();
    for (const row of sparse) {
        rankByItem.set(num(row.ID), num(row.RequiredSkillRank));
        skillByItem.set(num(row.ID), num(row.RequiredSkill));
    }
    const spellByEffect = new Map();
    for (const row of effects) spellByEffect.set(num(row.ID), num(row.SpellID));
    const recipesBySpell = new Map();
    for (const link of links) {
        const spell = spellByEffect.get(num(link.ItemEffectID));
        const itemId = num(link.ItemID);
        if (!spell || !itemId) continue;
        const list = recipesBySpell.get(spell) || [];
        list.push(itemId);
        recipesBySpell.set(spell, list);
    }
    const abilityBySpell = new Map();
    for (const row of abilities) {
        const spell = num(row.Spell);
        const list = abilityBySpell.get(spell) || [];
        list.push(row);
        abilityBySpell.set(spell, list);
    }
    return function craftInfo(profession, spell) {
        const skill = SKILL[profession] || 0;
        const recipes = recipesBySpell.get(spell) || [];
        let recipe = 0;
        for (const itemId of recipes) {
            if (!skill || skillByItem.get(itemId) === skill || !recipe) recipe = itemId;
            if (skill && skillByItem.get(itemId) === skill) break;
        }
        let rank = recipe ? rankByItem.get(recipe) || 0 : 0;
        let acquire = null;
        for (const row of abilityBySpell.get(spell) || []) {
            if (skill && num(row.SkillLine) !== skill) continue;
            if (!rank) rank = num(row.MinSkillLineRank);
            acquire = num(row.AcquireMethod);
            break;
        }
        return { spell, recipe, rank, acquire };
    };
}

function pack(sources, craftInfo) {
    const drops = [];
    const quests = [];
    const vendors = [];
    const reps = [];
    let craft = 0;
    let pvp = false;
    const seenDrop = new Set();
    const seenQuest = new Set();
    const seenVendor = new Set();
    const seenRep = new Set();
    for (const src of sources || []) {
        if (src.drop) {
            const npc = src.drop.npcId || 0;
            const zone = src.drop.zoneId || 0;
            const other = src.drop.otherName || "";
            const key = npc + ":" + zone + ":" + other;
            if (!seenDrop.has(key) && (npc || other)) {
                seenDrop.add(key);
                drops.push({ npc, zone, other });
            }
        } else if (src.quest && src.quest.id) {
            if (!seenQuest.has(src.quest.id)) {
                seenQuest.add(src.quest.id);
                quests.push({ id: src.quest.id, zone: src.quest.zoneId || 0, side: src.quest.faction || 0 });
            }
        } else if (src.soldBy && src.soldBy.npcId) {
            if (!seenVendor.has(src.soldBy.npcId)) {
                seenVendor.add(src.soldBy.npcId);
                vendors.push({ npc: src.soldBy.npcId, zone: src.soldBy.zoneId || 0 });
            }
        } else if (src.crafted && src.crafted.profession) {
            craft = src.crafted;

        } else if (src.rep && src.rep.repFactionId) {
            const key = src.rep.repFactionId + ":" + (src.rep.repLevel || 0);
            if (!seenRep.has(key)) {
                seenRep.add(key);
                reps.push({ faction: src.rep.repFactionId, level: src.rep.repLevel || 0 });
            }
        } else if (src.pvp) {
            pvp = true;
        }
    }
    if (!drops.length && !quests.length && !vendors.length && !reps.length && !craft && !pvp) {
        return null;
    }
    const parts = [];
    if (drops.length) {
        parts.push("d={" + drops.map((row) => {
            const bits = [row.npc, row.zone];
            if (row.other) bits.push(luaString(row.other));
            return "{" + bits.join(",") + "}";
        }).join(",") + "}");
    }
    if (quests.length) {
        parts.push("q={" + quests.map((row) => {
            const bits = [row.id, row.zone];
            if (row.side === 1 || row.side === 2) bits.push(row.side);
            return "{" + bits.join(",") + "}";
        }).join(",") + "}");
    }
    if (vendors.length) {
        parts.push("v={" + vendors.map((row) => "{" + row.npc + "," + row.zone + "}").join(",") + "}");
    }
    if (craft) {
        const info = craftInfo(craft.profession, craft.spellId || 0);
        parts.push("c=" + craft.profession);
        if (info.rank > 1) parts.push("k=" + info.rank);
        if (info.recipe) parts.push("rcp=" + info.recipe);
        if (info.spell) parts.push("sp=" + info.spell);
        if (info.acquire === 0) parts.push("a=0");
    }
    if (reps.length) {
        parts.push("r={" + reps.map((row) => "{" + row.faction + "," + row.level + "}").join(",") + "}");
    }
    if (pvp) parts.push("p=1");
    return "{ " + parts.join(", ") + " }";
}

async function loadDb() {
    fs.mkdirSync(CACHE, { recursive: true });
    if (!fs.existsSync(DB)) {
        const res = await fetch(URL);
        if (!res.ok) throw new Error(res.status + " " + res.statusText);
        fs.writeFileSync(DB, await res.text());
    }
    return JSON.parse(fs.readFileSync(DB, "utf8"));
}

(async () => {
    const db = await loadDb();
    const craftInfo = await craftIndex();
    const wanted = catalogIds();
    const lines = [];
    let covered = 0;
    for (const item of db.items || []) {
        if (!wanted.has(item.id)) continue;
        const packed = pack(item.sources, craftInfo);
        if (!packed) continue;
        covered++;
        lines.push("    [" + item.id + "] = " + packed + ",");
    }
    lines.sort((a, b) => Number(a.match(/\[(\d+)\]/)[1]) - Number(b.match(/\[(\d+)\]/)[1]));
    const body = [
        "-- Generated by Tools/build-sources.js from the wowsims Forever database.",
        "-- https://github.com/wowsims/forever  (MIT)",
        "-- d drop {npc, zone, otherName?}, q quest {id, zone, side?}, v vendor {npc, zone},",
        "-- c profession, k skill rank, rcp recipe item, sp craft spell, a acquire method,",
        "-- r reputation {faction, standing}, p pvp.",
        "",
        "local _, ns = ...",
        "",
        "ns.Sources = {",
        lines.join("\n"),
        "}",
        "",
    ].join("\n");
    fs.writeFileSync(OUT, body);
    console.log("wrote", covered, "of", wanted.size, "catalog sources to", OUT);
})().catch((err) => {
    console.error(err);
    process.exit(1);
});
