local ADDON, ns = ...

local Options = {}
ns.Options = Options

local function addonOff(get)
    if type(get) == "function" then
        return not get("enabled")
    end
    return ns.db and ns.db.enabled == false
end

local function scoreTipOff(get)
    if addonOff(get) then
        return true
    end
    if type(get) == "function" then
        return get("tooltipScore") == "off"
    end
    return ns.db and ns.db.tooltipScore == "off"
end

local function dropTipOff(get)
    if addonOff(get) then
        return true
    end
    if type(get) == "function" then
        return not get("tooltip")
    end
    return ns.db and ns.db.tooltip == false
end

local function levelSliderOff(get)
    if addonOff(get) then
        return true
    end
    if type(get) == "function" then
        return not get("levelLimit")
    end
    return ns.db and ns.db.levelLimit == false
end

local function sourcesListOff(get)
    if addonOff(get) then
        return true
    end
    if type(get) == "function" then
        return not get("sourcesList")
    end
    return ns.db and ns.db.sourcesList == false
end

function Options.Pages()
    return {
        {
            id = "main",
            label = ns.L("TITLE"),
            desc = ns.L("BLURB"),
            groups = {
                {
                    label = ns.L("OPT_WINDOW"),
                    switch = "enabled",
                    items = {
                        {
                            type = "toggle",
                            key = "enabled",
                            label = ns.L("ENABLED"),
                            desc = ns.L("ENABLED_DESC"),
                            default = true,
                        },
                        {
                            type = "toggle",
                            key = "upgradeMarks",
                            label = ns.L("UPGRADE_MARKS"),
                            desc = ns.L("UPGRADE_MARKS_DESC"),
                            default = true,
                            disabled = addonOff,
                        },
                        {
                            type = "button",
                            label = ns.L("OPEN"),
                            text = ns.L("OPEN"),
                            desc = ns.L("OPEN_DESC"),
                            disabled = addonOff,
                            func = function()
                                ns.Window.Show()
                            end,
                        },
                    },
                },
                {
                    label = ns.L("OPT_SOURCES"),
                    items = {
                        {
                            type = "toggle",
                            key = "sourcesList",
                            label = ns.L("SRC_LIST"),
                            desc = ns.L("SRC_LIST_DESC"),
                            default = true,
                            disabled = addonOff,
                        },
                        { type = "toggle", key = "sourcesGain", label = ns.L("SRC_GAIN"), desc = ns.L("SRC_GAIN_DESC"), default = true, disabled = sourcesListOff },
                        { type = "toggle", key = "sourcesPrice", label = ns.L("SRC_PRICE"), desc = ns.L("SRC_PRICE_DESC"), default = true, disabled = sourcesListOff },
                        { type = "toggle", key = "sourcesWorn", label = ns.L("SRC_WORN"), desc = ns.L("SRC_WORN_DESC"), default = true, disabled = sourcesListOff },
                        { type = "toggle", key = "sourcesLevels", label = ns.L("SRC_LEVELS"), desc = ns.L("SRC_LEVELS_DESC"), default = true, disabled = sourcesListOff },
                    },
                },
                {
                    label = ns.L("OPT_TOOLTIP"),
                    items = {
                        {
                            type = "dropdown",
                            key = "tooltipScore",
                            label = ns.L("TOOLTIP_SCORE"),
                            desc = ns.L("TOOLTIP_SCORE_DESC"),
                            choices = function()
                                return {
                                    always = ns.L("TIP_ALWAYS"),
                                    shift = ns.L("TIP_SHIFT"),
                                    alt = ns.L("TIP_ALT"),
                                    ctrl = ns.L("TIP_CTRL"),
                                    off = ns.L("TIP_OFF"),
                                }, { "always", "shift", "alt", "ctrl", "off" }
                            end,
                            default = "always",
                            disabled = addonOff,
                        },
                        { type = "toggle", key = "tipSpec", label = ns.L("TIP_SPEC"), desc = ns.L("TIP_SPEC_DESC"), default = true, disabled = scoreTipOff },
                        { type = "toggle", key = "tipSource", label = ns.L("TIP_SOURCE"), desc = ns.L("TIP_SOURCE_DESC"), default = false, disabled = scoreTipOff },
                        { type = "toggle", key = "tipScore", label = ns.L("TIP_SCORE"), desc = ns.L("TIP_SCORE_DESC"), default = true, disabled = scoreTipOff },
                        { type = "toggle", key = "tipWorn", label = ns.L("TIP_WORN"), desc = ns.L("TIP_WORN_DESC"), default = true, disabled = scoreTipOff },
                        { type = "toggle", key = "tipChange", label = ns.L("TIP_CHANGE"), desc = ns.L("TIP_CHANGE_DESC"), default = true, disabled = scoreTipOff },
                        { type = "toggle", key = "tipWear", label = ns.L("TIP_WEAR"), desc = ns.L("TIP_WEAR_DESC"), default = true, disabled = scoreTipOff },
                        {
                            type = "toggle",
                            key = "tooltip",
                            label = ns.L("TOOLTIP_DROPS"),
                            desc = ns.L("TOOLTIP_DROPS_DESC"),
                            default = true,
                            disabled = addonOff,
                        },
                        { type = "toggle", key = "tipBis", label = ns.L("TIP_BIS"), desc = ns.L("TIP_BIS_DESC"), default = true, disabled = dropTipOff },
                        { type = "toggle", key = "tipDrop", label = ns.L("TIP_DROP"), desc = ns.L("TIP_DROP_DESC"), default = true, disabled = dropTipOff },
                        { type = "toggle", key = "tipZone", label = ns.L("TIP_ZONE"), desc = ns.L("TIP_ZONE_DESC"), default = true, disabled = dropTipOff },
                        { type = "toggle", key = "tipQuest", label = ns.L("TIP_QUEST"), desc = ns.L("TIP_QUEST_DESC"), default = true, disabled = dropTipOff },
                        { type = "toggle", key = "tipFrom", label = ns.L("TIP_FROM"), desc = ns.L("TIP_FROM_DESC"), default = true, disabled = dropTipOff },
                        { type = "toggle", key = "tipVendor", label = ns.L("TIP_VENDOR"), desc = ns.L("TIP_VENDOR_DESC"), default = true, disabled = dropTipOff },
                        { type = "toggle", key = "tipCraft", label = ns.L("TIP_CRAFT"), desc = ns.L("TIP_CRAFT_DESC"), default = true, disabled = dropTipOff },
                        { type = "toggle", key = "tipRep", label = ns.L("TIP_REP"), desc = ns.L("TIP_REP_DESC"), default = true, disabled = dropTipOff },
                        { type = "toggle", key = "tipPvp", label = ns.L("TIP_PVP"), desc = ns.L("TIP_PVP_DESC"), default = true, disabled = dropTipOff },
                    },
                },
                {
                    label = ns.L("FILTERS"),
                    items = {
                        {
                            type = "toggle",
                            key = "skipRep",
                            label = ns.L("SKIP_REP"),
                            desc = ns.L("SKIP_REP_DESC"),
                            default = true,
                            disabled = addonOff,
                        },
                        {
                            type = "toggle",
                            key = "boeOnly",
                            label = ns.L("BOE_ONLY"),
                            desc = ns.L("BOE_ONLY_DESC"),
                            default = false,
                            disabled = addonOff,
                        },
                        {
                            type = "toggle",
                            key = "levelLimit",
                            label = ns.L("LEVEL_LIMIT"),
                            desc = ns.L("LEVEL_LIMIT_DESC"),
                            default = true,
                            disabled = addonOff,
                        },
                        {
                            type = "slider",
                            key = "band",
                            label = ns.L("BAND_SETTING"),
                            desc = ns.L("BAND_DESC"),
                            min = 1,
                            max = 8,
                            step = 1,
                            default = 3,
                            disabled = levelSliderOff,
                        },
                    },
                },
                {
                    label = ns.L("AH_TITLE"),
                    items = {
                        {
                            type = "toggle",
                            key = "ahWindow",
                            label = ns.L("AH_WINDOW"),
                            desc = ns.L("AH_WINDOW_DESC"),
                            default = true,
                            disabled = addonOff,
                        },
                    },
                },
                {
                    label = ns.L("OPT_SCORE"),
                    items = {
                        {
                            type = "dropdown",
                            key = "scoreSource",
                            label = ns.L("SCORE_SOURCE"),
                            desc = ns.L("SCORE_SOURCE_DESC"),
                            choices = function()
                                local keys, values = ns.Score.Sources()
                                return values, keys
                            end,
                            hidden = function()
                                return not ns.Score.HasChoice()
                            end,
                            disabled = addonOff,
                            default = "builtin",
                        },
                        {
                            type = "text",
                            label = ns.L("SCORE_BUILTIN"),
                            desc = ns.L("SCORE_ONLY_BUILTIN"),
                            hidden = function()
                                return ns.Score.HasChoice()
                            end,
                        },
                    },
                },
            },
        },
    }
end
