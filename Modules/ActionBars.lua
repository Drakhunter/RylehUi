local addonName, ns = ...

local AB = {}
ns.ActionBars = AB

local BAR_PREFIXES = {
    { prefix = "ActionButton", count = 12, barName = "MainActionBar", fallbackBarName = "MainMenuBar", bindPrefix = "ACTIONBUTTON" },
    { prefix = "MultiBarBottomLeftButton", count = 12, barName = "MultiBarBottomLeft", bindPrefix = "MULTIACTIONBAR1BUTTON" },
    { prefix = "MultiBarBottomRightButton", count = 12, barName = "MultiBarBottomRight", bindPrefix = "MULTIACTIONBAR2BUTTON" },
    { prefix = "MultiBarRightButton", count = 12, barName = "MultiBarRight", bindPrefix = "MULTIACTIONBAR3BUTTON" },
    { prefix = "MultiBarLeftButton", count = 12, barName = "MultiBarLeft", bindPrefix = "MULTIACTIONBAR4BUTTON" },
    { prefix = "MultiBar5Button", count = 12, barName = "MultiBar5", bindPrefix = "MULTIACTIONBAR5BUTTON" },
    { prefix = "MultiBar6Button", count = 12, barName = "MultiBar6", bindPrefix = "MULTIACTIONBAR6BUTTON" },
    { prefix = "MultiBar7Button", count = 12, barName = "MultiBar7", bindPrefix = "MULTIACTIONBAR7BUTTON" },
    { prefix = "PetActionButton", count = 10, barName = "PetActionBar", fallbackBarName = "PetActionBarFrame", bindPrefix = "BONUSACTIONBUTTON" },
    { prefix = "StanceButton", count = 10, barName = "StanceBar", fallbackBarName = "StanceBarFrame", bindPrefix = "SHAPESHIFTBUTTON" },
}

local LAYOUT_BAR_NAMES = {
    "MultiBarBottomLeft",
    "MultiBarBottomRight",
    "StanceBar",
    "StanceBarFrame",
    "PetActionBar",
    "PetActionBarFrame",
    "MultiBarRight",
    "MultiBarLeft",
}

local skinnedButtons = setmetatable({}, { __mode = "k" })
local origButtonState = setmetatable({}, { __mode = "k" })
local savedOrigLayout = setmetatable({}, { __mode = "k" })
local buttonHoverHooks = setmetatable({}, { __mode = "k" })
local barFadeHooks = setmetatable({}, { __mode = "k" })
local barLayoutHooks = setmetatable({}, { __mode = "k" })
local barButtonMap = setmetatable({}, { __mode = "k" })
local microBagsHooks = setmetatable({}, { __mode = "k" })
local suppressedHooks = setmetatable({}, { __mode = "k" })
local buttonBindCmd = setmetatable({}, { __mode = "k" })
local buttonOverlays = setmetatable({}, { __mode = "k" })
local suppressKeyByFrame = setmetatable({}, { __mode = "k" })
local origSuppressedMouse = setmetatable({}, { __mode = "k" })
local applyingSuppressedAlpha = false
local stateFlags = { gryphons = false, blizzXP = false }
local applyingLayout = false
local eventsRegistered = false
local editModeHooked = false
local layoutTimerPending = false
local pendingFullApply = false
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

local function EnsureButtonHoverHook(btn, bindCmd)
    if not btn then return end
    buttonBindCmd[btn] = bindCmd
    if not buttonHoverHooks[btn] and btn.HookScript then
        buttonHoverHooks[btn] = true
        btn:HookScript("OnEnter", function(self)
            if not ns:IsModuleEnabled("ActionBars") then return end
            if keybindActive then
                AB:BindAttach(self)
            end
            AB:UpdateBarFade()
        end)
        btn:HookScript("OnLeave", function()
            if not ns:IsModuleEnabled("ActionBars") then return end
            AB:UpdateBarFade()
        end)
    end
end

local function RestoreActionButton(btn)
    if not btn then return end
    local existingOverlay = buttonOverlays[btn]
    if existingOverlay then
        existingOverlay:Hide()
    end
    local bname = btn.GetName and btn:GetName()
    local st = origButtonState[btn]
    if st then
        local icon = btn.icon or (bname and _G[bname .. "Icon"])
        if icon and icon.SetTexCoord then
            icon:SetTexCoord(0, 1, 0, 1)
        end
        if icon and icon.AddMaskTexture and btn.IconMask and st.hadIconMask then
            pcall(icon.AddMaskTexture, icon, btn.IconMask)
        end
        if btn.IconMask then
            if btn.IconMask.SetAlpha and st.maskAlpha ~= nil then btn.IconMask:SetAlpha(st.maskAlpha) end
            if not (InCombatLockdown and InCombatLockdown()) and st.maskShown and btn.IconMask.Show then
                btn.IconMask:Show()
            end
        end
        local norm = btn.NormalTexture or (btn.GetNormalTexture and btn:GetNormalTexture()) or (bname and _G[bname .. "NormalTexture"])
        if norm and norm.SetAlpha and st.normAlpha ~= nil then norm:SetAlpha(st.normAlpha) end
        if btn.SlotBackground and btn.SlotBackground.SetAlpha and st.slotBgAlpha ~= nil then
            btn.SlotBackground:SetAlpha(st.slotBgAlpha)
        end
        if btn.SlotArt then
            if btn.SlotArt.SetAlpha and st.slotArtAlpha ~= nil then btn.SlotArt:SetAlpha(st.slotArtAlpha) end
            if not (InCombatLockdown and InCombatLockdown()) and st.slotArtShown and btn.SlotArt.Show then
                btn.SlotArt:Show()
            end
        end
        local floatingBG = btn.FloatingBG or (bname and _G[bname .. "FloatingBG"])
        if floatingBG and floatingBG.SetAlpha and st.floatingAlpha ~= nil then floatingBG:SetAlpha(st.floatingAlpha) end
        local border = btn.Border or (bname and _G[bname .. "Border"])
        if border and border.SetAlpha and st.borderAlpha ~= nil then border:SetAlpha(st.borderAlpha) end
    end
    local macroName = btn.Name or (bname and _G[bname .. "Name"])
    if macroName and macroName.SetAlpha then
        macroName:SetAlpha(1)
    end
end

local function SkinActionButton(btn, bindCmd)
    if not btn then return end
    EnsureButtonHoverHook(btn, bindCmd)

    local bname = btn.GetName and btn:GetName()
    local norm = btn.NormalTexture or (btn.GetNormalTexture and btn:GetNormalTexture()) or (bname and _G[bname .. "NormalTexture"])
    local slotBg = btn.SlotBackground
    local floatingBG = btn.FloatingBG or (bname and _G[bname .. "FloatingBG"])
    local border = btn.Border or (bname and _G[bname .. "Border"])

    if not origButtonState[btn] then
        origButtonState[btn] = {
            hadIconMask = btn.IconMask ~= nil,
            maskAlpha = (btn.IconMask and btn.IconMask.GetAlpha and btn.IconMask:GetAlpha()) or 1,
            maskShown = (btn.IconMask and btn.IconMask.IsShown and btn.IconMask:IsShown()) and true or false,
            normAlpha = (norm and norm.GetAlpha and norm:GetAlpha()) or 1,
            slotBgAlpha = (slotBg and slotBg.GetAlpha and slotBg:GetAlpha()) or 1,
            slotArtAlpha = (btn.SlotArt and btn.SlotArt.GetAlpha and btn.SlotArt:GetAlpha()) or 1,
            slotArtShown = (btn.SlotArt and btn.SlotArt.IsShown and btn.SlotArt:IsShown()) and true or false,
            floatingAlpha = (floatingBG and floatingBG.GetAlpha and floatingBG:GetAlpha()) or 1,
            borderAlpha = (border and border.GetAlpha and border:GetAlpha()) or 1,
        }
    end

    if not skinnedButtons[btn] then
        local overlay = CreateFrame("Frame", nil, btn, "BackdropTemplate")
        overlay:SetPoint("TOPLEFT", -1, 1)
        overlay:SetPoint("BOTTOMRIGHT", 1, -1)
        overlay:SetFrameLevel(math.max(1, (btn:GetFrameLevel() or 1) + 2))
        overlay:EnableMouse(false)
        ns.SkinFrame(overlay, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false, alpha = 0 })
        buttonOverlays[btn] = overlay

        local icon = btn.icon or (bname and _G[bname .. "Icon"])
        if icon and icon.SetTexCoord then
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        if icon and icon.RemoveMaskTexture and btn.IconMask then
            pcall(icon.RemoveMaskTexture, icon, btn.IconMask)
        end
        if btn.IconMask then
            if btn.IconMask.SetAlpha then btn.IconMask:SetAlpha(0) end
            if not (InCombatLockdown and InCombatLockdown()) and btn.IconMask.Hide then
                btn.IconMask:Hide()
            end
        end

        if norm and norm.SetAlpha then
            norm:SetAlpha(0)
        end
        if slotBg and slotBg.SetAlpha then
            slotBg:SetAlpha(0.35)
        end
        if btn.SlotArt then
            if btn.SlotArt.SetAlpha then btn.SlotArt:SetAlpha(0) end
            if not (InCombatLockdown and InCombatLockdown()) and btn.SlotArt.Hide then
                btn.SlotArt:Hide()
            end
        end
        if floatingBG and floatingBG.SetAlpha then
            floatingBG:SetAlpha(0)
        end
        if border and border.SetAlpha then
            border:SetAlpha(0.25)
        end

        skinnedButtons[btn] = true
    else
        local overlay = buttonOverlays[btn]
        if overlay then
            overlay:Show()
            ns.RestyleFrame(overlay)
        end
    end

    local cfg = ns.db and ns.db.actionBars
    if not cfg then return end

    local hotkey = btn.HotKey or (bname and _G[bname .. "HotKey"])
    if hotkey and hotkey.GetText then
        ns.UI.SetFont(hotkey, 10, "OUTLINE")
        if cfg.cleanHotkeys then
            local txt = hotkey:GetText()
            if txt ~= nil and not ns.IsSecret(txt) then
                hotkey:SetText(ShortenHotkey(txt))
            end
        end
    end

    local count = btn.Count or (bname and _G[bname .. "Count"])
    if count then
        ns.UI.SetFont(count, 10, "OUTLINE")
    end

    local macroName = btn.Name or (bname and _G[bname .. "Name"])
    if macroName then
        if cfg.showMacroNames then
            macroName:SetAlpha(1)
        else
            macroName:SetAlpha(0)
        end
    end
end

local function SetSuppressedMouseDisabled(target, disable)
    if not target then return end
    if disable then
        if not origSuppressedMouse[target] then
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
            origSuppressedMouse[target] = { mouse = me, click = mc, motion = mm }
        end
        if target.EnableMouse then pcall(target.EnableMouse, target, false) end
        if target.SetMouseClickEnabled then pcall(target.SetMouseClickEnabled, target, false) end
        if target.SetMouseMotionEnabled then pcall(target.SetMouseMotionEnabled, target, false) end
    else
        local orig = origSuppressedMouse[target]
        if orig then
            if target.EnableMouse then pcall(target.EnableMouse, target, orig.mouse) end
            if target.SetMouseClickEnabled then pcall(target.SetMouseClickEnabled, target, orig.click) end
            if target.SetMouseMotionEnabled then pcall(target.SetMouseMotionEnabled, target, orig.motion) end
        end
    end
end

local function SuppressBlizzFrame(f, hide, keyFlag)
    if not f then return end
    if not suppressedHooks[f] and type(hooksecurefunc) == "function" and type(f.SetAlpha) == "function" then
        suppressedHooks[f] = true
        hooksecurefunc(f, "SetAlpha", function(self, alpha)
            if applyingSuppressedAlpha then return end
            local activeFlag = suppressKeyByFrame[self]
            if not activeFlag or not stateFlags[activeFlag] then return end
            if EditModeManagerFrame and EditModeManagerFrame.IsShown and EditModeManagerFrame:IsShown() then
                return
            end
            if type(alpha) == "number" and not ns.IsSecret(alpha) and alpha > 0 then
                applyingSuppressedAlpha = true
                pcall(self.SetAlpha, self, 0)
                applyingSuppressedAlpha = false
            end
        end)
    end

    if hide then
        suppressKeyByFrame[f] = keyFlag
        applyingSuppressedAlpha = true
        if f.SetAlpha then pcall(f.SetAlpha, f, 0) end
        applyingSuppressedAlpha = false
        SetSuppressedMouseDisabled(f, true)
    else
        if suppressKeyByFrame[f] == keyFlag then
            suppressKeyByFrame[f] = nil
            applyingSuppressedAlpha = true
            if f.SetAlpha then pcall(f.SetAlpha, f, 1) end
            applyingSuppressedAlpha = false
            SetSuppressedMouseDisabled(f, false)
        end
    end
end

local function SetGryphonsHidden(hide)
    local h = hide and true or false
    stateFlags.gryphons = h
    ns.DeferCombat("AB_Gryphons", function()
        local targets = {}
        local function Add(f)
            if f then targets[#targets + 1] = f end
        end
        if MainActionBar then
            Add(MainActionBar.EndCaps)
            if MainActionBar.EndCaps then
                Add(MainActionBar.EndCaps.LeftEndCap)
                Add(MainActionBar.EndCaps.RightEndCap)
            end
            Add(MainActionBar.BorderArt)
            Add(MainActionBar.ActionBarPageNumber)
        end
        if MainMenuBarArtFrame then
            Add(MainMenuBarArtFrame.LeftEndCap)
            Add(MainMenuBarArtFrame.RightEndCap)
            Add(MainMenuBarArtFrame.Background)
        end
        if MainMenuBar then
            Add(MainMenuBar.EndCaps)
        end
        Add(MainMenuBarLeftEndCap)
        Add(MainMenuBarRightEndCap)
        for i = 1, #targets do
            SuppressBlizzFrame(targets[i], h, "gryphons")
        end
    end)
end

local function SetBlizzardXPHidden(hide)
    local h = hide and true or false
    stateFlags.blizzXP = h
    ns.DeferCombat("AB_BlizzXP", function()
        local targets = {}
        local function Add(f)
            if f then targets[#targets + 1] = f end
        end
        Add(StatusTrackingBarManager)
        Add(MainMenuExpBar)
        Add(ReputationWatchBar)
        for i = 1, #targets do
            SuppressBlizzFrame(targets[i], h, "blizzXP")
        end
        if StatusTrackingBarManager then
            SetSuppressedMouseDisabled(StatusTrackingBarManager.MainStatusTrackingBarContainer, h)
            SetSuppressedMouseDisabled(StatusTrackingBarManager.SecondaryStatusTrackingBarContainer, h)
        end
    end)
end

local function IsBarOrChildHovered(bar, spec)
    if not bar then return false end
    if bar.IsMouseOver and bar:IsMouseOver() then
        return true
    end
    if spec then
        for i = 1, spec.count do
            local btn = _G[spec.prefix .. i]
            if btn and btn.IsMouseOver and btn:IsMouseOver() then
                return true
            end
        end
    end
    local list = barButtonMap[bar]
    if list then
        for i = 1, #list do
            local btn = list[i]
            if btn and btn.IsMouseOver and btn:IsMouseOver() then
                return true
            end
        end
    end
    return false
end

function AB:UpdateBarFade(forceInCombat)
    if not ns:IsModuleEnabled("ActionBars") then return end
    local cfg = ns.db and ns.db.actionBars
    if not cfg then return end
    local inCombat
    if forceInCombat ~= nil then
        inCombat = forceInCombat and true or false
    else
        inCombat = ((InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player"), false))) and true or false
    end
    local targetAlpha = 1.0
    if cfg.fadeOutOfCombat and not inCombat and not keybindActive then
        targetAlpha = cfg.oocAlpha or 0.40
    end
    for _, spec in ipairs(BAR_PREFIXES) do
        local bar = _G[spec.barName] or (spec.fallbackBarName and _G[spec.fallbackBarName])
        if bar and bar.SetAlpha then
            if IsBarOrChildHovered(bar, spec) then
                bar:SetAlpha(1.0)
            else
                bar:SetAlpha(targetAlpha)
            end
        end
    end
end

local function IsFrameOrChildrenHovered(root)
    if not root then return false end
    if root.IsMouseOver and root:IsMouseOver() then
        return true
    end
    if root.GetChildren then
        local children = { root:GetChildren() }
        for i = 1, #children do
            local child = children[i]
            if child then
                if child.IsMouseOver and child:IsMouseOver() then
                    return true
                end
                if child.GetChildren then
                    local grand = { child:GetChildren() }
                    for j = 1, #grand do
                        local g = grand[j]
                        if g and g.IsMouseOver and g:IsMouseOver() then
                            return true
                        end
                    end
                end
            end
        end
    end
    return false
end

local function HookMicroBagsHover(root, depth)
    if not root or (depth or 0) > 3 then return end
    if not microBagsHooks[root] and root.HookScript then
        microBagsHooks[root] = true
        pcall(root.HookScript, root, "OnEnter", function()
            if ns:IsModuleEnabled("ActionBars") then
                AB:UpdateMicroBagsFade()
            end
        end)
        pcall(root.HookScript, root, "OnLeave", function()
            if ns:IsModuleEnabled("ActionBars") then
                AB:UpdateMicroBagsFade()
            end
        end)
    end
    if root.GetChildren then
        local children = { root:GetChildren() }
        for i = 1, #children do
            HookMicroBagsHover(children[i], (depth or 0) + 1)
        end
    end
end

function AB:UpdateMicroBagsFade()
    if not ns:IsModuleEnabled("ActionBars") then return end
    local cfg = ns.db and ns.db.actionBars
    if not cfg then return end
    local micro = MicroMenuContainer or MicroMenu
    local bags = BagsBar or MainMenuBarBackpackButton
    local shouldFade = cfg.fadeMicroAndBags and true or false
    if shouldFade then
        if micro then HookMicroBagsHover(micro, 0) end
        if bags then HookMicroBagsHover(bags, 0) end
    end
    local function ApplyFade(f)
        if not f or not f.SetAlpha then return end
        if not shouldFade then
            f:SetAlpha(1.0)
        elseif IsFrameOrChildrenHovered(f) then
            f:SetAlpha(1.0)
        else
            f:SetAlpha(0.22)
        end
    end
    ApplyFade(micro)
    ApplyFade(bags)
end

local function EnsureBarHooks(bar)
    if not bar then return end
    if not barFadeHooks[bar] and bar.HookScript then
        barFadeHooks[bar] = true
        pcall(bar.HookScript, bar, "OnEnter", function()
            if ns:IsModuleEnabled("ActionBars") then
                AB:UpdateBarFade()
            end
        end)
        pcall(bar.HookScript, bar, "OnLeave", function()
            if ns:IsModuleEnabled("ActionBars") then
                AB:UpdateBarFade()
            end
        end)
    end
end

local function EnsureBarLayoutHooks(bar)
    if not bar or barLayoutHooks[bar] or not bar.HookScript then return end
    barLayoutHooks[bar] = true
    pcall(bar.HookScript, bar, "OnShow", function()
        if not applyingLayout and ns:IsModuleEnabled("ActionBars") then
            AB:ApplyLayout()
        end
    end)
    pcall(bar.HookScript, bar, "OnHide", function()
        if not applyingLayout and ns:IsModuleEnabled("ActionBars") then
            AB:ApplyLayout()
        end
    end)
end

local function SafeSetScale(f, s)
    if not f or not s then return end
    local fn = f.SetScaleBase or f.SetScale
    if fn then pcall(fn, f, s) end
end

local function SafeClearAllPoints(f)
    if not f then return end
    local fn = f.ClearAllPointsBase or f.ClearAllPoints
    if fn then pcall(fn, f) end
end

local function SafeSetPoint(f, ...)
    if not f then return end
    local fn = f.SetPointBase or f.SetPoint
    if fn then pcall(fn, f, ...) end
end

local function SaveOrigFrameLayout(f)
    if not f or savedOrigLayout[f] then return end
    local pts = {}
    if f.GetNumPoints and f.GetPoint then
        local okN, np = pcall(f.GetNumPoints, f)
        if okN and type(np) == "number" then
            for i = 1, np do
                local okP, pt, rel, relPt, x, y = pcall(f.GetPoint, f, i)
                if okP and pt then
                    pts[#pts + 1] = { pt, rel, relPt, x, y }
                end
            end
        end
    end
    local sc = 1.0
    if f.GetScale then
        local okS, s = pcall(f.GetScale, f)
        if okS and type(s) == "number" and s > 0 then sc = s end
    end
    savedOrigLayout[f] = { scale = sc, points = pts }
end

local function RestoreOptimizedLayouts()
    ns.DeferCombat("AB_Layout", function()
        if InCombatLockdown and InCombatLockdown() then return end
        applyingLayout = true
        pcall(function()
            for f, orig in pairs(savedOrigLayout) do
                if f then
                    if orig.scale then SafeSetScale(f, orig.scale) end
                    if orig.points and #orig.points > 0 then
                        SafeClearAllPoints(f)
                        for i = 1, #orig.points do
                            local p = orig.points[i]
                            SafeSetPoint(f, p[1], p[2], p[3], p[4], p[5])
                        end
                    end
                end
            end
            for f in pairs(savedOrigLayout) do
                savedOrigLayout[f] = nil
            end
        end)
        applyingLayout = false
    end)
end

local function GetBottomFrameTopEdge(frameObj, defaultEdge)
    if frameObj and frameObj.GetTop then
        local ok, top = pcall(frameObj.GetTop, frameObj)
        local t = ok and ns.SafeNumber(top, nil) or nil
        if t and t > 0 and t < 240 then
            local sc = (frameObj.GetEffectiveScale and ns.SafeNumber(select(2, pcall(frameObj.GetEffectiveScale, frameObj)), 1)) or 1
            local uSc = (UIParent and UIParent.GetEffectiveScale and ns.SafeNumber(select(2, pcall(UIParent.GetEffectiveScale, UIParent)), 1)) or 1
            return t * (sc / (uSc > 0 and uSc or 1))
        end
    end
    return defaultEdge
end

function AB:ApplyLayout()
    if not ns:IsModuleEnabled("ActionBars") then return end
    local cfg = ns.db and ns.db.actionBars
    if not cfg then return end
    if not cfg.optimizeLayout then
        if next(savedOrigLayout) ~= nil then
            RestoreOptimizedLayouts()
        end
        return
    end
    if applyingLayout then return end
    if EditModeManagerFrame and EditModeManagerFrame.IsShown and EditModeManagerFrame:IsShown() then return end

    ns.DeferCombat("AB_Layout", function()
        if InCombatLockdown and InCombatLockdown() then return end
        if EditModeManagerFrame and EditModeManagerFrame.IsShown and EditModeManagerFrame:IsShown() then return end
        if not ns:IsModuleEnabled("ActionBars") then return end
        local curCfg = ns.db and ns.db.actionBars
        if not (curCfg and curCfg.optimizeLayout) or applyingLayout then return end

        applyingLayout = true
        local ok, err = pcall(function()
            local dbCfg = ns.db and ns.db.dataBars
            local bottomBarCfg = dbCfg and dbCfg.bottomBar
            local bottomBarEnabled = ns:IsModuleEnabled("DataBars") and bottomBarCfg and bottomBarCfg.enabled
            local bottomBarHeight = (bottomBarCfg and bottomBarCfg.height) or 22

            local xpCfg = ns.db and ns.db.xpBar
            local xpFrame = _G.RlyehUI_XPBar
            local xpBarEnabled = ns:IsModuleEnabled("XPBar") and xpCfg and xpCfg.enabled and (not xpFrame or not xpFrame.IsShown or xpFrame:IsShown())
            local xpBarHeight = (xpCfg and xpCfg.height) or 12

            local bottomMover = ns.db and ns.db.movers and ns.db.movers.BottomDataBar
            local bottomBarY = (bottomMover and bottomMover.point == "BOTTOM" and bottomMover.relPoint == "BOTTOM" and bottomMover.y) or 2
            local xpMover = ns.db and ns.db.movers and ns.db.movers.XPBar
            local xpBarY = (xpMover and xpMover.point == "BOTTOM" and xpMover.relPoint == "BOTTOM" and xpMover.y) or 26
            local xpScale = (xpMover and xpMover.point == "BOTTOM" and xpMover.relPoint == "BOTTOM" and xpMover.scale) or 1.0

            local bottomBarFrame = _G.RlyehUI_BottomDataBar
            local bottomBarTop = GetBottomFrameTopEdge(bottomBarEnabled and bottomBarFrame, bottomBarY + bottomBarHeight)
            local xpBarTop = GetBottomFrameTopEdge(xpBarEnabled and xpFrame, xpBarY + (xpBarHeight * xpScale))

            local topEdge = 4
            if bottomBarEnabled then
                topEdge = math.max(topEdge, bottomBarTop)
            end
            if xpBarEnabled then
                topEdge = math.max(topEdge, xpBarTop)
            end
            local bottomY = topEdge + 6

            local scale = ns.Clamp(curCfg.barScale or 0.86, 0.60, 1.20)
            local spacing = ns.Clamp(curCfg.barSpacing or 4, 0, 16)

            for i = 1, #LAYOUT_BAR_NAMES do
                local lb = _G[LAYOUT_BAR_NAMES[i]]
                if lb then EnsureBarLayoutHooks(lb) end
            end

            local mainBar = MainActionBar or MainMenuBar
            local lastCenterBar = nil
            if mainBar and (mainBar.SetScaleBase or mainBar.SetScale) and (mainBar.ClearAllPointsBase or mainBar.ClearAllPoints) and (mainBar.SetPointBase or mainBar.SetPoint) then
                SaveOrigFrameLayout(mainBar)
                SafeSetScale(mainBar, scale)
                SafeClearAllPoints(mainBar)
                SafeSetPoint(mainBar, "BOTTOM", UIParent, "BOTTOM", 0, math.floor(bottomY / scale + 0.5))
                lastCenterBar = mainBar
            end

            if MultiBarBottomLeft and MultiBarBottomLeft.IsShown and MultiBarBottomLeft:IsShown() then
                SaveOrigFrameLayout(MultiBarBottomLeft)
                SafeSetScale(MultiBarBottomLeft, scale)
                SafeClearAllPoints(MultiBarBottomLeft)
                if lastCenterBar then
                    SafeSetPoint(MultiBarBottomLeft, "BOTTOM", lastCenterBar, "TOP", 0, spacing)
                else
                    SafeSetPoint(MultiBarBottomLeft, "BOTTOM", UIParent, "BOTTOM", 0, math.floor(bottomY / scale + 0.5))
                end
                lastCenterBar = MultiBarBottomLeft
            end

            if MultiBarBottomRight and MultiBarBottomRight.IsShown and MultiBarBottomRight:IsShown() then
                SaveOrigFrameLayout(MultiBarBottomRight)
                SafeSetScale(MultiBarBottomRight, scale)
                SafeClearAllPoints(MultiBarBottomRight)
                if lastCenterBar then
                    SafeSetPoint(MultiBarBottomRight, "BOTTOM", lastCenterBar, "TOP", 0, spacing)
                else
                    SafeSetPoint(MultiBarBottomRight, "BOTTOM", UIParent, "BOTTOM", 0, math.floor(bottomY / scale + 0.5))
                end
                lastCenterBar = MultiBarBottomRight
            end

            local stanceBar = StanceBar or StanceBarFrame
            if stanceBar and stanceBar.IsShown and stanceBar:IsShown() and lastCenterBar then
                SaveOrigFrameLayout(stanceBar)
                SafeSetScale(stanceBar, scale * 0.92)
                SafeClearAllPoints(stanceBar)
                SafeSetPoint(stanceBar, "BOTTOMLEFT", lastCenterBar, "TOPLEFT", 0, spacing + 2)
            end

            local petBar = PetActionBar or PetActionBarFrame
            if petBar and petBar.IsShown and petBar:IsShown() and lastCenterBar then
                SaveOrigFrameLayout(petBar)
                SafeSetScale(petBar, scale * 0.92)
                SafeClearAllPoints(petBar)
                SafeSetPoint(petBar, "BOTTOMRIGHT", lastCenterBar, "TOPRIGHT", 0, spacing + 2)
            end

            if MultiBarRight and MultiBarRight.IsShown and MultiBarRight:IsShown() then
                SaveOrigFrameLayout(MultiBarRight)
                SafeSetScale(MultiBarRight, scale)
                SafeClearAllPoints(MultiBarRight)
                SafeSetPoint(MultiBarRight, "RIGHT", UIParent, "RIGHT", -6, 0)
            end

            if MultiBarLeft and MultiBarLeft.IsShown and MultiBarLeft:IsShown() then
                SaveOrigFrameLayout(MultiBarLeft)
                SafeSetScale(MultiBarLeft, scale)
                SafeClearAllPoints(MultiBarLeft)
                if MultiBarRight and MultiBarRight.IsShown and MultiBarRight:IsShown() then
                    SafeSetPoint(MultiBarLeft, "RIGHT", MultiBarRight, "LEFT", -spacing, 0)
                else
                    SafeSetPoint(MultiBarLeft, "RIGHT", UIParent, "RIGHT", -6, 0)
                end
            end

            if curCfg.tuckMicroAndBags ~= false then
                local micro = MicroMenuContainer or MicroMenu
                local bags = BagsBar or MainMenuBarBackpackButton
                local microScale = 0.78
                local cornerY = bottomBarEnabled and (bottomBarTop + 6) or 8
                local scaledCornerY = math.floor(cornerY / microScale + 0.5)

                if micro and (micro.SetScaleBase or micro.SetScale) and (micro.ClearAllPointsBase or micro.ClearAllPoints) and (micro.SetPointBase or micro.SetPoint) then
                    SaveOrigFrameLayout(micro)
                    SafeSetScale(micro, microScale)
                    SafeClearAllPoints(micro)
                    SafeSetPoint(micro, "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -6, scaledCornerY)
                end
                if bags and (bags.SetScaleBase or bags.SetScale) and (bags.ClearAllPointsBase or bags.ClearAllPoints) and (bags.SetPointBase or bags.SetPoint) then
                    SaveOrigFrameLayout(bags)
                    SafeSetScale(bags, microScale)
                    SafeClearAllPoints(bags)
                    if micro and micro.IsShown and micro:IsShown() then
                        SafeSetPoint(bags, "BOTTOMRIGHT", micro, "TOPRIGHT", 0, 3)
                    else
                        SafeSetPoint(bags, "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -6, scaledCornerY)
                    end
                end
            end

            AB:UpdateMicroBagsFade()
        end)
        applyingLayout = false
        if not ok then
            ns.LogError("ActionBars", "ApplyLayout", err)
        end
    end)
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
        local cmd = hoveredButton and buttonBindCmd[hoveredButton]
        if not cmd then return end
        if InCombatLockdown and InCombatLockdown() then return end
        if key == "ESCAPE" then
            AB:ToggleKeybindMode(false)
            return
        end
        if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then
            return
        end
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
    local cmd = btn and buttonBindCmd[btn]
    if not keybindActive or not cmd then return end
    EnsureKeybindFrames()
    hoveredButton = btn
    keybindOverlay:ClearAllPoints()
    keybindOverlay:SetAllPoints(btn)
    local cur = (GetBindingKey and GetBindingKey(cmd)) or "Unbound"
    keybindOverlay.infoFS:SetText(cmd .. " [" .. tostring(cur) .. "]")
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

local function SchedulePostApply(includeFullApply)
    if includeFullApply then
        pendingFullApply = true
        AB:Apply()
    else
        AB:ApplyLayout()
    end
    if C_Timer and C_Timer.After and not layoutTimerPending then
        layoutTimerPending = true
        C_Timer.After(0.15, function()
            layoutTimerPending = false
            local full = pendingFullApply
            pendingFullApply = false
            if not ns:IsModuleEnabled("ActionBars") then return end
            if full then
                AB:Apply()
            else
                AB:ApplyLayout()
            end
        end)
    end
end

function AB:Init()
    ns:On("COMBAT_STATE", function(inCombat)
        if inCombat and keybindActive then
            AB:ToggleKeybindMode(false)
        end
        AB:UpdateBarFade(inCombat)
    end)
    ns:On("MODULE_TOGGLED", function(id)
        if (id == "XPBar" or id == "DataBars") and ns:IsModuleEnabled("ActionBars") then
            AB:Apply()
        end
    end)
end

local function EnsureEditModeExitCallback()
    if not editModeHooked and EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        editModeHooked = true
        pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Exit", function()
            if ns:IsModuleEnabled("ActionBars") then
                SchedulePostApply(false)
            end
        end, AB)
    end
end

function AB:Enable()
    EnsureEditModeExitCallback()
    if eventsRegistered then return end
    eventsRegistered = true

    ns:RegisterEvent("UPDATE_BINDINGS", function()
        if ns:IsModuleEnabled("ActionBars") then AB:Apply() end
    end)
    ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        if ns:IsModuleEnabled("ActionBars") then SchedulePostApply(true) end
    end)
    ns:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED", function()
        if ns:IsModuleEnabled("ActionBars") then SchedulePostApply(false) end
    end)
    local layoutEvents = {
        "UPDATE_BONUS_ACTIONBAR",
        "ACTIONBAR_SHOWGRID",
        "ACTIONBAR_HIDEGRID",
        "PET_BAR_UPDATE",
        "UPDATE_SHAPESHIFT_FORMS",
    }
    for i = 1, #layoutEvents do
        ns:RegisterEvent(layoutEvents[i], function()
            if ns:IsModuleEnabled("ActionBars") then AB:ApplyLayout() end
        end)
    end
end

function AB:Disable()
    if keybindActive then self:ToggleKeybindMode(false) end
    SetGryphonsHidden(false)
    SetBlizzardXPHidden(false)
    for btn in pairs(skinnedButtons) do
        RestoreActionButton(btn)
    end
    if next(savedOrigLayout) ~= nil then
        RestoreOptimizedLayouts()
    end
    for _, spec in ipairs(BAR_PREFIXES) do
        local bar = _G[spec.barName] or (spec.fallbackBarName and _G[spec.fallbackBarName])
        if bar and bar.SetAlpha then bar:SetAlpha(1) end
    end
    local micro = MicroMenuContainer or MicroMenu
    if micro and micro.SetAlpha then micro:SetAlpha(1) end
    local bags = BagsBar or MainMenuBarBackpackButton
    if bags and bags.SetAlpha then bags:SetAlpha(1) end
end

function AB:Apply()
    local cfg = ns.db and ns.db.actionBars
    if not cfg then return end
    EnsureEditModeExitCallback()
    for _, spec in ipairs(BAR_PREFIXES) do
        local bar = _G[spec.barName] or (spec.fallbackBarName and _G[spec.fallbackBarName])
        if bar then
            EnsureBarHooks(bar)
            local list = barButtonMap[bar]
            if not list then
                list = {}
                barButtonMap[bar] = list
            elseif type(wipe) == "function" then
                wipe(list)
            else
                for k in pairs(list) do list[k] = nil end
            end
            for i = 1, spec.count do
                local btn = _G[spec.prefix .. i]
                if btn then
                    list[#list + 1] = btn
                    EnsureButtonHoverHook(btn, spec.bindPrefix .. i)
                    if cfg.skinBlizzardBars then
                        SkinActionButton(btn, spec.bindPrefix .. i)
                    elseif skinnedButtons[btn] then
                        RestoreActionButton(btn)
                    end
                end
            end
        else
            for i = 1, spec.count do
                local btn = _G[spec.prefix .. i]
                if btn then
                    EnsureButtonHoverHook(btn, spec.bindPrefix .. i)
                    if cfg.skinBlizzardBars then
                        SkinActionButton(btn, spec.bindPrefix .. i)
                    elseif skinnedButtons[btn] then
                        RestoreActionButton(btn)
                    end
                end
            end
        end
    end
    SetGryphonsHidden(cfg.hideGryphons and true or false)
    local shouldHideXP = (cfg.hideBlizzardXP ~= false) and (ns:IsModuleEnabled("XPBar") or ns:IsModuleEnabled("DataBars"))
    SetBlizzardXPHidden(shouldHideXP)
    self:ApplyLayout()
    self:UpdateBarFade()
    self:UpdateMicroBagsFade()
end

ns:RegisterModule("ActionBars", {
    title = "Action Bars & Quick-Bind",
    desc = "Clean obsidian action button borders, hotkey shorteners, OOC fading, gryphon hiding, and /rlyeh keys hover-binding.",
    order = 30,
    defaultEnabled = true,
}, AB)
