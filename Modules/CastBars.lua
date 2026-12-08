local addonName, ns = ...

local CB = {}
ns.CastBars = CB

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"

local CAST_UNITS = {
    { unit = "player", key = "player", moverId = "PlayerCastBar", label = "Player Cast Bar" },
    { unit = "target", key = "target", moverId = "TargetCastBar", label = "Target Cast Bar" },
    { unit = "focus", key = "focus", moverId = "FocusCastBar", label = "Focus Cast Bar" },
}

local bars = {}
local watcher = nil
local blizzBarHooked = setmetatable({}, { __mode = "k" })
local blizzBarSuppressed = setmetatable({}, { __mode = "k" })

local function ClearBarTimer(b)
    if not b or not b.bar then return end
    if type(b.bar.ClearTimerDuration) == "function" then
        pcall(b.bar.ClearTimerDuration, b.bar)
    elseif type(b.bar.SetTimerDuration) == "function" then
        pcall(b.bar.SetTimerDuration, b.bar, nil)
    end
end

local function HideCastBarClean(b)
    if not b then return end
    b.casting = false
    b.channeling = false
    b.fadeOut = false
    b.fadeTimer = nil
    b.useDurationObj = false
    b.durationObj = nil
    b.secretTiming = false
    if b.bar then
        ClearBarTimer(b)
        b.bar:SetMinMaxValues(0, 1)
        b.bar:SetValue(0)
    end
    if b.spark then b.spark:Hide() end
    if b.safeZone then b.safeZone:Hide() end
    if b.timerText then b.timerText:SetText("") end
    if b.unintShield then
        b.unintShield:SetAlpha(0)
        b.unintShield:Hide()
    end
    if b.unintOverlay then
        b.unintOverlay:SetAlpha(0)
        b.unintOverlay:Hide()
    end
    b:Hide()
end

local function IsEditModeActive()
    return EditModeManagerFrame and EditModeManagerFrame.IsShown and EditModeManagerFrame:IsShown() and true or false
end

local function SetBlizzBarSuppressed(bf, key, suppress)
    if not bf then return end
    if not blizzBarHooked[bf] and type(hooksecurefunc) == "function" then
        blizzBarHooked[bf] = true
        if type(bf.Show) == "function" then
            hooksecurefunc(bf, "Show", function(self)
                if blizzBarSuppressed[self] and ns:IsModuleEnabled("CastBars") and not IsEditModeActive() then
                    pcall(self.SetAlpha, self, 0)
                    if not (InCombatLockdown and InCombatLockdown()) then
                        pcall(self.Hide, self)
                    end
                end
            end)
        end
        if type(bf.SetShown) == "function" then
            hooksecurefunc(bf, "SetShown", function(self, shown)
                if shown and blizzBarSuppressed[self] and ns:IsModuleEnabled("CastBars") and not IsEditModeActive() then
                    pcall(self.SetAlpha, self, 0)
                    if not (InCombatLockdown and InCombatLockdown()) then
                        pcall(self.Hide, self)
                    end
                end
            end)
        end
    end
    blizzBarSuppressed[bf] = suppress and true or false
    if suppress then
        pcall(bf.SetAlpha, bf, 0)
        ns.DeferCombat("CB_BlizzHide_" .. key, function()
            if blizzBarSuppressed[bf] and not IsEditModeActive() then
                pcall(bf.Hide, bf)
            end
        end)
    else
        pcall(bf.SetAlpha, bf, 1)
    end
end

local function ApplyBlizzardCastBarSuppression(forceRestore)
    local cfg = ns.db and ns.db.castBars
    local modEnabled = (not forceRestore) and ns:IsModuleEnabled("CastBars") and cfg ~= nil
    local hidePlayer = modEnabled and cfg.hideBlizzardPlayerCast and cfg.player and cfg.player.enabled and true or false
    local hideTarget = modEnabled and (cfg.hideBlizzardTargetCast ~= false) and cfg.target and cfg.target.enabled and true or false
    local hideFocus = modEnabled and (cfg.hideBlizzardFocusCast ~= false) and cfg.focus and cfg.focus.enabled and true or false

    SetBlizzBarSuppressed(PlayerCastingBarFrame or CastingBarFrame, "player", hidePlayer)
    SetBlizzBarSuppressed(TargetFrameSpellBar or (TargetFrame and TargetFrame.spellbar), "target", hideTarget)
    SetBlizzBarSuppressed(FocusFrameSpellBar or (FocusFrame and FocusFrame.spellbar), "focus", hideFocus)
end

local function RefreshCastVisuals(b)
    local cfg = ns.db and ns.db.castBars
    local ucfg = cfg and cfg[b.key]
    if not ucfg then return end

    ns.RestyleFrame(b)
    local w = ucfg.width or 240
    local h = ucfg.height or 20
    b:SetSize(w, h)
    b.bar:SetStatusBarTexture(ns.Theme:GetBarTexture())

    local iconSize = math.max(10, h - 6)
    if cfg.showIcon then
        b.iconBox:Show()
        b.iconBox:SetSize(iconSize, iconSize)
        b.bar:ClearAllPoints()
        b.bar:SetPoint("TOPLEFT", b.iconBox, "TOPRIGHT", 3, 0)
        b.bar:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
    else
        b.iconBox:Hide()
        b.bar:ClearAllPoints()
        b.bar:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
        b.bar:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
    end

    if b.spark then
        b.spark:SetSize(16, h * 1.8)
        if cfg.showSpark == false or b.useDurationObj or b.secretTiming then
            b.spark:Hide()
        end
    end

    local wr, wg, wb = ns.Theme:GetColor("warning")
    if b.unintOverlay then
        if b.unintOverlay.fill then b.unintOverlay.fill:SetVertexColor(wr, wg, wb, 0.35) end
        if b.unintOverlay.topEdge then b.unintOverlay.topEdge:SetVertexColor(wr, wg, wb, 1) end
        if b.unintOverlay.botEdge then b.unintOverlay.botEdge:SetVertexColor(wr, wg, wb, 1) end
    end
    if b.unintShield then
        ns.RestyleFrame(b.unintShield)
        if b.unintShield.tex then
            b.unintShield.tex:SetVertexColor(wr, wg, wb, 1)
        end
        b.unintShield:ClearAllPoints()
        if cfg.showIcon then
            b.unintShield:SetPoint("CENTER", b.iconBox, "TOPLEFT", 2, -2)
        else
            b.unintShield:SetPoint("CENTER", b.bar, "LEFT", 2, 0)
        end
        if cfg.showUninterruptibleShield == false then
            b.unintShield:SetAlpha(0)
            b.unintShield:Hide()
        end
    end
end

local function ApplyUninterruptibleState(b, notInterruptible, unit, cfg)
    if not b or not b.bar then return end

    if unit == "target" or unit == "focus" then
        local dr, dg, db = ns.Theme:GetColor("danger")
        b.bar:SetStatusBarColor(dr, dg, db, 1)
    else
        local ar, ag, ab = ns.Theme:GetColor("accent")
        b.bar:SetStatusBarColor(ar, ag, ab, 1)
    end

    local showShield = (not cfg) or (cfg.showUninterruptibleShield ~= false)

    if ns.IsSecret(notInterruptible) then
        if b.unintShield then
            if showShield and b.unintShield.SetAlphaFromBoolean then
                pcall(b.unintShield.SetAlphaFromBoolean, b.unintShield, notInterruptible, 1, 0)
                b.unintShield:Show()
            else
                b.unintShield:SetAlpha(0)
                b.unintShield:Hide()
            end
        end
        if b.unintOverlay then
            if b.unintOverlay.SetAlphaFromBoolean then
                pcall(b.unintOverlay.SetAlphaFromBoolean, b.unintOverlay, notInterruptible, 0.55, 0)
                b.unintOverlay:Show()
            else
                b.unintOverlay:SetAlpha(0)
                b.unintOverlay:Hide()
            end
        end
    else
        local unint = notInterruptible and true or false
        if unint then
            local wr, wg, wb = ns.Theme:GetColor("warning")
            b.bar:SetStatusBarColor(wr, wg, wb, 1)
            if b.unintShield then
                if showShield then
                    b.unintShield:SetAlpha(1)
                    b.unintShield:Show()
                else
                    b.unintShield:SetAlpha(0)
                    b.unintShield:Hide()
                end
            end
            if b.unintOverlay then
                b.unintOverlay:SetAlpha(0.35)
                b.unintOverlay:Show()
            end
        else
            if b.unintShield then
                b.unintShield:SetAlpha(0)
                b.unintShield:Hide()
            end
            if b.unintOverlay then
                b.unintOverlay:SetAlpha(0)
                b.unintOverlay:Hide()
            end
        end
    end
end

local function GetBarEffectiveWidth(b, cfg, ucfg)
    local bw = b.bar and b.bar:GetWidth()
    if bw and bw > 0 then
        return bw
    end
    local w = (ucfg and ucfg.width) or 240
    local h = (ucfg and ucfg.height) or 20
    local iconSize = math.max(10, h - 6)
    if cfg and cfg.showIcon then
        return math.max(40, w - iconSize - 9)
    end
    return math.max(40, w - 6)
end

local function StartCast(unit, isChannel)
    local b = bars[unit]
    if not b or not ns:IsModuleEnabled("CastBars") then return end
    local cfg = ns.db and ns.db.castBars
    local ucfg = cfg and cfg[b.key]
    if not (cfg and ucfg and ucfg.enabled) then return end

    local name, text, texture, startMS, endMS, _, _, notInterruptible
    if isChannel and UnitChannelInfo then
        name, text, texture, startMS, endMS, _, notInterruptible = UnitChannelInfo(unit)
    elseif UnitCastingInfo then
        name, text, texture, startMS, endMS, _, _, notInterruptible = UnitCastingInfo(unit)
    end

    local hasName = name ~= nil and (ns.IsSecret(name) or name ~= "")
    local hasText = text ~= nil and (ns.IsSecret(text) or text ~= "")
    if not hasName and not hasText then
        if isChannel then
            b.channeling = false
        else
            b.casting = false
        end
        HideCastBarClean(b)
        return
    end

    b.casting = not isChannel
    b.channeling = isChannel and true or false
    b.fadeOut = false
    b.fadeTimer = nil

    local label = text
    if label == nil or (not ns.IsSecret(label) and label == "") then
        label = name
    end
    if label ~= nil and ns.IsSecret(label) then
        b.spellText:SetFormattedText("%s", label)
    else
        b.spellText:SetText(tostring(label or "Casting"))
    end

    if b.icon then
        if texture ~= nil and (ns.IsSecret(texture) or (texture ~= 0 and texture ~= "")) then
            local okTex = pcall(b.icon.SetTexture, b.icon, texture)
            if not okTex then
                b.icon:SetTexture(ns.MediaPath("ElderSign.tga"))
            end
        else
            b.icon:SetTexture(ns.MediaPath("ElderSign.tga"))
        end
    end

    ApplyUninterruptibleState(b, notInterruptible, unit, cfg)

    local sMS = ns.SafeNumber(startMS, nil)
    local eMS = ns.SafeNumber(endMS, nil)
    local barWidth = GetBarEffectiveWidth(b, cfg, ucfg)

    b.useDurationObj = false
    b.durationObj = nil
    local wasSecretTiming = b.secretTiming
    b.secretTiming = false

    local durObj = nil
    if isChannel and type(UnitChannelDuration) == "function" then
        local ok, d = pcall(UnitChannelDuration, unit)
        if ok then durObj = d end
    elseif not isChannel and type(UnitCastingDuration) == "function" then
        local ok, d = pcall(UnitCastingDuration, unit)
        if ok then durObj = d end
    end

    if durObj ~= nil and type(b.bar.SetTimerDuration) == "function" then
        local interp = (Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate) or 0
        local dir = isChannel
            and ((Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime) or 1)
            or ((Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.ElapsedTime) or 0)
        local okSet = pcall(b.bar.SetTimerDuration, b.bar, durObj, interp, dir)
        if okSet then
            b.useDurationObj = true
            b.durationObj = durObj
            b.secretTiming = false
            if b.spark then b.spark:Hide() end
        end
    end

    if b.safeZone then
        if unit == "player" and cfg.showLatency and sMS and eMS and eMS > sMS and GetNetStats then
            local dur = (eMS - sMS) / 1000
            local _, _, _, worldLat = GetNetStats()
            local latSec = ns.Clamp((ns.SafeNumber(worldLat, 0)) / 1000, 0, dur * 0.45)
            local frac = latSec / dur
            b.safeZone:SetWidth(math.max(1, barWidth * frac))
            b.safeZone:Show()
        else
            b.safeZone:Hide()
        end
    end

    if not b.useDurationObj then
        ClearBarTimer(b)
        if sMS and eMS and eMS > sMS then
            b.secretTiming = false
            b.startSec = sMS / 1000
            b.endSec = eMS / 1000
            b.duration = b.endSec - b.startSec
            b.bar:SetMinMaxValues(0, b.duration)
            local now = GetTime and GetTime() or b.startSec
            local initVal = isChannel and ns.Clamp(b.endSec - now, 0, b.duration) or ns.Clamp(now - b.startSec, 0, b.duration)
            b.bar:SetValue(initVal)
            if b.spark then
                if cfg.showSpark ~= false and barWidth > 0 then
                    local frac = (b.duration > 0) and ns.Clamp(initVal / b.duration, 0, 1) or 0
                    b.spark:ClearAllPoints()
                    b.spark:SetPoint("CENTER", b.bar, "LEFT", frac * barWidth, 0)
                    b.spark:Show()
                else
                    b.spark:Hide()
                end
            end
        else
            b.secretTiming = true
            if not wasSecretTiming then
                b.pulseTime = 0
            end
            b.bar:SetMinMaxValues(0, 1)
            b.bar:SetValue(1)
            if b.spark then b.spark:Hide() end
            if b.safeZone then b.safeZone:Hide() end
        end
    end

    b:SetAlpha(1)
    b:Show()
end

local function StopCast(unit, failed)
    local b = bars[unit]
    if not b then return end
    if not failed and b.fadeOut then
        return
    end
    local wasShown = b:IsShown() or b.casting or b.channeling
    b.casting = false
    b.channeling = false
    b.durationObj = nil
    b.useDurationObj = false
    b.secretTiming = false
    ClearBarTimer(b)
    if b.spark then b.spark:Hide() end
    if b.safeZone then b.safeZone:Hide() end
    if b.unintShield then
        b.unintShield:SetAlpha(0)
        b.unintShield:Hide()
    end
    if b.unintOverlay then
        b.unintOverlay:SetAlpha(0)
        b.unintOverlay:Hide()
    end

    if failed and wasShown then
        local dr, dg, db = ns.Theme:GetColor("danger")
        b.bar:SetMinMaxValues(0, 1)
        b.bar:SetValue(1)
        b.bar:SetStatusBarColor(dr, dg, db, 1)
        b.fadeOut = true
        b.fadeTimer = 0.35
        b:SetAlpha(1)
        b:Show()
    else
        HideCastBarClean(b)
    end
end

local function SyncUnitCast(unit)
    local b = bars[unit]
    if not b then return end
    if not ns:IsModuleEnabled("CastBars") then
        HideCastBarClean(b)
        return
    end
    local cfg = ns.db and ns.db.castBars
    local ucfg = cfg and cfg[b.key]
    if not (cfg and ucfg and ucfg.enabled) then
        HideCastBarClean(b)
        return
    end
    if unit ~= "player" and UnitExists and not ns.SafeBool(UnitExists(unit), true) then
        HideCastBarClean(b)
        return
    end

    StartCast(unit, false)
    if not b.casting then
        StartCast(unit, true)
    end
    if not (b.casting or b.channeling) then
        HideCastBarClean(b)
    end
end

local function BuildCastBar(spec)
    local f = CreateFrame("Frame", "RlyehUI_" .. spec.moverId, UIParent, "BackdropTemplate")
    f.unit = spec.unit
    f.key = spec.key
    f:SetSize(240, 20)
    f:SetClampedToScreen(true)
    ns.SkinFrame(f, { bgKey = "bg", borderKey = "border", borderStyle = "clean", ornaments = false })

    local iconBox = CreateFrame("Frame", nil, f, "BackdropTemplate")
    iconBox:SetPoint("TOPLEFT", 3, -3)
    iconBox:SetSize(14, 14)
    ns.SkinFrame(iconBox, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })
    local icon = iconBox:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.iconBox = iconBox
    f.icon = icon

    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetStatusBarTexture(ns.Theme:GetBarTexture())
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    f.bar = bar

    if spec.unit == "player" then
        local sz = bar:CreateTexture(nil, "OVERLAY", nil, 1)
        sz:SetTexture(WHITE8X8)
        sz:SetPoint("TOPRIGHT", 0, 0)
        sz:SetPoint("BOTTOMRIGHT", 0, 0)
        sz:SetVertexColor(0.95, 0.25, 0.35, 0.45)
        sz:Hide()
        f.safeZone = sz
    end

    local wr, wg, wb = ns.Theme:GetColor("warning")

    local unintOverlay = CreateFrame("Frame", nil, bar)
    unintOverlay:SetAllPoints(bar)
    unintOverlay:SetFrameLevel(bar:GetFrameLevel() + 1)
    local uFill = unintOverlay:CreateTexture(nil, "ARTWORK")
    uFill:SetAllPoints()
    uFill:SetTexture(WHITE8X8)
    uFill:SetVertexColor(wr, wg, wb, 0.35)
    local uTop = unintOverlay:CreateTexture(nil, "OVERLAY")
    uTop:SetTexture(WHITE8X8)
    uTop:SetHeight(2)
    uTop:SetPoint("TOPLEFT", 0, 0)
    uTop:SetPoint("TOPRIGHT", 0, 0)
    uTop:SetVertexColor(wr, wg, wb, 1)
    local uBot = unintOverlay:CreateTexture(nil, "OVERLAY")
    uBot:SetTexture(WHITE8X8)
    uBot:SetHeight(2)
    uBot:SetPoint("BOTTOMLEFT", 0, 0)
    uBot:SetPoint("BOTTOMRIGHT", 0, 0)
    uBot:SetVertexColor(wr, wg, wb, 1)
    unintOverlay.fill = uFill
    unintOverlay.topEdge = uTop
    unintOverlay.botEdge = uBot
    unintOverlay:SetAlpha(0)
    unintOverlay:Hide()
    f.unintOverlay = unintOverlay

    local textOverlay = CreateFrame("Frame", nil, bar)
    textOverlay:SetAllPoints(bar)
    textOverlay:SetFrameLevel(bar:GetFrameLevel() + 4)

    local spark = textOverlay:CreateTexture(nil, "ARTWORK")
    spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    spark:SetBlendMode("ADD")
    spark:SetSize(16, 36)
    spark:Hide()
    f.spark = spark

    local spellFS = textOverlay:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(spellFS, 11, "OUTLINE")
    spellFS:SetPoint("LEFT", 6, 0)
    spellFS:SetPoint("RIGHT", -44, 0)
    spellFS:SetJustifyH("LEFT")
    if spellFS.SetWordWrap then spellFS:SetWordWrap(false) end
    f.spellText = spellFS

    local timerFS = textOverlay:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(timerFS, 10, "OUTLINE")
    timerFS:SetPoint("RIGHT", -5, 0)
    timerFS:SetJustifyH("RIGHT")
    f.timerText = timerFS

    local shield = CreateFrame("Frame", nil, f, "BackdropTemplate")
    shield:SetSize(14, 14)
    shield:SetFrameLevel(f:GetFrameLevel() + 6)
    shield:SetPoint("CENTER", iconBox, "TOPLEFT", 2, -2)
    ns.SkinFrame(shield, { bgKey = "bg", borderKey = "warning", borderStyle = "clean", ornaments = false })
    local shieldTex = shield:CreateTexture(nil, "OVERLAY")
    shieldTex:SetPoint("TOPLEFT", 2, -2)
    shieldTex:SetPoint("BOTTOMRIGHT", -2, 2)
    shieldTex:SetTexture(ns.MediaPath("ElderSign.tga"))
    shieldTex:SetVertexColor(wr, wg, wb, 1)
    shield.tex = shieldTex
    shield:SetAlpha(0)
    shield:Hide()
    f.unintShield = shield

    f:SetScript("OnUpdate", function(self, elapsed)
        if self.fadeOut then
            if self.spark then self.spark:Hide() end
            self.fadeTimer = (self.fadeTimer or 0) - elapsed
            if self.fadeTimer <= 0 then
                self.fadeOut = false
                self:SetAlpha(1)
                self:Hide()
            else
                self:SetAlpha(ns.Clamp(self.fadeTimer / 0.35, 0, 1))
            end
            return
        end
        if not (self.casting or self.channeling) then return end

        local cfg = ns.db and ns.db.castBars

        if self.useDurationObj and self.durationObj then
            if self.spark then self.spark:Hide() end
            if (self.unit == "target" or self.unit == "focus") and UnitExists and not ns.SafeBool(UnitExists(self.unit), true) then
                HideCastBarClean(self)
                return
            end
            if cfg and cfg.showTimer and self.durationObj.GetRemainingDuration then
                local okRem, rem = pcall(self.durationObj.GetRemainingDuration, self.durationObj)
                if okRem and rem ~= nil then
                    local okFmt = pcall(self.timerText.SetFormattedText, self.timerText, "%.1fs", rem)
                    if not okFmt then
                        self.timerText:SetText("")
                    end
                    if not ns.IsSecret(rem) and type(rem) == "number" and rem <= 0 then
                        StopCast(self.unit, false)
                        return
                    end
                else
                    self.timerText:SetText("")
                end
            else
                self.timerText:SetText("")
            end
            return
        end

        if self.secretTiming then
            if self.spark then self.spark:Hide() end
            self.pulseTime = (self.pulseTime or 0) + (elapsed or 0)
            self:SetAlpha(0.7 + 0.3 * math.sin(self.pulseTime * 5))
            if cfg and cfg.showTimer then
                self.timerText:SetText("...")
            else
                self.timerText:SetText("")
            end
            return
        end

        local now = GetTime and GetTime() or 0
        local frac = 0
        if self.casting then
            local prog = now - self.startSec
            if prog >= self.duration then
                StopCast(self.unit, false)
                return
            end
            local val = ns.Clamp(prog, 0, self.duration)
            self.bar:SetValue(val)
            frac = (self.duration > 0) and ns.Clamp(val / self.duration, 0, 1) or 0
            if cfg and cfg.showTimer then
                self.timerText:SetText(string.format("%.1fs", math.max(0, self.endSec - now)))
            else
                self.timerText:SetText("")
            end
        elseif self.channeling then
            local rem = self.endSec - now
            if rem <= 0 then
                StopCast(self.unit, false)
                return
            end
            local val = ns.Clamp(rem, 0, self.duration)
            self.bar:SetValue(val)
            frac = (self.duration > 0) and ns.Clamp(val / self.duration, 0, 1) or 0
            if cfg and cfg.showTimer then
                self.timerText:SetText(string.format("%.1fs", math.max(0, rem)))
            else
                self.timerText:SetText("")
            end
        end

        if self.spark then
            if cfg and cfg.showSpark ~= false then
                local width = self.bar:GetWidth() or 0
                if width > 0 then
                    self.spark:ClearAllPoints()
                    self.spark:SetPoint("CENTER", self.bar, "LEFT", frac * width, 0)
                    self.spark:Show()
                else
                    self.spark:Hide()
                end
            else
                self.spark:Hide()
            end
        end
    end)

    f:Hide()
    bars[spec.unit] = f
    ns.Mover:Register(spec.moverId, spec.label, f, nil, nil, "castBars")
    return f
end

function CB:Init()
    for _, sp in ipairs(CAST_UNITS) do
        BuildCastBar(sp)
    end
    watcher = CreateFrame("Frame", nil, UIParent)
    watcher:SetScript("OnEvent", function(_, event, unit)
        if not ns:IsModuleEnabled("CastBars") then return end
        if event == "PLAYER_TARGET_CHANGED" then
            SyncUnitCast("target")
            return
        elseif event == "PLAYER_FOCUS_CHANGED" then
            SyncUnitCast("focus")
            return
        elseif event == "PLAYER_ENTERING_WORLD" then
            SyncUnitCast("player")
            SyncUnitCast("target")
            SyncUnitCast("focus")
            ApplyBlizzardCastBarSuppression(false)
            return
        end
        if not unit or not bars[unit] then return end
        if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED" then
            StartCast(unit, false)
        elseif event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
            StartCast(unit, true)
        elseif event == "UNIT_SPELLCAST_INTERRUPTIBLE" or event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE"
            or event == "UNIT_SPELLCAST_EMPOWER_START" or event == "UNIT_SPELLCAST_EMPOWER_UPDATE" then
            SyncUnitCast(unit)
        elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" or event == "UNIT_SPELLCAST_EMPOWER_STOP" then
            StopCast(unit, false)
        elseif event == "UNIT_SPELLCAST_FAILED" then
            local activeCast = UnitCastingInfo and UnitCastingInfo(unit)
            local activeChan = UnitChannelInfo and UnitChannelInfo(unit)
            if activeCast ~= nil or activeChan ~= nil then
                return
            end
            StopCast(unit, true)
        elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
            StopCast(unit, true)
        end
    end)
end

function CB:Enable()
    if watcher then
        local evs = {
            "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
            "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED",
            "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP",
            "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
            "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_UPDATE", "UNIT_SPELLCAST_EMPOWER_STOP",
            "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "PLAYER_ENTERING_WORLD",
        }
        for _, ev in ipairs(evs) do
            pcall(function() watcher:RegisterEvent(ev) end)
        end
    end
end

function CB:Disable()
    if watcher then watcher:UnregisterAllEvents() end
    for _, b in pairs(bars) do
        HideCastBarClean(b)
    end
    ApplyBlizzardCastBarSuppression(true)
end

function CB:Apply()
    local cfg = ns.db and ns.db.castBars
    if not cfg then return end
    for _, sp in ipairs(CAST_UNITS) do
        local b = bars[sp.unit]
        if b then
            RefreshCastVisuals(b)
            local ucfg = cfg[b.key]
            if not (ucfg and ucfg.enabled) then
                HideCastBarClean(b)
            end
        end
    end
    ApplyBlizzardCastBarSuppression(false)
end

ns:RegisterModule("CastBars", {
    title = "Eldritch Cast Bars",
    desc = "Movable Player, Target & Focus cast bars with spell icons, uninterruptible glows, and latency safe zone.",
    order = 20,
    defaultEnabled = true,
}, CB)

