local addonName, ns = ...

local XP = {}
ns.XPBar = XP

local container = nil
local bar = nil
local restedBar = nil
local txtFS = nil
local lastXP = nil
local eventsRegistered = false

local function NotifyActionBars()
    if ns.ActionBars and ns.ActionBars.ApplyLayout then
        ns.ActionBars:ApplyLayout()
    end
end

local function UpdateXPDisplay()
    if not container or not ns:IsModuleEnabled("XPBar") then return end
    local cfg = ns.db and ns.db.xpBar
    if not (cfg and cfg.enabled) then
        container:Hide()
        return
    end

    local tex = ns.Theme:GetBarTexture()
    bar:SetStatusBarTexture(tex)
    restedBar:SetStatusBarTexture(tex)

    local lvl = UnitLevel and ns.SafeNumber(UnitLevel("player"), 1) or 1
    local maxLvl = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
    local showXP = (lvl < maxLvl) and UnitXP and UnitXPMax

    if showXP then
        local cur = ns.SafeNumber(UnitXP("player"), 0)
        local maxv = math.max(1, ns.SafeNumber(UnitXPMax("player"), 1))
        if lastXP ~= nil and cur > lastXP then
            ns.sessionGainedXP = (ns.sessionGainedXP or 0) + (cur - lastXP)
        end
        lastXP = cur

        local rest = (cfg.showRested and GetXPExhaustion) and ns.SafeNumber(GetXPExhaustion(), 0) or 0
        bar:SetMinMaxValues(0, maxv)
        bar:SetValue(cur)
        local ar, ag, ab = ns.Theme:GetColor("accent")
        bar:SetStatusBarColor(ar, ag, ab, 1)

        if rest > 0 then
            restedBar:SetMinMaxValues(0, maxv)
            restedBar:SetValue(math.min(maxv, cur + rest))
            local mr, mg, mb = ns.Theme:GetColor("mana")
            restedBar:SetStatusBarColor(mr, mg, mb, 0.40)
            restedBar:Show()
        else
            restedBar:Hide()
        end

        local pct = (cur / maxv) * 100
        local restTxt = rest > 0 and string.format(" (+%s rested)", ns.FormatNumber(rest, "short") or "0") or ""
        txtFS:SetText(string.format("Lv %d · %s / %s (%.1f%%)%s",
            lvl, ns.FormatNumber(cur, "short") or "0", ns.FormatNumber(maxv, "short") or "0", pct, restTxt))
        container:Show()
        return
    end

    if cfg.showReputation and GetWatchedFactionInfo then
        local name, standing, minV, maxV, val = GetWatchedFactionInfo()
        name = ns.SafeString(name, nil)
        if name and maxV and minV and maxV > minV then
            local span = maxV - minV
            local prog = val - minV
            restedBar:Hide()
            bar:SetMinMaxValues(0, span)
            bar:SetValue(prog)
            local sr, sg, sb = ns.Theme:GetColor("success")
            bar:SetStatusBarColor(sr, sg, sb, 1)
            txtFS:SetText(string.format("%s · %d / %d (%.1f%%)", name, prog, span, (prog / span) * 100))
            container:Show()
            return
        end
    end

    container:Hide()
end

local function RefreshXP()
    if not container or not ns:IsModuleEnabled("XPBar") then return end
    local wasShown = container:IsShown() and true or false
    UpdateXPDisplay()
    local nowShown = container:IsShown() and true or false
    if wasShown ~= nowShown then
        NotifyActionBars()
    end
end

function XP:Init()
    container = CreateFrame("Frame", "RlyehUI_XPBar", UIParent, "BackdropTemplate")
    container:SetSize(460, 12)
    container:SetClampedToScreen(true)
    container:EnableMouse(true)
    ns.SkinFrame(container, { bgKey = "bg", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

    restedBar = CreateFrame("StatusBar", nil, container)
    restedBar:SetPoint("TOPLEFT", 2, -2)
    restedBar:SetPoint("BOTTOMRIGHT", -2, 2)
    restedBar:SetFrameLevel(container:GetFrameLevel() + 1)

    bar = CreateFrame("StatusBar", nil, container)
    bar:SetPoint("TOPLEFT", 2, -2)
    bar:SetPoint("BOTTOMRIGHT", -2, 2)
    bar:SetFrameLevel(container:GetFrameLevel() + 2)

    txtFS = bar:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(txtFS, 10, "OUTLINE")
    txtFS:SetPoint("CENTER", 0, 0)

    container:SetScript("OnEnter", function(self)
        if ns.db and ns.db.xpBar and ns.db.xpBar.showTextOnHover then
            txtFS:Show()
        end
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine("Ascension Progress", 0.18, 0.83, 0.75)
            local elapsed = math.max(1, (GetTime and GetTime() or 1) - (ns.sessionStart or 0))
            local gained = ns.sessionGainedXP or 0
            local xph = math.floor((gained / elapsed) * 3600 + 0.5)
            GameTooltip:AddDoubleLine("Session XP:", ns.FormatNumber(gained, "full") or "0", 0.7, 0.75, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("XP / Hour:", ns.FormatNumber(xph, "full") or "0", 0.7, 0.75, 0.8, 0.18, 0.83, 0.75)
            if xph > 0 and UnitXP and UnitXPMax then
                local rem = math.max(0, ns.SafeNumber(UnitXPMax("player"), 0) - ns.SafeNumber(UnitXP("player"), 0))
                GameTooltip:AddDoubleLine("Est. Time to Level:", ns.FormatDuration((rem / xph) * 3600), 0.7, 0.75, 0.8, 0.96, 0.75, 0.28)
            end
            GameTooltip:Show()
        end
    end)
    container:SetScript("OnLeave", function()
        if ns.db and ns.db.xpBar and ns.db.xpBar.showTextOnHover then
            txtFS:Hide()
        end
        if GameTooltip then GameTooltip:Hide() end
    end)

    ns.Mover:Register("XPBar", "XP & Reputation Bar", container, nil, nil, "xpBar")
end

function XP:Enable()
    if eventsRegistered then return end
    eventsRegistered = true
    ns:RegisterEvent("PLAYER_XP_UPDATE", RefreshXP)
    ns:RegisterEvent("UPDATE_EXHAUSTION", RefreshXP)
    ns:RegisterEvent("UPDATE_FACTION", RefreshXP)
    ns:RegisterEvent("PLAYER_LEVEL_UP", function(_, newLevel)
        lastXP = 0
        RefreshXP()
    end)
    ns:RegisterEvent("PLAYER_ENTERING_WORLD", RefreshXP)
end

function XP:Disable()
    if container then container:Hide() end
    NotifyActionBars()
end

function XP:Apply()
    local cfg = ns.db and ns.db.xpBar
    if not (container and cfg) then return end
    ns.RestyleFrame(container)
    container:SetSize(cfg.width or 460, cfg.height or 12)
    if cfg.showTextOnHover then txtFS:Hide() else txtFS:Show() end
    UpdateXPDisplay()
    NotifyActionBars()
end

ns:RegisterModule("XPBar", {
    title = "Experience & Reputation Bar",
    desc = "Sleek movable XP bar with rested XP overlay, automatic max-level reputation switch, and XP/hour ETA.",
    order = 70,
    defaultEnabled = true,
}, XP)
