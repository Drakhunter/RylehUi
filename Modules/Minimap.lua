local addonName, ns = ...

local MM = {}
ns.MinimapMod = MM

local container = nil
local ringTex = nil
local headerBar = nil
local zoneFS = nil
local coordFS = nil
local clockFS = nil
local drawerBtn = nil
local drawerFrame = nil
local collectedBtns = {}
local updateTicker = nil

local function UpdateCoordsAndClock()
    if not container or not container:IsShown() then return end
    local cfg = ns.db and ns.db.minimap
    if not cfg then return end

    if zoneFS and cfg.showHeader then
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
    end

    if coordFS then
        if cfg.showCoords and C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
            local mapID = C_Map.GetBestMapForUnit("player")
            local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
            if pos and pos.GetXY then
                local x, y = pos:GetXY()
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
        if cfg.showClock and date then
            clockFS:SetText(date("%H:%M"))
            clockFS:Show()
        else
            clockFS:Hide()
        end
    end
end

local function CollectMinimapButtons()
    if not drawerFrame then return end
    wipe(collectedBtns)
    if not Minimap or not Minimap.GetChildren then return end
    local children = { Minimap:GetChildren() }
    for _, child in ipairs(children) do
        local cname = child.GetName and child:GetName()
        if cname and (cname:find("^LibDBIcon10_") or cname:find("MinimapButton")) and not cname:find("^RlyehUI_") then
            collectedBtns[#collectedBtns + 1] = child
        end
    end

    if drawerBtn then
        if #collectedBtns > 0 and ns.db and ns.db.minimap and ns.db.minimap.buttonDrawer then
            drawerBtn:Show()
            drawerBtn.label:SetText(tostring(#collectedBtns))
        else
            drawerBtn:Hide()
            drawerFrame:Hide()
        end
    end

    if drawerFrame:IsShown() then
        local cols = 4
        local size = 26
        local pad = 4
        local rows = math.max(1, math.ceil(#collectedBtns / cols))
        drawerFrame:SetSize(cols * (size + pad) + pad, rows * (size + pad) + pad)
        for idx, b in ipairs(collectedBtns) do
            local r = math.floor((idx - 1) / cols)
            local c = (idx - 1) % cols
            b:SetParent(drawerFrame)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", drawerFrame, "TOPLEFT", pad + c * (size + pad), -pad - r * (size + pad))
            b:SetSize(size, size)
            b:Show()
        end
    end
end

function MM:Init()
    container = CreateFrame("Frame", "RlyehUI_Minimap", UIParent, "BackdropTemplate")
    container:SetSize(168, 192)
    container:SetClampedToScreen(true)
    ns.SkinFrame(container, { bgKey = "bg", borderKey = "border", cornerSize = 18 })

    headerBar = CreateFrame("Frame", nil, container, "BackdropTemplate")
    headerBar:SetPoint("TOPLEFT", 2, -2)
    headerBar:SetPoint("TOPRIGHT", -2, -2)
    headerBar:SetHeight(22)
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

    zoneFS = headerBar:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(zoneFS, 10, "OUTLINE")
    zoneFS:SetPoint("LEFT", sigilBtn, "RIGHT", 5, 0)
    zoneFS:SetPoint("RIGHT", -24, 0)
    zoneFS:SetJustifyH("LEFT")

    drawerBtn = ns.UI.CreateButton(headerBar, "0", 18, 16, function()
        if not ns.db or not ns.db.minimap then return end
        ns.db.minimap.drawerOpen = not ns.db.minimap.drawerOpen
        if ns.db.minimap.drawerOpen then
            drawerFrame:Show()
            CollectMinimapButtons()
        else
            drawerFrame:Hide()
        end
    end)
    drawerBtn:SetPoint("RIGHT", -3, 0)
    ns.UI.AttachTooltip(drawerBtn, "Abyssal Vault", "Toggle collected minimap addon buttons")
    drawerBtn:Hide()

    drawerFrame = CreateFrame("Frame", "RlyehUI_MinimapDrawer", container, "BackdropTemplate")
    drawerFrame:SetPoint("TOPRIGHT", container, "TOPLEFT", -6, 0)
    drawerFrame:SetSize(124, 34)
    ns.SkinFrame(drawerFrame, { bgKey = "bg", borderKey = "border", borderStyle = "clean", ornaments = false })
    drawerFrame:Hide()

    local mapSlot = CreateFrame("Frame", nil, container)
    mapSlot:SetPoint("TOPLEFT", headerBar, "BOTTOMLEFT", 2, -2)
    mapSlot:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -4, 4)
    container.mapSlot = mapSlot

    ringTex = mapSlot:CreateTexture(nil, "OVERLAY", nil, 6)
    ringTex:SetTexture(ns.MediaPath("MinimapRing.tga"))
    ringTex:SetAllPoints(mapSlot)
    ringTex:Hide()

    coordFS = mapSlot:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(coordFS, 10, "OUTLINE")
    coordFS:SetPoint("BOTTOMLEFT", mapSlot, "BOTTOMLEFT", 5, 4)

    clockFS = mapSlot:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(clockFS, 10, "OUTLINE")
    clockFS:SetPoint("BOTTOMRIGHT", mapSlot, "BOTTOMRIGHT", -5, 4)

    ns.Mover:Register("Minimap", "Minimap", container, nil, nil, "minimap")
end

function MM:Enable()
    ns:RegisterEvent("ZONE_CHANGED_NEW_AREA", UpdateCoordsAndClock)
    ns:RegisterEvent("ZONE_CHANGED", UpdateCoordsAndClock)
    ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        UpdateCoordsAndClock()
        CollectMinimapButtons()
    end)
    if C_Timer and C_Timer.NewTicker and not updateTicker then
        updateTicker = C_Timer.NewTicker(0.5, UpdateCoordsAndClock)
    end
end

function MM:Disable()
    if updateTicker and updateTicker.Cancel then
        updateTicker:Cancel()
        updateTicker = nil
    end
    if container then container:Hide() end
end

function MM:Apply()
    if not container then return end
    local cfg = ns.db and ns.db.minimap
    if not cfg then return end

    local size = cfg.size or 168
    local hdrH = cfg.showHeader and 24 or 0
    container:SetSize(size + 8, size + hdrH + 8)
    if cfg.showHeader then headerBar:Show() else headerBar:Hide() end

    container.mapSlot:ClearAllPoints()
    if cfg.showHeader then
        container.mapSlot:SetPoint("TOPLEFT", headerBar, "BOTTOMLEFT", 2, -2)
    else
        container.mapSlot:SetPoint("TOPLEFT", container, "TOPLEFT", 4, -4)
    end
    container.mapSlot:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -4, 4)

    local ar, ag, ab = ns.Theme:GetColor("accent")
    if cfg.shape == "circle" then
        ns.SkinFrame(container, { bgKey = "bg", borderKey = "border", borderStyle = "none", ornaments = false, alpha = 0 })
        ringTex:SetVertexColor(ar, ag, ab, 0.95)
        ringTex:Show()
    else
        ns.SkinFrame(container, { bgKey = "bg", borderKey = "border", cornerSize = 18 })
        ringTex:Hide()
    end

    if Minimap then
        ns.DeferCombat("MM_Attach", function()
            Minimap:SetParent(container.mapSlot)
            Minimap:ClearAllPoints()
            Minimap:SetAllPoints(container.mapSlot)
            if Minimap.SetMaskTexture then
                if cfg.shape == "circle" then
                    Minimap:SetMaskTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
                else
                    Minimap:SetMaskTexture("Interface\\Buttons\\WHITE8X8")
                end
            end
            if MinimapBorder then MinimapBorder:Hide() end
            if MinimapBorderTop then MinimapBorderTop:Hide() end
            if MinimapZoomIn then MinimapZoomIn:Hide() end
            if MinimapZoomOut then MinimapZoomOut:Hide() end
            if MinimapNorthTag then MinimapNorthTag:Hide() end
            if cfg.mouseWheelZoom then
                Minimap:EnableMouseWheel(true)
                Minimap:SetScript("OnMouseWheel", function(self, delta)
                    if delta > 0 and Minimap_ZoomIn then Minimap_ZoomIn()
                    elseif delta < 0 and Minimap_ZoomOut then Minimap_ZoomOut() end
                end)
            end
        end)
    end

    container:Show()
    UpdateCoordsAndClock()
    CollectMinimapButtons()
end

ns:RegisterModule("Minimap", {
    title = "Eldritch Minimap",
    desc = "Switchable Square or Elder Ring minimap with live coordinates, clock, mousewheel zoom, and Abyssal Button Vault.",
    order = 40,
    defaultEnabled = true,
}, MM)
