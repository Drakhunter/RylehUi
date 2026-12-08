local addonName, ns = ...

local BS = {}
ns.BlizzardSkin = BS

local menuBtn = nil
local settingsRegistered = false
local gameMenuHooked = false

local function SkinPopup(i, enabled)
    local p = _G["StaticPopup" .. i]
    if p then
        if enabled then
            ns.SkinBlizzardFrame(p, { bgKey = "bg", borderKey = "border", cornerSize = 18 })
        else
            ns.SetBlizzardSkinVisible(p, false)
        end
    end
end

local function ShouldShowMenuButton()
    local cfg = ns.db and ns.db.blizzardSkin
    return ns:IsModuleEnabled("BlizzardSkin")
        and cfg ~= nil
        and cfg.skinGameMenu
        and cfg.addMenuButton
        and GameMenuFrame ~= nil
        and (GameMenuFrame.IsShown and GameMenuFrame:IsShown() or false)
end

local function RefreshMenuButtonVisibility()
    if not menuBtn then return end
    if ShouldShowMenuButton() then
        menuBtn:Show()
    else
        menuBtn:Hide()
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
    if GameMenuFrame then ns.SetBlizzardSkinVisible(GameMenuFrame, false) end
    for i = 1, 4 do SkinPopup(i, false) end
    if ReadyCheckFrame then ns.SetBlizzardSkinVisible(ReadyCheckFrame, false) end
end

function BS:Apply()
    local cfg = ns.db and ns.db.blizzardSkin
    if not cfg then return end

    if GameMenuFrame then
        if cfg.skinGameMenu then
            ns.SkinBlizzardFrame(GameMenuFrame, { bgKey = "bg", borderKey = "border", cornerSize = 20 })
            if cfg.addMenuButton then
                ns.DeferCombat("BS_GameMenuBtn", function()
                    if not menuBtn then
                        menuBtn = ns.UI.CreateButton(UIParent, "R'lyeh UI", 144, 24, function()
                            if ns.ConfigUI then ns.ConfigUI:Open() end
                            if _G.RlyehUI_Grimoire and _G.RlyehUI_Grimoire.Raise then
                                pcall(_G.RlyehUI_Grimoire.Raise, _G.RlyehUI_Grimoire)
                            end
                        end)
                        menuBtn:SetFrameStrata("DIALOG")
                        menuBtn:SetFrameLevel(100)
                        menuBtn:SetPoint("TOP", GameMenuFrame, "BOTTOM", 0, -6)
                        menuBtn:Hide()
                    end
                    if not gameMenuHooked and GameMenuFrame.HookScript then
                        gameMenuHooked = true
                        pcall(GameMenuFrame.HookScript, GameMenuFrame, "OnShow", RefreshMenuButtonVisibility)
                        pcall(GameMenuFrame.HookScript, GameMenuFrame, "OnHide", RefreshMenuButtonVisibility)
                    end
                    RefreshMenuButtonVisibility()
                end)
            elseif menuBtn then
                menuBtn:Hide()
            end
        else
            ns.SetBlizzardSkinVisible(GameMenuFrame, false)
            if menuBtn then menuBtn:Hide() end
        end
    end

    for i = 1, 4 do
        SkinPopup(i, cfg.skinPopups and true or false)
    end

    if ReadyCheckFrame then
        if cfg.skinReadyCheck then
            ns.SkinBlizzardFrame(ReadyCheckFrame, { bgKey = "bg", borderKey = "border", cornerSize = 18 })
        else
            ns.SetBlizzardSkinVisible(ReadyCheckFrame, false)
        end
    end
end

ns:RegisterModule("BlizzardSkin", {
    title = "Blizzard Window Skins",
    desc = "Skins Game Menu, Popups, Ready Check, injects R'lyeh UI Escape button, and registers Settings -> AddOns launcher.",
    order = 80,
    defaultEnabled = true,
}, BS)
