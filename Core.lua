local ADDON, ns = ...

local DUI = DaylightUI
local API = DUI and DUI.API
local duiReady = API and API.major == 1 and (API.minor or 0) >= 32
local me = duiReady and API.For and API.For(ADDON) or nil

local MODULE = "DaylightBisCheck"
local ICON = "Interface\\AddOns\\DaylightBisCheck\\Media\\icon.png"
local booted = false
local loggedIn = false
local registered = false

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

local defaults = {
    enabled = true,
    tooltip = true,
    band = 3,
    specOverride = "",
    bear = false,
}

local function bindSaved()
    if type(DaylightBisCheckCharDB) ~= "table" then
        DaylightBisCheckCharDB = {}
    end
    ns.db = DaylightBisCheckCharDB
    for key, value in pairs(defaults) do
        if ns.db[key] == nil then
            ns.db[key] = value
        end
    end
    if type(ns.db.last) == "table" then
        ns.result = ns.db.last
    end
end

local function slashHandler(msg)
    if secret(msg) then
        return
    end
    msg = type(msg) == "string" and msg:lower():match("^%s*(.-)%s*$") or ""
    if msg == "gen" or msg == "generate" then
        ns.Generate.Run()
        ns.Window.Show()
        return
    end
    ns.Window.Toggle()
end

local function registerSlash()
    SLASH_DAYLIGHTBISCHECK1 = "/bis"
    SLASH_DAYLIGHTBISCHECK2 = "/bischeck"
    SlashCmdList.DAYLIGHTBISCHECK = slashHandler
    if me and me.RegisterCommand then
        me.RegisterCommand("bis", slashHandler, ns.L("CMD_HELP"))
    end
end

local function registerPlugin()
    if registered or not duiReady then
        return
    end
    registered = true
    local pluginSpec = {
        needs = { 1, 32 },
        icon = ICON,
        title = "Valixx's BiS Check",
        author = "Valixx",
        short = "BiS",
        blurb = ns.L("BLURB"),
        color = { 0.91, 0.55, 0.22 },
    }
    local moduleSpec = {
        plugin = MODULE,
        label = ns.L("TITLE"),
        defaults = defaults,
        options = { pages = ns.Options.Pages() },
        OnEnable = function(self)
            ns.mod = self
            if self.db and ns.db then
                for key, value in pairs(self.db) do
                    if ns.db[key] == nil then
                        ns.db[key] = value
                    end
                end
            end
        end,
        OnSettingChanged = function(self, path)
            ns.mod = self
            if type(path) == "string" and ns.db and self.db then
                ns.db[path] = self.db[path]
            end
        end,
    }
    if ns.Hub and ns.Hub.Join then
        ns.Hub.Join({
            addon = ADDON,
            dui = DUI,
            plugin = pluginSpec,
            module = moduleSpec,
            hubIcon = ICON,
        })
    else
        local plugin = DUI:RegisterPlugin(ADDON, pluginSpec)
        if plugin and not plugin.off then
            DUI:RegisterModule(ADDON, moduleSpec)
        end
    end
end

local function onLogin()
    if loggedIn then
        return
    end
    loggedIn = true
    bindSaved()
    registerPlugin()
    ns.Tooltip.Init()
    ns.Drops.Reset()
end

local function onAddonLoaded(name)
    if secret(name) then
        return
    end
    if name == "QuestieDB" then
        ns.Drops.Reset()
        return
    end
    if name ~= ADDON or booted then
        return
    end
    booted = true
    bindSaved()
    registerSlash()
    if IsLoggedIn and IsLoggedIn() then
        onLogin()
    end
end

bindSaved()

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        onAddonLoaded(arg1)
        return
    end
    if event == "PLAYER_LOGIN" then
        onLogin()
    end
end)
