local addonName, ns = ...

local AB = {}
ns.ActionBars = AB

local BAR_PREFIXES = {
    { prefix = "ActionButton", count = 12, barName = "MainActionBar", bindPrefix = "ACTIONBUTTON" },
    { prefix = "MultiBarBottomLeftButton", count = 12, barName = "MultiBarBottomLeft", bindPrefix = "MULTIACTIONBAR1BUTTON" },
    { prefix = "MultiBarBottomRightButton", count = 12, barName = "MultiBarBottomRight", bindPrefix = "MULTIACTIONBAR2BUTTON" },
    { prefix = "MultiBarRightButton", count = 12, barName = "MultiBarRight", bindPrefix = "MULTIACTIONBAR3BUTTON" },
    { prefix = "MultiBarLeftButton", count = 12, barName = "MultiBarLeft", bindPrefix = "MULTIACTIONBAR4BUTTON" },
    { prefix = "MultiBar5Button", count = 12, barName = "MultiBar5", bindPrefix = "MULTIACTIONBAR5BUTTON" },
    { prefix = "MultiBar6Button", count = 12, barName = "MultiBar6", bindPrefix = "MULTIACTIONBAR6BUTTON" },
    { prefix = "MultiBar7Button", count = 12, barName = "MultiBar7", bindPrefix = "MULTIACTIONBAR7BUTTON" },
    { prefix = "PetActionButton", count = 10, barName = "PetActionBar", bindPrefix = "BONUSACTIONBUTTON" },
    { prefix = "StanceButton", count = 10, barName = "StanceBar", bindPrefix = "SHAPESHIFTBUTTON" },
}

local skinnedButtons = {}
local keybindOverlay = nil
local keybindBanner = nil
local keybindActive = false
local hoveredButton = nil

local function ShortenHotkey(text)
    if not text or text == "" or text == RANGE_INDICATOR then return text end
    local s = text
    s = s:gsub("SHIFT%-", "S-")
    s = s:gsub("CTRL%-", "C-")
    s = s:gsub("ALT%-", "A-")
    s = s:gsub("Shift%-", "S-")
    s = s:gsub("Ctrl%-", "C-")
    s = s:gsub("Alt%-", "A-")
    s = s:gsub("Mouse Wheel Up", "MWU")
    s = s:gsub("Mouse Wheel Down", "MWD")
    s = s:gsub("Middle Mouse", "M3")
    s = s:gsub("Mouse Button ", "M")
    s = s:gsub("Num Pad ", "N")
    s = s:gsub("Spacebar", "Spc")
    return s
end

local function SkinActionButton(btn, bindCmd)
    if not btn then return end
    btn._rlyehBindCmd = bindCmd

    if not skinnedButtons[btn] then
        local overlay = CreateFrame("Frame", nil, btn, "BackdropTemplate")
        overlay:SetPoint("TOPLEFT", -1, 1)
        overlay:SetPoint("BOTTOMRIGHT", 1, -1)
        overlay:SetFrameLevel(math.max(1, (btn:GetFrameLevel() or 1) + 2))
        overlay:EnableMouse(false)
        ns.SkinFrame(overlay, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false, alpha = 0 })
        btn._rlyehOverlay = overlay

        local icon = btn.icon or _G[btn:GetName() .. "Icon"]
        if icon and icon.SetTexCoord then
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        local norm = btn.NormalTexture or (btn.GetNormalTexture and btn:GetNormalTexture()) or _G[btn:GetName() .. "NormalTexture"]
        if norm and norm.SetAlpha then
            norm:SetAlpha(0)
        end
        local slotBg = btn.SlotBackground
        if slotBg and slotBg.SetAlpha then
            slotBg:SetAlpha(0.35)
        end

        btn:HookScript("OnEnter", function(self)
            if keybindActive then
                AB:BindAttach(self)
            end
        end)

        skinnedButtons[btn] = true
    else
        ns.RestyleFrame(btn._rlyehOverlay)
    end

    local cfg = ns.db and ns.db.actionBars
    if not cfg then return end

    local hotkey = btn.HotKey or _G[btn:GetName() .. "HotKey"]
    if hotkey and hotkey.GetText then
        ns.UI.SetFont(hotkey, 10, "OUTLINE")
        if cfg.cleanHotkeys then
            local txt = hotkey:GetText()
            if txt and not ns.IsSecret(txt) then
                hotkey:SetText(ShortenHotkey(txt))
            end
        end
    end

    local macroName = btn.Name or _G[btn:GetName() .. "Name"]
    if macroName then
        if cfg.showMacroNames then
            macroName:SetAlpha(1)
        else
            macroName:SetAlpha(0)
        end
    end
end

local function SetGryphonsHidden(hide)
    ns.DeferCombat("AB_Gryphons", function()
        local targets = {
            MainMenuBarArtFrame and MainMenuBarArtFrame.LeftEndCap,
            MainMenuBarArtFrame and MainMenuBarArtFrame.RightEndCap,
            MainMenuBarArtFrame and MainMenuBarArtFrame.Background,
            MainMenuBar and MainMenuBar.EndCaps,
            MainMenuBarLeftEndCap,
            MainMenuBarRightEndCap,
        }
        for _, f in ipairs(targets) do
            if f then
                if hide then f:Hide() else f:Show() end
            end
        end
    end)
end

function AB:UpdateBarFade()
    local cfg = ns.db and ns.db.actionBars
    if not cfg then return end
    local inCombat = InCombatLockdown and InCombatLockdown()
    local targetAlpha = 1.0
    if cfg.fadeOutOfCombat and not inCombat and not keybindActive then
        targetAlpha = cfg.oocAlpha or 0.40
    end
    for _, spec in ipairs(BAR_PREFIXES) do
        local bar = _G[spec.barName]
        if bar and bar.SetAlpha then
            if bar.IsMouseOver and bar:IsMouseOver() then
                bar:SetAlpha(1.0)
            else
                bar:SetAlpha(targetAlpha)
            end
        end
    end
end

-- Quick Hover-Bind Mode
local function EnsureKeybindFrames()
    if keybindOverlay then return end

    keybindBanner = CreateFrame("Frame", "RlyehUI_KeybindBanner", UIParent, "BackdropTemplate")
    keybindBanner:SetSize(440, 74)
    keybindBanner:SetPoint("TOP", UIParent, "TOP", 0, -56)
    keybindBanner:SetFrameStrata("DIALOG")
    ns.SkinFrame(keybindBanner, { bgKey = "bg", borderKey = "border", borderStyle = "eldritch", cornerSize = 18 })

    local title = keybindBanner:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(title, 13, "OUTLINE")
    title:SetPoint("TOP", 0, -10)
    local ar, ag, ab = ns.Theme:GetColor("accent")
    title:SetTextColor(ar, ag, ab)
    title:SetText("Eldritch Quick-Bind Mode")

    local sub = keybindBanner:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(sub, 11, "")
    sub:SetPoint("TOP", title, "BOTTOM", 0, -4)
    sub:SetText("Hover any action button and press a key or mouse button. ESC to save & exit.")

    local doneBtn = ns.UI.CreateButton(keybindBanner, "Finish & Save", 120, 22, function()
        AB:ToggleKeybindMode(false)
    end)
    doneBtn:SetPoint("BOTTOM", 0, 8)
    keybindBanner:Hide()

    keybindOverlay = CreateFrame("Button", "RlyehUI_KeybindHover", UIParent, "BackdropTemplate")
    keybindOverlay:SetFrameStrata("FULLSCREEN_DIALOG")
    keybindOverlay:EnableKeyboard(true)
    keybindOverlay:EnableMouseWheel(true)
    keybindOverlay:RegisterForClicks("AnyUp")
    ns.SkinFrame(keybindOverlay, { bgKey = "accentSoft", borderKey = "accent", borderStyle = "clean", ornaments = false, alpha = 0.42 })

    local infoFS = keybindOverlay:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(infoFS, 10, "OUTLINE")
    infoFS:SetPoint("BOTTOM", keybindOverlay, "TOP", 0, 4)
    infoFS:SetText("")
    keybindOverlay.infoFS = infoFS

    local function ApplyBindKey(key)
        if not hoveredButton or not hoveredButton._rlyehBindCmd then return end
        if InCombatLockdown and InCombatLockdown() then return end
        if key == "ESCAPE" then
            AB:ToggleKeybindMode(false)
            return
        end
        if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then
            return
        end
        local cmd = hoveredButton._rlyehBindCmd
        if key == "RightButton" or key == "DELETE" or key == "BACKSPACE" then
            if GetBindingKey and SetBinding then
                local existing = GetBindingKey(cmd)
                if existing then
                    SetBinding(existing)
                end
            end
            ns:Print("Cleared binding for " .. cmd)
        else
            local prefix = ""
            if IsAltKeyDown and IsAltKeyDown() then prefix = prefix .. "ALT-" end
            if IsControlKeyDown and IsControlKeyDown() then prefix = prefix .. "CTRL-" end
            if IsShiftKeyDown and IsShiftKeyDown() then prefix = prefix .. "SHIFT-" end
            local fullKey = prefix .. key
            if SetBinding then
                pcall(SetBinding, fullKey, cmd)
            end
            ns:Print(string.format("Bound |cff2dd4bf%s|r -> %s", fullKey, cmd))
        end
        if SaveBindings and GetCurrentBindingSet then
            pcall(SaveBindings, GetCurrentBindingSet())
        end
        AB:BindAttach(hoveredButton)
    end

    keybindOverlay:SetScript("OnKeyDown", function(_, key)
        ApplyBindKey(key)
    end)
    keybindOverlay:SetScript("OnClick", function(_, btn)
        if btn == "LeftButton" then return end
        local map = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5", RightButton = "RightButton" }
        ApplyBindKey(map[btn] or btn)
    end)
    keybindOverlay:SetScript("OnMouseWheel", function(_, delta)
        ApplyBindKey(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
    end)
    keybindOverlay:SetScript("OnLeave", function(self)
        self:Hide()
        hoveredButton = nil
    end)
    keybindOverlay:Hide()
end

function AB:BindAttach(btn)
    if not keybindActive or not btn or not btn._rlyehBindCmd then return end
    EnsureKeybindFrames()
    hoveredButton = btn
    keybindOverlay:ClearAllPoints()
    keybindOverlay:SetAllPoints(btn)
    local cur = (GetBindingKey and GetBindingKey(btn._rlyehBindCmd)) or "Unbound"
    keybindOverlay.infoFS:SetText(btn._rlyehBindCmd .. " [" .. tostring(cur) .. "]")
    keybindOverlay:Show()
end

function AB:ToggleKeybindMode(force)
    if InCombatLockdown and InCombatLockdown() then
        ns:Print("Cannot toggle Quick-Bind mode in combat.")
        return
    end
    EnsureKeybindFrames()
    if force ~= nil then
        keybindActive = force and true or false
    else
        keybindActive = not keybindActive
    end
    if keybindActive then
        ns.RestyleFrame(keybindBanner)
        keybindBanner:Show()
        self:UpdateBarFade()
        ns:Print("Quick-Bind Mode enabled. Hover buttons & press keys.")
    else
        keybindBanner:Hide()
        keybindOverlay:Hide()
        hoveredButton = nil
        self:UpdateBarFade()
        ns:Print("Quick-Bind Mode saved & closed.")
    end
end

function AB:Init()
    ns:On("COMBAT_STATE", function(inCombat)
        if inCombat and keybindActive then
            AB:ToggleKeybindMode(false)
        end
        AB:UpdateBarFade()
    end)
end

function AB:Enable()
    ns:RegisterEvent("UPDATE_BINDINGS", function()
        if ns:IsModuleEnabled("ActionBars") then AB:Apply() end
    end)
end

function AB:Disable()
    if keybindActive then self:ToggleKeybindMode(false) end
    SetGryphonsHidden(false)
    for _, spec in ipairs(BAR_PREFIXES) do
        local bar = _G[spec.barName]
        if bar and bar.SetAlpha then bar:SetAlpha(1) end
    end
end

function AB:Apply()
    local cfg = ns.db and ns.db.actionBars
    if not cfg then return end
    if cfg.skinBlizzardBars then
        for _, spec in ipairs(BAR_PREFIXES) do
            for i = 1, spec.count do
                local btn = _G[spec.prefix .. i]
                if btn then
                    SkinActionButton(btn, spec.bindPrefix .. i)
                end
            end
        end
    end
    SetGryphonsHidden(cfg.hideGryphons and true or false)
    self:UpdateBarFade()
end

ns:RegisterModule("ActionBars", {
    title = "Action Bars & Quick-Bind",
    desc = "Clean obsidian action button borders, hotkey shorteners, OOC fading, gryphon hiding, and /rlyeh keys hover-binding.",
    order = 30,
    defaultEnabled = true,
}, AB)
