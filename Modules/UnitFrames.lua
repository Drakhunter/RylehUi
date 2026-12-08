local addonName, ns = ...

local UF = {}
ns.UnitFrames = UF

local UNIT_LIST = {
    { unit = "player", key = "player", moverId = "PlayerFrame", label = "Player Unit Frame" },
    { unit = "target", key = "target", moverId = "TargetFrame", label = "Target Unit Frame" },
    { unit = "targettarget", key = "targettarget", moverId = "TargetTargetFrame", label = "Target of Target" },
    { unit = "pet", key = "pet", moverId = "PetFrame", label = "Pet Unit Frame" },
    { unit = "focus", key = "focus", moverId = "FocusFrame", label = "Focus Unit Frame" },
}

local frames = {}
local vignetteFrame = nil
local watcherFrame = nil
local blizzardHidden = false
local portraitTimers = {}
local blizzAlphaHooked = setmetatable({}, { __mode = "k" })
local origBlizzMouse = setmetatable({}, { __mode = "k" })
local applyingBlizzAlpha = false
local editModeCallbackRegistered = false

local POWER_FALLBACK = {
    [0] = { 0.22, 0.65, 0.95 }, -- Mana
    [1] = { 0.88, 0.22, 0.25 }, -- Rage
    [2] = { 0.95, 0.55, 0.18 }, -- Focus
    [3] = { 0.96, 0.85, 0.25 }, -- Energy
}

local function GetPowerColor(unit)
    local pType, pToken = UnitPowerType(unit)
    if pToken and not ns.IsSecret(pToken) and PowerBarColor and PowerBarColor[pToken] then
        local c = PowerBarColor[pToken]
        return c.r, c.g, c.b
    end
    local idx = ns.SafeNumber(pType, 0)
    local fb = POWER_FALLBACK[idx]
    if fb then return fb[1], fb[2], fb[3] end
    return ns.Theme:GetColor("mana")
end

local function SetMouseDisabledSaved(target, disable)
    if not target then return end
    if disable then
        if not origBlizzMouse[target] then
            local me, mc, mm = true, true, true
            if target.IsMouseEnabled then
                local ok, v = pcall(target.IsMouseEnabled, target)
                if ok and type(v) == "boolean" then me = v end
            end
            if target.IsMouseClickEnabled then
                local ok, v = pcall(target.IsMouseClickEnabled, target)
                if ok and type(v) == "boolean" then mc = v end
            end
            if target.IsMouseMotionEnabled then
                local ok, v = pcall(target.IsMouseMotionEnabled, target)
                if ok and type(v) == "boolean" then mm = v end
            end
            origBlizzMouse[target] = { mouse = me, click = mc, motion = mm }
        end
        if target.EnableMouse then pcall(target.EnableMouse, target, false) end
        if target.SetMouseClickEnabled then pcall(target.SetMouseClickEnabled, target, false) end
        if target.SetMouseMotionEnabled then pcall(target.SetMouseMotionEnabled, target, false) end
    else
        local orig = origBlizzMouse[target]
        if orig then
            if target.EnableMouse then pcall(target.EnableMouse, target, orig.mouse) end
            if target.SetMouseClickEnabled then pcall(target.SetMouseClickEnabled, target, orig.click) end
            if target.SetMouseMotionEnabled then pcall(target.SetMouseMotionEnabled, target, orig.motion) end
        end
    end
end

local function EnsureBlizzAlphaHook(f)
    if not f or blizzAlphaHooked[f] or type(hooksecurefunc) ~= "function" or type(f.SetAlpha) ~= "function" then
        return
    end
    blizzAlphaHooked[f] = true
    hooksecurefunc(f, "SetAlpha", function(self, alpha)
        if applyingBlizzAlpha or not blizzardHidden then return end
        if EditModeManagerFrame and EditModeManagerFrame.IsShown and EditModeManagerFrame:IsShown() then return end
        if type(alpha) == "number" and not ns.IsSecret(alpha) and alpha > 0 then
            applyingBlizzAlpha = true
            pcall(self.SetAlpha, self, 0)
            applyingBlizzAlpha = false
        end
    end)
end

local function SetBlizzardFramesHidden(hide)
    local blizz = {
        PlayerFrame,
        TargetFrame,
        FocusFrame,
        PetFrame,
    }
    ns.DeferCombat("UF_BlizzHide", function()
        blizzardHidden = hide and true or false
        for i = 1, #blizz do
            local f = blizz[i]
            if f then
                if blizzardHidden then
                    EnsureBlizzAlphaHook(f)
                    applyingBlizzAlpha = true
                    if f.SetAlpha then pcall(f.SetAlpha, f, 0) end
                    applyingBlizzAlpha = false
                    SetMouseDisabledSaved(f, true)
                    SetMouseDisabledSaved(f.healthbar, true)
                    SetMouseDisabledSaved(f.manabar, true)
                else
                    applyingBlizzAlpha = true
                    if f.SetAlpha then pcall(f.SetAlpha, f, 1) end
                    applyingBlizzAlpha = false
                    SetMouseDisabledSaved(f, false)
                    SetMouseDisabledSaved(f.healthbar, false)
                    SetMouseDisabledSaved(f.manabar, false)
                end
            end
        end
    end)
end

local function UpdateComboPips(f)
    if not f or not f.pips then return end
    local cfg = ns.db and ns.db.unitFrames
    if not (cfg and cfg.showClassResources) then
        f.pipHolder:Hide()
        return
    end
    local cp = 0
    if UnitPower and Enum and Enum.PowerType and Enum.PowerType.ComboPoints then
        cp = ns.SafeNumber(UnitPower("player", Enum.PowerType.ComboPoints), 0)
    elseif GetComboPoints then
        cp = ns.SafeNumber(GetComboPoints("player", "target"), 0)
    end
    local maxCp = 5
    if UnitPowerMax and Enum and Enum.PowerType and Enum.PowerType.ComboPoints then
        maxCp = ns.Clamp(ns.SafeNumber(UnitPowerMax("player", Enum.PowerType.ComboPoints), 5), 0, 8)
    end
    if maxCp <= 0 then
        f.pipHolder:Hide()
        return
    end
    f.pipHolder:Show()
    local ar, ag, ab = ns.Theme:GetColor("accent")
    local br, bg, bb = ns.Theme:GetColor("panel")
    for i = 1, 5 do
        local pip = f.pips[i]
        if i <= maxCp then
            pip:Show()
            if i <= cp then
                pip:SetBackdropColor(ar, ag, ab, 1)
            else
                pip:SetBackdropColor(br, bg, bb, 0.9)
            end
        else
            pip:Hide()
        end
    end
end

local function RefreshPortrait(f, unit)
    if not f or not f.portrait then return end
    local cfg = ns.db and ns.db.unitFrames
    if not (cfg and cfg.showPortraits and ns:IsModuleEnabled("UnitFrames")) then return end
    local u = unit or f.unit
    if not u then return end
    if u ~= "player" and UnitExists and not ns.SafeBool(UnitExists(u), true) then return end

    local pm = f.portrait
    pcall(function()
        if pm.ClearModel then pm:ClearModel() end
        if pm.SetUnit then pm:SetUnit(u) end
        if pm.SetCamera then pm:SetCamera(0) end
        if pm.SetPortraitZoom then pm:SetPortraitZoom(1) end
        if pm.SetAlpha then pm:SetAlpha(1) end
    end)
end

local function SchedulePortraitRefresh(unit)
    if not (C_Timer and C_Timer.After) then return end
    local key = unit or "__all__"
    portraitTimers[key] = (portraitTimers[key] or 0) + 1
    local token = portraitTimers[key]
    C_Timer.After(0.2, function()
        if portraitTimers[key] ~= token then return end
        if not ns:IsModuleEnabled("UnitFrames") then return end
        if unit then
            local f = frames[unit]
            if f and f.portrait and f:IsShown() then
                RefreshPortrait(f, unit)
            end
        else
            for _, sp in ipairs(UNIT_LIST) do
                local f = frames[sp.unit]
                if f and f.portrait and f:IsShown() then
                    RefreshPortrait(f, sp.unit)
                end
            end
        end
    end)
end

function UF:UpdateUnit(unit)
    local f = frames[unit]
    if not f then return end
    local cfg = ns.db and ns.db.unitFrames
    local ucfg = cfg and cfg[f.key]
    if not (cfg and ucfg and ucfg.enabled) then return end

    local exists = true
    if unit ~= "player" and UnitExists then
        exists = ns.SafeBool(UnitExists(unit), true)
    end
    if not exists then return end

    local tex = ns.Theme:GetBarTexture()
    f.hpBar:SetStatusBarTexture(tex)
    f.mpBar:SetStatusBarTexture(tex)

    -- Secret-safe health & power bar updates
    local hpCur = UnitHealth and UnitHealth(unit)
    local hpMax = UnitHealthMax and UnitHealthMax(unit)
    ns.SetSecretSafeBar(f.hpBar, hpCur, hpMax)

    local mpCur = UnitPower and UnitPower(unit)
    local mpMax = UnitPowerMax and UnitPowerMax(unit)
    ns.SetSecretSafeBar(f.mpBar, mpCur, mpMax)

    -- Health Color
    local hr, hg, hb
    local isPlayer = UnitIsPlayer and ns.SafeBool(UnitIsPlayer(unit), false)
    if isPlayer and cfg.colorByClass then
        local _, cls = UnitClass(unit)
        hr, hg, hb = ns.GetClassColor(cls)
    elseif not isPlayer and cfg.colorByReaction then
        hr, hg, hb = ns.GetReactionColor(unit)
    else
        hr, hg, hb = ns.Theme:GetColor("accent")
    end
    f.hpBar:SetStatusBarColor(hr, hg, hb, 1)

    local pr, pg, pb = GetPowerColor(unit)
    f.mpBar:SetStatusBarColor(pr, pg, pb, 1)

    -- Text (secret-safe)
    ns.SetSecretSafeUnitText(f.hpText, unit, ucfg.textMode or "curpct", false)

    if ucfg.showName then
        local name = ns.SafeString(UnitName and UnitName(unit), (unit == "player" and "Cultist" or "Eldritch Entity"))
        f.nameText:SetText(name)
        f.nameText:Show()
    else
        f.nameText:Hide()
    end

    if ucfg.showLevel then
        local lvl = UnitLevel and ns.SafeNumber(UnitLevel(unit), nil)
        local classif = UnitClassification and ns.SafeString(UnitClassification(unit), "normal") or "normal"
        local suffix = ""
        if classif == "worldboss" then suffix = " Boss"
        elseif classif == "rareelite" then suffix = "+R"
        elseif classif == "elite" then suffix = "+"
        elseif classif == "rare" then suffix = "R" end
        if lvl and lvl < 0 then
            f.levelText:SetText("??" .. suffix)
        elseif lvl then
            f.levelText:SetText(tostring(lvl) .. suffix)
        else
            f.levelText:SetText("")
        end
        f.levelText:Show()
    else
        f.levelText:Hide()
    end

    -- 3D Portrait
    if f.portraitHolder then
        if cfg.showPortraits and f.portrait then
            local wasHidden = not f.portraitHolder:IsShown()
            f.portraitHolder:Show()
            if wasHidden or not f._portraitLoaded then
                RefreshPortrait(f, unit)
                f._portraitLoaded = true
            end
        else
            f.portraitHolder:Hide()
            f._portraitLoaded = false
        end
    end

    -- Combat / Resting / Threat / Raid Target / Pet Happiness
    if f.combatEye then
        local onlyPT = (cfg.combatEyeOnlyPlayerTarget ~= false)
        local allowedUnit = (not onlyPT) or (unit == "player" or unit == "target")
        local inCombat = (unit == "player" and InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat(unit), false))
        if cfg.showCombatEye and allowedUnit and inCombat then
            local dr, dg, db = ns.Theme:GetColor("danger")
            f.combatEye:SetVertexColor(dr, dg, db, 1)
            f.combatEye:Show()
        else
            f.combatEye:Hide()
        end
    end

    if f.restingText and unit == "player" then
        if IsResting and ns.SafeBool(IsResting(), false) then
            local ar, ag, ab = ns.Theme:GetColor("accent")
            f.restingText:SetTextColor(ar, ag, ab)
            f.restingText:SetText("zZz")
            f.restingText:Show()
        else
            f.restingText:Hide()
        end
    end

    if f.raidIcon and GetRaidTargetIndex then
        local rt = ns.SafeNumber(GetRaidTargetIndex(unit), nil)
        if rt and rt >= 1 and rt <= 8 and SetRaidTargetIconTexture then
            SetRaidTargetIconTexture(f.raidIcon, rt)
            f.raidIcon:Show()
        else
            f.raidIcon:Hide()
        end
    end

    if f.petHappy and unit == "pet" then
        if cfg.showPetHappiness and GetPetHappiness then
            local hap = ns.SafeNumber(GetPetHappiness(), nil)
            if hap == 3 then
                f.petHappy:SetText("Ecstatic")
                f.petHappy:SetTextColor(0.20, 0.85, 0.55)
                f.petHappy:Show()
            elseif hap == 2 then
                f.petHappy:SetText("Content")
                f.petHappy:SetTextColor(0.95, 0.72, 0.15)
                f.petHappy:Show()
            elseif hap == 1 then
                f.petHappy:SetText("Furious")
                f.petHappy:SetTextColor(0.95, 0.25, 0.35)
                f.petHappy:Show()
            else
                f.petHappy:Hide()
            end
        else
            f.petHappy:Hide()
        end
    end

    if cfg.showThreatGlow and UnitThreatSituation then
        local threat = ns.SafeNumber(UnitThreatSituation("player", unit == "player" and nil or unit), 0)
        if threat >= 2 then
            local dr, dg, db = ns.Theme:GetColor("danger")
            if f.SetBackdropBorderColor then f:SetBackdropBorderColor(dr, dg, db, 1) end
        else
            local br, bg, bb, ba = ns.Theme:GetColor("border")
            if f.SetBackdropBorderColor then f:SetBackdropBorderColor(br, bg, bb, ba) end
        end
    end

    if unit == "player" then
        UpdateComboPips(f)
    end
end

local function UpdateSanityVignette(forceInCombat)
    if not vignetteFrame then return end
    local cfg = ns.db and ns.db.unitFrames
    if not (cfg and cfg.sanityVignette and ns:IsModuleEnabled("UnitFrames")) then
        vignetteFrame:Hide()
        return
    end
    vignetteFrame:Show()
    local inCombat
    if forceInCombat ~= nil then
        inCombat = forceInCombat and true or false
    else
        inCombat = ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player"), false))) and true or false
    end
    local baseAlpha = cfg.sanityVignetteAlpha or 0.45
    local lowHp = false
    local cur = UnitHealth and UnitHealth("player")
    local maxv = UnitHealthMax and UnitHealthMax("player")
    if cur ~= nil and maxv ~= nil and not ns.IsSecret(cur) and not ns.IsSecret(maxv) and maxv > 0 then
        if (cur / maxv) < 0.35 then lowHp = true end
    end
    if lowHp then
        local r, g, b = ns.Theme:GetColor("danger")
        vignetteFrame.tex:SetVertexColor(r, g, b, math.min(0.85, baseAlpha + 0.25))
    elseif inCombat then
        local r, g, b = ns.Theme:GetColor("accent")
        vignetteFrame.tex:SetVertexColor(r, g, b, baseAlpha)
    else
        local r, g, b = ns.Theme:GetColor("accent")
        vignetteFrame.tex:SetVertexColor(r, g, b, baseAlpha * 0.35)
    end
end

function UF:UpdateFade(forceInCombat)
    local cfg = ns.db and ns.db.unitFrames
    if not cfg then return end
    local mode = cfg.fadeMode or "always"
    local fadeA = cfg.fadeAlpha or 0.35
    local inCombat
    if forceInCombat ~= nil then
        inCombat = forceInCombat and true or false
    else
        inCombat = ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player"), false))) and true or false
    end
    local hasTarget = UnitExists and ns.SafeBool(UnitExists("target"), false)

    for _, f in pairs(frames) do
        local alpha = 1.0
        if mode == "combat" and not inCombat then
            alpha = fadeA
        elseif mode == "target" and not inCombat and not hasTarget then
            alpha = fadeA
        elseif mode == "mouseover" and not f:IsMouseOver() and not inCombat then
            alpha = fadeA
        end
        f:SetAlpha(alpha)
    end
end

local function BuildUnitFrame(spec)
    local globalName = "RlyehUI_" .. spec.moverId
    local f = CreateFrame("Button", globalName, UIParent, "SecureUnitButtonTemplate,BackdropTemplate")
    f.unit = spec.unit
    f.key = spec.key
    f.moverId = spec.moverId
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForClicks("AnyUp")
    ns.SkinFrame(f, { bgKey = "bg", borderKey = "border", cornerSize = 18 })

    ns.DeferCombat("UF_Attr_" .. spec.unit, function()
        f:SetAttribute("unit", spec.unit)
        f:SetAttribute("*type1", "target")
        f:SetAttribute("*type2", "togglemenu")
    end)

    -- 3D Portrait Container
    if spec.key == "player" or spec.key == "target" or spec.key == "focus" then
        local ph = CreateFrame("Frame", nil, f, "BackdropTemplate")
        ph:SetPoint("TOPLEFT", 6, -6)
        ph:SetPoint("BOTTOMLEFT", 6, 6)
        ph:SetWidth(42)
        ns.SkinFrame(ph, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })
        local pm = CreateFrame("PlayerModel", nil, ph)
        pm:SetPoint("TOPLEFT", 2, -2)
        pm:SetPoint("BOTTOMRIGHT", -2, 2)
        pm:SetScript("OnShow", function()
            RefreshPortrait(f, f.unit)
        end)
        pcall(pm.HookScript, pm, "OnModelLoaded", function(self)
            pcall(self.SetCamera, self, 0)
            if self.SetPortraitZoom then
                pcall(self.SetPortraitZoom, self, 1)
            end
            if self.SetAlpha then
                pcall(self.SetAlpha, self, 1)
            end
        end)
        f.portraitHolder = ph
        f.portrait = pm
    end

    local barArea = CreateFrame("Frame", nil, f)
    barArea:SetPoint("TOPLEFT", f.portraitHolder and f.portraitHolder or f, f.portraitHolder and "TOPRIGHT" or "TOPLEFT", f.portraitHolder and 6 or 6, f.portraitHolder and 0 or -6)
    barArea:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 6)
    f.barArea = barArea

    local hp = CreateFrame("StatusBar", nil, barArea, "BackdropTemplate")
    hp:SetStatusBarTexture(ns.Theme:GetBarTexture())
    hp:SetMinMaxValues(0, 1)
    hp:SetValue(1)
    ns.SkinFrame(hp, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })
    f.hpBar = hp

    local mp = CreateFrame("StatusBar", nil, barArea, "BackdropTemplate")
    mp:SetStatusBarTexture(ns.Theme:GetBarTexture())
    mp:SetMinMaxValues(0, 1)
    mp:SetValue(1)
    ns.SkinFrame(mp, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })
    f.mpBar = mp

    local nameFS = hp:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(nameFS, 11, "OUTLINE")
    nameFS:SetPoint("TOPLEFT", 5, -3)
    nameFS:SetPoint("RIGHT", -56, 0)
    nameFS:SetJustifyH("LEFT")
    f.nameText = nameFS

    local lvlFS = hp:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(lvlFS, 10, "OUTLINE")
    lvlFS:SetPoint("TOPRIGHT", -4, -3)
    lvlFS:SetJustifyH("RIGHT")
    f.levelText = lvlFS

    local hpFS = hp:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(hpFS, 11, "OUTLINE")
    hpFS:SetPoint("BOTTOMRIGHT", -5, 3)
    hpFS:SetJustifyH("RIGHT")
    f.hpText = hpFS

    local eye = f:CreateTexture(nil, "OVERLAY", nil, 7)
    eye:SetTexture(ns.MediaPath("EldritchEye.tga"))
    eye:SetSize(12, 12)
    eye:SetPoint("TOP", f, "TOP", 0, -1)
    eye:Hide()
    f.combatEye = eye

    local raidIcon = hp:CreateTexture(nil, "OVERLAY", nil, 7)
    raidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    raidIcon:SetSize(16, 16)
    raidIcon:SetPoint("CENTER", hp, "TOP", 0, 2)
    raidIcon:Hide()
    f.raidIcon = raidIcon

    if spec.unit == "player" then
        local rest = hp:CreateFontString(nil, "OVERLAY")
        ns.UI.SetFont(rest, 9, "OUTLINE")
        rest:SetPoint("BOTTOMLEFT", 5, 3)
        rest:Hide()
        f.restingText = rest

        local pipHolder = CreateFrame("Frame", nil, f)
        pipHolder:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 4, 4)
        pipHolder:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -4, 4)
        pipHolder:SetHeight(7)
        f.pipHolder = pipHolder
        f.pips = {}
        for i = 1, 5 do
            local pip = CreateFrame("Frame", nil, pipHolder, "BackdropTemplate")
            pip:SetHeight(6)
            ns.SkinFrame(pip, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })
            f.pips[i] = pip
        end
    end

    if spec.unit == "pet" then
        local hap = hp:CreateFontString(nil, "OVERLAY")
        ns.UI.SetFont(hap, 9, "OUTLINE")
        hap:SetPoint("BOTTOMLEFT", 4, 2)
        hap:Hide()
        f.petHappy = hap
    end

    f:SetScript("OnEnter", function(self)
        UF:UpdateFade()
        if UnitFrame_OnEnter then
            pcall(UnitFrame_OnEnter, self)
        elseif GameTooltip_SetDefaultAnchor and GameTooltip then
            GameTooltip_SetDefaultAnchor(GameTooltip, self)
            GameTooltip:SetUnit(self.unit)
            GameTooltip:Show()
        end
    end)
    f:SetScript("OnLeave", function(self)
        UF:UpdateFade()
        if UnitFrame_OnLeave then
            pcall(UnitFrame_OnLeave, self)
        elseif GameTooltip then
            GameTooltip:Hide()
        end
    end)

    frames[spec.unit] = f
    ns.Mover:Register(spec.moverId, spec.label, f, nil, nil, "unitFrames")
    return f
end

function UF:LayoutFrame(f)
    local cfg = ns.db and ns.db.unitFrames
    local ucfg = cfg and cfg[f.key]
    if not ucfg then return end

    ns.DeferCombat("UF_Layout_" .. f.unit, function()
        local w = ucfg.width or 200
        local h = ucfg.height or 50
        local ph = ucfg.powerHeight or 10
        f:SetSize(w, h)

        if f.portraitHolder then
            if cfg.showPortraits then
                f.portraitHolder:Show()
                f.portraitHolder:SetWidth(math.max(28, h - 12))
                f.barArea:ClearAllPoints()
                f.barArea:SetPoint("TOPLEFT", f.portraitHolder, "TOPRIGHT", 6, 0)
                f.barArea:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 6)
            else
                f.portraitHolder:Hide()
                f.barArea:ClearAllPoints()
                f.barArea:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -6)
                f.barArea:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 6)
            end
        end

        f.mpBar:ClearAllPoints()
        f.mpBar:SetPoint("BOTTOMLEFT", f.barArea, "BOTTOMLEFT", 0, 0)
        f.mpBar:SetPoint("BOTTOMRIGHT", f.barArea, "BOTTOMRIGHT", 0, 0)
        f.mpBar:SetHeight(ph)

        f.hpBar:ClearAllPoints()
        f.hpBar:SetPoint("TOPLEFT", f.barArea, "TOPLEFT", 0, 0)
        f.hpBar:SetPoint("BOTTOMRIGHT", f.mpBar, "TOPRIGHT", 0, 3)

        if f.pips then
            local pw = math.max(16, math.floor((w - 24) / 5))
            for i = 1, 5 do
                local pip = f.pips[i]
                pip:ClearAllPoints()
                pip:SetWidth(pw)
                if i == 1 then
                    pip:SetPoint("LEFT", f.pipHolder, "LEFT", 0, 0)
                else
                    pip:SetPoint("LEFT", f.pips[i - 1], "RIGHT", 4, 0)
                end
            end
        end

        if f.unit == "player" then
            if ucfg.enabled and ns:IsModuleEnabled("UnitFrames") then
                f:Show()
            else
                f:Hide()
            end
        else
            if ucfg.enabled and ns:IsModuleEnabled("UnitFrames") then
                if RegisterUnitWatch then pcall(RegisterUnitWatch, f) else f:Show() end
            else
                if UnregisterUnitWatch then pcall(UnregisterUnitWatch, f) end
                f:Hide()
            end
        end
    end)
end

function UF:Init()
    for _, spec in ipairs(UNIT_LIST) do
        BuildUnitFrame(spec)
    end

    vignetteFrame = CreateFrame("Frame", "RlyehUI_SanityVignette", UIParent)
    vignetteFrame:SetAllPoints(UIParent)
    vignetteFrame:SetFrameStrata("BACKGROUND")
    vignetteFrame:EnableMouse(false)
    local tex = vignetteFrame:CreateTexture(nil, "BACKGROUND")
    tex:SetAllPoints()
    tex:SetTexture(ns.MediaPath("SanityVignette.tga"))
    vignetteFrame.tex = tex
    vignetteFrame:Hide()

    watcherFrame = CreateFrame("Frame", nil, UIParent)
    watcherFrame:SetScript("OnEvent", function(_, event, unit)
        if not ns:IsModuleEnabled("UnitFrames") then return end
        if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_POWER_UPDATE"
            or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" or event == "UNIT_NAME_UPDATE"
            or event == "UNIT_THREAT_SITUATION_UPDATE" then
            if unit and frames[unit] then
                UF:UpdateUnit(unit)
            end
            if unit == "player" then UpdateSanityVignette() end
        elseif event == "PLAYER_TARGET_CHANGED" then
            UF:UpdateUnit("target")
            RefreshPortrait(frames.target, "target")
            UF:UpdateUnit("targettarget")
            UF:UpdateUnit("player")
            UF:UpdateFade()
        elseif event == "PLAYER_FOCUS_CHANGED" then
            UF:UpdateUnit("focus")
            RefreshPortrait(frames.focus, "focus")
        elseif event == "UNIT_PORTRAIT_UPDATE" or event == "UNIT_MODEL_CHANGED"
            or event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE" then
            local targetUnit = (unit == "vehicle") and "player" or unit
            if targetUnit and frames[targetUnit] then
                RefreshPortrait(frames[targetUnit], targetUnit)
                SchedulePortraitRefresh(targetUnit)
            elseif event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE" then
                if frames.player then
                    RefreshPortrait(frames.player, "player")
                    SchedulePortraitRefresh("player")
                end
            end
        elseif event == "PLAYER_CONTROL_LOST" or event == "PLAYER_CONTROL_GAINED"
            or event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
            if frames.player then
                RefreshPortrait(frames.player, "player")
                SchedulePortraitRefresh("player")
            end
        elseif event == "UNIT_PET" or event == "UNIT_HAPPINESS" then
            UF:UpdateUnit("pet")
        elseif event == "UNIT_TARGET" then
            if unit == "target" then UF:UpdateUnit("targettarget") end
        elseif event == "RAID_TARGET_UPDATE" then
            for _, sp in ipairs(UNIT_LIST) do UF:UpdateUnit(sp.unit) end
        elseif event == "PLAYER_UPDATE_RESTING" then
            for _, sp in ipairs(UNIT_LIST) do UF:UpdateUnit(sp.unit) end
            UF:UpdateFade()
            UpdateSanityVignette()
        elseif event == "PLAYER_ENTERING_WORLD" then
            for _, sp in ipairs(UNIT_LIST) do
                UF:UpdateUnit(sp.unit)
                if frames[sp.unit] and frames[sp.unit].portrait then
                    RefreshPortrait(frames[sp.unit], sp.unit)
                end
            end
            SchedulePortraitRefresh(nil)
            UF:UpdateFade()
            UpdateSanityVignette()
        elseif event == "EDIT_MODE_LAYOUTS_UPDATED" then
            if blizzardHidden then
                SetBlizzardFramesHidden(true)
            end
        end
    end)

    ns:On("COMBAT_STATE", function(inCombat)
        UF:UpdateUnit("player")
        UF:UpdateUnit("target")
        UF:UpdateFade(inCombat)
        UpdateSanityVignette(inCombat)
    end)
end

function UF:Enable()
    if watcherFrame then
        local evs = {
            "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER",
            "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_THREAT_SITUATION_UPDATE",
            "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED",
            "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
            "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "PLAYER_MOUNT_DISPLAY_CHANGED",
            "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_PET", "UNIT_HAPPINESS",
            "UNIT_TARGET", "RAID_TARGET_UPDATE", "PLAYER_UPDATE_RESTING", "PLAYER_ENTERING_WORLD",
            "EDIT_MODE_LAYOUTS_UPDATED",
        }
        for _, ev in ipairs(evs) do
            pcall(function() watcherFrame:RegisterEvent(ev) end)
        end
    end
    if not editModeCallbackRegistered and EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        editModeCallbackRegistered = true
        pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Exit", function()
            if blizzardHidden and ns:IsModuleEnabled("UnitFrames") then
                SetBlizzardFramesHidden(true)
            end
        end, UF)
    end
end

function UF:Disable()
    if watcherFrame then
        watcherFrame:UnregisterAllEvents()
    end
    for _, f in pairs(frames) do
        ns.DeferCombat("UF_Disable_" .. f.unit, function()
            if UnregisterUnitWatch then pcall(UnregisterUnitWatch, f) end
            f:Hide()
        end)
    end
    if vignetteFrame then vignetteFrame:Hide() end
    if blizzardHidden then
        SetBlizzardFramesHidden(false)
    end
end

function UF:Apply()
    local cfg = ns.db and ns.db.unitFrames
    if not cfg then return end
    for _, spec in ipairs(UNIT_LIST) do
        local f = frames[spec.unit]
        if f then
            ns.RestyleFrame(f)
            self:LayoutFrame(f)
            self:UpdateUnit(spec.unit)
            if f.portrait then
                RefreshPortrait(f, spec.unit)
            end
        end
    end
    SetBlizzardFramesHidden(cfg.hideBlizzardFrames and true or false)
    self:UpdateFade()
    UpdateSanityVignette()
end

ns:RegisterModule("UnitFrames", {
    title = "Unit Frames & Sanity Vignette",
    desc = "Secret-safe Player, Target, ToT, Pet & Focus frames with 3D portraits, class pips, threat glow, and Sanity Vignette.",
    order = 10,
    defaultEnabled = true,
}, UF)
