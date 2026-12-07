local addonName, ns = ...

local CB = {}
ns.CastBars = CB

local CAST_UNITS = {
    { unit = "player", key = "player", moverId = "PlayerCastBar", label = "Player Cast Bar" },
    { unit = "target", key = "target", moverId = "TargetCastBar", label = "Target Cast Bar" },
    { unit = "focus", key = "focus", moverId = "FocusCastBar", label = "Focus Cast Bar" },
}

local bars = {}
local watcher = nil
local blizzHidden = false

local function SetBlizzPlayerCastHidden(hide)
    local bf = PlayerCastingBarFrame or CastingBarFrame
    if not bf then return end
    ns.DeferCombat("CB_BlizzHide", function()
        if hide then
            pcall(function() bf:UnregisterAllEvents() end)
            pcall(function() bf:Hide() end)
        else
            pcall(function() bf:Show() end)
        end
        blizzHidden = hide
    end)
end

local function RefreshCastVisuals(b)
    local cfg = ns.db and ns.db.castBars
    local ucfg = cfg and cfg[b.key]
    if not ucfg then return end

    ns.RestyleFrame(b)
    b:SetSize(ucfg.width or 240, ucfg.height or 20)
    b.bar:SetStatusBarTexture(ns.Theme:GetBarTexture())

    local iconSize = (ucfg.height or 20)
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

    if not name and not text then
        b:Hide()
        return
    end

    b.casting = not isChannel
    b.channeling = isChannel and true or false
    b.fadeOut = false

    local label = text or name
    if ns.IsSecret(label) then
        b.spellText:SetFormattedText("%s", label)
    else
        b.spellText:SetText(tostring(label or "Casting"))
    end

    if texture and b.icon then
        b.icon:SetTexture(texture)
    else
        b.icon:SetTexture(ns.MediaPath("ElderSign.tga"))
    end

    local uninterruptible = ns.SafeBool(notInterruptible, false)
    if uninterruptible then
        local wr, wg, wb = ns.Theme:GetColor("warning")
        b.bar:SetStatusBarColor(wr, wg, wb, 1)
    elseif unit == "target" or unit == "focus" then
        local dr, dg, db = ns.Theme:GetColor("danger")
        b.bar:SetStatusBarColor(dr, dg, db, 1)
    else
        local ar, ag, ab = ns.Theme:GetColor("accent")
        b.bar:SetStatusBarColor(ar, ag, ab, 1)
    end

    local sMS = ns.SafeNumber(startMS, nil)
    local eMS = ns.SafeNumber(endMS, nil)
    if sMS and eMS and eMS > sMS then
        b.secretTiming = false
        b.startSec = sMS / 1000
        b.endSec = eMS / 1000
        b.duration = b.endSec - b.startSec
        b.bar:SetMinMaxValues(0, b.duration)
        b.bar:SetValue(isChannel and b.duration or 0)

        if b.safeZone and unit == "player" and cfg.showLatency and GetNetStats then
            local _, _, _, worldLat = GetNetStats()
            local latSec = ns.Clamp((ns.SafeNumber(worldLat, 0)) / 1000, 0, b.duration * 0.45)
            local frac = latSec / b.duration
            local bw = b.bar:GetWidth() or 200
            b.safeZone:SetWidth(math.max(1, bw * frac))
            b.safeZone:Show()
        elseif b.safeZone then
            b.safeZone:Hide()
        end
    else
        -- Secret timing fallback: shimmer pulse, never do math on secret startMS/endMS
        b.secretTiming = true
        b.bar:SetMinMaxValues(0, 1)
        b.bar:SetValue(1)
        if b.safeZone then b.safeZone:Hide() end
    end

    b:SetAlpha(1)
    b:Show()
end

local function StopCast(unit, failed)
    local b = bars[unit]
    if not b then return end
    b.casting = false
    b.channeling = false
    if failed then
        local dr, dg, db = ns.Theme:GetColor("danger")
        b.bar:SetStatusBarColor(dr, dg, db, 1)
        b.fadeOut = true
        b.fadeTimer = 0.35
    else
        b:Hide()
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
    iconBox:SetSize(16, 16)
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
        local sz = bar:CreateTexture(nil, "OVERLAY")
        sz:SetTexture("Interface\\Buttons\\WHITE8X8")
        sz:SetPoint("TOPRIGHT", 0, 0)
        sz:SetPoint("BOTTOMRIGHT", 0, 0)
        sz:SetVertexColor(0.95, 0.25, 0.35, 0.45)
        sz:Hide()
        f.safeZone = sz
    end

    local spellFS = bar:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(spellFS, 11, "OUTLINE")
    spellFS:SetPoint("LEFT", 6, 0)
    spellFS:SetPoint("RIGHT", -44, 0)
    spellFS:SetJustifyH("LEFT")
    f.spellText = spellFS

    local timerFS = bar:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(timerFS, 10, "OUTLINE")
    timerFS:SetPoint("RIGHT", -5, 0)
    timerFS:SetJustifyH("RIGHT")
    f.timerText = timerFS

    f:SetScript("OnUpdate", function(self, elapsed)
        if self.fadeOut then
            self.fadeTimer = (self.fadeTimer or 0) - elapsed
            if self.fadeTimer <= 0 then
                self.fadeOut = false
                self:Hide()
            else
                self:SetAlpha(ns.Clamp(self.fadeTimer / 0.35, 0, 1))
            end
            return
        end
        if not (self.casting or self.channeling) then return end
        if self.secretTiming then
            self.timerText:SetText("")
            return
        end
        local now = GetTime and GetTime() or 0
        if self.casting then
            local prog = now - self.startSec
            if prog >= self.duration then
                StopCast(self.unit, false)
                return
            end
            self.bar:SetValue(ns.Clamp(prog, 0, self.duration))
            if ns.db and ns.db.castBars and ns.db.castBars.showTimer then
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
            self.bar:SetValue(ns.Clamp(rem, 0, self.duration))
            if ns.db and ns.db.castBars and ns.db.castBars.showTimer then
                self.timerText:SetText(string.format("%.1fs", math.max(0, rem)))
            else
                self.timerText:SetText("")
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
            StartCast("target", false)
            if not bars.target:IsShown() then StartCast("target", true) end
            return
        elseif event == "PLAYER_FOCUS_CHANGED" then
            StartCast("focus", false)
            if not bars.focus:IsShown() then StartCast("focus", true) end
            return
        end
        if not unit or not bars[unit] then return end
        if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED" then
            StartCast(unit, false)
        elseif event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
            StartCast(unit, true)
        elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" or event == "UNIT_SPELLCAST_SUCCEEDED" then
            if event ~= "UNIT_SPELLCAST_SUCCEEDED" then
                StopCast(unit, false)
            end
        elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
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
            "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
        }
        for _, ev in ipairs(evs) do
            pcall(function() watcher:RegisterEvent(ev) end)
        end
    end
end

function CB:Disable()
    if watcher then watcher:UnregisterAllEvents() end
    for _, b in pairs(bars) do b:Hide() end
    if blizzHidden then SetBlizzPlayerCastHidden(false) end
end

function CB:Apply()
    local cfg = ns.db and ns.db.castBars
    if not cfg then return end
    for _, sp in ipairs(CAST_UNITS) do
        local b = bars[sp.unit]
        if b then
            RefreshCastVisuals(b)
        end
    end
    SetBlizzPlayerCastHidden(cfg.hideBlizzardPlayerCast and true or false)
end

ns:RegisterModule("CastBars", {
    title = "Eldritch Cast Bars",
    desc = "Movable Player, Target & Focus cast bars with spell icons, uninterruptible glows, and latency safe zone.",
    order = 20,
    defaultEnabled = true,
}, CB)
