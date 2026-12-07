local addonName, ns = ...

local BS = {}
ns.BlizzardSkin = BS

local menuBtn = nil
local settingsRegistered = false

local function SkinPopup(i)
    local p = _G["StaticPopup" .. i]
    if p then
        ns.SkinFrame(p, { bgKey = "bg", borderKey = "border", cornerSize = 18 })
    end
end

local function RegisterNativeSettingsPanel()
    if settingsRegistered then return end
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
        return
    end
    local panel = CreateFrame("Frame", "RlyehUI_BlizzardSettingsCanvas", UIParent, "BackdropTemplate")
    panel:SetSize(600, 420)

    local sigil = panel:CreateTexture(nil, "ARTWORK")
    sigil:SetTexture(ns.MediaPath("ElderSign.tga"))
    sigil:SetSize(48, 48)
    sigil:SetPoint("TOPLEFT", 20, -20)

    local title = panel:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(title, 18, "OUTLINE")
    title:SetPoint("LEFT", sigil, "RIGHT", 14, 6)
    local ar, ag, ab = ns.Theme:GetColor("accent")
    title:SetTextColor(ar, ag, ab)
    title:SetText("R'lyeh UI — Mythos Interface Suite")

    local sub = panel:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(sub, 12, "")
    sub:SetPoint("TOPLEFT", sigil, "BOTTOMLEFT", 0, -14)
    sub:SetWidth(540)
    sub:SetJustifyH("LEFT")
    sub:SetText("R'lyeh UI uses its dedicated Eldritch Grimoire customization studio, Astral Unlock Mode, and Necronomicon Info Hub.\n\nSlash commands: /rlyeh, /cthulhu, /rlyeh move, /rlyeh hub, /rlyeh keys, /rlyeh probe")

    local btnOpen = ns.UI.CreateButton(panel, "Open Eldritch Grimoire (/rlyeh)", 230, 30, function()
        if ns.ConfigUI then ns.ConfigUI:Open() end
    end)
    btnOpen:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -18)

    local btnMove = ns.UI.CreateButton(panel, "Astral Unlock Mode (/rlyeh move)", 230, 30, function()
        if ns.Mover then ns.Mover:Toggle() end
    end)
    btnMove:SetPoint("LEFT", btnOpen, "RIGHT", 12, 0)

    local btnHub = ns.UI.CreateButton(panel, "Open Necronomicon Info Hub", 230, 30, function()
        if ns.InfoHub then ns.InfoHub:Open() end
    end)
    btnHub:SetPoint("TOPLEFT", btnOpen, "BOTTOMLEFT", 0, -10)

    local category = Settings.RegisterCanvasLayoutCategory(panel, "R'lyeh UI")
    Settings.RegisterAddOnCategory(category)
    ns.settingsCategory = category
    settingsRegistered = true
end

function BS:Init()
    RegisterNativeSettingsPanel()
end

function BS:Enable()
end

function BS:Disable()
    if menuBtn then menuBtn:Hide() end
end

function BS:Apply()
    local cfg = ns.db and ns.db.blizzardSkin
    if not cfg then return end

    if GameMenuFrame and cfg.skinGameMenu then
        ns.SkinFrame(GameMenuFrame, { bgKey = "bg", borderKey = "border", cornerSize = 20 })
        if cfg.addMenuButton then
            ns.DeferCombat("BS_GameMenuBtn", function()
                if not menuBtn then
                    menuBtn = ns.UI.CreateButton(GameMenuFrame, "R'lyeh UI", 144, 24, function()
                        if HideUIPanel then pcall(HideUIPanel, GameMenuFrame) else GameMenuFrame:Hide() end
                        if ns.ConfigUI then ns.ConfigUI:Open() end
                    end)
                    menuBtn:SetPoint("TOP", GameMenuFrame, "BOTTOM", 0, -6)
                end
                menuBtn:Show()
            end)
        elseif menuBtn then
            menuBtn:Hide()
        end
    end

    if cfg.skinPopups then
        for i = 1, 4 do SkinPopup(i) end
    end

    if ReadyCheckFrame and cfg.skinReadyCheck then
        ns.SkinFrame(ReadyCheckFrame, { bgKey = "bg", borderKey = "border", cornerSize = 18 })
    end
end

ns:RegisterModule("BlizzardSkin", {
    title = "Blizzard Window Skins",
    desc = "Skins Game Menu, Popups, Ready Check, injects R'lyeh UI Escape button, and registers Settings -> AddOns launcher.",
    order = 80,
    defaultEnabled = true,
}, BS)
