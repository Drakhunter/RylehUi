local addonName, ns = ...

local CFG = {}
ns.ConfigUI = CFG

local frame = nil
local navBtns = {}
local contentScroll = nil
local contentBody = nil
local activeTab = "home"
local searchQuery = ""
local exportEditBox = nil
local importEditBox = nil
local newProfileEdit = nil
local renderingTab = false

local TABS = {
    { id = "home", label = "Home & Presets" },
    { id = "theme", label = "Theme & Style" },
    { id = "modules", label = "Modules" },
    { id = "unitFrames", label = "Unit Frames" },
    { id = "castBars", label = "Cast & XP Bars" },
    { id = "actionBars", label = "ActionBars & Map" },
    { id = "dataBars", label = "InfoBars & Tips" },
    { id = "chat", label = "Chat & Windows" },
    { id = "qol", label = "QoL & Automation" },
    { id = "profiles", label = "Profiles & Sharing" },
    { id = "help", label = "Diagnostics & Help" },
}

local TAB_ALIASES = {
    general = "home",
    suite = "home",
    presets = "home",
    overview = "home",
    minimap = "actionBars",
    actionbars = "actionBars",
    xpbar = "castBars",
    castbars = "castBars",
    unitframes = "unitFrames",
    databars = "dataBars",
    tooltips = "dataBars",
    qol = "qol",
    chat = "chat",
    profiles = "profiles",
    modules = "modules",
}

local function ResolveTabId(tabId)
    if type(tabId) ~= "string" or tabId == "" then
        return nil
    end
    local mapped = TAB_ALIASES[tabId:lower()] or tabId
    for _, t in ipairs(TABS) do
        if t.id == mapped then
            return t.id
        end
    end
    return "home"
end

local function ClearBody()
    local kids = { contentBody:GetChildren() }
    for _, k in ipairs(kids) do
        k:Hide()
        k:SetParent(nil)
    end
    local regs = { contentBody:GetRegions() }
    for _, r in ipairs(regs) do r:Hide() end
end

local function AddSectionFlow(title, builder)
    local sec = ns.UI.CreateSection(contentBody, title, 588)
    local y = -38
    local nextY = builder(sec, y)
    sec:SetHeight(math.max(70, math.abs(nextY) + 14))
    return sec
end

local function StackSections(sections)
    local y = 4
    for _, sec in ipairs(sections) do
        sec:ClearAllPoints()
        sec:SetPoint("TOPLEFT", contentBody, "TOPLEFT", 4, -y)
        y = y + sec:GetHeight() + 10
    end
    contentBody:SetHeight(math.max(400, y + 12))
    if contentScroll and contentScroll.SetVerticalScroll then
        contentScroll:SetVerticalScroll(0)
    end
end

local function PlaceTwoCol(sec, items, startY)
    local y = startY
    local col = 0
    local rowH = 0
    for _, item in ipairs(items) do
        local x = col == 0 and 12 or 302
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", sec, "TOPLEFT", x, y)
        local h = item:GetHeight() or 24
        if h > rowH then rowH = h end
        col = col + 1
        if col >= 2 then
            col = 0
            y = y - (rowH + 6)
            rowH = 0
        end
    end
    if col > 0 then
        y = y - (rowH + 6)
    end
    return y
end

-- Tab Builders
local function BuildHomeTab()
    local secs = {}
    secs[#secs + 1] = AddSectionFlow("Welcome to R'lyeh UI — Lovecraftian Modular HUD", function(sec, y)
        local desc = sec:CreateFontString(nil, "OVERLAY")
        ns.UI.SetFont(desc, 11, "")
        desc:SetPoint("TOPLEFT", 12, y)
        desc:SetWidth(562)
        desc:SetJustifyH("LEFT")
        desc:SetText("Built specifically for WoW: Forever (Interface 16001) with secret-safe unit bars, zero combat-log reliance, modular subsystems, and live instant-apply theming. Right-Click any checkbox, slider, dropdown, or color swatch to restore its default.")
        local btn1 = ns.UI.CreateButton(sec, "Astral Unlock Mode (/rlyeh move)", 180, 24, function()
            frame:Hide()
            if ns.Mover then ns.Mover:Unlock() end
        end)
        btn1:SetPoint("TOPLEFT", 12, y - 48)
        local btn2 = ns.UI.CreateButton(sec, "Open Info Hub (/rlyeh hub)", 180, 24, function()
            if ns.InfoHub then ns.InfoHub:Open() end
        end)
        btn2:SetPoint("LEFT", btn1, "RIGHT", 8, 0)
        local btn3 = ns.UI.CreateButton(sec, "Quick-Bind Keys (/rlyeh keys)", 180, 24, function()
            frame:Hide()
            local ab = ns.modules.ActionBars and ns.modules.ActionBars.mod
            if ab and ab.ToggleKeybindMode then ab:ToggleKeybindMode(true) end
        end)
        btn3:SetPoint("LEFT", btn2, "RIGHT", 8, 0)
        return y - 82
    end)

    secs[#secs + 1] = AddSectionFlow("One-Click Layout Presets", function(sec, y)
        local order = { "balanced", "minimalist_raid", "classic_inspired", "streamer_wide" }
        local cy = y
        for _, key in ipairs(order) do
            local p = ns.LayoutPresets[key]
            if p then
                local btn = ns.UI.CreateButton(sec, "Apply: " .. p.name, 190, 24, function()
                    ns.Profiles:ApplyLayoutPreset(key)
                    ns:Print("Applied layout preset: " .. p.name)
                end)
                btn:SetPoint("TOPLEFT", 12, cy)
                local pDesc = sec:CreateFontString(nil, "OVERLAY")
                ns.UI.SetFont(pDesc, 10, "")
                local mr, mg, mb = ns.Theme:GetColor("muted")
                pDesc:SetTextColor(mr, mg, mb)
                pDesc:SetPoint("LEFT", btn, "RIGHT", 10, 0)
                pDesc:SetWidth(360)
                pDesc:SetJustifyH("LEFT")
                pDesc:SetText(p.desc)
                cy = cy - 30
            end
        end
        return cy
    end)

    secs[#secs + 1] = AddSectionFlow("General Preferences", function(sec, y)
        local g = ns.db.general
        local dg = ns.Defaults.general
        return PlaceTwoCol(sec, {
            ns.UI.CreateCheckbox(sec, "Show Login Greeting", "Display welcome banner in chat at login",
                function() return g.loginBanner end, function(v) g.loginBanner = v end, dg.loginBanner),
            ns.UI.CreateCheckbox(sec, "Lovecraftian Flavor Whispers", "Atmospheric Old God messages on level up",
                function() return g.lovecraftFlavor end, function(v) g.lovecraftFlavor = v end, dg.lovecraftFlavor),
            ns.UI.CreateCheckbox(sec, "Magnetic Frame Snapping", "Snap movers to grid & other frame edges",
                function() return g.snapEnabled end, function(v) g.snapEnabled = v end, dg.snapEnabled),
            ns.UI.CreateCheckbox(sec, "Skin ForeverSuite Sibling Windows", "Apply R'lyeh Mythos palette tinting to GoHam, ForeverFriends & ChronicleWeaver",
                function() return g.suiteSkinning ~= false end,
                function(v)
                    g.suiteSkinning = v
                    if ns.SuiteHost and ns.SuiteHost.RegisterHost then ns.SuiteHost:RegisterHost() end
                    ns:RefreshAll()
                end, dg.suiteSkinning),
            ns.UI.CreateSlider(sec, "Snap Grid Spacing (px)", "Grid density in Astral Unlock Mode", 16, 64, 16, "%d px",
                function() return g.gridSize end, function(v) g.gridSize = v end, dg.gridSize),
        }, y)
    end)

    secs[#secs + 1] = AddSectionFlow("Forever Suite Ecosystem (Zero-Duplication Hub)", function(sec, y)
        local suite = ns.Suite or _G.ForeverSuite
        if not suite then
            local emptyFS = sec:CreateFontString(nil, "OVERLAY")
            ns.UI.SetFont(emptyFS, 11, "")
            emptyFS:SetPoint("TOPLEFT", 12, y)
            emptyFS:SetText("Standalone Mode (Core/SuiteBridge.lua unavailable).")
            return y - 28
        end

        local cy = y
        local addons = (type(suite.GetAddons) == "function" and suite:GetAddons()) or {}
        if #addons > 0 then
            local colX = 12
            for _, rec in ipairs(addons) do
                local btnLabel = rec.shortLabel or rec.name or rec.id
                if colX + 134 > 580 then
                    colX = 12
                    cy = cy - 30
                end
                local targetId = rec.id
                local slashTxt = (type(rec.slash) == "string" and rec.slash ~= "") and (" (" .. rec.slash .. ")") or ""
                local lb = ns.UI.CreateButton(sec, btnLabel .. slashTxt, 132, 24, function()
                    if suite.ToggleAddon then suite:ToggleAddon(targetId) end
                end)
                lb:SetPoint("TOPLEFT", colX, cy)
                colX = colX + 140
            end
            cy = cy - 34
        end

        local claims = (type(suite.GetAllClaims) == "function" and suite:GetAllClaims()) or {}
        local claimLines = {}
        for _, c in ipairs(claims) do
            local yielded = {}
            if type(c.contenders) == "table" then
                for _, cand in ipairs(c.contenders) do
                    if cand.owner ~= c.owner then
                        yielded[#yielded + 1] = tostring(cand.owner)
                    end
                end
            end
            local yStr = #yielded > 0 and (" (yielded: " .. table.concat(yielded, ", ") .. ")") or ""
            claimLines[#claimLines + 1] = string.format("|cff%s%s|r -> %s%s", ns.Theme:GetHex("accent"), c.key, tostring(c.owner), yStr)
        end

        local tpList = (type(suite.GetDetectedThirdPartyList) == "function" and suite:GetDetectedThirdPartyList()) or {}
        local tpNames = {}
        for _, item in ipairs(tpList) do
            tpNames[#tpNames + 1] = item.label or item.id
        end

        local summaryFS = sec:CreateFontString(nil, "OVERLAY")
        ns.UI.SetFont(summaryFS, 10, "")
        summaryFS:SetPoint("TOPLEFT", 12, cy)
        summaryFS:SetWidth(562)
        summaryFS:SetJustifyH("LEFT")
        local txt = (#claimLines > 0) and ("Active Ownership:\n  " .. table.concat(claimLines, "\n  ")) or "No shared feature claims active."
        if #tpNames > 0 then
            txt = txt .. "\nRespected 3rd-Party Addons: |cff94a3b8" .. table.concat(tpNames, ", ") .. "|r"
        end
        summaryFS:SetText(txt)
        local lineCount = 2 + #claimLines + (#tpNames > 0 and 1 or 0)
        return cy - (lineCount * 14 + 8)
    end)
    StackSections(secs)
end

local function BuildThemeTab()
    local secs = {}
    secs[#secs + 1] = AddSectionFlow("Lovecraftian Mythos Palettes (Instant Live Apply)", function(sec, y)
        local cy = y
        for _, key in ipairs(ns.Theme.ORDER) do
            local p = ns.Theme.PRESETS[key]
            local row = CreateFrame("Button", nil, sec, "BackdropTemplate")
            row:SetSize(564, 34)
            row:SetPoint("TOPLEFT", 12, cy)
            ns.SkinFrame(row, { bgKey = "panel", borderKey = (ns.Theme:GetPresetKey() == key and "accent" or "borderMuted"), borderStyle = "clean", ornaments = false })
            local sw = row:CreateTexture(nil, "OVERLAY")
            sw:SetTexture("Interface\\Buttons\\WHITE8X8")
            sw:SetSize(18, 18)
            sw:SetPoint("LEFT", 8, 0)
            sw:SetVertexColor(p.accent[1], p.accent[2], p.accent[3], 1)

            local lbl = row:CreateFontString(nil, "OVERLAY")
            ns.UI.SetFont(lbl, 11, "OUTLINE")
            lbl:SetPoint("LEFT", sw, "RIGHT", 10, 0)
            lbl:SetText(p.name)
            lbl:SetTextColor(p.accent[1], p.accent[2], p.accent[3])

            local sub = row:CreateFontString(nil, "OVERLAY")
            ns.UI.SetFont(sub, 10, "")
            sub:SetPoint("RIGHT", -10, 0)
            sub:SetText(p.subtitle)
            sub:SetTextColor(p.muted[1], p.muted[2], p.muted[3])

            row:SetScript("OnClick", function()
                ns.Theme:ApplyTheme(key)
                CFG:RenderTab()
            end)
            cy = cy - 38
        end
        return cy
    end)

    secs[#secs + 1] = AddSectionFlow("Surface Style, Typography & Textures", function(sec, y)
        local t = ns.db.theme
        local dt = ns.Defaults.theme
        local texOpts = {}
        for k, v in pairs(ns.Theme.BAR_TEXTURES) do texOpts[#texOpts + 1] = { value = k, label = v.name } end
        table.sort(texOpts, function(a, b) return a.label < b.label end)
        local fontOpts = {}
        for k, v in pairs(ns.Theme.FONTS) do fontOpts[#fontOpts + 1] = { value = k, label = v.name } end
        table.sort(fontOpts, function(a, b) return a.label < b.label end)

        return PlaceTwoCol(sec, {
            ns.UI.CreateDropdown(sec, "Bar Texture", "Texture applied to unit, cast, XP & flight bars", texOpts,
                function() return t.barTexture end,
                function(v) t.barTexture = v; ns:Fire("THEME_CHANGED"); ns:RefreshAll() end, dt.barTexture),
            ns.UI.CreateDropdown(sec, "Border Style", "Frame border rendering style",
                { { value = "eldritch", label = "Eldritch Frame" }, { value = "glow", label = "Abyssal Glow" },
                  { value = "clean", label = "Clean Pixel 1px" }, { value = "none", label = "Borderless" } },
                function() return t.borderStyle end,
                function(v) t.borderStyle = v; ns:Fire("THEME_CHANGED"); ns:RefreshAll() end, dt.borderStyle),
            ns.UI.CreateDropdown(sec, "Global Font", "Typography across R'lyeh UI", fontOpts,
                function() return t.font end,
                function(v) t.font = v; ns:Fire("THEME_CHANGED"); ns:RefreshAll(); CFG:RenderTab() end, dt.font),
            ns.UI.CreateSlider(sec, "Font Scale", "Multiply all UI font sizes", 0.80, 1.35, 0.05, "%.2fx",
                function() return t.fontScale end,
                function(v) t.fontScale = v; ns:Fire("THEME_CHANGED"); ns:RefreshAll() end, dt.fontScale),
            ns.UI.CreateCheckbox(sec, "Tentacle Corner Ornaments", "Render Lovecraftian corner flourishes on panels",
                function() return t.ornaments end,
                function(v) t.ornaments = v; ns:Fire("THEME_CHANGED"); ns:RefreshAll() end, dt.ornaments),
        }, y)
    end)

    secs[#secs + 1] = AddSectionFlow("Custom RGBA Color Overrides", function(sec, y)
        local curTheme = ns.Theme:Get()
        local basePreset = ns.Theme.PRESETS[ns.Theme:GetPresetKey()]
        local items = {
            { "accent", "Accent Glow" }, { "border", "Frame Border" },
            { "bg", "Window Background" }, { "card", "Card Surface" },
            { "text", "Primary Text" }, { "danger", "Hostile / Danger" },
            { "warning", "Warning / Elite" }, { "success", "Friendly / Success" },
        }
        local controls = {}
        for _, it in ipairs(items) do
            local ck = it[1]
            controls[#controls + 1] = ns.UI.CreateColorSwatch(sec, it[2], "Customize " .. it[2] .. " RGBA",
                function()
                    local c = curTheme[ck]
                    return c[1], c[2], c[3], c[4] or 1
                end,
                function(r, g, b, a)
                    ns.Theme:SetCustomColor(ck, r, g, b, a)
                end,
                basePreset[ck]
            )
        end
        local nextY = PlaceTwoCol(sec, controls, y)
        local clrBtn = ns.UI.CreateButton(sec, "Reset All Custom Colors", 180, 24, function()
            ns.Theme:ClearCustomColors()
            CFG:RenderTab()
        end)
        clrBtn:SetPoint("TOPLEFT", 12, nextY - 6)
        return nextY - 36
    end)
    StackSections(secs)
end

local function BuildModulesTab()
    local secs = {}
    secs[#secs + 1] = AddSectionFlow("Modular Subsystems (Toggle Individual Components)", function(sec, y)
        local cy = y
        for _, id in ipairs(ns.moduleOrder) do
            if id ~= "ConfigUI" then
                local entry = ns.modules[id]
                local cb = ns.UI.CreateCheckbox(sec, entry.title, entry.desc,
                    function() return ns:IsModuleEnabled(id) end,
                    function(v) ns:SetModuleEnabled(id, v) end,
                    entry.defaultEnabled
                )
                cb:SetPoint("TOPLEFT", 12, cy)
                local descFS = sec:CreateFontString(nil, "OVERLAY")
                ns.UI.SetFont(descFS, 10, "")
                local mr, mg, mb = ns.Theme:GetColor("muted")
                descFS:SetTextColor(mr, mg, mb)
                descFS:SetPoint("TOPLEFT", 36, cy - 22)
                descFS:SetWidth(530)
                descFS:SetJustifyH("LEFT")
                descFS:SetText(entry.desc or "")
                cy = cy - 46
            end
        end
        return cy
    end)
    StackSections(secs)
end

local function BuildUnitFramesTab()
    local uf = ns.db.unitFrames
    local duf = ns.Defaults.unitFrames
    local secs = {}
    secs[#secs + 1] = AddSectionFlow("Global Unit Frame & Sanity Vignette Settings", function(sec, y)
        return PlaceTwoCol(sec, {
            ns.UI.CreateCheckbox(sec, "Hide Blizzard Unit Frames", "Replace default Player/Target/Focus/Pet frames",
                function() return uf.hideBlizzardFrames end, function(v) uf.hideBlizzardFrames = v; ns:RefreshAll() end, duf.hideBlizzardFrames),
            ns.UI.CreateCheckbox(sec, "Class-Color Players", "Color player health bars by class",
                function() return uf.colorByClass end, function(v) uf.colorByClass = v; ns:RefreshAll() end, duf.colorByClass),
            ns.UI.CreateCheckbox(sec, "Reaction-Color NPCs", "Color NPC bars green/yellow/red",
                function() return uf.colorByReaction end, function(v) uf.colorByReaction = v; ns:RefreshAll() end, duf.colorByReaction),
            ns.UI.CreateCheckbox(sec, "3D Animated Portraits", "Render 3D unit model inside portrait box",
                function() return uf.showPortraits end, function(v) uf.showPortraits = v; ns:RefreshAll() end, duf.showPortraits),
            ns.UI.CreateCheckbox(sec, "Class Resource / Combo Pips", "Show combo point pips above player frame",
                function() return uf.showClassResources end, function(v) uf.showClassResources = v; ns:RefreshAll() end, duf.showClassResources),
            ns.UI.CreateCheckbox(sec, "Threat Glow & Combat Eye", "Eldritch Eye combat badge & aggro border glow",
                function() return uf.showCombatEye end, function(v) uf.showCombatEye = v; uf.showThreatGlow = v; ns:RefreshAll() end, duf.showCombatEye),
            ns.UI.CreateCheckbox(sec, "Combat Eye: Player & Target Only", "Hide combat eye badge on smaller Pet, ToT & Focus frames",
                function() return uf.combatEyeOnlyPlayerTarget ~= false end, function(v) uf.combatEyeOnlyPlayerTarget = v; ns:RefreshAll() end, duf.combatEyeOnlyPlayerTarget),
            ns.UI.CreateCheckbox(sec, "Sanity Vignette Screen Aura", "Subtle tentacle-vein screen edge pulse in combat / low HP",
                function() return uf.sanityVignette end, function(v) uf.sanityVignette = v; ns:RefreshAll() end, duf.sanityVignette),
            ns.UI.CreateSlider(sec, "Sanity Vignette Intensity", "Max opacity of screen-edge vignette", 0.10, 0.85, 0.05, "%.2f",
                function() return uf.sanityVignetteAlpha end, function(v) uf.sanityVignetteAlpha = v; ns:RefreshAll() end, duf.sanityVignetteAlpha),
            ns.UI.CreateCheckbox(sec, "Show Unit Frame Auras", "Display debuffs & buffs on R'lyeh unit frames (secret-safe in combat)",
                function() return uf.showAuras ~= false end, function(v) uf.showAuras = v; ns:RefreshAll() end, duf.showAuras),
            ns.UI.CreateCheckbox(sec, "Color Debuffs by Dispel Type", "Tint debuff borders by Magic, Curse, Disease & Poison",
                function() return uf.colorDebuffsByType ~= false end, function(v) uf.colorDebuffsByType = v; ns:RefreshAll() end, duf.colorDebuffsByType),
            ns.UI.CreateCheckbox(sec, "Show Aura Duration Bar", "Display remaining duration bar along bottom of aura icons",
                function() return uf.showAuraTimerBar ~= false end, function(v) uf.showAuraTimerBar = v; ns:RefreshAll() end, duf.showAuraTimerBar),
            ns.UI.CreateCheckbox(sec, "Only Show My Debuffs", "Filter non-player unit debuffs to your own casts (HARMFUL|PLAYER)",
                function() return uf.onlyPlayerDebuffs and true or false end, function(v) uf.onlyPlayerDebuffs = v; ns:RefreshAll() end, duf.onlyPlayerDebuffs),
            ns.UI.CreateDropdown(sec, "Frame Visibility / Fade Mode", "When unit frames fade out",
                { { value = "always", label = "Always Full Opacity" }, { value = "combat", label = "Fade Out of Combat" },
                  { value = "target", label = "Fade Without Target" }, { value = "mouseover", label = "Fade Until Mouseover" } },
                function() return uf.fadeMode end, function(v) uf.fadeMode = v; ns:RefreshAll() end, duf.fadeMode),
            ns.UI.CreateSlider(sec, "Faded Opacity", "Opacity when faded out", 0.0, 1.0, 0.05, "%.2f",
                function() return uf.fadeAlpha end, function(v) uf.fadeAlpha = v; ns:RefreshAll() end, duf.fadeAlpha),
        }, y)
    end)

    local unitOrder = {
        { "player", "Player Frame" }, { "target", "Target Frame" },
        { "targettarget", "Target of Target" }, { "pet", "Pet Frame" }, { "focus", "Focus Frame" },
    }
    for _, u in ipairs(unitOrder) do
        local k, lbl = u[1], u[2]
        local uc = uf[k]
        local duc = duf[k]
        secs[#secs + 1] = AddSectionFlow(lbl, function(sec, y)
            return PlaceTwoCol(sec, {
                ns.UI.CreateCheckbox(sec, "Enable " .. lbl, "Show this unit frame",
                    function() return uc.enabled end, function(v) uc.enabled = v; ns:RefreshAll() end, duc.enabled),
                ns.UI.CreateDropdown(sec, "Health Text Format", "Secret-safe text formatting",
                    { { value = "curmaxpct", label = "Current / Max (%)" }, { value = "curpct", label = "Current (%)" },
                      { value = "curmax", label = "Current / Max" }, { value = "pct", label = "Percent Only" },
                      { value = "cur", label = "Current Only" }, { value = "none", label = "Hidden" } },
                    function() return uc.textMode end, function(v) uc.textMode = v; ns:RefreshAll() end, duc.textMode),
                ns.UI.CreateSlider(sec, "Width", "Frame width in pixels", 90, 360, 4, "%d px",
                    function() return uc.width end, function(v) uc.width = v; ns:RefreshAll() end, duc.width),
                ns.UI.CreateSlider(sec, "Height", "Frame height in pixels", 24, 96, 2, "%d px",
                    function() return uc.height end, function(v) uc.height = v; ns:RefreshAll() end, duc.height),
                ns.UI.CreateSlider(sec, "Power Bar Height", "Mana/Rage/Energy bar thickness", 4, 24, 1, "%d px",
                    function() return uc.powerHeight end, function(v) uc.powerHeight = v; ns:RefreshAll() end, duc.powerHeight),
                ns.UI.CreateCheckbox(sec, "Show Name & Level", "Display unit name and level badge",
                    function() return uc.showName end, function(v) uc.showName = v; uc.showLevel = v; ns:RefreshAll() end, duc.showName),
                ns.UI.CreateCheckbox(sec, "Show Debuffs", "Display debuff icons above this unit frame",
                    function() return uc.showDebuffs ~= false end, function(v) uc.showDebuffs = v; ns:RefreshAll() end, duc.showDebuffs),
                ns.UI.CreateCheckbox(sec, "Show Buffs", "Display buff icons below this unit frame",
                    function() return uc.showBuffs and true or false end, function(v) uc.showBuffs = v; ns:RefreshAll() end, duc.showBuffs),
                ns.UI.CreateSlider(sec, "Aura Icon Size", "Size of debuff & buff icons in pixels", 14, 32, 2, "%d px",
                    function() return uc.auraSize or duc.auraSize or 22 end, function(v) uc.auraSize = v; ns:RefreshAll() end, duc.auraSize),
            }, y)
        end)
    end
    StackSections(secs)
end

local function BuildCastBarsTab()
    local cb = ns.db.castBars
    local dcb = ns.Defaults.castBars
    local xp = ns.db.xpBar
    local dxp = ns.Defaults.xpBar
    local secs = {}

    secs[#secs + 1] = AddSectionFlow("Eldritch Cast Bars", function(sec, y)
        return PlaceTwoCol(sec, {
            ns.UI.CreateCheckbox(sec, "Hide Blizzard Player Cast Bar", "Hide default player cast bar",
                function() return cb.hideBlizzardPlayerCast end, function(v) cb.hideBlizzardPlayerCast = v; ns:RefreshAll() end, dcb.hideBlizzardPlayerCast),
            ns.UI.CreateCheckbox(sec, "Hide Blizzard Target Cast Bar", "Hide default target cast bar",
                function() return cb.hideBlizzardTargetCast ~= false end, function(v) cb.hideBlizzardTargetCast = v; ns:RefreshAll() end, dcb.hideBlizzardTargetCast),
            ns.UI.CreateCheckbox(sec, "Hide Blizzard Focus Cast Bar", "Hide default focus cast bar",
                function() return cb.hideBlizzardFocusCast ~= false end, function(v) cb.hideBlizzardFocusCast = v; ns:RefreshAll() end, dcb.hideBlizzardFocusCast),
            ns.UI.CreateCheckbox(sec, "Show Spell Icon", "Render spell icon beside cast bar",
                function() return cb.showIcon end, function(v) cb.showIcon = v; ns:RefreshAll() end, dcb.showIcon),
            ns.UI.CreateCheckbox(sec, "Show Cast Timer", "Display remaining seconds",
                function() return cb.showTimer end, function(v) cb.showTimer = v; ns:RefreshAll() end, dcb.showTimer),
            ns.UI.CreateCheckbox(sec, "Show Cast Spark", "Render glowing progress spark (open timing)",
                function() return cb.showSpark ~= false end, function(v) cb.showSpark = v; ns:RefreshAll() end, dcb.showSpark),
            ns.UI.CreateCheckbox(sec, "Show Uninterruptible Shield", "Display sealed shield & aura for protected casts",
                function() return cb.showUninterruptibleShield ~= false end, function(v) cb.showUninterruptibleShield = v; ns:RefreshAll() end, dcb.showUninterruptibleShield),
            ns.UI.CreateCheckbox(sec, "Player Latency Safe Zone", "Show network ping overlay on player bar",
                function() return cb.showLatency end, function(v) cb.showLatency = v; ns:RefreshAll() end, dcb.showLatency),
            ns.UI.CreateSlider(sec, "Player Cast Width", "Player cast bar width", 140, 420, 4, "%d px",
                function() return cb.player.width end, function(v) cb.player.width = v; ns:RefreshAll() end, dcb.player.width),
            ns.UI.CreateSlider(sec, "Player Cast Height", "Player cast bar height", 12, 38, 1, "%d px",
                function() return cb.player.height end, function(v) cb.player.height = v; ns:RefreshAll() end, dcb.player.height),
            ns.UI.CreateSlider(sec, "Target Cast Width", "Target cast bar width", 120, 400, 4, "%d px",
                function() return cb.target.width end, function(v) cb.target.width = v; ns:RefreshAll() end, dcb.target.width),
            ns.UI.CreateSlider(sec, "Target Cast Height", "Target cast bar height", 12, 36, 1, "%d px",
                function() return cb.target.height end, function(v) cb.target.height = v; ns:RefreshAll() end, dcb.target.height),
        }, y)
    end)

    secs[#secs + 1] = AddSectionFlow("Experience & Reputation Bar", function(sec, y)
        return PlaceTwoCol(sec, {
            ns.UI.CreateCheckbox(sec, "Enable XP / Rep Bar", "Show movable XP & Reputation progress bar",
                function() return xp.enabled end, function(v) xp.enabled = v; ns:RefreshAll() end, dxp.enabled),
            ns.UI.CreateCheckbox(sec, "Show Rested XP Overlay", "Draw rested bonus segment",
                function() return xp.showRested end, function(v) xp.showRested = v; ns:RefreshAll() end, dxp.showRested),
            ns.UI.CreateCheckbox(sec, "Show Reputation at Cap", "Switch to watched reputation at max level",
                function() return xp.showReputation end, function(v) xp.showReputation = v; ns:RefreshAll() end, dxp.showReputation),
            ns.UI.CreateCheckbox(sec, "Text Only on Hover", "Hide XP text until mouseover",
                function() return xp.showTextOnHover end, function(v) xp.showTextOnHover = v; ns:RefreshAll() end, dxp.showTextOnHover),
            ns.UI.CreateSlider(sec, "XP Bar Width", "Width in pixels", 200, 800, 10, "%d px",
                function() return xp.width end, function(v) xp.width = v; ns:RefreshAll() end, dxp.width),
            ns.UI.CreateSlider(sec, "XP Bar Height", "Height in pixels", 6, 28, 1, "%d px",
                function() return xp.height end, function(v) xp.height = v; ns:RefreshAll() end, dxp.height),
        }, y)
    end)
    StackSections(secs)
end

local function BuildActionBarsTab()
    local ab = ns.db.actionBars
    local dab = ns.Defaults.actionBars
    local mm = ns.db.minimap
    local dmm = ns.Defaults.minimap
    local secs = {}

    secs[#secs + 1] = AddSectionFlow("Action Bars & Quick Hover-Bind", function(sec, y)
        local ny = PlaceTwoCol(sec, {
            ns.UI.CreateCheckbox(sec, "Skin Blizzard Action Buttons", "Clean obsidian borders & cropped icons",
                function() return ab.skinBlizzardBars end, function(v) ab.skinBlizzardBars = v; ns:RefreshAll() end, dab.skinBlizzardBars),
            ns.UI.CreateCheckbox(sec, "Optimize Action Bar Layout", "Align bottom bars cleanly above XP & Info bars",
                function() return ab.optimizeLayout ~= false end, function(v) ab.optimizeLayout = v; ns:RefreshAll() end, dab.optimizeLayout),
            ns.UI.CreateCheckbox(sec, "Hide Blizzard Gryphons", "Remove default MainActionBar endcaps & bar art",
                function() return ab.hideGryphons end, function(v) ab.hideGryphons = v; ns:RefreshAll() end, dab.hideGryphons),
            ns.UI.CreateCheckbox(sec, "Hide Blizzard XP / Rep Bar", "Suppress StatusTrackingBarManager duplicate bar",
                function() return ab.hideBlizzardXP ~= false end, function(v) ab.hideBlizzardXP = v; ns:RefreshAll() end, dab.hideBlizzardXP),
            ns.UI.CreateCheckbox(sec, "Tuck Micro Menu & Bags", "Anchor MicroMenu & Bags cleanly above Bottom DataBar",
                function() return ab.tuckMicroAndBags ~= false end, function(v) ab.tuckMicroAndBags = v; ns:RefreshAll() end, dab.tuckMicroAndBags),
            ns.UI.CreateCheckbox(sec, "Fade Micro Menu & Bags", "Dim MicroMenu & Bags until hovered",
                function() return ab.fadeMicroAndBags ~= false end, function(v) ab.fadeMicroAndBags = v; ns:RefreshAll() end, dab.fadeMicroAndBags),
            ns.UI.CreateSlider(sec, "Action Bar Scale", "Uniform scale for optimized action bars", 0.65, 1.15, 0.01, "%.2fx",
                function() return ab.barScale or 0.86 end, function(v) ab.barScale = v; ns:RefreshAll() end, dab.barScale),
            ns.UI.CreateSlider(sec, "Action Bar Spacing", "Vertical gap between stacked bars", 0, 12, 1, "%d px",
                function() return ab.barSpacing or 4 end, function(v) ab.barSpacing = v; ns:RefreshAll() end, dab.barSpacing),
            ns.UI.CreateCheckbox(sec, "Shorten Hotkey Labels", "Abbreviate Shift/Ctrl/Alt/MouseWheel labels",
                function() return ab.cleanHotkeys end, function(v) ab.cleanHotkeys = v; ns:RefreshAll() end, dab.cleanHotkeys),
            ns.UI.CreateCheckbox(sec, "Show Macro Names", "Display macro text on buttons",
                function() return ab.showMacroNames end, function(v) ab.showMacroNames = v; ns:RefreshAll() end, dab.showMacroNames),
            ns.UI.CreateCheckbox(sec, "Fade Bars Out of Combat", "Dim action bars when idle",
                function() return ab.fadeOutOfCombat end, function(v) ab.fadeOutOfCombat = v; ns:RefreshAll() end, dab.fadeOutOfCombat),
            ns.UI.CreateSlider(sec, "Out-of-Combat Opacity", "Alpha when faded out of combat", 0.05, 1.0, 0.05, "%.2f",
                function() return ab.oocAlpha end, function(v) ab.oocAlpha = v; ns:RefreshAll() end, dab.oocAlpha),
        }, y)
        local kb = ns.UI.CreateButton(sec, "Launch Quick Hover-Bind (/rlyeh keys)", 250, 24, function()
            frame:Hide()
            local m = ns.modules.ActionBars and ns.modules.ActionBars.mod
            if m and m.ToggleKeybindMode then m:ToggleKeybindMode(true) end
        end)
        kb:SetPoint("TOPLEFT", 12, ny - 4)
        return ny - 34
    end)

    secs[#secs + 1] = AddSectionFlow("Eldritch Minimap & Button Vault", function(sec, y)
        return PlaceTwoCol(sec, {
            ns.UI.CreateDropdown(sec, "Minimap Shape", "Switch instantly between Square & Circular Elder Ring",
                { { value = "square", label = "Obsidian Square" }, { value = "circle", label = "Elder Temple Ring" } },
                function() return mm.shape end, function(v) mm.shape = v; ns:RefreshAll() end, dmm.shape),
            ns.UI.CreateSlider(sec, "Minimap Size", "Width & height in pixels", 120, 260, 4, "%d px",
                function() return mm.size end, function(v) mm.size = v; ns:RefreshAll() end, dmm.size),
            ns.UI.CreateCheckbox(sec, "Strip Blizzard Minimap Chrome", "Hide default ring, clock, zone banner & zoom buttons",
                function() return mm.hideBlizzardChrome ~= false end, function(v) mm.hideBlizzardChrome = v; ns:RefreshAll() end, dmm.hideBlizzardChrome),
            ns.UI.CreateCheckbox(sec, "Show Tracking Icon", "Dock minimap tracking icon inside top-left corner",
                function() return mm.showTrackingIcon ~= false end, function(v) mm.showTrackingIcon = v; ns:RefreshAll() end, dmm.showTrackingIcon),
            ns.UI.CreateCheckbox(sec, "Show Mail Indicator", "Dock unread mail icon cleanly on minimap",
                function() return mm.showMailIcon ~= false end, function(v) mm.showMailIcon = v; ns:RefreshAll() end, dmm.showMailIcon),
            ns.UI.CreateCheckbox(sec, "Show Zone Header", "Display colored territory banner above map",
                function() return mm.showHeader end, function(v) mm.showHeader = v; ns:RefreshAll() end, dmm.showHeader),
            ns.UI.CreateCheckbox(sec, "Show Live Coordinates", "Display X, Y player coordinates",
                function() return mm.showCoords end, function(v) mm.showCoords = v; ns:RefreshAll() end, dmm.showCoords),
            ns.UI.CreateCheckbox(sec, "Show Clock", "Display time in minimap corner (Click: Calendar)",
                function() return mm.showClock end, function(v) mm.showClock = v; ns:RefreshAll() end, dmm.showClock),
            ns.UI.CreateCheckbox(sec, "Abyssal Button Vault", "Collect addon & ForeverSuite buttons into drawer",
                function() return mm.buttonDrawer end, function(v) mm.buttonDrawer = v; ns:RefreshAll() end, dmm.buttonDrawer),
        }, y)
    end)
    StackSections(secs)
end

local function BuildDataBarsTab()
    local db = ns.db.dataBars
    local ddb = ns.Defaults.dataBars
    local tt = ns.db.tooltips
    local dtt = ns.Defaults.tooltips
    local secs = {}

    local runeOpts = {}
    if ns.DataBars and ns.DataBars.RUNE_ORDER then
        for _, rk in ipairs(ns.DataBars.RUNE_ORDER) do
            runeOpts[#runeOpts + 1] = { value = rk, label = ns.DataBars.RUNES[rk].label }
        end
    end

    local function BuildBarSection(title, barCfg, defCfg)
        return AddSectionFlow(title, function(sec, y)
            local ctrls = {
                ns.UI.CreateCheckbox(sec, "Enable DataBar", "Show this telemetry strip",
                    function() return barCfg.enabled end, function(v) barCfg.enabled = v; ns:RefreshAll() end, defCfg.enabled),
                ns.UI.CreateSlider(sec, "Bar Height", "Thickness in pixels", 18, 34, 1, "%d px",
                    function() return barCfg.height end, function(v) barCfg.height = v; ns:RefreshAll() end, defCfg.height),
                ns.UI.CreateSlider(sec, "Bar Width (0 = Full)", "0 spans full screen width", 0, 1920, 40, "%d px",
                    function() return barCfg.width end, function(v) barCfg.width = v; ns:RefreshAll() end, defCfg.width),
                ns.UI.CreateSlider(sec, "Slot Count", "Number of visible Information Runes", 3, 9, 1, "%d slots",
                    function() return barCfg.slotCount end, function(v) barCfg.slotCount = v; ns:RefreshAll(); CFG:RenderTab() end, defCfg.slotCount),
            }
            for idx = 1, (barCfg.slotCount or 7) do
                local i = idx
                ctrls[#ctrls + 1] = ns.UI.CreateDropdown(sec, "Slot " .. i .. " Rune", "Choose Information Rune", runeOpts,
                    function() return barCfg.slots[i] or "zone" end,
                    function(v) barCfg.slots[i] = v; ns:RefreshAll() end,
                    defCfg.slots[i]
                )
            end
            return PlaceTwoCol(sec, ctrls, y)
        end)
    end

    secs[#secs + 1] = BuildBarSection("Top Info DataBar & Rune Slots", db.topBar, ddb.topBar)
    secs[#secs + 1] = BuildBarSection("Bottom Info DataBar & Rune Slots", db.bottomBar, ddb.bottomBar)

    secs[#secs + 1] = AddSectionFlow("Eldritch Tooltips (TooltipDataProcessor)", function(sec, y)
        return PlaceTwoCol(sec, {
            ns.UI.CreateCheckbox(sec, "Skin Game Tooltips", "Apply Mythos border & obsidian backdrop",
                function() return tt.skinTooltips end, function(v) tt.skinTooltips = v; ns:RefreshAll() end, dtt.skinTooltips),
            ns.UI.CreateCheckbox(sec, "Anchor to Cursor", "Attach tooltips directly to mouse cursor",
                function() return tt.cursorAnchor end, function(v) tt.cursorAnchor = v end, dtt.cursorAnchor),
            ns.UI.CreateCheckbox(sec, "Hide in Combat", "Suppress unit tooltips during combat",
                function() return tt.hideInCombat end, function(v) tt.hideInCombat = v end, dtt.hideInCombat),
            ns.UI.CreateCheckbox(sec, "Shift Overrides Combat Hide", "Hold Shift to show tooltip in combat",
                function() return tt.shiftOverrideCombat end, function(v) tt.shiftOverrideCombat = v end, dtt.shiftOverrideCombat),
            ns.UI.CreateCheckbox(sec, "Show Guild & Rank", "Display unit guild name and rank",
                function() return tt.showGuildRank end, function(v) tt.showGuildRank = v end, dtt.showGuildRank),
            ns.UI.CreateCheckbox(sec, "Show Target-of-Target", "Display who unit is currently targeting",
                function() return tt.showTargetOfTarget end, function(v) tt.showTargetOfTarget = v end, dtt.showTargetOfTarget),
            ns.UI.CreateCheckbox(sec, "Show Item Level & Bag Count", "Show item iLvl and owned count",
                function() return tt.showItemLevel end, function(v) tt.showItemLevel = v; tt.showBagCount = v end, dtt.showItemLevel),
            ns.UI.CreateCheckbox(sec, "Show Vendor Price & IDs", "Show Item/Spell IDs and vendor price",
                function() return tt.showVendorPrice end, function(v) tt.showVendorPrice = v; tt.showItemID = v; tt.showSpellID = v end, dtt.showVendorPrice),
        }, y)
    end)
    StackSections(secs)
end

local function BuildChatTab()
    local ch = ns.db.chat
    local dch = ns.Defaults.chat
    local bs = ns.db.blizzardSkin
    local dbs = ns.Defaults.blizzardSkin
    local secs = {}

    secs[#secs + 1] = AddSectionFlow("Obsidian Chat Frame & EditBox", function(sec, y)
        return PlaceTwoCol(sec, {
            ns.UI.CreateCheckbox(sec, "Skin Chat & EditBox", "Apply dark obsidian framing to chat windows",
                function() return ch.skinChat end, function(v) ch.skinChat = v; ns:RefreshAll() end, dch.skinChat),
            ns.UI.CreateCheckbox(sec, "Abbreviate Channel Tags", "Shorten [Guild] -> [G], [Party] -> [P], etc.",
                function() return ch.shortChannels end, function(v) ch.shortChannels = v end, dch.shortChannels),
            ns.UI.CreateCheckbox(sec, "Show Timestamps", "Prefix incoming chat lines with HH:MM",
                function() return ch.timestamps end, function(v) ch.timestamps = v end, dch.timestamps),
            ns.UI.CreateCheckbox(sec, "Dock EditBox Above Chat", "Move chat input box to top of chat frame",
                function() return ch.editBoxTop end, function(v) ch.editBoxTop = v; ns:RefreshAll() end, dch.editBoxTop),
            ns.UI.CreateSlider(sec, "EditBox Background Opacity", "Accessibility backdrop opacity for chat input", 0.25, 1.0, 0.05, "%.2f",
                function() return ch.editBoxAlpha end, function(v) ch.editBoxAlpha = v; ns:RefreshAll() end, dch.editBoxAlpha),
            ns.UI.CreateCheckbox(sec, "Mousewheel Scroll & Copy Button", "Scroll chat with wheel & show Transcript Copy button",
                function() return ch.mouseWheelScroll end, function(v) ch.mouseWheelScroll = v; ch.showCopyButton = v; ns:RefreshAll() end, dch.mouseWheelScroll),
        }, y)
    end)

    secs[#secs + 1] = AddSectionFlow("Blizzard Window Skins", function(sec, y)
        return PlaceTwoCol(sec, {
            ns.UI.CreateCheckbox(sec, "Skin Game Menu (Escape)", "Theme Escape menu with Mythos borders",
                function() return bs.skinGameMenu end, function(v) bs.skinGameMenu = v; ns:RefreshAll() end, dbs.skinGameMenu),
            ns.UI.CreateCheckbox(sec, "Add 'R'lyeh UI' Escape Button", "Quick Grimoire button under Game Menu",
                function() return bs.addMenuButton end, function(v) bs.addMenuButton = v; ns:RefreshAll() end, dbs.addMenuButton),
            ns.UI.CreateCheckbox(sec, "Skin Confirmation Popups", "Theme StaticPopup1..4 dialogs",
                function() return bs.skinPopups end, function(v) bs.skinPopups = v; ns:RefreshAll() end, dbs.skinPopups),
            ns.UI.CreateCheckbox(sec, "Skin Ready Check Frame", "Theme Ready Check prompt",
                function() return bs.skinReadyCheck end, function(v) bs.skinReadyCheck = v; ns:RefreshAll() end, dbs.skinReadyCheck),
        }, y)
    end)
    StackSections(secs)
end

local function BuildQoLTab()
    local q = ns.db.qol
    local dq = ns.Defaults.qol
    local secs = {}
    secs[#secs + 1] = AddSectionFlow("WoW Forever Quality-of-Life & Automation", function(sec, y)
        return PlaceTwoCol(sec, {
            ns.UI.CreateCheckbox(sec, "Auto-Sell Gray Junk", "Automatically sell poor-quality items at merchants",
                function() return q.autoSellJunk end, function(v) q.autoSellJunk = v end, dq.autoSellJunk),
            ns.UI.CreateCheckbox(sec, "Auto-Repair Gear", "Repair equipped armor upon visiting a repair NPC",
                function() return q.autoRepair end, function(v) q.autoRepair = v end, dq.autoRepair),
            ns.UI.CreateCheckbox(sec, "Use Guild Bank for Repairs", "Attempt guild repair funds before personal gold",
                function() return q.autoRepairGuild end, function(v) q.autoRepairGuild = v end, dq.autoRepairGuild),
            ns.UI.CreateCheckbox(sec, "Fast Auto-Loot", "Instant loot sweep on loot open (Shift pauses)",
                function() return q.fastLoot end, function(v) q.fastLoot = v end, dq.fastLoot),
            ns.UI.CreateCheckbox(sec, "Auto-Accept & Complete Quests", "Fast quest turn-ins when single reward (Shift pauses)",
                function() return q.autoQuest end, function(v) q.autoQuest = v end, dq.autoQuest),
            ns.UI.CreateCheckbox(sec, "Skip Cinematics & Movies", "Skip cutscenes automatically (hold Shift to watch)",
                function() return q.skipCinematics end, function(v) q.skipCinematics = v end, dq.skipCinematics),
            ns.UI.CreateCheckbox(sec, "Auto-Fill 'DELETE' Prompt", "Pre-fill DELETE text on rare item destruction",
                function() return q.autoFillDelete end, function(v) q.autoFillDelete = v end, dq.autoFillDelete),
            ns.UI.CreateCheckbox(sec, "Class Trainer 'Train All' Button", "Adds 1-click Train All button to class trainers",
                function() return q.trainAllButton end, function(v) q.trainAllButton = v end, dq.trainAllButton),
            ns.UI.CreateCheckbox(sec, "Auto-Accept Friend/Guild Invites", "Accept party invites from friends & guildmates",
                function() return q.autoAcceptFriendsGuild end, function(v) q.autoAcceptFriendsGuild = v end, dq.autoAcceptFriendsGuild),
            ns.UI.CreateCheckbox(sec, "Auto-Decline Stranger Duels", "Decline incoming duel requests automatically",
                function() return q.autoDeclineDuels end, function(v) q.autoDeclineDuels = v end, dq.autoDeclineDuels),
            ns.UI.CreateCheckbox(sec, "Quiet UI Error Messages", "Filter repetitive mana/range/cooldown error text",
                function() return q.quietErrors end, function(v) q.quietErrors = v end, dq.quietErrors),
            ns.UI.CreateCheckbox(sec, "Auto-Release in Battlegrounds", "Automatically release spirit in BGs (unless Soulstoned)",
                function() return q.autoReleaseBG end, function(v) q.autoReleaseBG = v end, dq.autoReleaseBG),
            ns.UI.CreateCheckbox(sec, "Equipment Item Level Badges", "Display item level numbers on PaperDoll slots",
                function() return q.itemLevelOverlay end, function(v) q.itemLevelOverlay = v; ns:RefreshAll() end, dq.itemLevelOverlay),
            ns.UI.CreateCheckbox(sec, "Flight Path Timer & Recorder", "Records route durations & shows live flight ETA bar",
                function() return q.flightTimer end, function(v) q.flightTimer = v end, dq.flightTimer),
            ns.UI.CreateCheckbox(sec, "OOC Pet / Buff Reminder", "Alert out of combat when Hunter pet is missing",
                function() return q.consumableReminder end, function(v) q.consumableReminder = v; ns:RefreshAll() end, dq.consumableReminder),
            ns.UI.CreateCheckbox(sec, "Max Camera Zoom Override", "Apply extended camera distance factor",
                function() return q.maxCameraZoom end, function(v) q.maxCameraZoom = v; ns:RefreshAll() end, dq.maxCameraZoom),
            ns.UI.CreateSlider(sec, "Camera Max Zoom Factor", "Maximum zoom multiplier", 1.5, 2.6, 0.1, "%.1fx",
                function() return q.cameraZoomFactor end, function(v) q.cameraZoomFactor = v; ns:RefreshAll() end, dq.cameraZoomFactor),
        }, y)
    end)
    StackSections(secs)
end

local function BuildProfilesTab()
    local secs = {}
    secs[#secs + 1] = AddSectionFlow("Profile Management", function(sec, y)
        local profOpts = function()
            local out = {}
            for _, name in ipairs(ns.Profiles:GetProfileList()) do
                out[#out + 1] = { value = name, label = name }
            end
            return out
        end
        local dd = ns.UI.CreateDropdown(sec, "Active Profile", "Switch profile for current character", profOpts,
            function() return ns.Profiles:GetActiveProfileName() end,
            function(v) ns.Profiles:SetProfile(v); CFG:RenderTab() end
        )
        dd:SetPoint("TOPLEFT", 12, y)

        local _, eb = ns.UI.CreateEditBox(sec, 220, 22, false)
        eb:GetParent():SetPoint("TOPLEFT", 302, y - 16)
        newProfileEdit = eb

        local createBtn = ns.UI.CreateButton(sec, "Create / Copy", 110, 22, function()
            local nm = eb:GetText()
            if nm and nm ~= "" then
                ns.Profiles:CreateProfile(nm, ns.Profiles:GetActiveProfileName())
                eb:SetText("")
                CFG:RenderTab()
            end
        end)
        createBtn:SetPoint("TOPLEFT", 302, y - 44)

        local resetBtn = ns.UI.CreateButton(sec, "Reset Active", 110, 22, function()
            ns.Profiles:ResetProfile()
            CFG:RenderTab()
            ns:Print("Profile reset to defaults.")
        end)
        resetBtn:SetPoint("TOPLEFT", 12, y - 48)

        local delBtn = ns.UI.CreateButton(sec, "Delete Other...", 110, 22, function()
            local list = ns.Profiles:GetProfileList()
            local cur = ns.Profiles:GetActiveProfileName()
            for _, p in ipairs(list) do
                if p ~= "Default" and p ~= cur then
                    ns.Profiles:DeleteProfile(p)
                    ns:Print("Deleted profile: " .. p)
                    CFG:RenderTab()
                    return
                end
            end
            ns:Print("No inactive non-Default profile to delete.")
        end)
        delBtn:SetPoint("LEFT", resetBtn, "RIGHT", 8, 0)

        return y - 78
    end)

    secs[#secs + 1] = AddSectionFlow("Export & Import Profile String (RLYEH1:...)", function(sec, y)
        local lbl1 = sec:CreateFontString(nil, "OVERLAY")
        ns.UI.SetFont(lbl1, 10, "")
        lbl1:SetPoint("TOPLEFT", 12, y)
        lbl1:SetText("Export current profile (compatible with R'lyeh Studio web designer):")

        local expBox, expEb = ns.UI.CreateEditBox(sec, 562, 64, true)
        expBox:SetPoint("TOPLEFT", 12, y - 16)
        exportEditBox = expEb

        local genBtn = ns.UI.CreateButton(sec, "Generate Export String", 180, 22, function()
            local str = ns.Profiles:Export()
            expEb:SetText(str)
            expEb:SetFocus()
            expEb:HighlightText()
        end)
        genBtn:SetPoint("TOPLEFT", 12, y - 86)

        local lbl2 = sec:CreateFontString(nil, "OVERLAY")
        ns.UI.SetFont(lbl2, 10, "")
        lbl2:SetPoint("TOPLEFT", 12, y - 118)
        lbl2:SetText("Paste an RLYEH1:... string below to import:")

        local impBox, impEb = ns.UI.CreateEditBox(sec, 562, 64, true)
        impBox:SetPoint("TOPLEFT", 12, y - 134)
        importEditBox = impEb

        local statusFS = sec:CreateFontString(nil, "OVERLAY")
        ns.UI.SetFont(statusFS, 10, "OUTLINE")
        statusFS:SetPoint("LEFT", 196, y - 216)
        statusFS:SetText("")

        local impBtn = ns.UI.CreateButton(sec, "Validate & Import Profile", 180, 22, function()
            local ok, res = ns.Profiles:Import(impEb:GetText())
            if ok then
                local r, g, b = ns.Theme:GetColor("success")
                statusFS:SetTextColor(r, g, b)
                statusFS:SetText(string.format("Imported %d settings successfully!", tonumber(res) or 0))
                CFG:RenderTab()
            else
                local r, g, b = ns.Theme:GetColor("danger")
                statusFS:SetTextColor(r, g, b)
                statusFS:SetText("Error: " .. tostring(res))
            end
        end)
        impBtn:SetPoint("TOPLEFT", 12, y - 204)

        return y - 238
    end)
    StackSections(secs)
end

local function BuildHelpTab()
    local secs = {}
    secs[#secs + 1] = AddSectionFlow("Slash Commands & Key Shortcuts", function(sec, y)
        local lines = {
            "/rlyeh  (or /cthulhu, /cui, /rui)  — Open this Eldritch Grimoire",
            "/rlyeh move  — Toggle Astral Unlock Mode (drag, snap, arrow-nudge frames)",
            "/rlyeh hub  — Open Necronomicon Information Hub (Stats, Gold, Dungeons, Notes)",
            "/rlyeh keys  — Toggle Quick Hover-Bind mode for Action Bars",
            "/rlyeh theme <name>  — Switch theme (rlyeh, carcosa, nyarlathotep, innsmouth, azathoth)",
            "/rlyeh probe  — Inspect live WoW Forever APIs & secret-value status",
            "/rlyeh errors  — Print internal error log",
        }
        local cy = y
        for _, l in ipairs(lines) do
            local fs = sec:CreateFontString(nil, "OVERLAY")
            ns.UI.SetFont(fs, 11, "")
            fs:SetPoint("TOPLEFT", 12, cy)
            fs:SetText(l)
            cy = cy - 20
        end
        return cy
    end)

    secs[#secs + 1] = AddSectionFlow("WoW Forever 16001 Diagnostics", function(sec, y)
        local probeBtn = ns.UI.CreateButton(sec, "Run Forever Probe", 150, 24, function() ns:RunProbe() end)
        probeBtn:SetPoint("TOPLEFT", 12, y)
        local errBtn = ns.UI.CreateButton(sec, "Print Errors (" .. #ns.errors .. ")", 150, 24, function() ns:PrintErrors() end)
        errBtn:SetPoint("LEFT", probeBtn, "RIGHT", 10, 0)
        return y - 36
    end)
    StackSections(secs)
end

local SEARCH_INDEX = {
    { tab = "home", keys = "preset balanced raid classic streamer banner flavor grid snap suite ecosystem skinning" },
    { tab = "theme", keys = "theme color swatch carcosa rlyeh nyarlathotep innsmouth azathoth font border texture ornaments" },
    { tab = "modules", keys = "enable disable modules toggle subsystem" },
    { tab = "unitFrames", keys = "player target focus pet tot health power portrait sanity vignette threat combo pips fade eye" },
    { tab = "castBars", keys = "castbar cast latency icon timer xp experience rested reputation shield spark target focus" },
    { tab = "actionBars", keys = "actionbar hotkey macro gryphon keybind optimize scale micro bags minimap ring square coords clock vault drawer chrome tracking mail" },
    { tab = "dataBars", keys = "topbar bottombar databar rune gold bags durability tooltip anchor itemlevel spellid suite" },
    { tab = "chat", keys = "chat editbox channel timestamp url copy gamemenu popup readycheck" },
    { tab = "qol", keys = "sell junk repair loot quest cinematic delete train all duel camera zoom flight timer reminder" },
    { tab = "profiles", keys = "profile export import rlyeh1 share copy reset" },
    { tab = "help", keys = "slash command help probe error diagnostics" },
}

function CFG:RenderTab()
    if not contentBody or renderingTab then return end
    renderingTab = true
    local ok, err = xpcall(function()
        ClearBody()
        for _, btn in ipairs(navBtns) do
            if btn.tabId == activeTab then
                local ar, ag, ab = ns.Theme:GetColor("accent")
                btn:SetBackdropBorderColor(ar, ag, ab, 1)
                btn.label:SetTextColor(ar, ag, ab)
            else
                ns.RestyleFrame(btn)
                local tr, tg, tb = ns.Theme:GetColor("text")
                btn.label:SetTextColor(tr, tg, tb)
            end
        end
        if activeTab == "home" then BuildHomeTab()
        elseif activeTab == "theme" then BuildThemeTab()
        elseif activeTab == "modules" then BuildModulesTab()
        elseif activeTab == "unitFrames" then BuildUnitFramesTab()
        elseif activeTab == "castBars" then BuildCastBarsTab()
        elseif activeTab == "actionBars" then BuildActionBarsTab()
        elseif activeTab == "dataBars" then BuildDataBarsTab()
        elseif activeTab == "chat" then BuildChatTab()
        elseif activeTab == "qol" then BuildQoLTab()
        elseif activeTab == "profiles" then BuildProfilesTab()
        elseif activeTab == "help" then BuildHelpTab()
        end
    end, function(e) return tostring(e) end)
    renderingTab = false
    if not ok and ns.LogError then
        ns.LogError("ConfigUI", "RenderTab", err)
    end
end

local function EnsureGrimoireFrame()
    if frame then return frame end
    local f = CreateFrame("Frame", "RlyehUI_Grimoire", UIParent, "BackdropTemplate")
    f:SetSize(840, 540)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    ns.SkinFrame(f, { bgKey = "bg", borderKey = "border", cornerSize = 28 })
    ns.UI.EnableEscapeClose(f)

    local sigil = f:CreateTexture(nil, "ARTWORK")
    sigil:SetTexture(ns.MediaPath("ElderSign.tga"))
    sigil:SetSize(32, 32)
    sigil:SetPoint("TOPLEFT", 14, -10)

    local title = f:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(title, 15, "OUTLINE")
    title:SetPoint("LEFT", sigil, "RIGHT", 10, 2)
    local ar, ag, ab = ns.Theme:GetColor("accent")
    title:SetTextColor(ar, ag, ab)
    title:SetText("R'lyeh UI — Eldritch Grimoire  v" .. tostring(ns.version))

    local _, searchEb = ns.UI.CreateEditBox(f, 180, 22, false)
    searchEb:GetParent():SetPoint("TOPRIGHT", -270, -14)
    searchEb:SetText("")
    searchEb:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        local q = (self:GetText() or ""):lower():match("^%s*(.-)%s*$")
        if q ~= "" then
            for _, entry in ipairs(SEARCH_INDEX) do
                if entry.keys:find(q, 1, true) or entry.tab:lower():find(q, 1, true) then
                    activeTab = entry.tab
                    CFG:RenderTab()
                    return
                end
            end
        end
    end)

    local sLbl = f:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(sLbl, 10, "")
    sLbl:SetPoint("RIGHT", searchEb:GetParent(), "LEFT", -6, 0)
    sLbl:SetText("Jump:")

    local unlockBtn = ns.UI.CreateButton(f, "Unlock UI", 84, 22, function()
        f:Hide()
        if ns.Mover then ns.Mover:Toggle() end
    end)
    unlockBtn:SetPoint("TOPRIGHT", -176, -14)

    local hubBtn = ns.UI.CreateButton(f, "Info Hub", 78, 22, function()
        if ns.InfoHub then ns.InfoHub:Open() end
    end)
    hubBtn:SetPoint("TOPRIGHT", -92, -14)

    local closeBtn = ns.UI.CreateButton(f, "Close", 66, 22, function() f:Hide() end)
    closeBtn:SetPoint("TOPRIGHT", -16, -14)

    -- Left Sidebar
    local sidebar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    sidebar:SetPoint("TOPLEFT", 14, -52)
    sidebar:SetPoint("BOTTOMLEFT", 14, 14)
    sidebar:SetWidth(174)
    ns.SkinFrame(sidebar, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

    for i, t in ipairs(TABS) do
        local nb = ns.UI.CreateButton(sidebar, t.label, 158, 28, function()
            activeTab = t.id
            CFG:RenderTab()
        end)
        nb.tabId = t.id
        nb:SetPoint("TOPLEFT", 8, -10 - (i - 1) * 32)
        navBtns[#navBtns + 1] = nb
    end

    local bodyWrap = CreateFrame("Frame", nil, f, "BackdropTemplate")
    bodyWrap:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 10, 0)
    bodyWrap:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 14)
    ns.SkinFrame(bodyWrap, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

    contentScroll, contentBody = ns.UI.CreateScrollFrame(bodyWrap, 616, 464)
    contentScroll:SetPoint("TOPLEFT", 8, -8)
    contentScroll:SetPoint("BOTTOMRIGHT", -8, 8)
    contentBody:SetWidth(596)

    f:Hide()
    frame = f
    return f
end

function CFG:Open(tabId)
    EnsureGrimoireFrame()
    local resolved = ResolveTabId(tabId)
    if resolved then activeTab = resolved end
    ns.RestyleFrame(frame)
    self:RenderTab()
    frame:Show()
    if frame.Raise then frame:Raise() end
end

function CFG:ShowTab(tabId)
    self:Open(tabId or activeTab)
end

function CFG:IsShown()
    return (frame and frame:IsShown()) and true or false
end

function CFG:Toggle(tabId)
    EnsureGrimoireFrame()
    if frame:IsShown() and not tabId then
        frame:Hide()
    else
        self:Open(tabId)
    end
end

function CFG:Init()
    ns:On("THEME_CHANGED", function()
        if frame and frame:IsShown() then
            ns.RestyleFrame(frame)
            CFG:RenderTab()
        end
    end)
    ns:On("PROFILE_CHANGED", function()
        if frame and frame:IsShown() then
            CFG:RenderTab()
        end
    end)
    local suite = ns.Suite or _G.ForeverSuite
    if suite and type(suite.On) == "function" then
        local function onSuiteChanged()
            if frame and frame:IsShown() and activeTab == "home" then
                CFG:RenderTab()
            end
        end
        suite:On("ADDON_REGISTERED", onSuiteChanged)
        suite:On("CLAIM_CHANGED", onSuiteChanged)
        suite:On("UI_HOST_REGISTERED", onSuiteChanged)
    end
end

function CFG:Enable() end
function CFG:Disable() if frame then frame:Hide() end end
function CFG:Apply()
    if frame and frame:IsShown() then
        ns.RestyleFrame(frame)
        self:RenderTab()
    end
end

ns:RegisterModule("ConfigUI", {
    title = "Eldritch Grimoire",
    desc = "11-tab visual customization studio (/rlyeh) with presets, color pickers, and RLYEH1 profile sharing.",
    order = 99,
    defaultEnabled = true,
}, CFG)
