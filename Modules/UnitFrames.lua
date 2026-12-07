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

local function SetBlizzardFramesHidden(hide)
    local blizz = {
        { frame = PlayerFrame, name = "PlayerFrame" },
        { frame = TargetFrame, name = "TargetFrame" },
        { frame = FocusFrame, name = "FocusFrame" },
        { frame = PetFrame, name = "PetFrame" },
    }
    ns.DeferCombat("UF_BlizzHide", function()
        for _, item in ipairs(blizz) do
            local f = item.frame
            if f then
                if hide then
                    if UnregisterUnitWatch then pcall(UnregisterUnitWatch, f) end
                    pcall(function() f:Hide() end)
                    pcall(function() f:SetAlpha(0) end)
                else
                    pcall(function() f:SetAlpha(1) end)
                    if item.name == "PlayerFrame" then
                        pcall(function() f:Show() end)
                    elseif RegisterUnitWatch then
                        pcall(RegisterUnitWatch, f)
                    end
                end
            end
        end
        blizzardHidden = hide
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
            f.portraitHolder:Show()
            if f.portrait.SetUnit then
                pcall(function()
                    f.portrait:SetUnit(unit)
                    if f.portrait.SetPortraitZoom then f.portrait:SetPortraitZoom(1) end
                end)
            end
        else
            f.portraitHolder:Hide()
        end
    end

    -- Combat / Resting / Threat / Raid Target / Pet Happiness
    if f.combatEye then
        local inCombat = (unit == "player" and InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat(unit), false))
        if cfg.showCombatEye and inCombat then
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

local function UpdateSanityVignette()
    if not vignetteFrame then return end
    local cfg = ns.db and ns.db.unitFrames
    if not (cfg and cfg.sanityVignette and ns:IsModuleEnabled("UnitFrames")) then
        vignetteFrame:Hide()
        return
    end
    vignetteFrame:Show()
    local inCombat = InCombatLockdown and InCombatLockdown()
    local baseAlpha = cfg.sanityVignetteAlpha or 0.45
    local lowHp = false
    local cur = UnitHealth and UnitHealth("player")
    local maxv = UnitHealthMax and UnitHealthMax("player")
    if cur and maxv and not ns.IsSecret(cur) and not ns.IsSecret(maxv) and maxv > 0 then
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

function UF:UpdateFade()
    local cfg = ns.db and ns.db.unitFrames
    if not cfg then return end
    local mode = cfg.fadeMode or "always"
    local fadeA = cfg.fadeAlpha or 0.35
    local inCombat = InCombatLockdown and InCombatLockdown()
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
    eye:SetSize(18, 18)
    eye:SetPoint("TOP", f, "TOP", 0, 8)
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
            UF:UpdateUnit("targettarget")
            UF:UpdateUnit("player")
            UF:UpdateFade()
        elseif event == "PLAYER_FOCUS_CHANGED" then
            UF:UpdateUnit("focus")
        elseif event == "UNIT_PET" or event == "UNIT_HAPPINESS" then
            UF:UpdateUnit("pet")
        elseif event == "UNIT_TARGET" then
            if unit == "target" then UF:UpdateUnit("targettarget") end
        elseif event == "RAID_TARGET_UPDATE" then
            for _, sp in ipairs(UNIT_LIST) do UF:UpdateUnit(sp.unit) end
        elseif event == "PLAYER_UPDATE_RESTING" or event == "PLAYER_ENTERING_WORLD" then
            for _, sp in ipairs(UNIT_LIST) do UF:UpdateUnit(sp.unit) end
            UF:UpdateFade()
            UpdateSanityVignette()
        end
    end)

    ns:On("COMBAT_STATE", function()
        UF:UpdateUnit("player")
        UF:UpdateFade()
        UpdateSanityVignette()
    end)
end

function UF:Enable()
    if watcherFrame then
        local evs = {
            "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER",
            "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_THREAT_SITUATION_UPDATE",
            "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_PET", "UNIT_HAPPINESS",
            "UNIT_TARGET", "RAID_TARGET_UPDATE", "PLAYER_UPDATE_RESTING", "PLAYER_ENTERING_WORLD",
        }
        for _, ev in ipairs(evs) do
            pcall(function() watcherFrame:RegisterEvent(ev) end)
        end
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
