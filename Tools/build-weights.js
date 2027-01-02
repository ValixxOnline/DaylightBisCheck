// Builds Data/Weights.lua from Sharpie's Gear Judge Forever weight tables.
// Weight values: CC BY 4.0, Sharpie's Gear Judge by Supersharpie.
// https://sharpiesgearjudge.web.app
// Changed: solo-leveling curves only, mapped onto this addon's spec keys.
// Talent hooks, hit caps, gear-point blends, and the level 50-59 raid drift are not included.

const fs = require("fs");
const path = require("path");

const SRC = path.join(process.env.TEMP || "/tmp", "bischeck-sharpie");
const OUT = path.join(__dirname, "..", "Data", "Weights.lua");

const SPECS = [
    { spec: "arms", classFile: "Warrior", role: "Leveling", raid: "ARMS_RAID" },
    { spec: "fury", classFile: "Warrior", role: "Leveling_DW", raid: "FURY_DW" },
    { spec: "protection", classFile: "Warrior", role: "Leveling_Tank", raid: "PROT_RAID", className: "WARRIOR" },
    { spec: "holy", classFile: "Paladin", role: "Leveling_Healer", raid: "HOLY_RAID", className: "PALADIN" },
    { spec: "protection", classFile: "Paladin", role: "Leveling_Tank", raid: "PROT_DEEP", className: "PALADIN" },
    { spec: "retribution", classFile: "Paladin", role: "Leveling", raid: "RET_STANDARD" },
    { spec: "beastmastery", classFile: "Hunter", role: "Leveling", raid: "BM_RAID" },
    { spec: "marksmanship", classFile: "Hunter", role: "Leveling", raid: "MM_RAID" },
    { spec: "survival", classFile: "Hunter", role: "Leveling", raid: "SV_RAID" },
    { spec: "assassination", classFile: "Rogue", role: "Leveling_Dagger", raid: "ASSN_MUTILATE" },
    { spec: "combat", classFile: "Rogue", role: "Leveling", raid: "COMBAT_RAID" },
    { spec: "subtlety", classFile: "Rogue", role: "Leveling_Hemo", raid: "COMBAT_DAGGERS" },
    { spec: "discipline", classFile: "Priest", role: "Leveling_Healer", raid: "DISC_RAID" },
    { spec: "holy", classFile: "Priest", role: "Leveling_Healer", raid: "HOLY_RAID", className: "PRIEST" },
    { spec: "shadow", classFile: "Priest", role: "Leveling", raid: "SHADOW_RAID" },
    { spec: "elemental", classFile: "Shaman", role: "Leveling_Caster", raid: "ELE_RAID" },
    { spec: "enhancement", classFile: "Shaman", role: "Leveling", raid: "ENH_RAID" },
    { spec: "restoration", classFile: "Shaman", role: "Leveling_Healer", raid: "RESTO_RAID", className: "SHAMAN" },
    { spec: "arcane", classFile: "Mage", role: "Leveling_Arcane", raid: "ARCANE_RAID" },
    { spec: "fire", classFile: "Mage", role: "Leveling_Fire", raid: "FIRE_RAID" },
    { spec: "frost", classFile: "Mage", role: "Leveling", raid: "FROST_RAID" },
    { spec: "affliction", classFile: "Warlock", role: "Leveling", raid: "AFF_RAID" },
    { spec: "demonology", classFile: "Warlock", role: "Leveling_Demo", raid: "DEMO_PACT_RAID" },
    { spec: "destruction", classFile: "Warlock", role: "Leveling_Fire", raid: "DESTRO_RAID" },
    { spec: "balance", classFile: "Druid", role: "Leveling_Caster", raid: "BALANCE_RAID" },
    { spec: "feral", classFile: "Druid", role: "Leveling", raid: "CAT_RAID" },
    { spec: "feralbear", classFile: "Druid", role: "Leveling_Bear", raid: "BEAR_RAID" },
    { spec: "restoration", classFile: "Druid", role: "Leveling_Healer", raid: "RESTO_RAID", className: "DRUID" },
];

const KEY = {
    ITEM_MOD_STRENGTH_SHORT: 4,
    ITEM_MOD_AGILITY_SHORT: 3,
    ITEM_MOD_STAMINA_SHORT: 7,
    ITEM_MOD_INTELLECT_SHORT: 5,
    ITEM_MOD_SPIRIT_SHORT: 6,
    ITEM_MOD_HEALTH_SHORT: 1,
    ITEM_MOD_MANA_SHORT: 0,
    ITEM_MOD_ATTACK_POWER_SHORT: 38,
    ITEM_MOD_RANGED_ATTACK_POWER_SHORT: 39,
    ITEM_MOD_FERAL_ATTACK_POWER_SHORT: 40,
    ITEM_MOD_SPELL_POWER_SHORT: 45,
    ITEM_MOD_SPELL_DAMAGE_SHORT: 42,
    ITEM_MOD_SPELL_HEALING_DONE_SHORT: 41,
    ITEM_MOD_HIT_RATING_SHORT: "hit",
    ITEM_MOD_HIT_SPELL_RATING_SHORT: "spellHit",
    ITEM_MOD_CRIT_RATING_SHORT: "crit",
    ITEM_MOD_SPELL_CRIT_RATING_SHORT: "spellCrit",
    ITEM_MOD_HASTE_RATING_SHORT: 36,
    ITEM_MOD_EXPERTISE_RATING_SHORT: 37,
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT: 12,
    ITEM_MOD_DODGE_RATING_SHORT: 13,
    ITEM_MOD_PARRY_RATING_SHORT: 14,
    ITEM_MOD_BLOCK_RATING_SHORT: 15,
    ITEM_MOD_BLOCK_VALUE_SHORT: 48,
    ITEM_MOD_WEAPON_SKILL_RATING_SHORT: 11,
    ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT: 44,
    ITEM_MOD_SPELL_PENETRATION_SHORT: 47,
    ITEM_MOD_MANA_REGENERATION_SHORT: 43,
    ITEM_MOD_HEALTH_REGENERATION_SHORT: 46,
    ITEM_MOD_HOLY_DAMAGE_SHORT: 84,
    ITEM_MOD_FIRE_DAMAGE_SHORT: 85,
    ITEM_MOD_NATURE_DAMAGE_SHORT: 86,
    ITEM_MOD_FROST_DAMAGE_SHORT: 87,
    ITEM_MOD_SHADOW_DAMAGE_SHORT: 88,
    ITEM_MOD_ARCANE_DAMAGE_SHORT: 89,
    ITEM_MOD_ARMOR_SHORT: "armor",
    ITEM_MOD_DAMAGE_PER_SECOND_SHORT: "dps",
    MSC_WEAPON_DPS_MELEE: "melee",
    MSC_WEAPON_DPS_OH: "oh",
};

function specKey(row) {
    return row.className ? row.spec + "_" + row.className.toLowerCase() : row.spec;
}

function parseWeights(blob) {
    const out = {};
    const re = /\["([A-Z0-9_]+)"\]\s*=\s*(-?\d+(?:\.\d+)?)/g;
    let match;
    while ((match = re.exec(blob))) {
        const mapped = KEY[match[1]];
        if (mapped == null) continue;
        const value = Number(match[2]);
        if (!value && mapped !== "melee" && mapped !== "oh" && mapped !== "dps") continue;
        out[mapped] = value;
    }
    return out;
}

function parseCurve(text, role) {
    const start = text.indexOf("\n " + role + " = {");
    if (start < 0) throw new Error("missing role " + role);
    const from = start + role.length + 5;
    const next = text.slice(from).search(/\n [A-Za-z0-9_]+ = \{/);
    const block = next < 0 ? text.slice(from) : text.slice(from, from + next);
    const frames = [];
    const re = /\{\s*(\d+),\s*\{([\s\S]*?)\}\s*\}/g;
    let match;
    while ((match = re.exec(block))) {
        frames.push({ level: Number(match[1]), weights: parseWeights(match[2]) });
    }
    if (!frames.length) throw new Error("empty curve " + role);
    return frames;
}

function parseRaid(text, name) {
    const start = text.indexOf('["' + name + '"]');
    if (start < 0) throw new Error("missing raid " + name);
    const open = text.indexOf("{", start);
    const close = text.indexOf("}", open);
    return parseWeights(text.slice(open, close + 1));
}

function luaKey(key) {
    return /^\d+$/.test(String(key)) ? "[" + key + "]" : key;
}

function luaWeights(weights) {
    const keys = Object.keys(weights).sort((a, b) => String(a).localeCompare(String(b), "en", { numeric: true }));
    return "{ " + keys.map((key) => luaKey(key) + " = " + weights[key]).join(", ") + " }";
}

const lines = [];
lines.push("local ADDON, ns = ...");
lines.push("");
lines.push("-- Leveling weight curves and level-60 profiles.");
lines.push("-- Values from Sharpie's Gear Judge by Supersharpie, CC BY 4.0.");
lines.push("-- https://sharpiesgearjudge.web.app");
lines.push("-- Changed: solo-leveling curves at the player's level, and the matching level-60 profile.");
lines.push("-- Talent hooks, hit caps, gear-point blends, and the level 50-59 raid drift are not applied.");
lines.push("ns.Weights = {");
lines.push("    curves = {");

const curves = {};
const raids = {};
for (const row of SPECS) {
    const key = specKey(row);
    if (!curves[key]) {
        curves[key] = parseCurve(fs.readFileSync(path.join(SRC, row.classFile + "_Curves.lua"), "utf8"), row.role);
    }
    if (!raids[key]) {
        raids[key] = parseRaid(fs.readFileSync(path.join(SRC, row.classFile + ".lua"), "utf8"), row.raid);
    }
}

for (const key of Object.keys(curves).sort()) {
    lines.push("        " + key + " = {");
    for (const frame of curves[key]) {
        lines.push("            { " + frame.level + ", " + luaWeights(frame.weights) + " },");
    }
    lines.push("        },");
}
lines.push("    },");
lines.push("    raid = {");
for (const key of Object.keys(raids).sort()) {
    lines.push("        " + key + " = " + luaWeights(raids[key]) + ",");
}
lines.push("    },");
lines.push("}");
lines.push("");

fs.writeFileSync(OUT, lines.join("\n"));
console.log("wrote", OUT, "specs", Object.keys(curves).length);
