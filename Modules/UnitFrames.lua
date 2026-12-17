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

local MAX_AURA_SLOTS = 16

local DISPEL_INDEXES = {
    None = 0,
    Magic = 1,
    Curse = 2,
    Disease = 3,
    Poison = 4,
    Enrage = 9,
    Bleed = 11,
}

local DEBUFF_COLORS = {
    None = { r = 0.80, g = 0.15, b = 0.18, a = 1 },
    Magic = { r = 0.20, g = 0.60, b = 1.00, a = 1 },
    Curse = { r = 0.60, g = 0.00, b = 1.00, a = 1 },
    Disease = { r = 0.60, g = 0.40, b = 0.00, a = 1 },
    Poison = { r = 0.00, g = 0.60, b = 0.00, a = 1 },
    Enrage = { r = 0.95, g = 0.20, b = 0.45, a = 1 },
    Bleed = { r = 1.00, g = 0.20, b = 0.60, a = 1 },
}

local debuffColorCurve = nil
local alphaCurve = nil
local durationColorCurve = nil

local function MakeCurveColor(c)
    if CreateColor then
        local ok, col = pcall(CreateColor, c.r, c.g, c.b, c.a or 1)
        if ok and col then return col end
    end
    return c
end

local function ExtractColorRGB(color)
    if not color then return nil, nil, nil end
    if type(color.GetRGB) == "function" then
        local ok, r, g, b = pcall(color.GetRGB, color)
        if ok and r ~= nil and g ~= nil and b ~= nil then
            return r, g, b
        end
    end
    if color.r ~= nil and color.g ~= nil and color.b ~= nil then
        return color.r, color.g, color.b
    end
    return nil, nil, nil
end

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local NATIVE_AURA_TEMPLATE = "CustomAuraContainerTemplate, DisableUntrustedLayoutScriptsTemplate"
local NATIVE_AURA_TEMPLATE_FALLBACK = "CustomAuraContainerTemplate"
local nativeDispelConfig = nil

local function HasNativeAuraContainers()
    return type(C_AuraContainerUtil) == "table" or type(AuraContainerSortMethod) == "table"
end

local function IsRestrictedAuras()
    if InCombatLockdown and InCombatLockdown() then
        return true
    end
    if C_RestrictedActions and type(C_RestrictedActions.GetAddOnRestrictionState) == "function" then
        local rt = Enum and Enum.AddOnRestrictionType
        if rt then
            local checks = { rt.Combat, rt.Encounter, rt.ChallengeMode, rt.PvPMatch }
            for i = 1, #checks do
                local kind = checks[i]
                if kind ~= nil then
                    local ok, state = pcall(C_RestrictedActions.GetAddOnRestrictionState, kind)
                    if ok and type(state) == "number" and state > 1 then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function GetNativeDispelConfig()
    if nativeDispelConfig then return nativeDispelConfig end
    local colorMap = {}
    for key, c in pairs(DEBUFF_COLORS) do
        colorMap[key] = MakeCurveColor(c)
    end
    local styleEnum = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
    nativeDispelConfig = {
        style = styleEnum and styleEnum.PreserveAsset or nil,
        showWhenHarmful = true,
        showWhenHelpful = false,
        showWithoutDispelType = true,
        customDispelColorMap = colorMap,
    }
    return nativeDispelConfig
end

local function GetFlowDirection(name, fallback)
    if AnchorUtil and type(AnchorUtil.FlowDirection) == "table" then
        local v = AnchorUtil.FlowDirection[name]
        if v ~= nil then return v end
    end
    return fallback
end

local function GetFlowAxisHorizontal()
    if AnchorUtil and type(AnchorUtil.FlowLayoutAxis) == "table" then
        return AnchorUtil.FlowLayoutAxis.Horizontal
    end
    return nil
end

local function StyleNativeAuraButton(container, button)
    if not (container and button) then return end
    local cfg = ns.db and ns.db.unitFrames
    local iconSize = container._iconSize or 22

    pcall(button.SetSize, button, iconSize, iconSize)
    if button.SetMouseMotionEnabled then
        pcall(button.SetMouseMotionEnabled, button, true)
    end
    if not container._isHarmful and container._boundUnit == "player" and button.SetCancelAuraButtons then
        local keyDown = C_CVar and C_CVar.GetCVarBool and C_CVar.GetCVarBool("ActionButtonUseKeyDown")
        pcall(button.SetCancelAuraButtons, button, keyDown and "RightButtonDown" or "RightButtonUp")
    end

    if button.texture then
        button.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if button.SetIcon then
            pcall(button.SetIcon, button, button.texture)
        end
    end

    local br, bg, bb = ns.Theme:GetColor("border")
    if button.border then
        button.border:SetVertexColor(br, bg, bb, 1)
    end

    if button.dispelBorder then
        if container._isHarmful then
            local dc = DEBUFF_COLORS.None
            button.dispelBorder:SetVertexColor(dc.r, dc.g, dc.b, 1)
        else
            button.dispelBorder:SetVertexColor(br, bg, bb, 1)
        end
        if button.ClearDispelTypeTextures then
            pcall(button.ClearDispelTypeTextures, button)
        end
        if container._isHarmful and (not cfg or cfg.colorDebuffsByType ~= false) and button.AddDispelTypeTexture then
            pcall(button.AddDispelTypeTexture, button, button.dispelBorder, GetNativeDispelConfig())
        end
    end

    if button.cooldown and button.SetDurationCooldown then
        pcall(button.SetDurationCooldown, button, button.cooldown)
    end

    if button.count then
        ns.UI.SetFont(button.count, 10, "OUTLINE")
        if button.SetApplicationCount then
            pcall(button.SetApplicationCount, button, button.count)
        end
    end

    if button.statusBar then
        button.statusBar:SetStatusBarTexture(ns.Theme:GetBarTexture())
        if container._isHarmful then
            local dc = DEBUFF_COLORS.None
            button.statusBar:SetStatusBarColor(dc.r, dc.g, dc.b, 1)
        else
            local ar, ag, ab = ns.Theme:GetColor("accent")
            button.statusBar:SetStatusBarColor(ar, ag, ab, 1)
        end
        local showBar = (not cfg) or (cfg.showAuraTimerBar ~= false)
        if showBar and button.SetDurationBar then
            local timerDir = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime
            local okBar = false
            if timerDir ~= nil then
                okBar = pcall(button.SetDurationBar, button, button.statusBar, { direction = timerDir })
            end
            if not okBar then
                pcall(button.SetDurationBar, button, button.statusBar)
            end
            button.statusBar:Show()
        else
            if button.ClearDurationBar then
                pcall(button.ClearDurationBar, button)
            end
            button.statusBar:Hide()
        end
    end
end

local function InitNativeAuraButton(container, button)
    if not (container and button) then return end
    container._buttons[button] = true

    local backdrop = button:CreateTexture(nil, "BACKGROUND", nil, -3)
    backdrop:SetTexture(WHITE8X8)
    backdrop:SetVertexColor(0, 0, 0, 1)
    backdrop:SetAllPoints()
    button.backdrop = backdrop

    local border = button:CreateTexture(nil, "BACKGROUND", nil, -2)
    border:SetTexture(WHITE8X8)
    border:SetAllPoints()
    button.border = border

    local dispel = button:CreateTexture(nil, "BACKGROUND", nil, -1)
    dispel:SetTexture(WHITE8X8)
    dispel:SetAllPoints()
    button.dispelBorder = dispel

    local tex = button:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 1, -1)
    tex:SetPoint("BOTTOMRIGHT", -1, 1)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.texture = tex

    local hl = button:CreateTexture(nil, "HIGHLIGHT")
    hl:SetColorTexture(1, 1, 1, 0.28)
    hl:SetAllPoints(tex)
    button.highlight = hl

    local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cd:SetAllPoints(tex)
    if cd.SetDrawSwipe then cd:SetDrawSwipe(true) end
    if cd.SetDrawBling then cd:SetDrawBling(false) end
    if cd.SetReverse then cd:SetReverse(true) end
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    if cd.EnableMouse then cd:EnableMouse(false) end
    button.cooldown = cd

    local raised = CreateFrame("Frame", nil, button)
    raised:SetAllPoints()
    if raised.EnableMouse then raised:EnableMouse(false) end
    if raised.SetFrameLevel and button.GetFrameLevel then
        raised:SetFrameLevel((button:GetFrameLevel() or 1) + 5)
    end
    button.raised = raised

    local count = raised:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(count, 10, "OUTLINE")
    count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
    count:SetJustifyH("RIGHT")
    button.count = count

    local bar = CreateFrame("StatusBar", nil, raised)
    bar:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 1, 1)
    bar:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
    bar:SetHeight(3)
    if bar.EnableMouse then bar:EnableMouse(false) end
    bar:SetStatusBarTexture(ns.Theme:GetBarTexture())
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    button.statusBar = bar

    StyleNativeAuraButton(container, button)
end

local function CreateNativeAuraContainer(parent, name, isHarmful)
    if not HasNativeAuraContainers() or type(CreateFrame) ~= "function" then
        return nil
    end
    local ok, container = pcall(CreateFrame, "AuraContainer", name, parent, NATIVE_AURA_TEMPLATE)
    if not (ok and container) then
        ok, container = pcall(CreateFrame, "AuraContainer", name, parent, NATIVE_AURA_TEMPLATE_FALLBACK)
    end
    if not (ok and container and type(container.AddAuraGroup) == "function" and type(container.SetUnit) == "function") then
        return nil
    end

    container._isHarmful = isHarmful and true or false
    container._groupKey = isHarmful and "debuffs" or "buffs"
    container._buttons = {}
    container._groupAdded = false
    container._boundUnit = nil
    container._iconSize = 22

    if container.SetFrameLevel and parent and parent.GetFrameLevel then
        pcall(container.SetFrameLevel, container, (parent:GetFrameLevel() or 1) + 4)
    end
    pcall(container.SetSize, container, 200, 22)
    if isHarmful then
        pcall(container.SetPoint, container, "BOTTOMLEFT", parent, "TOPLEFT", 0, 4)
    else
        pcall(container.SetPoint, container, "TOPLEFT", parent, "BOTTOMLEFT", 0, -4)
    end
    return container
end

local function ConfigureNativeAuraContainer(f, container)
    if not (f and container) then return end
    local cfg = ns.db and ns.db.unitFrames
    local ucfg = cfg and cfg[f.key]
    if not (cfg and ucfg) then return end

    local isHarmful = container._isHarmful
    local key = container._groupKey
    local w = ucfg.width or 200
    local iconSize = ucfg.auraSize or 22
    local spacing = 3
    local perRow = math.max(1, math.floor((w + spacing) / (iconSize + spacing)))
    local lineSize = (iconSize + spacing) * perRow
    local yOff = (f.unit == "player" and cfg.showClassResources) and 14 or 4

    container._iconSize = iconSize

    pcall(function()
        container:ClearAllPoints()
        if isHarmful then
            container:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, yOff)
        else
            container:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4)
        end
        container:SetSize(w, iconSize)
    end)

    if container.SetFlowLayoutAnchorPoint then
        pcall(container.SetFlowLayoutAnchorPoint, container, isHarmful and "BOTTOMLEFT" or "TOPLEFT")
    end
    if container.SetFlowLayoutGrowthDirection then
        local horiz = GetFlowDirection("Right", 1)
        local vert = isHarmful and GetFlowDirection("Up", 1) or GetFlowDirection("Down", -1)
        pcall(container.SetFlowLayoutGrowthDirection, container, horiz, vert)
    end
    local axis = GetFlowAxisHorizontal()
    if axis ~= nil and container.SetFlowLayoutAxis then
        pcall(container.SetFlowLayoutAxis, container, axis)
    end
    if container.SetFlowLayoutPadding then
        pcall(container.SetFlowLayoutPadding, container, 0, 0, 0, 0)
    end
    if container.SetFlowLayoutMaximumLineSize then
        pcall(container.SetFlowLayoutMaximumLineSize, container, lineSize)
    end

    if container._boundUnit ~= f.unit then
        if pcall(container.SetUnit, container, f.unit) then
            container._boundUnit = f.unit
        end
    end

    local filter = isHarmful
        and ((cfg.onlyPlayerDebuffs and f.unit ~= "player") and "HARMFUL|PLAYER" or "HARMFUL")
        or "HELPFUL"
    local enabled = (cfg.showAuras ~= false) and ucfg.enabled and ns:IsModuleEnabled("UnitFrames")
        and (isHarmful and (ucfg.showDebuffs ~= false) or (not isHarmful and ucfg.showBuffs and true or false))
    local maxCount = 0
    if enabled then
        maxCount = isHarmful
            and ns.Clamp(ucfg.maxDebuffs or 16, 0, MAX_AURA_SLOTS)
            or ns.Clamp(ucfg.maxBuffs or 8, 0, MAX_AURA_SLOTS)
    end

    local layout = {
        elementWidth = iconSize,
        elementHeight = iconSize,
        elementSpacing = spacing,
        lineSpacing = spacing,
        groupSpacing = spacing,
    }
    local sortMethod = AuraContainerSortMethod and (AuraContainerSortMethod.Expiration or AuraContainerSortMethod.Default) or nil
    local sortDirection = AuraContainerSortDirection and AuraContainerSortDirection.Normal or nil

    local hasGroup = container._groupAdded
    if not hasGroup and type(container.HasAuraGroup) == "function" then
        local okHas, existsGroup = pcall(container.HasAuraGroup, container, key)
        if okHas and existsGroup == true then
            hasGroup = true
            container._groupAdded = true
        end
    end

    if not hasGroup then
        local groupOpts = {
            initializeFrame = function(btn)
                InitNativeAuraButton(container, btn)
            end,
            maxFrameCount = maxCount,
            sortMethod = sortMethod,
            sortDirection = sortDirection,
            layout = layout,
        }
        local okAdd = pcall(container.AddAuraGroup, container, key, filter, groupOpts)
        if okAdd then
            if type(container.HasAuraGroup) == "function" then
                local okHas, existsGroup = pcall(container.HasAuraGroup, container, key)
                if okHas and existsGroup == true then
                    container._groupAdded = true
                end
            else
                container._groupAdded = true
            end
        end
    else
        if container.SetAuraGroupFilterString then
            pcall(container.SetAuraGroupFilterString, container, key, filter)
        end
        if container.SetAuraGroupMaxFrameCount then
            pcall(container.SetAuraGroupMaxFrameCount, container, key, maxCount)
        end
        if container.SetAuraGroupSortMethod and sortMethod ~= nil then
            pcall(container.SetAuraGroupSortMethod, container, key, sortMethod, sortDirection)
        end
        if container.SetAuraGroupLayout then
            pcall(container.SetAuraGroupLayout, container, key, layout)
        end
        if not IsRestrictedAuras() then
            for btn in pairs(container._buttons) do
                StyleNativeAuraButton(container, btn)
            end
        end
    end
end

local function SyncNativeAuraContainer(f, container, unitExists)
    if not (f and container) then return end
    local cfg = ns.db and ns.db.unitFrames
    local ucfg = cfg and cfg[f.key]
    local isHarmful = container._isHarmful
    local want = unitExists
        and cfg ~= nil
        and ucfg ~= nil
        and ucfg.enabled
        and ns:IsModuleEnabled("UnitFrames")
        and (cfg.showAuras ~= false)
        and (isHarmful and (ucfg.showDebuffs ~= false) or (not isHarmful and ucfg.showBuffs and true or false))
        and true or false

    if want then
        if container.Show then
            pcall(container.Show, container)
        end
        if not container._groupAdded and not IsRestrictedAuras() then
            ConfigureNativeAuraContainer(f, container)
        end
        if container.SetEnabled then
            pcall(container.SetEnabled, container, true)
        end
        if container.SetAuraProcessingPolicy then
            pcall(container.SetAuraProcessingPolicy, container, 0)
        end
        if container.UpdateAllAuras then
            pcall(container.UpdateAllAuras, container)
        end
    else
        if container.SetEnabled then
            pcall(container.SetEnabled, container, false)
        end
        if container.Hide then
            pcall(container.Hide, container)
        end
    end
end

local function GetDebuffColorCurve()
    if debuffColorCurve then return debuffColorCurve end
    if not (C_CurveUtil and type(C_CurveUtil.CreateColorCurve) == "function") then
        return nil
    end
    local ok, curve = pcall(C_CurveUtil.CreateColorCurve)
    if not (ok and curve) then return nil end
    local stepType = Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step
    if stepType and curve.SetType then
        pcall(curve.SetType, curve, stepType)
    end
    if curve.AddPoint then
        for key, idx in pairs(DISPEL_INDEXES) do
            local c = DEBUFF_COLORS[key] or DEBUFF_COLORS.None
            pcall(curve.AddPoint, curve, idx, MakeCurveColor(c))
        end
    end
    debuffColorCurve = curve
    return debuffColorCurve
end

local function GetAlphaCurve()
    if alphaCurve then return alphaCurve end
    if not (C_CurveUtil and type(C_CurveUtil.CreateCurve) == "function") then
        return nil
    end
    local ok, curve = pcall(C_CurveUtil.CreateCurve)
    if not (ok and curve) then return nil end
    local stepType = Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step
    if stepType and curve.SetType then
        pcall(curve.SetType, curve, stepType)
    end
    if curve.AddPoint then
        pcall(curve.AddPoint, curve, 0, 0)
        pcall(curve.AddPoint, curve, 0.001, 1)
    end
    alphaCurve = curve
    return alphaCurve
end

local function GetDurationColorCurve()
    if durationColorCurve then return durationColorCurve end
    if not (C_CurveUtil and type(C_CurveUtil.CreateColorCurve) == "function") then
        return nil
    end
    local ok, curve = pcall(C_CurveUtil.CreateColorCurve)
    if not (ok and curve) then return nil end
    local linearType = Enum and Enum.LuaCurveType and Enum.LuaCurveType.Linear
    if linearType and curve.SetType then
        pcall(curve.SetType, curve, linearType)
    end
    if curve.AddPoint then
        pcall(curve.AddPoint, curve, 0.2, MakeCurveColor({ r = 1.0, g = 0.3, b = 0.3, a = 1 }))
        pcall(curve.AddPoint, curve, 0.6, MakeCurveColor({ r = 1.0, g = 1.0, b = 0.3, a = 1 }))
        pcall(curve.AddPoint, curve, 0.8, MakeCurveColor({ r = 0.3, g = 1.0, b = 0.0, a = 1 }))
    end
    durationColorCurve = curve
    return durationColorCurve
end

local function GradientRGB(frac)
    if frac <= 0.5 then
        local t = frac * 2
        return 1.0, 0.3 + (0.7 * t), 0.3
    end
    local t = (frac - 0.5) * 2
    return 1.0 - (0.7 * t), 1.0, 0.3 * (1 - t)
end

local function GetUnitAuraData(unit, index, filter)
    if C_UnitAuras and type(C_UnitAuras.GetAuraDataByIndex) == "function" then
        local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
        if ok then
            return data
        end
        return nil
    elseif type(UnitAura) == "function" then
        local ok, name, icon, applications, dispelName, duration, expirationTime, sourceUnit,
            isStealable, nameplateShowPersonal, spellId, canApplyAura, isBossAura,
            isFromPlayerOrPlayerPet, nameplateShowAll, timeMod = pcall(UnitAura, unit, index, filter)
        if not ok or (name == nil and icon == nil) then
            return nil
        end
        return {
            name = name,
            icon = icon,
            applications = applications,
            dispelName = dispelName,
            duration = duration,
            expirationTime = expirationTime,
            sourceUnit = sourceUnit,
            isStealable = isStealable,
            nameplateShowPersonal = nameplateShowPersonal,
            spellId = spellId,
            canApplyAura = canApplyAura,
            isBossAura = isBossAura,
            isFromPlayerOrPlayerPet = isFromPlayerOrPlayerPet,
            nameplateShowAll = nameplateShowAll,
            timeMod = timeMod,
        }
    end
    return nil
end

local function SetAuraTooltip(btn)
    if not (GameTooltip and btn and btn.unit and btn.index) then return end
    if GameTooltip.IsForbidden and GameTooltip:IsForbidden() then return end
    local filter = btn.filter or btn.baseFilter or "HARMFUL"
    local isHelpful = (btn.baseFilter == "HELPFUL")
    if btn.auraInstanceID then
        if isHelpful and GameTooltip.SetUnitBuffByAuraInstanceID then
            local ok = pcall(GameTooltip.SetUnitBuffByAuraInstanceID, GameTooltip, btn.unit, btn.auraInstanceID)
            if ok then return end
        elseif not isHelpful and GameTooltip.SetUnitDebuffByAuraInstanceID then
            local ok = pcall(GameTooltip.SetUnitDebuffByAuraInstanceID, GameTooltip, btn.unit, btn.auraInstanceID)
            if ok then return end
        end
    end
    if GameTooltip.SetUnitAura then
        pcall(GameTooltip.SetUnitAura, GameTooltip, btn.unit, btn.index, filter)
    end
end

local function UpdateAuraStatusBar(btn)
    if not (btn and btn.statusBar) then return end
    local cfg = ns.db and ns.db.unitFrames
    if not (cfg and cfg.showAuraTimerBar ~= false) then return end

    if btn.auraDuration then
        local cCurve = GetDurationColorCurve()
        if cCurve and btn.auraDuration.EvaluateRemainingPercent then
            local okC, color = pcall(btn.auraDuration.EvaluateRemainingPercent, btn.auraDuration, cCurve)
            if okC and color then
                local r, g, b = ExtractColorRGB(color)
                if r and g and b then
                    pcall(btn.statusBar.SetStatusBarColor, btn.statusBar, r, g, b, 1)
                end
            end
        end
        if btn.auraDuration.GetRemainingDuration then
            local okR, remaining = pcall(btn.auraDuration.GetRemainingDuration, btn.auraDuration)
            if okR and remaining then
                pcall(btn.statusBar.SetValue, btn.statusBar, remaining)
            end
        end
    elseif btn.timeLeft then
        local dur = ns.SafeNumber(btn.duration, 0) or 0
        local frac = (dur > 0) and ns.Clamp(btn.timeLeft / dur, 0, 1) or 0
        local r, g, b = GradientRGB(frac)
        pcall(btn.statusBar.SetStatusBarColor, btn.statusBar, r, g, b, 1)
        pcall(btn.statusBar.SetValue, btn.statusBar, math.max(0, btn.timeLeft))
    end
end

local function ClearAuraButton(btn)
    if not btn then return end
    btn.unit = nil
    btn.index = nil
    btn.filter = nil
    btn.auraInstanceID = nil
    btn.auraDuration = nil
    btn.duration = nil
    btn.expiration = nil
    btn.modRate = nil
    btn.timeLeft = nil
    if btn.cooldown and btn.cooldown.Clear then
        pcall(btn.cooldown.Clear, btn.cooldown)
    end
    if btn.statusBar then
        btn.statusBar:SetAlpha(0)
    end
    if btn.count then
        btn.count:SetText("")
    end
    btn:Hide()
end

local function CreateAuraButton(holder, baseFilter)
    local btn = CreateFrame("Button", nil, holder, "BackdropTemplate")
    btn.baseFilter = baseFilter
    btn.filter = baseFilter
    btn:EnableMouse(true)
    ns.SkinFrame(btn, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

    local tex = btn:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 2, -2)
    tex:SetPoint("BOTTOMRIGHT", -2, 2)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.texture = tex

    local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
    cd:SetAllPoints(tex)
    if cd.SetDrawSwipe then cd:SetDrawSwipe(true) end
    if cd.SetDrawBling then cd:SetDrawBling(false) end
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    if cd.EnableMouse then cd:EnableMouse(false) end
    btn.cooldown = cd

    local raised = CreateFrame("Frame", nil, btn)
    raised:SetAllPoints()
    if raised.EnableMouse then raised:EnableMouse(false) end
    if raised.SetFrameLevel and btn.GetFrameLevel then
        raised:SetFrameLevel((btn:GetFrameLevel() or 1) + 5)
    end
    btn.raised = raised

    local count = raised:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(count, 10, "OUTLINE")
    count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    count:SetJustifyH("RIGHT")
    btn.count = count

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetColorTexture(1, 1, 1, 0.28)
    hl:SetAllPoints(tex)
    btn.highlight = hl

    local bar = CreateFrame("StatusBar", nil, raised)
    bar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 1, 1)
    bar:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    bar:SetHeight(3)
    if bar.EnableMouse then bar:EnableMouse(false) end
    bar:SetStatusBarTexture(ns.Theme:GetBarTexture())
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetAlpha(0)
    btn.statusBar = bar

    btn:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        if GameTooltip.IsForbidden and GameTooltip:IsForbidden() then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT", -2, -2)
        SetAuraTooltip(self)
        self.elapsed = 0
    end)

    btn:SetScript("OnLeave", function()
        if GameTooltip and not (GameTooltip.IsForbidden and GameTooltip:IsForbidden()) then
            GameTooltip:Hide()
        end
    end)

    btn:SetScript("OnUpdate", function(self, elapsed)
        if self.elapsed and self.elapsed > 0.1 then
            if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(self) then
                SetAuraTooltip(self)
            end
            UpdateAuraStatusBar(self)
            if self.timeLeft and not self.auraDuration then
                local now = GetTime and GetTime() or 0
                local modRate = ns.SafeNumber(self.modRate, 1) or 1
                if modRate == 0 then modRate = 1 end
                self.timeLeft = ((tonumber(self.expiration) or 0) - now) / modRate
                if self.timeLeft < 0.1 then
                    self.timeLeft = nil
                    if self.statusBar then self.statusBar:SetAlpha(0) end
                end
            end
            self.elapsed = 0
        else
            self.elapsed = (self.elapsed or 0) + elapsed
        end
    end)

    btn:Hide()
    return btn
end

local function UpdateAuraButton(btn, unit, index, filter, cfg)
    local data = GetUnitAuraData(unit, index, filter)
    if not data then
        ClearAuraButton(btn)
        return false
    end

    local icon = data.icon
    if btn.texture then
        if icon and (ns.IsSecret(icon) or (icon ~= 0 and icon ~= "")) then
            pcall(btn.texture.SetTexture, btn.texture, icon)
        else
            ClearAuraButton(btn)
            return false
        end
    end

    if btn.count then
        local count = data.applications
        if ns.IsSecret(count) then
            if C_UnitAuras and type(C_UnitAuras.GetAuraApplicationDisplayCount) == "function" and data.auraInstanceID then
                local okCnt, txt = pcall(C_UnitAuras.GetAuraApplicationDisplayCount, unit, data.auraInstanceID, 2, 999)
                if okCnt and txt then
                    pcall(btn.count.SetText, btn.count, txt)
                else
                    btn.count:SetText("")
                end
            else
                btn.count:SetText("")
            end
        else
            local n = ns.SafeNumber(count, 0) or 0
            if n >= 2 and n <= 999 then
                btn.count:SetText(tostring(n))
            else
                btn.count:SetText("")
            end
        end
    end

    local isHarmful = (filter == "HARMFUL" or filter == "HARMFUL|PLAYER")
    local br, bg, bb
    if isHarmful then
        if cfg.colorDebuffsByType ~= false then
            local debuffType = data.dispelName
            if not ns.IsSecret(debuffType) then
                local c = DEBUFF_COLORS[debuffType or "None"] or DEBUFF_COLORS.None
                br, bg, bb = c.r, c.g, c.b
            elseif C_UnitAuras and type(C_UnitAuras.GetAuraDispelTypeColor) == "function" and data.auraInstanceID then
                local curve = GetDebuffColorCurve()
                if curve then
                    local okCol, color = pcall(C_UnitAuras.GetAuraDispelTypeColor, unit, data.auraInstanceID, curve)
                    if okCol and color then
                        br, bg, bb = ExtractColorRGB(color)
                    end
                end
                if not br then
                    local c = DEBUFF_COLORS.None
                    br, bg, bb = c.r, c.g, c.b
                end
            else
                local c = DEBUFF_COLORS.None
                br, bg, bb = c.r, c.g, c.b
            end
        else
            local c = DEBUFF_COLORS.None
            br, bg, bb = c.r, c.g, c.b
        end
    else
        if not ns.IsSecret(data.isStealable) and data.isStealable then
            br, bg, bb = ns.Theme:GetColor("accent")
        else
            br, bg, bb = ns.Theme:GetColor("border")
        end
    end

    if btn.SetBackdropBorderColor then
        pcall(btn.SetBackdropBorderColor, btn, br, bg, bb, 1)
    end

    local duration = data.duration
    local expiration = data.expirationTime
    local modRate = data.timeMod

    btn.unit = unit
    btn.index = index
    btn.filter = filter
    btn.auraInstanceID = data.auraInstanceID
    btn.duration = duration
    btn.expiration = expiration
    btn.modRate = modRate

    local auraDuration = nil
    if C_UnitAuras and type(C_UnitAuras.GetAuraDuration) == "function" and data.auraInstanceID then
        local okDur, durObj = pcall(C_UnitAuras.GetAuraDuration, unit, data.auraInstanceID)
        if okDur then
            auraDuration = durObj
        end
    end
    btn.auraDuration = auraDuration

    local now = GetTime and GetTime() or 0
    if ns.IsSecret(expiration) then
        btn.timeLeft = 0
    else
        local expNum = tonumber(expiration) or 0
        local modNum = ns.SafeNumber(modRate, 1) or 1
        if modNum == 0 then modNum = 1 end
        btn.timeLeft = (expNum - now) / modNum
    end

    local showTimerBar = (cfg.showAuraTimerBar ~= false)
    if auraDuration and btn.cooldown and type(btn.cooldown.SetCooldownFromDurationObject) == "function" then
        pcall(btn.cooldown.SetCooldownFromDurationObject, btn.cooldown, auraDuration)
        if btn.statusBar then
            if showTimerBar then
                local showBar = 1
                local aCurve = GetAlphaCurve()
                if aCurve and auraDuration.EvaluateRemainingDuration then
                    local okA, alphaVal = pcall(auraDuration.EvaluateRemainingDuration, auraDuration, aCurve)
                    if okA and alphaVal then
                        showBar = alphaVal
                    end
                end
                pcall(btn.statusBar.SetAlpha, btn.statusBar, showBar)
                if duration then
                    pcall(btn.statusBar.SetMinMaxValues, btn.statusBar, 0, duration)
                end
                pcall(btn.statusBar.SetStatusBarColor, btn.statusBar, br, bg, bb, 1)
                UpdateAuraStatusBar(btn)
            else
                btn.statusBar:SetAlpha(0)
            end
        end
    elseif not ns.IsSecret(duration) and not ns.IsSecret(expiration) and type(duration) == "number" and duration > 0 and type(expiration) == "number" then
        if btn.cooldown and btn.cooldown.SetCooldown then
            local modNum = ns.SafeNumber(modRate, 1) or 1
            if modNum == 0 then modNum = 1 end
            pcall(btn.cooldown.SetCooldown, btn.cooldown, expiration - duration, duration, modNum)
        end
        if btn.statusBar then
            if showTimerBar then
                pcall(btn.statusBar.SetMinMaxValues, btn.statusBar, 0, duration)
                pcall(btn.statusBar.SetValue, btn.statusBar, math.max(0, btn.timeLeft or 0))
                UpdateAuraStatusBar(btn)
                pcall(btn.statusBar.SetAlpha, btn.statusBar, 1)
            else
                btn.statusBar:SetAlpha(0)
            end
        end
    else
        if btn.cooldown and btn.cooldown.Clear then
            pcall(btn.cooldown.Clear, btn.cooldown)
        end
        if btn.statusBar then
            btn.statusBar:SetAlpha(0)
        end
    end

    btn.elapsed = 0
    btn:Show()
    return true
end

function UF:ClearAuras(f)
    if not f then return end
    if f.useNativeAuras then
        SyncNativeAuraContainer(f, f.debuffContainer, false)
        SyncNativeAuraContainer(f, f.buffContainer, false)
    end
    if f.debuffs then
        for i = 1, #f.debuffs do
            ClearAuraButton(f.debuffs[i])
        end
    end
    if f.buffs then
        for i = 1, #f.buffs do
            ClearAuraButton(f.buffs[i])
        end
    end
end

local function DoesUnitExist(unit)
    if unit == "player" then return true end
    if UnitExists then
        local rawEx = UnitExists(unit)
        local hasExists = ns.IsSecret(rawEx) and true or (rawEx and true or false)
        local isVisible = false
        if UnitIsVisible then
            local rawVis = UnitIsVisible(unit)
            isVisible = (not ns.IsSecret(rawVis)) and (rawVis and true or false) or false
        end
        return hasExists or isVisible
    elseif UnitIsVisible then
        local rawVis = UnitIsVisible(unit)
        return ns.IsSecret(rawVis) and true or (rawVis and true or false)
    end
    return true
end

function UF:LayoutAuras(f)
    if not f then return end
    local cfg = ns.db and ns.db.unitFrames
    local ucfg = cfg and cfg[f.key]
    if not (cfg and ucfg) then return end

    if f.useNativeAuras then
        ns.DeferCombat("UF_AuraLayout_" .. f.unit, function()
            ConfigureNativeAuraContainer(f, f.debuffContainer)
            ConfigureNativeAuraContainer(f, f.buffContainer)
            local exists = DoesUnitExist(f.unit)
            SyncNativeAuraContainer(f, f.debuffContainer, exists)
            SyncNativeAuraContainer(f, f.buffContainer, exists)
        end)
        return
    end

    local w = ucfg.width or 200
    local iconSize = ucfg.auraSize or 22
    local spacing = 3
    local perRow = math.max(1, math.floor((w + spacing) / (iconSize + spacing)))
    local barTex = ns.Theme:GetBarTexture()

    if f.debuffHolder and f.debuffs then
        local yOff = (f.unit == "player" and cfg.showClassResources) and 14 or 4
        f.debuffHolder:ClearAllPoints()
        f.debuffHolder:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, yOff)
        f.debuffHolder:SetSize(w, iconSize)
        for i = 1, MAX_AURA_SLOTS do
            local btn = f.debuffs[i]
            if btn then
                ns.RestyleFrame(btn)
                btn:SetSize(iconSize, iconSize)
                btn:ClearAllPoints()
                local col = (i - 1) % perRow
                local row = math.floor((i - 1) / perRow)
                btn:SetPoint("BOTTOMLEFT", f.debuffHolder, "BOTTOMLEFT", col * (iconSize + spacing), row * (iconSize + spacing))
                if btn.statusBar then
                    btn.statusBar:SetStatusBarTexture(barTex)
                end
                if btn.count then
                    ns.UI.SetFont(btn.count, 10, "OUTLINE")
                end
            end
        end
    end

    if f.buffHolder and f.buffs then
        f.buffHolder:ClearAllPoints()
        f.buffHolder:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4)
        f.buffHolder:SetSize(w, iconSize)
        for i = 1, MAX_AURA_SLOTS do
            local btn = f.buffs[i]
            if btn then
                ns.RestyleFrame(btn)
                btn:SetSize(iconSize, iconSize)
                btn:ClearAllPoints()
                local col = (i - 1) % perRow
                local row = math.floor((i - 1) / perRow)
                btn:SetPoint("TOPLEFT", f.buffHolder, "TOPLEFT", col * (iconSize + spacing), -row * (iconSize + spacing))
                if btn.statusBar then
                    btn.statusBar:SetStatusBarTexture(barTex)
                end
                if btn.count then
                    ns.UI.SetFont(btn.count, 10, "OUTLINE")
                end
            end
        end
    end
end

function UF:UpdateAuras(unit)
    local f = unit and frames[unit]
    if not f then return end
    local cfg = ns.db and ns.db.unitFrames
    local ucfg = cfg and cfg[f.key]
    if not (cfg and ucfg and ucfg.enabled and ns:IsModuleEnabled("UnitFrames") and cfg.showAuras ~= false) then
        self:ClearAuras(f)
        return
    end

    if not DoesUnitExist(unit) then
        self:ClearAuras(f)
        return
    end

    if f.useNativeAuras then
        SyncNativeAuraContainer(f, f.debuffContainer, true)
        SyncNativeAuraContainer(f, f.buffContainer, true)
        return
    end

    if f.debuffs then
        local showDebuffs = (ucfg.showDebuffs ~= false)
        local maxD = showDebuffs and ns.Clamp(ucfg.maxDebuffs or 16, 0, MAX_AURA_SLOTS) or 0
        local filterD = (cfg.onlyPlayerDebuffs and unit ~= "player") and "HARMFUL|PLAYER" or "HARMFUL"
        local active = true
        for i = 1, MAX_AURA_SLOTS do
            local btn = f.debuffs[i]
            if btn then
                if active and i <= maxD then
                    active = UpdateAuraButton(btn, unit, i, filterD, cfg)
                else
                    ClearAuraButton(btn)
                end
            end
        end
    end

    if f.buffs then
        local showBuffs = ucfg.showBuffs and true or false
        local maxB = showBuffs and ns.Clamp(ucfg.maxBuffs or 8, 0, MAX_AURA_SLOTS) or 0
        local active = true
        for i = 1, MAX_AURA_SLOTS do
            local btn = f.buffs[i]
            if btn then
                if active and i <= maxB then
                    active = UpdateAuraButton(btn, unit, i, "HELPFUL", cfg)
                else
                    ClearAuraButton(btn)
                end
            end
        end
    end
end

function UF:UpdateUnit(unit)
    local f = frames[unit]
    if not f then return end
    local cfg = ns.db and ns.db.unitFrames
    local ucfg = cfg and cfg[f.key]
    if not (cfg and ucfg and ucfg.enabled) then return end

    if not DoesUnitExist(unit) then
        self:ClearAuras(f)
        return
    end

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

    self:UpdateAuras(unit)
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

    local nativeDebuffs = CreateNativeAuraContainer(f, globalName .. "_Debuffs", true)
    local nativeBuffs = CreateNativeAuraContainer(f, globalName .. "_Buffs", false)
    if nativeDebuffs and nativeBuffs then
        f.useNativeAuras = true
        f.debuffContainer = nativeDebuffs
        f.buffContainer = nativeBuffs
    else
        f.useNativeAuras = false
        local debuffHolder = CreateFrame("Frame", nil, f)
        debuffHolder:SetSize(200, 22)
        f.debuffHolder = debuffHolder
        f.debuffs = {}
        for i = 1, MAX_AURA_SLOTS do
            f.debuffs[i] = CreateAuraButton(debuffHolder, "HARMFUL")
        end

        local buffHolder = CreateFrame("Frame", nil, f)
        buffHolder:SetSize(200, 22)
        f.buffHolder = buffHolder
        f.buffs = {}
        for i = 1, MAX_AURA_SLOTS do
            f.buffs[i] = CreateAuraButton(buffHolder, "HELPFUL")
        end
    end

    if f.HookScript then
        f:HookScript("OnShow", function(self)
            UF:UpdateUnit(self.unit)
            UF:UpdateAuras(self.unit)
        end)
        f:HookScript("OnHide", function(self)
            UF:ClearAuras(self)
        end)
    end

    frames[spec.unit] = f
    ns.Mover:Register(spec.moverId, spec.label, f, nil, nil, "unitFrames")
    return f
end

function UF:LayoutFrame(f)
    local cfg = ns.db and ns.db.unitFrames
    local ucfg = cfg and cfg[f.key]
    if not ucfg then return end

    self:LayoutAuras(f)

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
        if event == "UNIT_AURA" then
            if unit and frames[unit] and not frames[unit].useNativeAuras then
                UF:UpdateAuras(unit)
            end
            if unit == "target" and frames.targettarget and not frames.targettarget.useNativeAuras then
                UF:UpdateAuras("targettarget")
            end
        elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_POWER_UPDATE"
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
        UF:UpdateUnit("targettarget")
        UF:UpdateUnit("focus")
        UF:UpdateFade(inCombat)
        UpdateSanityVignette(inCombat)
    end)
end

function UF:Enable()
    if watcherFrame then
        local evs = {
            "UNIT_AURA",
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
        self:ClearAuras(f)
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
