local addonName, ns = ...

ns.addonName = addonName
ns.title = "R'lyeh UI"
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")) or "1.0.0"

ns.errors = {}
ns.modules = {}
ns.moduleOrder = {}
ns.moduleStates = {}

local eventHandlers = {}
local internalListeners = {}
local combatQueue = {}
local combatOrder = {}
local unitEventFrame = nil
local unitHandlers = {}

-- Capability detection (never infer combat rules from WOW_PROJECT_ID == 1 alone)
ns.Env = {
    projectId = WOW_PROJECT_ID,
    isForever = (WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT) and true or false,
    build = (GetBuildInfo and select(2, GetBuildInfo())) or "?",
    interfaceVersion = (GetBuildInfo and select(4, GetBuildInfo())) or 0,
    hasSecrets = type(issecretvalue) == "function",
    hasC_Spell = type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function",
    hasC_Item = type(C_Item) == "table" and type(C_Item.GetItemInfo) == "function",
    hasC_Container = type(C_Container) == "table" and type(C_Container.GetContainerNumSlots) == "function",
    hasGameRules = type(C_GameRules) == "table" and type(C_GameRules.GetForeverExperiencePreset) == "function",
    hasTooltipProcessor = type(TooltipDataProcessor) == "table" and type(TooltipDataProcessor.AddTooltipPostCall) == "function",
    hasUnitHealthPercent = type(UnitHealthPercent) == "function",
    hasUnitPowerPercent = type(UnitPowerPercent) == "function",
    hasCurveScale100 = type(CurveConstants) == "table" and CurveConstants.ScaleTo100 ~= nil,
    hasAbbreviateNumbers = type(AbbreviateNumbers) == "function",
    hasSettingsAPI = type(Settings) == "table" and type(Settings.RegisterCanvasLayoutCategory) == "function",
    hasAuraContainer = type(C_AuraContainerUtil) == "table" or type(AuraContainerSortMethod) == "table",
}

function ns.MediaPath(file)
    return "Interface\\AddOns\\" .. addonName .. "\\Media\\" .. file
end

-- Secret-value guards (WoW Forever / Midnight 12.1.5 compliance)
function ns.IsSecret(val)
    if type(issecretvalue) ~= "function" then
        return false
    end
    return issecretvalue(val) and true or false
end

function ns.SafeString(val, fallback)
    if val == nil or ns.IsSecret(val) then
        return fallback
    end
    return tostring(val)
end

function ns.SafeNumber(val, fallback)
    if val == nil or ns.IsSecret(val) then
        return fallback
    end
    local n = tonumber(val)
    if n == nil then
        return fallback
    end
    return n
end

function ns.SafeBool(val, fallback)
    if val == nil or ns.IsSecret(val) then
        return fallback
    end
    return val and true or false
end

function ns.Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function ns.FormatNumber(n, mode)
    if n == nil or ns.IsSecret(n) then
        return nil
    end
    local num = tonumber(n)
    if not num then
        return nil
    end
    if mode == "full" then
        local s = tostring(math.floor(num + 0.5))
        local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
        return formatted
    end
    local absn = math.abs(num)
    if absn >= 1000000 then
        return string.format("%.2fM", num / 1000000)
    elseif absn >= 10000 then
        return string.format("%.1fK", num / 1000)
    elseif absn >= 1000 then
        return string.format("%.2fK", num / 1000)
    end
    return tostring(math.floor(num + 0.5))
end

function ns.FormatMoney(copper)
    if copper == nil or ns.IsSecret(copper) then
        return "|cff94a3b8--g|r"
    end
    local total = math.max(0, math.floor(tonumber(copper) or 0))
    local g = math.floor(total / 10000)
    local s = math.floor((total % 10000) / 100)
    local c = total % 100
    if g > 0 then
        return string.format("|cffffd700%dg|r |cffc7c7cf%02ds|r |cffeda55f%02dc|r", g, s, c)
    elseif s > 0 then
        return string.format("|cffc7c7cf%ds|r |cffeda55f%02dc|r", s, c)
    else
        return string.format("|cffeda55f%dc|r", c)
    end
end

function ns.FormatDuration(sec)
    local s = ns.SafeNumber(sec, 0)
    if s < 0 then s = 0 end
    if s >= 3600 then
        return string.format("%dh %dm", math.floor(s / 3600), math.floor((s % 3600) / 60))
    elseif s >= 60 then
        return string.format("%d:%02d", math.floor(s / 60), math.floor(s % 60))
    elseif s >= 10 then
        return string.format("%.0fs", s)
    end
    return string.format("%.1fs", s)
end

-- Secret-safe StatusBar & FontString helpers
function ns.SetSecretSafeBar(bar, cur, maxv)
    if not bar then return end
    if maxv == nil or cur == nil then
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0)
        return
    end
    bar:SetMinMaxValues(0, maxv)
    bar:SetValue(cur)
end

function ns.SetSecretSafeUnitText(fs, unit, mode, isPower)
    if not fs then return end
    if mode == "none" then
        fs:SetText("")
        return
    end
    local cur = isPower and UnitPower(unit) or UnitHealth(unit)
    local maxv = isPower and UnitPowerMax(unit) or UnitHealthMax(unit)
    if cur == nil or maxv == nil then
        fs:SetText("")
        return
    end

    if not ns.IsSecret(cur) and not ns.IsSecret(maxv) and type(cur) == "number" and type(maxv) == "number" then
        local curStr = ns.FormatNumber(cur, "short") or "0"
        local maxStr = ns.FormatNumber(maxv, "short") or "0"
        local pct = (maxv > 0) and math.floor((cur / maxv) * 100 + 0.5) or 0
        if mode == "cur" then
            fs:SetText(curStr)
        elseif mode == "pct" then
            fs:SetText(pct .. "%")
        elseif mode == "curpct" then
            fs:SetText(string.format("%s (%d%%)", curStr, pct))
        elseif mode == "curmax" then
            fs:SetText(string.format("%s / %s", curStr, maxStr))
        else -- "curmaxpct"
            fs:SetText(string.format("%s / %s (%d%%)", curStr, maxStr, pct))
        end
        return
    end

    -- Secret path: NEVER do arithmetic or string concatenation on secret values; pass directly to C FontString formatting
    if mode == "pct" then
        if not isPower and ns.Env.hasUnitHealthPercent then
            local ok, p
            if ns.Env.hasCurveScale100 then
                ok, p = pcall(UnitHealthPercent, unit, true, CurveConstants.ScaleTo100)
            else
                ok, p = pcall(UnitHealthPercent, unit)
            end
            if ok and p ~= nil then
                fs:SetFormattedText("%.0f%%", p)
                return
            end
        elseif isPower and ns.Env.hasUnitPowerPercent then
            local ok, p
            if ns.Env.hasCurveScale100 then
                ok, p = pcall(UnitPowerPercent, unit, nil, true, CurveConstants.ScaleTo100)
            else
                ok, p = pcall(UnitPowerPercent, unit)
            end
            if ok and p ~= nil then
                fs:SetFormattedText("%.0f%%", p)
                return
            end
        end
        fs:SetFormattedText("%s", cur)
    elseif mode == "curmax" or mode == "curmaxpct" then
        fs:SetFormattedText("%s / %s", cur, maxv)
    else
        fs:SetFormattedText("%s", cur)
    end
end

-- Error & logging helpers
local function RecordError(moduleId, phase, err)
    local msg = tostring(err or "unknown error")
    table.insert(ns.errors, {
        time = (date and date("%H:%M:%S")) or "00:00:00",
        module = tostring(moduleId or "Core"),
        phase = tostring(phase or "run"),
        err = msg,
    })
    if #ns.errors > 50 then
        table.remove(ns.errors, 1)
    end
end

function ns.LogError(moduleId, phase, err)
    RecordError(moduleId, phase, err)
end

function ns.SafeCall(moduleId, phase, fn, ...)
    if type(fn) ~= "function" then return true end
    local argc = select("#", ...)
    local args = { ... }
    local ok, res = xpcall(function()
        return fn(unpack(args, 1, argc))
    end, function(e)
        if debugstack then
            return tostring(e) .. "\n" .. debugstack(2, 4, 4)
        end
        return tostring(e)
    end)
    if not ok then
        RecordError(moduleId, phase, res)
    end
    return ok, res
end

function ns:Print(msg)
    local hex = "2dd4bf"
    if ns.Theme and ns.Theme.GetHex then
        hex = ns.Theme:GetHex("accent")
    end
    local out = string.format("|cff%s[R'lyeh]|r %s", hex, tostring(msg or ""))
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(out, 0.90, 0.94, 0.95)
    else
        print(out)
    end
end

function ns:PrintErrors()
    if #ns.errors == 0 then
        ns:Print("The stars are right: 0 errors recorded.")
        return
    end
    ns:Print(string.format("%d error(s) recorded:", #ns.errors))
    for i, e in ipairs(ns.errors) do
        ns:Print(string.format("[%s] %s (%s): %s", e.time, e.module, e.phase, e.err))
    end
end

-- Combat Lockdown Deferral Queue
function ns.DeferCombat(key, fn)
    if type(fn) ~= "function" then return end
    if InCombatLockdown and InCombatLockdown() then
        local k = tostring(key or ("fn_" .. tostring(fn)))
        if combatQueue[k] == nil then
            table.insert(combatOrder, k)
        end
        combatQueue[k] = fn
        return true
    end
    ns.SafeCall("CombatQueue", "immediate", fn)
    return false
end

local function FlushCombatQueue()
    if InCombatLockdown and InCombatLockdown() then return end
    if #combatOrder == 0 then return end
    local order = {}
    local funcs = {}
    for i = 1, #combatOrder do
        local k = combatOrder[i]
        order[i] = k
        funcs[k] = combatQueue[k]
    end
    wipe(combatOrder)
    wipe(combatQueue)
    for i = 1, #order do
        local fn = funcs[order[i]]
        if fn then
            ns.SafeCall("CombatQueue", order[i], fn)
        end
    end
end

-- Internal Pub/Sub Bus
function ns:On(msg, fn)
    if not internalListeners[msg] then
        internalListeners[msg] = {}
    end
    table.insert(internalListeners[msg], fn)
end

function ns:Fire(msg, ...)
    local list = internalListeners[msg]
    if not list then return end
    for i = 1, #list do
        ns.SafeCall("Bus", msg, list[i], ...)
    end
end

-- Single Event Dispatcher Frame
local eventFrame = CreateFrame("Frame", "RlyehUI_EventFrame", UIParent)

function ns:RegisterEvent(event, handler)
    if not eventHandlers[event] then
        eventHandlers[event] = {}
        pcall(function() eventFrame:RegisterEvent(event) end)
    end
    table.insert(eventHandlers[event], handler)
end

function ns:UnregisterEvent(event, handler)
    local list = eventHandlers[event]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i] == handler then
            table.remove(list, i)
        end
    end
    if #list == 0 then
        eventHandlers[event] = nil
        pcall(function() eventFrame:UnregisterEvent(event) end)
    end
end

function ns:RegisterUnitEvent(event, unit1, unit2, handler)
    local f = CreateFrame("Frame", nil, UIParent)
    local ok
    if unit2 then
        ok = pcall(function() f:RegisterUnitEvent(event, unit1, unit2) end)
    else
        ok = pcall(function() f:RegisterUnitEvent(event, unit1) end)
    end
    if not ok then
        ns:RegisterEvent(event, handler)
        return f
    end
    f:SetScript("OnEvent", function(_, ev, ...)
        ns.SafeCall("UnitEvent", ev, handler, ev, ...)
    end)
    table.insert(unitHandlers, f)
    return f
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = eventHandlers[event]
    if not list then return end
    for i = 1, #list do
        ns.SafeCall("Event", event, list[i], event, ...)
    end
end)

-- Guarded Module Registry
function ns:RegisterModule(id, meta, mod)
    if ns.modules[id] then return end
    ns.modules[id] = {
        id = id,
        title = (meta and meta.title) or id,
        desc = (meta and meta.desc) or "",
        order = (meta and meta.order) or 50,
        defaultEnabled = (meta and meta.defaultEnabled ~= false),
        mod = mod,
    }
    table.insert(ns.moduleOrder, id)
end

function ns:IsModuleEnabled(id)
    if ns.db and ns.db.modules and ns.db.modules[id] ~= nil then
        return ns.db.modules[id] and true or false
    end
    local entry = ns.modules[id]
    return entry and entry.defaultEnabled or false
end

function ns:SetModuleEnabled(id, enabled)
    local entry = ns.modules[id]
    if not entry then return end
    if ns.db then
        ns.db.modules = ns.db.modules or {}
        ns.db.modules[id] = enabled and true or false
    end
    local state = ns.moduleStates[id]
    if not state then
        state = { initialized = false, enabled = false }
        ns.moduleStates[id] = state
    end
    if enabled then
        if not state.initialized and entry.mod.Init then
            local ok = ns.SafeCall(id, "Init", entry.mod.Init, entry.mod)
            state.initialized = ok
        end
        if not state.enabled and entry.mod.Enable then
            local ok = ns.SafeCall(id, "Enable", entry.mod.Enable, entry.mod)
            state.enabled = ok
        else
            state.enabled = true
        end
        if entry.mod.Apply then
            ns.SafeCall(id, "Apply", entry.mod.Apply, entry.mod)
        end
    else
        if state.enabled and entry.mod.Disable then
            ns.SafeCall(id, "Disable", entry.mod.Disable, entry.mod)
        end
        state.enabled = false
    end
    ns:Fire("MODULE_TOGGLED", id, enabled)
end

function ns:InitModules()
    table.sort(ns.moduleOrder, function(a, b)
        return (ns.modules[a].order or 50) < (ns.modules[b].order or 50)
    end)
    for _, id in ipairs(ns.moduleOrder) do
        local entry = ns.modules[id]
        local enabled = ns:IsModuleEnabled(id)
        local state = { initialized = false, enabled = false }
        ns.moduleStates[id] = state
        if entry.mod.Init then
            state.initialized = ns.SafeCall(id, "Init", entry.mod.Init, entry.mod)
        else
            state.initialized = true
        end
        if enabled then
            if entry.mod.Enable then
                state.enabled = ns.SafeCall(id, "Enable", entry.mod.Enable, entry.mod)
            else
                state.enabled = true
            end
            if entry.mod.Apply then
                ns.SafeCall(id, "Apply", entry.mod.Apply, entry.mod)
            end
        end
    end
end

function ns:RefreshAll()
    for _, id in ipairs(ns.moduleOrder) do
        local entry = ns.modules[id]
        local state = ns.moduleStates[id]
        if state and state.enabled and entry.mod.Apply then
            ns.SafeCall(id, "Apply", entry.mod.Apply, entry.mod)
        end
    end
    if ns.SuiteHost and ns.SuiteHost.SyncClaims then
        ns.SafeCall("SuiteHost", "SyncClaims", ns.SuiteHost.SyncClaims, ns.SuiteHost)
    end
    ns:Fire("CONFIG_REFRESH")
end

-- Diagnostic Probe (WoW Forever 16001)
function ns:RunProbe()
    local e = ns.Env
    ns:Print(string.format("Version %s | Build %s | Interface %s | ProjectID %s (%s)",
        tostring(ns.version),
        ns.SafeString(e.build, "?"),
        ns.SafeString(e.interfaceVersion, "?"),
        ns.SafeString(e.projectId, "?"),
        e.isForever and "WoW Forever / Camelot" or "Mainline/Other"
    ))
    ns:Print(string.format("APIs: Secrets=%s AuraContainer=%s C_Spell=%s C_Item=%s C_Container=%s TooltipProc=%s GameRules=%s Settings=%s",
        tostring(e.hasSecrets), tostring(e.hasAuraContainer), tostring(e.hasC_Spell), tostring(e.hasC_Item),
        tostring(e.hasC_Container), tostring(e.hasTooltipProcessor),
        tostring(e.hasGameRules), tostring(e.hasSettingsAPI)
    ))
    if e.hasGameRules and C_GameRules.IsHardcoreActive then
        local hc = ns.SafeBool(C_GameRules.IsHardcoreActive(), false)
        local preset = C_GameRules.GetForeverExperiencePreset and C_GameRules.GetForeverExperiencePreset()
        local presetName = "Unknown"
        if Enum and Enum.ForeverExperiencePreset then
            if preset == Enum.ForeverExperiencePreset.Classic then presetName = "Classic"
            elseif preset == Enum.ForeverExperiencePreset.Enhanced then presetName = "Enhanced" end
        end
        ns:Print(string.format("Forever Ruleset: Hardcore=%s | Preset=%s | Errors=%d",
            tostring(hc), presetName, #ns.errors))
    end
    local h = UnitHealth and UnitHealth("player")
    ns:Print("UnitHealth('player') secret status: " .. (ns.IsSecret(h) and "SEALED (secret-safe mode active)" or "OPEN"))
end

-- Lifecycle Bootstrapping
ns:RegisterEvent("ADDON_LOADED", function(_, loaded)
    if loaded ~= addonName then return end
    if ns.Profiles and ns.Profiles.Load then
        ns.SafeCall("Profiles", "Load", ns.Profiles.Load, ns.Profiles)
    end
    if ns.InitModules then
        ns:InitModules()
    end
    if ns.SuiteHost and ns.SuiteHost.Init then
        ns.SafeCall("SuiteHost", "Init", ns.SuiteHost.Init, ns.SuiteHost)
    end
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
    ns.sessionStart = GetTime and GetTime() or 0
    ns.sessionStartXP = UnitXP and UnitXP("player") or 0
    ns.sessionGainedXP = 0
    ns.sessionStartGold = GetMoney and ns.SafeNumber(GetMoney(), 0) or 0
    ns:Fire("RLYEH_LOGIN")
    if ns.db and ns.db.general and ns.db.general.loginBanner ~= false then
        local name = ns.SafeString(UnitName and UnitName("player"), "Cultist")
        ns:Print(string.format("Ph'nglui mglw'nafh Cthulhu R'lyeh... Welcome, %s. Type |cff2dd4bf/rlyeh|r for the Eldritch Grimoire.", name))
    end
end)

ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    FlushCombatQueue()
    ns:Fire("COMBAT_STATE", false)
end)

ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
    if ns.Mover and ns.Mover.IsUnlocked and ns.Mover:IsUnlocked() then
        ns.Mover:Lock()
        ns:Print("Astral Unlock Mode sealed upon entering combat.")
    end
    ns:Fire("COMBAT_STATE", true)
end)

-- Slash Commands
local function HandleSlash(msg)
    local raw = tostring(msg or ""):match("^%s*(.-)%s*$")
    local cmd, arg = raw:match("^(%S+)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "" or cmd == "config" or cmd == "options" or cmd == "grimoire" then
        if ns.ConfigUI and ns.ConfigUI.Toggle then
            ns.ConfigUI:Toggle()
        else
            ns:Print("Grimoire module is disabled or unavailable.")
        end
    elseif cmd == "move" or cmd == "unlock" then
        if ns.Mover then ns.Mover:Toggle() end
    elseif cmd == "lock" then
        if ns.Mover then ns.Mover:Lock() end
    elseif cmd == "hub" or cmd == "info" then
        if ns.InfoHub and ns.InfoHub.Toggle then
            ns.InfoHub:Toggle()
        end
    elseif cmd == "keys" or cmd == "bind" or cmd == "kb" then
        local ab = ns.modules.ActionBars and ns.modules.ActionBars.mod
        if ab and ab.ToggleKeybindMode then
            ab:ToggleKeybindMode()
        end
    elseif cmd == "theme" then
        if arg ~= "" and ns.Theme and ns.Theme.ApplyTheme then
            if ns.Theme:ApplyTheme(arg:lower()) then
                ns:Print("Switched Mythos theme to |cff2dd4bf" .. arg:lower() .. "|r.")
            else
                ns:Print("Unknown theme. Try: rlyeh, carcosa, nyarlathotep, innsmouth, azathoth")
            end
        else
            ns:Print("Usage: /rlyeh theme <rlyeh|carcosa|nyarlathotep|innsmouth|azathoth>")
        end
    elseif cmd == "probe" then
        ns:RunProbe()
    elseif cmd == "errors" then
        ns:PrintErrors()
    elseif cmd == "reset" then
        if arg == "confirm" and ns.Profiles then
            ns.Profiles:ResetProfile()
            ns:Print("Active profile restored to defaults.")
        else
            ns:Print("Type |cfff43f5e/rlyeh reset confirm|r to reset the current profile.")
        end
    elseif cmd == "help" then
        ns:Print("Commands:")
        ns:Print("  /rlyeh - Open Eldritch Grimoire settings")
        ns:Print("  /rlyeh move - Toggle Astral Unlock Mode (drag & snap frames)")
        ns:Print("  /rlyeh hub - Open Necronomicon Info Hub")
        ns:Print("  /rlyeh keys - Toggle Quick Hover-Bind mode")
        ns:Print("  /rlyeh theme <name> - Switch Mythos theme")
        ns:Print("  /rlyeh probe - Inspect WoW Forever APIs & secret flags")
        ns:Print("  /rlyeh errors - Show internal module error log")
    else
        if ns.ConfigUI and ns.ConfigUI.Toggle then
            ns.ConfigUI:Toggle()
        end
    end
end

SLASH_RLYEHUI1 = "/rlyeh"
SLASH_RLYEHUI2 = "/cthulhu"
SLASH_RLYEHUI3 = "/cui"
SLASH_RLYEHUI4 = "/rui"
SlashCmdList["RLYEHUI"] = HandleSlash

-- Addon Compartment Callbacks (must be real globals named in TOC)
function RlyehUI_OnCompartmentClick(_, buttonName)
    if buttonName == "RightButton" then
        if ns.InfoHub and ns.InfoHub.Toggle then
            ns.InfoHub:Toggle()
        end
    elseif IsShiftKeyDown and IsShiftKeyDown() then
        if ns.Mover then ns.Mover:Toggle() end
    else
        if ns.ConfigUI and ns.ConfigUI.Toggle then
            ns.ConfigUI:Toggle()
        end
    end
end

function RlyehUI_OnCompartmentEnter(_, owner)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine("R'lyeh UI", 0.18, 0.83, 0.75)
    GameTooltip:AddLine("Version " .. tostring(ns.version), 0.7, 0.75, 0.78)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-Click: Open Eldritch Grimoire (/rlyeh)", 0.9, 0.9, 0.9)
    GameTooltip:AddLine("Right-Click: Open Necronomicon Info Hub", 0.9, 0.9, 0.9)
    GameTooltip:AddLine("Shift+Click: Toggle Astral Unlock Mode", 0.9, 0.9, 0.9)
    GameTooltip:Show()
end

function RlyehUI_OnCompartmentLeave()
    if GameTooltip then GameTooltip:Hide() end
end
