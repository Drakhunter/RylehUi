local addonName, ns = ...

local MM = {}
ns.MinimapMod = MM

local container = nil
local overlayFrame = nil
local ringTex = nil
local headerBar = nil
local zoneFS = nil
local coordFS = nil
local clockFS = nil
local clockBtn = nil
local drawerBtn = nil
local drawerFrame = nil
local updateTicker = nil

local isEnabled = false
local chromeHidden = false
local minimapAttached = false
local layoutHooked = false
local layoutPending = false
local layoutApplying = false
local getMinimapShapeOverridden = false
local savedOrigGetMinimapShape = nil

local hookedChrome = setmetatable({}, { __mode = "k" })
local suppressedFrames = setmetatable({}, { __mode = "k" })
local chromeHideFlag = setmetatable({}, { __mode = "k" })
local chromeOrigShown = setmetatable({}, { __mode = "k" })
local origMinimapState = nil
local blizzOrigFrames = setmetatable({}, { __mode = "k" })

local collectedMap = {}
local collectedBtns = {}
local suiteBtnDescs = {}
local suiteBtns = {}
local suiteOrder = {}

local BLACKLIST_PATTERNS = {
    "^RlyehUI_",
    "^MinimapCluster",
    "^MinimapBackdrop",
    "^HybridMinimap",
    "^TimeManagerClock",
    "^GameTimeFrame",
    "^AddonCompartment",
    "^QueueStatus",
    "^MiniMapTracking",
    "^MiniMapMail",
    "^MiniMapBattlefield",
    "^MiniMapLFG",
    "^MiniMapInstanceDifficulty",
    "^GuildInstanceDifficulty",
    "^MiniMapChallengeMode",
    "^ExpansionLandingPage",
    "^GarrisonLandingPage",
    "^MinimapZoom",
    "^MinimapBorder",
    "^MinimapNorthTag",
    "^MinimapToggle",
    "^MiniMapWorldMap",
    "^MinimapZoneText",
    "^MinimapCompass",
    "^MiniMapPing",
    "^MiniMapRecording",
}

local function UpdateHeaderZoneAnchor()
    if not zoneFS or not headerBar then return end
    zoneFS:ClearAllPoints()
    local anchorLeft = headerBar.sigilBtn
    if anchorLeft then
        zoneFS:SetPoint("LEFT", anchorLeft, "RIGHT", 5, 0)
    else
        zoneFS:SetPoint("LEFT", headerBar, "LEFT", 6, 0)
    end
    if drawerBtn and drawerBtn:IsShown() then
        zoneFS:SetPoint("RIGHT", drawerBtn, "LEFT", -4, 0)
    else
        zoneFS:SetPoint("RIGHT", headerBar, "RIGHT", -6, 0)
    end
end

local function UpdateCoordsAndClock()
    if not container or not container:IsShown() then return end
    local cfg = ns.db and ns.db.minimap
    if not cfg then return end

    if zoneFS and cfg.showHeader ~= false then
        local z = ns.SafeString(GetMinimapZoneText and GetMinimapZoneText(), ns.SafeString(GetZoneText and GetZoneText(), "Sunken Coast"))
        zoneFS:SetText(z)
        local pvp = GetZonePVPInfo and ns.SafeString(GetZonePVPInfo(), "contested") or "contested"
        if pvp == "friendly" or pvp == "sanctuary" then
            local r, g, b = ns.Theme:GetColor("success")
            zoneFS:SetTextColor(r, g, b)
        elseif pvp == "hostile" or pvp == "combat" then
            local r, g, b = ns.Theme:GetColor("danger")
            zoneFS:SetTextColor(r, g, b)
        else
            local r, g, b = ns.Theme:GetColor("accent")
            zoneFS:SetTextColor(r, g, b)
        end
        UpdateHeaderZoneAnchor()
    end

    if coordFS then
        if cfg.showCoords ~= false and C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
            local mapID = ns.SafeNumber(C_Map.GetBestMapForUnit("player"), nil)
            local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
            if pos and pos.GetXY then
                local x, y = pos:GetXY()
                x = ns.SafeNumber(x, nil)
                y = ns.SafeNumber(y, nil)
                if x and y and (x > 0 or y > 0) then
                    coordFS:SetText(string.format("%.1f, %.1f", x * 100, y * 100))
                else
                    coordFS:SetText("--, --")
                end
            else
                coordFS:SetText("Instanced")
            end
            coordFS:Show()
        else
            coordFS:Hide()
        end
    end

    if clockFS then
        if cfg.showClock ~= false and date then
            clockFS:SetText(date("%H:%M"))
            clockFS:Show()
            if clockBtn then
                local sw = (clockFS.GetStringWidth and ns.SafeNumber(clockFS:GetStringWidth(), 32)) or 32
                clockBtn:SetSize(math.max(38, sw + 8), 16)
                clockBtn:Show()
            end
        else
            clockFS:Hide()
            if clockBtn then clockBtn:Hide() end
        end
    end
end

local function ZoomMinimap(delta)
    if not Minimap or not delta then return end
    if Minimap.GetZoom and Minimap.SetZoom then
        local cur = ns.SafeNumber(Minimap:GetZoom(), 0)
        local maxz = (Minimap.GetZoomLevels and ns.SafeNumber(Minimap:GetZoomLevels(), 5)) or 5
        if maxz < 1 then maxz = 5 end
        local nextZoom = delta > 0 and math.min(maxz - 1, cur + 1) or math.max(0, cur - 1)
        pcall(Minimap.SetZoom, Minimap, nextZoom)
    elseif delta > 0 then
        if Minimap.ZoomIn and Minimap.ZoomIn.Click then
            pcall(Minimap.ZoomIn.Click, Minimap.ZoomIn)
        elseif Minimap_ZoomIn then
            pcall(Minimap_ZoomIn)
        end
    elseif delta < 0 then
        if Minimap.ZoomOut and Minimap.ZoomOut.Click then
            pcall(Minimap.ZoomOut.Click, Minimap.ZoomOut)
        elseif Minimap_ZoomOut then
            pcall(Minimap_ZoomOut)
        end
    end
end

local function ApplyMinimapShapeOverride(enable)
    if enable then
        if not getMinimapShapeOverridden then
            savedOrigGetMinimapShape = _G.GetMinimapShape
            getMinimapShapeOverridden = true
        end
        _G.GetMinimapShape = function()
            return (ns.db and ns.db.minimap and ns.db.minimap.shape == "circle") and "ROUND" or "SQUARE"
        end
    elseif getMinimapShapeOverridden then
        _G.GetMinimapShape = savedOrigGetMinimapShape
        getMinimapShapeOverridden = false
    end
end

local function RefreshLibDBIcon()
    if InCombatLockdown and InCombatLockdown() then return end
    if type(LibStub) ~= "function" and not (type(LibStub) == "table" and type(LibStub.GetLibrary) == "function") then
        return
    end
    local ok, ldbIcon = pcall(LibStub, "LibDBIcon-1.0", true)
    if not ok or type(ldbIcon) ~= "table" then return end
    if type(ldbIcon.GetButtonList) ~= "function" or type(ldbIcon.Refresh) ~= "function" then return end
    local okList, list = pcall(ldbIcon.GetButtonList, ldbIcon)
    if not okList or type(list) ~= "table" then return end
    for i = 1, #list do
        pcall(ldbIcon.Refresh, ldbIcon, list[i])
    end
end

local function SaveBlizzFrameOrig(f)
    if not f or blizzOrigFrames[f] then return end
    local pts = {}
    if f.GetNumPoints and f.GetPoint then
        local n = f:GetNumPoints() or 0
        for i = 1, n do
            local pt, relTo, relPt, x, y = f:GetPoint(i)
            if pt then
                pts[#pts + 1] = { pt, relTo, relPt, x or 0, y or 0 }
            end
        end
    end
    blizzOrigFrames[f] = {
        parent = (f.GetParent and f:GetParent()) or MinimapCluster or UIParent,
        scale = (f.GetScale and ns.SafeNumber(f:GetScale(), 1)) or 1,
        points = pts,
    }
end

local function RestoreBlizzFrameOrig(f)
    if not f then return end
    local orig = blizzOrigFrames[f]
    if not orig then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if f.SetParent and orig.parent then
        f:SetParent(orig.parent)
    end
    if f.SetScale then
        f:SetScale(orig.scale or 1)
    end
    if f.ClearAllPoints and f.SetPoint and orig.points and #orig.points > 0 then
        f:ClearAllPoints()
        for i = 1, #orig.points do
            local p = orig.points[i]
            f:SetPoint(p[1], p[2], p[3], p[4], p[5])
        end
    end
    blizzOrigFrames[f] = nil
end

local function SuppressChromeFrame(f, hide)
    if not f then return end
    if not hookedChrome[f] and type(hooksecurefunc) == "function" and type(f.Show) == "function" then
        hooksecurefunc(f, "Show", function(self)
            if chromeHidden and chromeHideFlag[self] then
                if self.SetAlpha then self:SetAlpha(0) end
                if self.Hide and not (InCombatLockdown and InCombatLockdown()) then
                    self:Hide()
                end
            end
        end)
        hookedChrome[f] = true
    end

    if hide then
        if chromeOrigShown[f] == nil and f.IsShown then
            chromeOrigShown[f] = ns.SafeBool(f:IsShown(), false)
        end
        chromeHideFlag[f] = true
        suppressedFrames[f] = true
        if f.SetAlpha then f:SetAlpha(0) end
        if f.Hide and not (InCombatLockdown and InCombatLockdown()) then
            f:Hide()
        end
    else
        local wasHiddenByUs = chromeHideFlag[f]
        chromeHideFlag[f] = nil
        suppressedFrames[f] = nil
        if wasHiddenByUs then
            if f.SetAlpha then f:SetAlpha(1) end
            if chromeOrigShown[f] and f.Show and not (InCombatLockdown and InCombatLockdown()) then
                f:Show()
            end
            chromeOrigShown[f] = nil
        end
    end
end

local function RestoreAllChrome()
    chromeHidden = false
    local list = {}
    for f in pairs(suppressedFrames) do
        list[#list + 1] = f
    end
    for i = 1, #list do
        SuppressChromeFrame(list[i], false)
    end
end

local function GetTrackingFrame()
    return (MinimapCluster and MinimapCluster.Tracking) or MiniMapTracking or MiniMapTrackingFrame
end

local function GetMailFrame()
    return (MinimapCluster and MinimapCluster.IndicatorFrame and MinimapCluster.IndicatorFrame.MailFrame)
        or (MinimapCluster and MinimapCluster.MailFrame)
        or MiniMapMailFrame
end

local function GetDifficultyFrame()
    return (MinimapCluster and MinimapCluster.InstanceDifficulty) or MiniMapInstanceDifficulty
end

local function GetQueueFrame()
    return QueueStatusButton or MiniMapBattlefieldFrame
end

local function ApplyChromeSuppression(cfg)
    local hideChrome = (not cfg) or (cfg.hideBlizzardChrome ~= false)
    chromeHidden = hideChrome

    SuppressChromeFrame(MinimapCompassTexture, hideChrome)
    if MinimapBackdrop and MinimapBackdrop.StaticBorder then
        SuppressChromeFrame(MinimapBackdrop.StaticBorder, hideChrome)
    end
    SuppressChromeFrame(MinimapBorder, hideChrome)
    SuppressChromeFrame(MinimapBorderTop, hideChrome)
    SuppressChromeFrame(MinimapNorthTag, hideChrome)
    SuppressChromeFrame(MinimapToggleButton, hideChrome)
    SuppressChromeFrame(MiniMapWorldMapButton, hideChrome)
    SuppressChromeFrame(MinimapZoomIn, hideChrome)
    SuppressChromeFrame(MinimapZoomOut, hideChrome)
    if Minimap then
        SuppressChromeFrame(Minimap.ZoomIn, hideChrome)
        SuppressChromeFrame(Minimap.ZoomOut, hideChrome)
    end
    if MinimapCluster then
        SuppressChromeFrame(MinimapCluster.BorderTop, hideChrome)
        SuppressChromeFrame(MinimapCluster.ZoneTextButton, hideChrome)
    end
    SuppressChromeFrame(MinimapZoneTextButton, hideChrome)
    SuppressChromeFrame(MinimapZoneText, hideChrome)
    SuppressChromeFrame(GameTimeFrame, hideChrome)

    local hideClock = hideChrome and ((not cfg) or (cfg.showClock ~= false))
    SuppressChromeFrame(TimeManagerClockButton, hideClock)

    if MinimapBackdrop and MinimapBackdrop.GetRegions then
        local regs = { MinimapBackdrop:GetRegions() }
        for i = 1, #regs do
            if regs[i] then
                SuppressChromeFrame(regs[i], hideChrome)
            end
        end
    end
end

local function ApplyBlizzardChromeAndDocking()
    if not container or not container.mapSlot then return end
    local cfg = ns.db and ns.db.minimap
    if not cfg then return end

    ApplyChromeSuppression(cfg)

    if Minimap then
        if not origMinimapState then
            local pts = {}
            if Minimap.GetNumPoints and Minimap.GetPoint then
                local n = Minimap:GetNumPoints() or 0
                for i = 1, n do
                    local pt, relTo, relPt, x, y = Minimap:GetPoint(i)
                    if pt then
                        pts[#pts + 1] = { pt, relTo, relPt, x or 0, y or 0 }
                    end
                end
            end
            origMinimapState = {
                parent = (Minimap.GetParent and Minimap:GetParent()) or MinimapBackdrop or MinimapCluster,
                points = pts,
                w = (Minimap.GetWidth and ns.SafeNumber(Minimap:GetWidth(), 140)) or 140,
                h = (Minimap.GetHeight and ns.SafeNumber(Minimap:GetHeight(), 140)) or 140,
            }
        end

        if Minimap:GetParent() ~= container.mapSlot then
            Minimap:SetParent(container.mapSlot)
        end
        Minimap:ClearAllPoints()
        Minimap:SetAllPoints(container.mapSlot)

        if Minimap.SetMaskTexture then
            if cfg.shape == "circle" then
                pcall(Minimap.SetMaskTexture, Minimap, ns.MediaPath("MinimapMask.tga"))
            else
                pcall(Minimap.SetMaskTexture, Minimap, "Interface\\Buttons\\WHITE8X8")
            end
        end

        if cfg.mouseWheelZoom ~= false then
            Minimap:EnableMouseWheel(true)
            Minimap:SetScript("OnMouseWheel", function(_, delta)
                if ns.db and ns.db.minimap and ns.db.minimap.mouseWheelZoom ~= false then
                    ZoomMinimap(delta)
                end
            end)
        else
            Minimap:EnableMouseWheel(false)
            Minimap:SetScript("OnMouseWheel", nil)
        end
    end

    local mapLevel = (Minimap and Minimap.GetFrameLevel and Minimap:GetFrameLevel())
        or ((container.mapSlot:GetFrameLevel() or 1) + 1)
    if overlayFrame then
        overlayFrame:SetFrameLevel(math.max(10, mapLevel + 8))
    end
    if clockBtn then
        clockBtn:SetFrameLevel(math.max(11, mapLevel + 9))
    end

    local dockLevel = math.max(11, mapLevel + 9)

    local trackBtn = GetTrackingFrame()
    if trackBtn then
        SaveBlizzFrameOrig(trackBtn)
        if cfg.showTrackingIcon ~= false then
            SuppressChromeFrame(trackBtn, false)
            if trackBtn:GetParent() ~= container.mapSlot then
                trackBtn:SetParent(container.mapSlot)
            end
            trackBtn:ClearAllPoints()
            trackBtn:SetPoint("TOPLEFT", container.mapSlot, "TOPLEFT", 4, -4)
            if trackBtn.SetScale then trackBtn:SetScale(0.85) end
            if trackBtn.SetFrameLevel then trackBtn:SetFrameLevel(dockLevel) end
            if trackBtn.SetAlpha then trackBtn:SetAlpha(1) end
            if trackBtn.Show then trackBtn:Show() end
        else
            SuppressChromeFrame(trackBtn, true)
        end
    end

    local mailBtn = GetMailFrame()
    if mailBtn then
        local indicatorFrame = MinimapCluster and MinimapCluster.IndicatorFrame
        local mailInIndicator = indicatorFrame and (
            (indicatorFrame.MailFrame and mailBtn == indicatorFrame.MailFrame)
            or (mailBtn.GetParent and mailBtn:GetParent() == indicatorFrame)
        )
        if mailInIndicator then
            SaveBlizzFrameOrig(indicatorFrame)
            if indicatorFrame:GetParent() ~= container.mapSlot then
                indicatorFrame:SetParent(container.mapSlot)
            end
            indicatorFrame:ClearAllPoints()
            indicatorFrame:SetPoint("BOTTOMLEFT", container.mapSlot, "BOTTOMLEFT", 4, 18)
            if indicatorFrame.SetFrameLevel then indicatorFrame:SetFrameLevel(dockLevel) end
            if cfg.showMailIcon ~= false then
                SuppressChromeFrame(mailBtn, false)
                if mailBtn.SetAlpha then mailBtn:SetAlpha(1) end
                if HasNewMail and ns.SafeBool(HasNewMail(), false) and mailBtn.Show then
                    mailBtn:Show()
                end
            else
                SuppressChromeFrame(mailBtn, true)
            end
        else
            SaveBlizzFrameOrig(mailBtn)
            if cfg.showMailIcon ~= false then
                SuppressChromeFrame(mailBtn, false)
                if mailBtn:GetParent() ~= container.mapSlot then
                    mailBtn:SetParent(container.mapSlot)
                end
                mailBtn:ClearAllPoints()
                mailBtn:SetPoint("BOTTOMLEFT", container.mapSlot, "BOTTOMLEFT", 4, 18)
                if mailBtn.SetFrameLevel then mailBtn:SetFrameLevel(dockLevel) end
                if mailBtn.SetAlpha then mailBtn:SetAlpha(1) end
                if HasNewMail and ns.SafeBool(HasNewMail(), false) and mailBtn.Show then
                    mailBtn:Show()
                end
            else
                SuppressChromeFrame(mailBtn, true)
            end
        end
    end

    local diffFrame = GetDifficultyFrame()
    local diffTargets = {}
    if diffFrame then diffTargets[#diffTargets + 1] = diffFrame end
    if GuildInstanceDifficulty and GuildInstanceDifficulty ~= diffFrame then
        diffTargets[#diffTargets + 1] = GuildInstanceDifficulty
    end
    if MiniMapChallengeMode and MiniMapChallengeMode ~= diffFrame then
        diffTargets[#diffTargets + 1] = MiniMapChallengeMode
    end
    for i = 1, #diffTargets do
        local df = diffTargets[i]
        SaveBlizzFrameOrig(df)
        if df:GetParent() ~= container.mapSlot then
            df:SetParent(container.mapSlot)
        end
        df:ClearAllPoints()
        df:SetPoint("TOPRIGHT", container.mapSlot, "TOPRIGHT", -4, -4)
        if df.SetScale then df:SetScale(0.85) end
        if df.SetFrameLevel then df:SetFrameLevel(dockLevel) end
    end

    local qBtn = GetQueueFrame()
    if qBtn then
        local qp = qBtn.GetParent and qBtn:GetParent()
        local minimapCont = MinimapCluster and MinimapCluster.MinimapContainer
        if qp == Minimap or qp == MinimapCluster or qp == MinimapBackdrop or qp == container or qp == container.mapSlot or (minimapCont and qp == minimapCont) then
            SaveBlizzFrameOrig(qBtn)
            if qBtn:GetParent() ~= container then
                qBtn:SetParent(container)
            end
            qBtn:ClearAllPoints()
            qBtn:SetPoint("BOTTOMLEFT", container, "BOTTOMLEFT", -4, -4)
            if qBtn.SetFrameLevel then
                qBtn:SetFrameLevel(math.max(15, dockLevel + 2))
            end
        end
    end
end

local function EnsureMinimapLayoutHook()
    if layoutHooked then return end
    if MinimapCluster and type(MinimapCluster.Layout) == "function" and type(hooksecurefunc) == "function" then
        hooksecurefunc(MinimapCluster, "Layout", function()
            if not minimapAttached or layoutPending or layoutApplying then return end
            layoutPending = true
            local function ReapplyAfterLayout()
                layoutPending = false
                if not minimapAttached or not isEnabled or not container or not container.mapSlot then return end
                ns.DeferCombat("MM_Attach", function()
                    if not minimapAttached or not isEnabled or layoutApplying then return end
                    layoutApplying = true
                    ns.SafeCall("Minimap", "LayoutReapply", ApplyBlizzardChromeAndDocking)
                    layoutApplying = false
                end)
            end
            if C_Timer and C_Timer.After then
                C_Timer.After(0, ReapplyAfterLayout)
            else
                ReapplyAfterLayout()
            end
        end)
        layoutHooked = true
    end
end

local function IsKnownBlizzardFrame(child)
    if child == Minimap or child == MinimapBackdrop or child == MinimapCluster then return true end
    if child == container or child == drawerFrame or child == headerBar or child == overlayFrame then return true end
    if child == GetTrackingFrame() or child == GetMailFrame() or child == GetDifficultyFrame() or child == GetQueueFrame() then
        return true
    end
    if child == GuildInstanceDifficulty or child == MiniMapChallengeMode then return true end
    if child == TimeManagerClockButton or child == GameTimeFrame or child == AddonCompartmentFrame then return true end
    if Minimap and (child == Minimap.ZoomIn or child == Minimap.ZoomOut) then return true end
    if MinimapCluster then
        if child == MinimapCluster.MinimapContainer or child == MinimapCluster.BorderTop
            or child == MinimapCluster.ZoneTextButton or child == MinimapCluster.IndicatorFrame then
            return true
        end
    end
    return false
end

local function IsSuiteDuplicateButton(cname)
    if not cname or cname == "" then return false end
    local libName = cname:match("^LibDBIcon10_(.+)$")
    if libName and suiteBtnDescs[libName] then
        return true
    end
    local mmPrefix = cname:match("^(.+)MinimapButton$")
    if mmPrefix and suiteBtnDescs[mmPrefix] then
        return true
    end
    local iconPrefix = cname:match("^(.+)MinimapIcon$")
    if iconPrefix and suiteBtnDescs[iconPrefix] then
        return true
    end
    if ns.Suite and type(ns.Suite.minimapButtons) == "table" and type(ns.Suite.ShouldHideMinimapButton) == "function" then
        if libName and ns.Suite.minimapButtons[libName] and ns.Suite:ShouldHideMinimapButton(libName) then
            return true
        end
        if mmPrefix and ns.Suite.minimapButtons[mmPrefix] and ns.Suite:ShouldHideMinimapButton(mmPrefix) then
            return true
        end
    end
    return false
end

local function HasVisibleIconTexture(child)
    if not child or not child.GetRegions then return false end
    local regs = { child:GetRegions() }
    for i = 1, #regs do
        local r = regs[i]
        if r and r.IsObjectType and r:IsObjectType("Texture") and r.GetTexture then
            local tex = r:GetTexture()
            if tex ~= nil and (not r.IsShown or ns.SafeBool(r:IsShown(), true)) then
                return true
            end
        end
    end
    return false
end

local function IsCollectableAddonButton(child)
    if not child or collectedMap[child] then return false end
    if IsKnownBlizzardFrame(child) then return false end
    if not child.SetParent or not child.SetPoint then return false end
    if child.IsProtected and ns.SafeBool(child:IsProtected(), false) then return false end

    local cname = child.GetName and ns.SafeString(child:GetName(), nil)
    if type(cname) ~= "string" or cname == "" then return false end

    for i = 1, #BLACKLIST_PATTERNS do
        if cname:find(BLACKLIST_PATTERNS[i]) then
            return false
        end
    end

    if IsSuiteDuplicateButton(cname) then
        return false
    end

    if not (child.IsShown and ns.SafeBool(child:IsShown(), false)) then
        return false
    end

    if cname:find("^LibDBIcon10_")
        or cname:find("MinimapButton")
        or cname:find("MinimapIcon")
        or cname:find("ZygorGuidesViewerMapIcon")
        or cname:find("BugSack")
        or cname:find("Sparkles")
        or cname:find("ButtonFrame")
        or cname:find("Broker") then
        return true
    end

    if child.IsObjectType and child:IsObjectType("Button")
        and not cname:find("^Minimap")
        and not cname:find("^MiniMap")
        and HasVisibleIconTexture(child) then
        return true
    end

    return false
end

local function RestoreSingleCollectedButton(b, infoOverride)
    local info = infoOverride or collectedMap[b]
    if not b or not info then return end
    if InCombatLockdown and InCombatLockdown() then return end
    b:SetParent(info.origParent or Minimap or UIParent)
    if b.SetScale then b:SetScale(info.origScale or 1) end
    if b.SetSize and info.w and info.h and info.w > 0 and info.h > 0 then
        b:SetSize(info.w, info.h)
    end
    b:ClearAllPoints()
    if info.points and #info.points > 0 then
        for i = 1, #info.points do
            local p = info.points[i]
            b:SetPoint(p[1], p[2], p[3], p[4], p[5])
        end
    else
        b:SetPoint("CENTER", info.origParent or Minimap or UIParent, "CENTER", 0, 0)
    end
end

local function RestoreCollectedButtons()
    if #collectedBtns == 0 then return end
    ns.DeferCombat("MM_Vault", function()
        if isEnabled and ns.db and ns.db.minimap and ns.db.minimap.buttonDrawer ~= false then
            return
        end
        for i = 1, #collectedBtns do
            local b = collectedBtns[i]
            RestoreSingleCollectedButton(b)
            collectedMap[b] = nil
        end
        wipe(collectedBtns)
    end)
end

local function CreateOrUpdateSuiteButton(addonId, descriptor)
    if not drawerFrame or type(descriptor) ~= "table" then return nil end
    local btn = suiteBtns[addonId]
    if not btn then
        btn = CreateFrame("Button", "RlyehUI_VaultSuite_" .. tostring(addonId), drawerFrame, "BackdropTemplate")
        btn:SetSize(26, 26)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
        ns.SkinFrame(btn, { bgKey = "card", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(18, 18)
        icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        btn.icon = icon

        btn:SetScript("OnEnter", function(self)
            local ar, ag, ab = ns.Theme:GetColor("accent")
            local sr, sg, sb, sa = ns.Theme:GetColor("accentSoft")
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(ar, ag, ab, 1) end
            if self.SetBackdropColor then self:SetBackdropColor(sr, sg, sb, math.max(sa, 0.6)) end

            local desc = self._rlyehSuiteDesc
            if not desc then return end
            if type(desc.onEnter) == "function" then
                pcall(desc.onEnter, self)
                return
            end
            if not GameTooltip then return end
            if type(desc.onTooltip) == "function" then
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:ClearLines()
                pcall(desc.onTooltip, GameTooltip)
                GameTooltip:Show()
                return
            end
            if type(desc.tooltip) == "function" then
                pcall(desc.tooltip, self)
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:ClearLines()
            local title = ns.SafeString(desc.name or desc.shortLabel or self._rlyehAddonId, tostring(self._rlyehAddonId or "Addon"))
            GameTooltip:AddLine(title, ar, ag, ab)
            if type(desc.tooltip) == "string" and desc.tooltip ~= "" then
                GameTooltip:AddLine(desc.tooltip, 0.85, 0.90, 0.92, true)
            end
            if type(desc.tooltipLines) == "table" then
                for i = 1, #desc.tooltipLines do
                    local line = desc.tooltipLines[i]
                    if type(line) == "string" then
                        GameTooltip:AddLine(line, 0.85, 0.90, 0.92, true)
                    elseif type(line) == "table" and line[1] then
                        GameTooltip:AddLine(tostring(line[1]), line[2] or 0.85, line[3] or 0.90, line[4] or 0.92, true)
                    end
                end
            end
            GameTooltip:Show()
        end)

        btn:SetScript("OnLeave", function(self)
            ns.RestyleFrame(self)
            local desc = self._rlyehSuiteDesc
            if desc and type(desc.onLeave) == "function" then
                pcall(desc.onLeave, self)
            end
            if GameTooltip then GameTooltip:Hide() end
        end)

        btn:SetScript("OnClick", function(self, mouseBtn)
            local desc = self._rlyehSuiteDesc
            if not desc then return end
            if mouseBtn == "RightButton" and type(desc.onRightClick) == "function" then
                pcall(desc.onRightClick, self, mouseBtn)
            elseif type(desc.onClick) == "function" then
                pcall(desc.onClick, self, mouseBtn)
            end
        end)

        suiteBtns[addonId] = btn
    end

    btn._rlyehAddonId = addonId
    btn._rlyehSuiteDesc = descriptor
    if btn.icon then
        btn.icon:SetTexture(descriptor.icon or ns.MediaPath("ElderSign.tga"))
    end
    ns.RestyleFrame(btn)
    return btn
end

local function SyncSuiteButtons()
    if not drawerFrame then return end
    if ns.Suite and ns.Suite.uiHost and ns.Suite.uiHost.suppressMinimapButtons == true and type(ns.Suite.minimapButtons) == "table" then
        for addonId, desc in pairs(ns.Suite.minimapButtons) do
            if type(addonId) == "string" and type(desc) == "table" and not suiteBtnDescs[addonId] then
                suiteBtnDescs[addonId] = desc
            end
        end
    end

    wipe(suiteOrder)
    for addonId, desc in pairs(suiteBtnDescs) do
        CreateOrUpdateSuiteButton(addonId, desc)
        suiteOrder[#suiteOrder + 1] = addonId
    end
    table.sort(suiteOrder, function(a, b)
        local da = suiteBtnDescs[a]
        local db = suiteBtnDescs[b]
        local oa = (da and tonumber(da.order)) or 50
        local ob = (db and tonumber(db.order)) or 50
        if oa ~= ob then return oa < ob end
        return tostring(a) < tostring(b)
    end)
end

local function LayoutVaultButtons()
    if not drawerFrame then return end
    local cfg = ns.db and ns.db.minimap
    if not isEnabled or not container or not container:IsShown() then
        if drawerBtn then drawerBtn:Hide() end
        drawerFrame:Hide()
        return
    end

    SyncSuiteButtons()

    if not cfg or cfg.buttonDrawer == false then
        if drawerBtn then drawerBtn:Hide() end
        drawerFrame:Hide()
        RestoreCollectedButtons()
        UpdateHeaderZoneAnchor()
        return
    end

    local allBtns = {}
    for i = 1, #suiteOrder do
        local sb = suiteBtns[suiteOrder[i]]
        if sb then
            allBtns[#allBtns + 1] = sb
        end
    end
    for i = 1, #collectedBtns do
        local cb = collectedBtns[i]
        if cb and collectedMap[cb] then
            allBtns[#allBtns + 1] = cb
        end
    end

    local total = #allBtns
    if total == 0 then
        if drawerBtn then drawerBtn:Hide() end
        drawerFrame:Hide()
        UpdateHeaderZoneAnchor()
        return
    end

    if drawerBtn then
        drawerBtn:Show()
        if drawerBtn.label then
            drawerBtn.label:SetText(tostring(total))
        end
    end
    UpdateHeaderZoneAnchor()

    ns.DeferCombat("MM_Vault", function()
        if not isEnabled or not drawerFrame then return end
        local size = 26
        local pad = 4
        local cols = math.min(4, math.max(1, total))
        local rows = math.max(1, math.ceil(total / cols))
        drawerFrame:SetSize(cols * (size + pad) + pad, rows * (size + pad) + pad)

        local btnLevel = (drawerFrame:GetFrameLevel() or 1) + 4
        for idx = 1, total do
            local b = allBtns[idx]
            local r = math.floor((idx - 1) / cols)
            local c = (idx - 1) % cols
            if b:GetParent() ~= drawerFrame then
                b:SetParent(drawerFrame)
            end
            if b.SetScale then b:SetScale(1) end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", drawerFrame, "TOPLEFT", pad + c * (size + pad), -pad - r * (size + pad))
            b:SetSize(size, size)
            if b.SetFrameLevel then b:SetFrameLevel(btnLevel) end
            b:Show()
        end

        local curCfg = ns.db and ns.db.minimap
        if curCfg and curCfg.drawerOpen == true then
            ns.RestyleFrame(drawerFrame)
            drawerFrame:Show()
        else
            drawerFrame:Hide()
        end
    end)
end

local function PurgeDuplicateCollectedButton(addonId)
    if type(addonId) ~= "string" then return end
    for i = #collectedBtns, 1, -1 do
        local b = collectedBtns[i]
        local cname = b and b.GetName and ns.SafeString(b:GetName(), "")
        if cname and IsSuiteDuplicateButton(cname) then
            local savedInfo = collectedMap[b]
            collectedMap[b] = nil
            table.remove(collectedBtns, i)
            ns.DeferCombat("MM_Purge_" .. addonId, function()
                RestoreSingleCollectedButton(b, savedInfo)
                if ns.Suite and type(ns.Suite.ShouldHideMinimapButton) == "function" and ns.Suite:ShouldHideMinimapButton(addonId) then
                    if b and b.Hide then b:Hide() end
                end
            end)
        end
    end
end

local function CollectMinimapButtons()
    if not drawerFrame then return end
    local cfg = ns.db and ns.db.minimap
    if cfg and cfg.buttonDrawer ~= false then
        local scanParents = {}
        local seenParents = {}
        local function AddParent(p)
            if p and p.GetChildren and not seenParents[p] then
                seenParents[p] = true
                scanParents[#scanParents + 1] = p
            end
        end
        AddParent(Minimap)
        AddParent(MinimapBackdrop)
        AddParent(MinimapCluster)
        if MinimapCluster and MinimapCluster.MinimapContainer then
            AddParent(MinimapCluster.MinimapContainer)
        end

        for pIdx = 1, #scanParents do
            local parentFrame = scanParents[pIdx]
            local children = { parentFrame:GetChildren() }
            for i = 1, #children do
                local child = children[i]
                if IsCollectableAddonButton(child) then
                    local pts = {}
                    if child.GetNumPoints and child.GetPoint then
                        local n = child:GetNumPoints() or 0
                        for k = 1, n do
                            local pt, relTo, relPt, x, y = child:GetPoint(k)
                            if pt then
                                pts[#pts + 1] = { pt, relTo, relPt, x or 0, y or 0 }
                            end
                        end
                    end
                    collectedMap[child] = {
                        origParent = (child.GetParent and child:GetParent()) or parentFrame,
                        origScale = (child.GetScale and ns.SafeNumber(child:GetScale(), 1)) or 1,
                        points = pts,
                        w = (child.GetWidth and ns.SafeNumber(child:GetWidth(), 32)) or 32,
                        h = (child.GetHeight and ns.SafeNumber(child:GetHeight(), 32)) or 32,
                    }
                    collectedBtns[#collectedBtns + 1] = child
                end
            end
        end
    end

    LayoutVaultButtons()
end

function MM:RegisterSuiteButton(addonId, descriptor)
    if type(addonId) ~= "string" or addonId == "" or type(descriptor) ~= "table" then return end
    suiteBtnDescs[addonId] = descriptor
    PurgeDuplicateCollectedButton(addonId)
    if drawerFrame then
        CreateOrUpdateSuiteButton(addonId, descriptor)
        LayoutVaultButtons()
    end
end

local function OnZoneChanged()
    UpdateCoordsAndClock()
end

local function OnEnteringWorld()
    if not isEnabled then return end
    MM:Apply()
    if C_Timer and C_Timer.After then
        C_Timer.After(2.0, function()
            if isEnabled then
                CollectMinimapButtons()
            end
        end)
    end
end

local function OnLateAddonLoaded(_, loadedName)
    if not isEnabled or loadedName == addonName then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, function()
            if isEnabled then
                CollectMinimapButtons()
            end
        end)
    else
        CollectMinimapButtons()
    end
end

function MM:Init()
    container = CreateFrame("Frame", "RlyehUI_Minimap", UIParent, "BackdropTemplate")
    container:SetSize(176, 200)
    container:SetFrameStrata("LOW")
    container:SetClampedToScreen(true)
    ns.SkinFrame(container, { bgKey = "bg", borderKey = "border", cornerSize = 18 })

    headerBar = CreateFrame("Frame", nil, container, "BackdropTemplate")
    headerBar:SetPoint("TOPLEFT", 2, -2)
    headerBar:SetPoint("TOPRIGHT", -2, -2)
    headerBar:SetHeight(22)
    headerBar:SetFrameLevel((container:GetFrameLevel() or 1) + 5)
    ns.SkinFrame(headerBar, { bgKey = "card", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

    local sigilBtn = CreateFrame("Button", nil, headerBar)
    sigilBtn:SetSize(16, 16)
    sigilBtn:SetPoint("LEFT", 4, 0)
    sigilBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local sigilTex = sigilBtn:CreateTexture(nil, "ARTWORK")
    sigilTex:SetAllPoints()
    sigilTex:SetTexture(ns.MediaPath("ElderSign.tga"))
    sigilBtn:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" and ns.InfoHub then
            ns.InfoHub:Toggle()
        elseif ns.ConfigUI then
            ns.ConfigUI:Toggle()
        end
    end)
    ns.UI.AttachTooltip(sigilBtn, "R'lyeh Signet", "Left-Click: Eldritch Grimoire\nRight-Click: Necronomicon Info Hub")
    headerBar.sigilBtn = sigilBtn

    drawerBtn = ns.UI.CreateButton(headerBar, "0", 20, 16, function()
        if not ns.db or not ns.db.minimap then return end
        ns.db.minimap.drawerOpen = not ns.db.minimap.drawerOpen
        CollectMinimapButtons()
    end)
    drawerBtn:SetPoint("RIGHT", -3, 0)
    ns.UI.AttachTooltip(drawerBtn, "Abyssal Vault", "Toggle collected minimap & ForeverSuite buttons")
    drawerBtn:Hide()

    zoneFS = headerBar:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(zoneFS, 10, "OUTLINE")
    zoneFS:SetJustifyH("LEFT")
    if zoneFS.SetWordWrap then zoneFS:SetWordWrap(false) end
    if zoneFS.SetMaxLines then zoneFS:SetMaxLines(1) end
    UpdateHeaderZoneAnchor()

    drawerFrame = CreateFrame("Frame", "RlyehUI_MinimapDrawer", container, "BackdropTemplate")
    drawerFrame:SetPoint("TOPRIGHT", container, "TOPLEFT", -6, 0)
    drawerFrame:SetSize(124, 34)
    drawerFrame:SetFrameStrata("MEDIUM")
    drawerFrame:SetFrameLevel(20)
    drawerFrame:SetClampedToScreen(true)
    ns.SkinFrame(drawerFrame, { bgKey = "bg", borderKey = "border", borderStyle = "clean", ornaments = false })
    drawerFrame:Hide()

    local mapSlot = CreateFrame("Frame", nil, container)
    mapSlot:SetPoint("TOPLEFT", headerBar, "BOTTOMLEFT", 2, -2)
    mapSlot:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -4, 4)
    function mapSlot:Layout() end
    function mapSlot:MarkDirty() end
    function container:Layout() end
    function container:MarkDirty() end
    container.mapSlot = mapSlot

    overlayFrame = CreateFrame("Frame", nil, mapSlot)
    overlayFrame:SetAllPoints(mapSlot)
    overlayFrame:SetFrameLevel((mapSlot:GetFrameLevel() or 1) + 10)
    overlayFrame:EnableMouse(false)

    ringTex = overlayFrame:CreateTexture(nil, "OVERLAY", nil, 1)
    ringTex:SetTexture(ns.MediaPath("MinimapRing.tga"))
    ringTex:SetAllPoints(overlayFrame)
    ringTex:Hide()

    coordFS = overlayFrame:CreateFontString(nil, "OVERLAY")
    if coordFS.SetDrawLayer then
        pcall(coordFS.SetDrawLayer, coordFS, "OVERLAY", 7)
    end
    ns.UI.SetFont(coordFS, 10, "OUTLINE")
    coordFS:SetPoint("BOTTOMLEFT", overlayFrame, "BOTTOMLEFT", 5, 4)

    clockBtn = CreateFrame("Button", nil, overlayFrame)
    clockBtn:SetSize(42, 16)
    clockBtn:SetPoint("BOTTOMRIGHT", overlayFrame, "BOTTOMRIGHT", -2, 2)
    clockBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    clockBtn:EnableMouseWheel(true)
    clockBtn:SetScript("OnMouseWheel", function(_, delta)
        if ns.db and ns.db.minimap and ns.db.minimap.mouseWheelZoom ~= false then
            ZoomMinimap(delta)
        end
    end)
    clockBtn:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            if type(ToggleTimeManager) == "function" then
                pcall(ToggleTimeManager)
            elseif type(TimeManager_Toggle) == "function" then
                pcall(TimeManager_Toggle)
            end
        else
            if type(ToggleCalendar) == "function" then
                pcall(ToggleCalendar)
            elseif C_Calendar and type(C_Calendar.OpenCalendar) == "function" then
                pcall(C_Calendar.OpenCalendar)
            end
        end
    end)
    ns.UI.AttachTooltip(clockBtn, "Time & Calendar", "Left-Click: Toggle Calendar\nRight-Click: Toggle Time Manager")

    clockFS = clockBtn:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(clockFS, 10, "OUTLINE")
    clockFS:SetPoint("BOTTOMRIGHT", clockBtn, "BOTTOMRIGHT", -3, 2)

    ns.Mover:Register("Minimap", "Minimap", container, nil, nil, "minimap")
    SyncSuiteButtons()
end

function MM:Enable()
    isEnabled = true
    ns:RegisterEvent("ZONE_CHANGED_NEW_AREA", OnZoneChanged)
    ns:RegisterEvent("ZONE_CHANGED", OnZoneChanged)
    ns:RegisterEvent("ZONE_CHANGED_INDOORS", OnZoneChanged)
    ns:RegisterEvent("PLAYER_ENTERING_WORLD", OnEnteringWorld)
    ns:RegisterEvent("ADDON_LOADED", OnLateAddonLoaded)
    if C_Timer and C_Timer.NewTicker and not updateTicker then
        updateTicker = C_Timer.NewTicker(0.5, UpdateCoordsAndClock)
    end
end

function MM:Disable()
    isEnabled = false
    minimapAttached = false
    if updateTicker and updateTicker.Cancel then
        updateTicker:Cancel()
        updateTicker = nil
    end

    ns:UnregisterEvent("ZONE_CHANGED_NEW_AREA", OnZoneChanged)
    ns:UnregisterEvent("ZONE_CHANGED", OnZoneChanged)
    ns:UnregisterEvent("ZONE_CHANGED_INDOORS", OnZoneChanged)
    ns:UnregisterEvent("PLAYER_ENTERING_WORLD", OnEnteringWorld)
    ns:UnregisterEvent("ADDON_LOADED", OnLateAddonLoaded)

    ApplyMinimapShapeOverride(false)

    ns.DeferCombat("MM_Attach", function()
        if isEnabled then return end
        RestoreAllChrome()
        local blizzToRestore = {}
        for f in pairs(blizzOrigFrames) do
            blizzToRestore[#blizzToRestore + 1] = f
        end
        for i = 1, #blizzToRestore do
            RestoreBlizzFrameOrig(blizzToRestore[i])
        end

        if Minimap and origMinimapState then
            local targetParent = origMinimapState.parent or MinimapBackdrop or MinimapCluster
            if targetParent and Minimap:GetParent() ~= targetParent then
                Minimap:SetParent(targetParent)
            end
            if Minimap.SetSize and origMinimapState.w and origMinimapState.h then
                Minimap:SetSize(origMinimapState.w, origMinimapState.h)
            end
            Minimap:ClearAllPoints()
            if origMinimapState.points and #origMinimapState.points > 0 then
                for i = 1, #origMinimapState.points do
                    local p = origMinimapState.points[i]
                    Minimap:SetPoint(p[1], p[2], p[3], p[4], p[5])
                end
            elseif targetParent then
                Minimap:SetPoint("CENTER", targetParent, "CENTER", 0, 0)
            end
            if Minimap.SetMaskTexture then
                pcall(Minimap.SetMaskTexture, Minimap, "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
            end
            Minimap:SetScript("OnMouseWheel", nil)
        end

        if MinimapCluster and type(MinimapCluster.Layout) == "function" then
            pcall(MinimapCluster.Layout, MinimapCluster)
        end
        RestoreCollectedButtons()
        RefreshLibDBIcon()
    end)

    if drawerFrame then drawerFrame:Hide() end
    if drawerBtn then drawerBtn:Hide() end
    if container then container:Hide() end
end

function MM:Apply()
    if not container or not isEnabled then return end
    local cfg = ns.db and ns.db.minimap
    if not cfg then return end

    local size = cfg.size or 168
    local showHdr = (cfg.showHeader ~= false)
    local hdrH = showHdr and 24 or 0
    local isCircle = (cfg.shape == "circle")
    local ringOutset = isCircle and math.max(8, math.floor(size * 0.075 + 0.5)) or 0
    local ringPad = isCircle and (ringOutset + 2) or 4

    container:SetFrameStrata("LOW")
    container:SetSize(size + ringPad * 2, size + hdrH + ringPad * 2)
    if showHdr then headerBar:Show() else headerBar:Hide() end

    container.mapSlot:ClearAllPoints()
    if isCircle then
        container.mapSlot:SetSize(size, size)
        if showHdr then
            container.mapSlot:SetPoint("TOP", headerBar, "BOTTOM", 0, -ringPad)
        else
            container.mapSlot:SetPoint("TOP", container, "TOP", 0, -ringPad)
        end
    else
        if showHdr then
            container.mapSlot:SetPoint("TOPLEFT", headerBar, "BOTTOMLEFT", 2, -2)
        else
            container.mapSlot:SetPoint("TOPLEFT", container, "TOPLEFT", 4, -4)
        end
        container.mapSlot:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -4, 4)
    end

    local ar, ag, ab = ns.Theme:GetColor("accent")
    if isCircle then
        ns.SkinFrame(container, { bgKey = "bg", borderKey = "border", borderStyle = "none", ornaments = false, alpha = 0 })
        ringTex:ClearAllPoints()
        ringTex:SetPoint("TOPLEFT", overlayFrame, "TOPLEFT", -ringOutset, ringOutset)
        ringTex:SetPoint("BOTTOMRIGHT", overlayFrame, "BOTTOMRIGHT", ringOutset, -ringOutset)
        ringTex:SetVertexColor(ar, ag, ab, 0.95)
        ringTex:Show()
        if coordFS then
            coordFS:ClearAllPoints()
            coordFS:SetPoint("BOTTOMLEFT", overlayFrame, "BOTTOMLEFT", 0, -2)
        end
        if clockBtn then
            clockBtn:ClearAllPoints()
            clockBtn:SetPoint("BOTTOMRIGHT", overlayFrame, "BOTTOMRIGHT", 2, -2)
        end
    else
        ns.SkinFrame(container, { bgKey = "bg", borderKey = "border", cornerSize = 18 })
        ringTex:ClearAllPoints()
        ringTex:SetAllPoints(overlayFrame)
        ringTex:Hide()
        if coordFS then
            coordFS:ClearAllPoints()
            coordFS:SetPoint("BOTTOMLEFT", overlayFrame, "BOTTOMLEFT", 5, 4)
        end
        if clockBtn then
            clockBtn:ClearAllPoints()
            clockBtn:SetPoint("BOTTOMRIGHT", overlayFrame, "BOTTOMRIGHT", -2, 2)
        end
    end
    ns.RestyleFrame(headerBar)
    ns.RestyleFrame(drawerFrame)
    ns.RestyleFrame(drawerBtn)

    ApplyMinimapShapeOverride(true)
    minimapAttached = true
    EnsureMinimapLayoutHook()

    ns.DeferCombat("MM_Attach", function()
        if not isEnabled then return end
        layoutApplying = true
        ns.SafeCall("Minimap", "ApplyAttach", ApplyBlizzardChromeAndDocking)
        layoutApplying = false
    end)

    if ns.Mover and ns.Mover.ApplyPosition then
        ns.Mover:ApplyPosition("Minimap")
    end

    container:Show()
    UpdateCoordsAndClock()
    CollectMinimapButtons()
    RefreshLibDBIcon()
end

ns:RegisterModule("Minimap", {
    title = "Eldritch Minimap",
    desc = "Switchable Square or Elder Ring minimap with live coordinates, clock, mousewheel zoom, and Abyssal Button Vault.",
    order = 40,
    defaultEnabled = true,
}, MM)
