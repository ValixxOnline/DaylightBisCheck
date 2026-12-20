local ADDON, ns = ...

local Options = {}
ns.Options = Options

function Options.Pages()
    return {
        {
            id = "main",
            label = ns.L("TITLE"),
            desc = ns.L("BLURB"),
            groups = {
                {
                    label = ns.L("TITLE"),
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
                            key = "tooltip",
                            label = ns.L("TOOLTIP_DROPS"),
                            desc = ns.L("TOOLTIP_DROPS_DESC"),
                            default = true,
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
                        },
                        {
                            type = "button",
                            label = ns.L("OPEN"),
                            text = ns.L("OPEN"),
                            desc = ns.L("OPEN_DESC"),
                            func = function()
                                ns.Window.Show()
                            end,
                        },
                    },
                },
            },
        },
    }
end
