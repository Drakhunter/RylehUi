-- =========================================================================
-- Core/SuiteHost.lua
-- R'lyeh UI ForeverSuite v1 UI Host & Feature Ownership Adapter
-- Target Client: World of Warcraft: Forever (Interface: 16001, Client 1.60.1)
-- =========================================================================
local addonName, ns = ...

local SH = {}
ns.SuiteHost = SH

local initialized = false

local function GetSuite()
    local s = ns.Suite or _G.ForeverSuite
    if type(s) == "table" then
        return s
    end
    return nil
end

local FALLBACK_COLORS = {
    bg          = { 0.031, 0.047, 0.059, 0.94 },
    panel       = { 0.024, 0.035, 0.045, 0.92 },
    card        = { 0.055, 0.082, 0.102, 0.96 },
    border      = { 0.176, 0.831, 0.749, 0.85 },
    borderMuted = { 0.118, 0.251, 0.243, 0.90 },
    accent      = { 0.176, 0.831, 0.749, 1.0 },
    muted       = { 0.502, 0.627, 0.651, 1.0 },
    text        = { 0.886, 0.941, 0.945, 1.0 },
}

local function BuildColorArray(themeTable, key)
    local fb = FALLBACK_COLORS[key] or FALLBACK_COLORS.accent
    if type(themeTable) == "table" and type(themeTable[key]) == "table" then
        local c = themeTable[key]
        return {
            tonumber(c[1]) or fb[1],
            tonumber(c[2]) or fb[2],
            tonumber(c[3]) or fb[3],
            tonumber(c[4]) or fb[4] or 1,
        }
    end
    if ns.Theme and type(ns.Theme.GetColor) == "function" then
        local r, g, b, a = ns.Theme:GetColor(key)
        return {
            tonumber(r) or fb[1],
            tonumber(g) or fb[2],
            tonumber(b) or fb[3],
            tonumber(a) or fb[4] or 1,
        }
    end
    return { fb[1], fb[2], fb[3], fb[4] or 1 }
end

local function GetThemePayload()
    local preset = "rlyeh"
    local themeTable = nil
    if ns.Theme then
        if type(ns.Theme.GetPresetKey) == "function" then
            preset = ns.Theme:GetPresetKey() or "rlyeh"
        end
        if type(ns.Theme.Get) == "function" then
            themeTable = ns.Theme:Get()
        end
    end
    return {
        preset      = preset,
        bg          = BuildColorArray(themeTable, "bg"),
        panel       = BuildColorArray(themeTable, "panel"),
        card        = BuildColorArray(themeTable, "card"),
        border      = BuildColorArray(themeTable, "border"),
        borderMuted = BuildColorArray(themeTable, "borderMuted"),
        accent      = BuildColorArray(themeTable, "accent"),
        muted       = BuildColorArray(themeTable, "muted"),
        text        = BuildColorArray(themeTable, "text"),
    }
end

function SH:GetThemePayload()
    return GetThemePayload()
end

-- SuiteBridge invokes hostDesc.applySkin(addonId, frameKey, frame, kind).
-- Also guard direct (frame, kind, addonId, frameKey) calls safely.
local function ApplySuiteSkin(addonId, frameKey, frame, kind)
    if type(addonId) ~= "string" and addonId ~= nil and type(frame) ~= "table" and type(frame) ~= "userdata" then
        frame, kind, addonId, frameKey = addonId, frameKey, frame, kind
    end
    if not frame then
        return
    end
    if ns.db and ns.db.general and ns.db.general.suiteSkinning == false then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        return
    end
    if not (ns.Theme and type(ns.Theme.GetColor) == "function") then
        return
    end

    local kindUpper = type(kind) == "string" and string.upper(kind) or "WINDOW"

    if type(frame.SetBackdropColor) == "function" then
        local bgKey = (kindUpper == "TOAST" or kindUpper == "HUD") and "panel" or "bg"
        local r, g, b = ns.Theme:GetColor(bgKey)
        local alpha = 0.94
        if type(frame.GetBackdropColor) == "function" then
            local ok, _, _, _, existingA = pcall(frame.GetBackdropColor, frame)
            if ok then
                if ns.SafeNumber then
                    existingA = ns.SafeNumber(existingA, nil)
                elseif type(existingA) ~= "number" then
                    existingA = nil
                end
                if type(existingA) == "number" then
                    alpha = existingA
                end
            end
        end
        pcall(frame.SetBackdropColor, frame, r, g, b, alpha)
    end

    if type(frame.SetBackdropBorderColor) == "function" then
        local borderKey = (kindUpper == "TOAST") and "accent" or "border"
        local br, bg, bb = ns.Theme:GetColor(borderKey)
        pcall(frame.SetBackdropBorderColor, frame, br, bg, bb, 0.92)
    end
end

function SH:ApplySuiteSkin(addonId, frameKey, frame, kind)
    return ApplySuiteSkin(addonId, frameKey, frame, kind)
end

local function SyncClaim(Suite, featureId, enabled, label)
    if enabled then
        if type(Suite.ClaimFeature) == "function" then
            local group = type(Suite.claims) == "table" and Suite.claims[featureId]
            local existing = type(group) == "table" and group["RlyehUI"]
            if not existing or existing.priority ~= 5 or existing.label ~= label then
                Suite:ClaimFeature(featureId, "RlyehUI", 5, label)
            end
        end
    else
        if type(Suite.ReleaseFeature) == "function" then
            Suite:ReleaseFeature(featureId, "RlyehUI")
        end
    end
end

function SH:SyncClaims()
    local Suite = GetSuite()
    if not Suite then
        return
    end

    local qolEnabled = (ns.IsModuleEnabled and ns:IsModuleEnabled("QoL")) and true or false
    local qol = (ns.db and ns.db.qol) or {}
    local ttEnabled = (ns.IsModuleEnabled and ns:IsModuleEnabled("Tooltips")) and true or false
    local tt = (ns.db and ns.db.tooltips) or {}

    SyncClaim(Suite, "merchant.autoRepair", qolEnabled and qol.autoRepair == true, "R'lyeh UI Auto-Repair")
    SyncClaim(Suite, "merchant.autoSellGreys", qolEnabled and qol.autoSellJunk == true, "R'lyeh UI Junk Sacrifice")
    SyncClaim(Suite, "loot.fasterAutoLoot", qolEnabled and qol.fastLoot == true, "R'lyeh UI Fast Loot")
    SyncClaim(Suite, "quest.autoAutomation", qolEnabled and qol.autoQuest == true, "R'lyeh UI Auto-Quest")
    SyncClaim(Suite, "social.autoAcceptGroupInvite", qolEnabled and qol.autoAcceptFriendsGuild == true, "R'lyeh UI Friends/Guild Invite")
    SyncClaim(Suite, "tooltip.altInventory", ttEnabled and tt.showBagCount == true, "R'lyeh UI Owned Count")
    SyncClaim(Suite, "tooltip.vendorPrice", ttEnabled and tt.showVendorPrice == true, "R'lyeh UI Vendor Value")
end

-- SuiteBridge calls hostDesc.getToastAnchor(addonId, originY).
-- Returns topFloor only when originY would overlap R'lyeh UI's TopDataBar;
-- returns nil otherwise so SuiteBridge continues multi-toast lane stacking.
function SH:GetToastAnchor(addonId, originY)
    local topBarEnabled = (ns.IsModuleEnabled and ns:IsModuleEnabled("DataBars")
        and ns.db and ns.db.dataBars and ns.db.dataBars.topBar
        and ns.db.dataBars.topBar.enabled == true) and true or false
    local barHeight = (ns.db and ns.db.dataBars and ns.db.dataBars.topBar
        and tonumber(ns.db.dataBars.topBar.height)) or 22
    local topFloor = topBarEnabled and -(barHeight + 42) or -42

    local baseY = nil
    if type(originY) == "number" then
        baseY = originY
    elseif type(addonId) == "number" then
        baseY = addonId
    end

    if type(baseY) ~= "number" then
        return topFloor
    end
    if baseY > topFloor then
        return topFloor
    end
    return nil
end

function SH:RegisterHost()
    local Suite = GetSuite()
    if not Suite then
        return
    end

    local iconPath = (ns.MediaPath and ns.MediaPath("ElderSign.tga")) or "Interface\\AddOns\\RlyehUI\\Media\\ElderSign.tga"

    if type(Suite.RegisterAddon) == "function" then
        Suite:RegisterAddon("RlyehUI", {
            id = "RlyehUI",
            name = "R'lyeh UI",
            shortLabel = "R'lyeh",
            colorHex = "2dd4bf",
            icon = iconPath,
            version = ns.version or "1.0.0",
            order = 5,
            slash = "/rlyeh",
            toggle = function()
                if ns.ConfigUI and ns.ConfigUI.Toggle then
                    ns.ConfigUI:Toggle()
                end
            end,
            open = function(tab)
                if tab == "hub" and ns.InfoHub and ns.InfoHub.Toggle then
                    ns.InfoHub:Toggle()
                elseif ns.ConfigUI and ns.ConfigUI.ShowTab then
                    ns.ConfigUI:ShowTab(tab)
                elseif ns.ConfigUI and ns.ConfigUI.Toggle then
                    ns.ConfigUI:Toggle()
                end
            end,
            isShown = function()
                if ns.ConfigUI and ns.ConfigUI.IsShown then
                    return ns.ConfigUI:IsShown() and true or false
                end
                local f = _G.RlyehUI_Grimoire
                return (f and f.IsShown and f:IsShown()) and true or false
            end,
            getSummary = function()
                local preset = (ns.Theme and ns.Theme.GetPresetKey and ns.Theme:GetPresetKey()) or "rlyeh"
                local profile = (ns.Profiles and ns.Profiles.GetActiveProfileName and ns.Profiles:GetActiveProfileName()) or "Default"
                return { text = string.format("Theme: %s | %s", tostring(preset), tostring(profile)) }
            end,
        })
    end

    if type(Suite.RegisterUIHost) == "function" then
        local minimapEnabled = (ns.IsModuleEnabled and ns:IsModuleEnabled("Minimap")) and true or false
        local drawerEnabled = (ns.db and ns.db.minimap and ns.db.minimap.buttonDrawer ~= false) and true or false
        Suite:RegisterUIHost({
            id = "RlyehUI",
            name = "R'lyeh UI",
            version = ns.version or "1.0.0",
            theme = GetThemePayload(),
            suppressMinimapButtons = (minimapEnabled and drawerEnabled) and true or false,
            applySkin = ApplySuiteSkin,
            registerMinimapButton = function(addonId, desc)
                if ns.MinimapMod and ns.MinimapMod.RegisterSuiteButton then
                    ns.MinimapMod:RegisterSuiteButton(addonId, desc)
                end
            end,
            getToastAnchor = function(addonId, originY)
                return SH:GetToastAnchor(addonId, originY)
            end,
        })
    end
end

function SH:Init()
    self:SyncClaims()
    self:RegisterHost()
    if initialized then
        return
    end
    initialized = true

    local function RefreshHost()
        SH:SyncClaims()
        SH:RegisterHost()
    end

    if ns.On then
        ns:On("THEME_CHANGED", RefreshHost)
        ns:On("PROFILE_CHANGED", RefreshHost)
        ns:On("CONFIG_REFRESH", RefreshHost)
        ns:On("RLYEH_LOGIN", RefreshHost)
        ns:On("MODULE_TOGGLED", RefreshHost)
    end
end

if ns.RegisterEvent then
    ns:RegisterEvent("PLAYER_LOGIN", function()
        if not initialized then
            SH:Init()
        end
    end)
end
