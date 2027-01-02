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

function ns.PaintAccentLine(frame)
    if not frame or not API then
        return
    end
    local line = frame.accentLine
    if not line then
        line = frame:CreateTexture(nil, "OVERLAY")
        line:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -2)
        line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -2)
        frame.accentLine = line
    end
    line:SetHeight(API.LINE or 2)
    line:SetColorTexture(1, 1, 1, 1)
    if API.PaintAccent then
        API.PaintAccent(line, 1)
    elseif API.Accent then
        local r, g, b = API.Accent()
        if not secret(r) and type(r) == "number" then
            line:SetColorTexture(r, g, b, 1)
        end
    end
    line:Show()
end

local defaults = {
    enabled = true,
    tooltip = true,
    skipRep = true,
    levelLimit = true,
    boeOnly = false,
    band = 3,
    specOverride = "",
    bear = false,
    scoreSource = "builtin",
    ahWindow = true,
    upgradeMarks = true,
    tooltipScore = "always",
    tipSpec = true,
    tipSource = false,
    tipScore = true,
    tipWorn = true,
    tipChange = true,
    tipWear = true,
    tipBis = true,
    tipDrop = true,
    tipZone = true,
    tipQuest = true,
    tipFrom = true,
    tipVendor = true,
    tipCraft = true,
    tipRep = true,
    tipPvp = true,
    sourcesList = true,
    sourcesGain = true,
    sourcesPrice = true,
    sourcesWorn = true,
    sourcesLevels = true,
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
            if ns.Window and ns.Window.SyncFilters then
                ns.Window.SyncFilters()
            end
            if (path == "skipRep" or path == "levelLimit" or path == "boeOnly" or path == "band" or path == "scoreSource") and ns.Window and ns.Window.Shown and ns.Window.Shown() and ns.result then
                ns.Generate.Run()
                ns.Window.Refresh()
            end
            if (path == "skipRep" or path == "levelLimit" or path == "boeOnly" or path == "band" or path == "scoreSource") and ns.Auction and ns.Auction.Rebuild then
                ns.Auction.Rebuild()
            end
            if path == "ahWindow" and ns.AuctionUI and ns.AuctionUI.Sync then
                ns.AuctionUI.Sync()
            end
            if (path == "upgradeMarks" or path == "scoreSource" or path == "enabled") and ns.Marks and ns.Marks.Refresh then
                ns.Marks.Refresh()
            end
            if (path == "sourcesList" or path == "sourcesGain" or path == "sourcesPrice" or path == "sourcesWorn" or path == "sourcesLevels" or path == "enabled") and ns.Window and ns.Window.SyncSources then
                ns.Window.SyncSources()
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
    if ns.Marks and ns.Marks.Init then
        ns.Marks.Init()
    end
    ns.Drops.Reset()
    if ns.AuctionUI and ns.AuctionUI.Init then
        ns.AuctionUI.Init()
    end
    if ns.Catalog and ns.Catalog.OnWarm then
        ns.Catalog.OnWarm(function()
            if ns.db and ns.db.enabled == false then
                return
            end
            if ns.result and ns.Generate and ns.Generate.Run then
                ns.Generate.Run()
                if ns.Window and ns.Window.Shown and ns.Window.Shown() and ns.Window.Refresh then
                    ns.Window.Refresh()
                end
            end
            if ns.Auction and ns.Auction.Rebuild and ns.AuctionUI and ns.AuctionUI.Shown and ns.AuctionUI.Shown() then
                ns.Auction.Rebuild()
            end
            if ns.Marks and ns.Marks.Refresh then
                ns.Marks.Refresh()
            end
        end)
    end
    if ns.Catalog and ns.Catalog.Warm then
        ns.Catalog.Warm()
    end
    if API and API.On then
        API.On("StyleChanged", function()
            if ns.Window and ns.Window.PaintAccent then
                ns.Window.PaintAccent()
            end
            if ns.AuctionUI and ns.AuctionUI.PaintAccent then
                ns.AuctionUI.PaintAccent()
            end
        end, ADDON)
    end
end

local function onAddonLoaded(name)
    if secret(name) then
        return
    end
    if name == "QuestieDB" then
        ns.Drops.Reset()
        if ns.Catalog and ns.Catalog.Reset then
            ns.Catalog.Reset()
        end
        if loggedIn and ns.Catalog and ns.Catalog.Warm then
            ns.Catalog.Warm()
        end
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

local itemRefresh = false

local function scheduleItemRefresh()
    if itemRefresh then
        return
    end
    itemRefresh = true
    C_Timer.After(0.4, function()
        itemRefresh = false
        local busy = ns.Catalog and ns.Catalog.Busy and ns.Catalog.Busy()
        if not busy and ns.result and ns.Generate and ns.Generate.Run and ns.Window and ns.Window.Shown and ns.Window.Shown() then
            ns.Generate.Run()
            if ns.Window.Refresh then
                ns.Window.Refresh()
            end
        end
        if not busy and ns.Auction and ns.Auction.Rebuild and ns.AuctionUI and ns.AuctionUI.Shown and ns.AuctionUI.Shown() then
            ns.Auction.Rebuild()
        end
        if ns.Marks and ns.Marks.Refresh then
            ns.Marks.Refresh()
        end
    end)
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_LEVEL_UP")
boot:RegisterEvent("GET_ITEM_INFO_RECEIVED")
boot:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
boot:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        onAddonLoaded(arg1)
        return
    end
    if event == "PLAYER_LOGIN" then
        onLogin()
        return
    end
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        if ns.Marks and ns.Marks.Refresh then
            ns.Marks.Refresh()
        end
        return
    end
    if event == "GET_ITEM_INFO_RECEIVED" then
        if type(arg1) == "number" and not (ns.Items and ns.Items[arg1]) then
            if ns.Catalog and ns.Catalog.Forget then
                ns.Catalog.Forget(arg1)
            end
            if ns.Catalog and ns.Catalog.Get then
                ns.Catalog.Get(arg1)
            end
            scheduleItemRefresh()
        end
        return
    end
    if event == "PLAYER_LEVEL_UP" and ns.db and ns.db.enabled ~= false and ns.Score and ns.Score.Source() == "builtin" then
        if ns.Catalog and ns.Catalog.Warm then
            ns.Catalog.Warm()
        end
        if ns.result and ns.Generate and ns.Generate.Run then
            ns.Generate.Run()
            if ns.Window and ns.Window.Shown and ns.Window.Shown() and ns.Window.Refresh then
                ns.Window.Refresh()
            end
        end
        if ns.Auction and ns.Auction.Rebuild then
            ns.Auction.Rebuild()
        end
        if ns.Marks and ns.Marks.Refresh then
            ns.Marks.Refresh()
        end
    end
end)
