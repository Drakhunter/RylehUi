local addonName, ns = ...

local Hub = {}
ns.InfoHub = Hub

local hubFrame = nil
local tabButtons = {}
local activeTab = "character"
local contentArea = nil
local dungeonFilter = ""
local noteScope = "char"
local pullTicker = nil
local pullBar = nil

local TABS = {
    { id = "character", label = "Character & Stats" },
    { id = "wealth", label = "Wealth & Ledger" },
    { id = "world", label = "World & Dungeons" },
    { id = "notes", label = "Field Notes" },
    { id = "tools", label = "Tools & Diagnostics" },
}

local FOREVER_DUNGEONS = {
    { name = "Ragefire Chasm", lvl = "13 - 18", loc = "Orgrimmar", kind = "Dungeon" },
    { name = "Hall of Thanes (Forever)", lvl = "13 - 18", loc = "Dun Morogh", kind = "Forever Dungeon" },
    { name = "Ruins of Lordaeron (Forever)", lvl = "15 - 20", loc = "Tirisfal Glades", kind = "Forever Dungeon" },
    { name = "Wailing Caverns", lvl = "17 - 24", loc = "The Barrens", kind = "Dungeon" },
    { name = "The Deadmines", lvl = "17 - 26", loc = "Westfall", kind = "Dungeon" },
    { name = "Shadowfang Keep", lvl = "22 - 30", loc = "Silverpine Forest", kind = "Dungeon" },
    { name = "Blackfathom Deeps", lvl = "24 - 32", loc = "Ashenvale", kind = "Dungeon" },
    { name = "Excavation Site: Wetlands (Forever)", lvl = "24 - 29", loc = "Wetlands", kind = "Forever Dungeon" },
    { name = "The Stockade", lvl = "24 - 32", loc = "Stormwind City", kind = "Dungeon" },
    { name = "City of Dalaran (Forever)", lvl = "28 - 33", loc = "Alterac / Silverpine", kind = "Forever Dungeon" },
    { name = "Gnomeregan", lvl = "29 - 38", loc = "Dun Morogh", kind = "Dungeon" },
    { name = "Razorfen Kraul", lvl = "29 - 38", loc = "The Barrens", kind = "Dungeon" },
    { name = "Scarlet Monastery", lvl = "30 - 44", loc = "Tirisfal Glades", kind = "Dungeon" },
    { name = "The Drowned City (Forever)", lvl = "35 - 40", loc = "Stranglethorn / Coast", kind = "Forever Dungeon" },
    { name = "Razorfen Downs", lvl = "37 - 46", loc = "The Barrens", kind = "Dungeon" },
    { name = "Krol'dok Stronghold (Forever)", lvl = "40 - 45", loc = "Badlands", kind = "Forever Dungeon" },
    { name = "Uldaman", lvl = "41 - 51", loc = "Badlands", kind = "Dungeon" },
    { name = "Zul'Farrak", lvl = "44 - 54", loc = "Tanaris", kind = "Dungeon" },
    { name = "Maraudon", lvl = "46 - 55", loc = "Desolace", kind = "Dungeon" },
    { name = "Alcaz Prison (Forever)", lvl = "48 - 53", loc = "Dustwallow Marsh", kind = "Forever Dungeon" },
    { name = "Temple of Atal'Hakkar", lvl = "50 - 58", loc = "Swamp of Sorrows", kind = "Dungeon" },
    { name = "Blackrock Depths", lvl = "52 - 60", loc = "Blackrock Mountain", kind = "Dungeon" },
    { name = "Blackmaw Hold (Forever)", lvl = "55 - 60", loc = "Azshara / North", kind = "Forever Dungeon" },
    { name = "Lower Blackrock Spire", lvl = "55 - 60", loc = "Blackrock Mountain", kind = "Dungeon" },
    { name = "Dire Maul", lvl = "55 - 60", loc = "Feralas", kind = "Dungeon" },
    { name = "Scholomance", lvl = "58 - 60", loc = "Western Plaguelands", kind = "Dungeon" },
    { name = "Stratholme", lvl = "58 - 60", loc = "Eastern Plaguelands", kind = "Dungeon" },
    { name = "Shaper's Terrace (Forever)", lvl = "58 - 60", loc = "Un'Goro / Hyjal", kind = "Forever Dungeon" },
    { name = "The Barrow Deeps (Forever)", lvl = "60 (10-Man)", loc = "Moonglade / Hyjal", kind = "Forever Raid" },
    { name = "Hyjal Summit (Forever)", lvl = "60 (20-Man)", loc = "Mount Hyjal", kind = "Forever Raid" },
    { name = "Onyxia's Lair", lvl = "60 (40-Man)", loc = "Dustwallow Marsh", kind = "Raid" },
    { name = "Molten Core", lvl = "60 (40-Man)", loc = "Blackrock Mountain", kind = "Raid" },
    { name = "Blackwing Lair", lvl = "60 (40-Man)", loc = "Blackrock Mountain", kind = "Raid" },
}

local function ClearChildren(frame)
    local children = { frame:GetChildren() }
    for _, c in ipairs(children) do
        c:Hide()
        c:SetParent(nil)
    end
    local regions = { frame:GetRegions() }
    for _, r in ipairs(regions) do
        r:Hide()
    end
end

local function AddKVLine(parent, x, y, label, value, colorKey)
    local lbl = parent:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(lbl, 11, "")
    lbl:SetPoint("TOPLEFT", x, y)
    local mr, mg, mb = ns.Theme:GetColor("muted")
    lbl:SetTextColor(mr, mg, mb)
    lbl:SetText(label)

    local val = parent:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(val, 11, "OUTLINE")
    val:SetPoint("TOPLEFT", x + 150, y)
    local vr, vg, vb = ns.Theme:GetColor(colorKey or "text")
    val:SetTextColor(vr, vg, vb)
    val:SetText(tostring(value))
end

local function GetAverageILvl()
    local sum, count = 0, 0
    if GetInventoryItemLink and C_Item and C_Item.GetDetailedItemLevelInfo then
        for slot = 1, 18 do
            if slot ~= 4 then
                local link = GetInventoryItemLink("player", slot)
                if link then
                    local ilvl = C_Item.GetDetailedItemLevelInfo(link)
                    ilvl = ns.SafeNumber(ilvl, nil)
                    if ilvl and ilvl > 0 then
                        sum = sum + ilvl
                        count = count + 1
                    end
                end
            end
        end
    end
    return count > 0 and math.floor((sum / count) * 10 + 0.5) / 10 or 0
end

local function StartLocalPullTimer(seconds)
    if not pullBar then
        pullBar = CreateFrame("Frame", "RlyehUI_PullBar", UIParent, "BackdropTemplate")
        pullBar:SetSize(240, 26)
        pullBar:SetPoint("TOP", UIParent, "TOP", 0, -165)
        ns.SkinFrame(pullBar, { bgKey = "bg", borderKey = "accent", borderStyle = "clean", ornaments = false })
        pullBar.bar = CreateFrame("StatusBar", nil, pullBar)
        pullBar.bar:SetPoint("TOPLEFT", 3, -3)
        pullBar.bar:SetPoint("BOTTOMRIGHT", -3, 3)
        pullBar.bar:SetStatusBarTexture(ns.Theme:GetBarTexture())
        local ar, ag, ab = ns.Theme:GetColor("accent")
        pullBar.bar:SetStatusBarColor(ar, ag, ab, 1)
        pullBar.txt = pullBar.bar:CreateFontString(nil, "OVERLAY")
        ns.UI.SetFont(pullBar.txt, 11, "OUTLINE")
        pullBar.txt:SetPoint("CENTER", 0, 0)
        pullBar:Hide()
    end
    if pullTicker and pullTicker.Cancel then pullTicker:Cancel() end
    local total = seconds or 10
    local rem = total
    pullBar.bar:SetMinMaxValues(0, total)
    pullBar.bar:SetValue(rem)
    pullBar.txt:SetText(string.format("Ritual Pull: %ds", rem))
    pullBar:Show()
    ns:Print(string.format("Started local ritual pull timer: %d seconds.", total))
    if C_Timer and C_Timer.NewTicker then
        pullTicker = C_Timer.NewTicker(1, function(self)
            rem = rem - 1
            if rem <= 0 then
                pullBar.txt:SetText("ENGAGE!")
                pullBar.bar:SetValue(0)
                self:Cancel()
                C_Timer.After(1.5, function() pullBar:Hide() end)
                if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
                    pcall(PlaySound, SOUNDKIT.RAID_WARNING)
                end
            else
                pullBar.bar:SetValue(rem)
                pullBar.txt:SetText(string.format("Ritual Pull: %ds", rem))
            end
        end)
    end
end

local function RenderCharacterTab(pane)
    local secLeft = ns.UI.CreateSection(pane, "Cultist Vessel & Primary Attributes", 345)
    secLeft:SetSize(345, 225)
    secLeft:SetPoint("TOPLEFT", 0, 0)

    local name = ns.SafeString(UnitName and UnitName("player"), "Cultist")
    local lvl = UnitLevel and ns.SafeNumber(UnitLevel("player"), 1) or 1
    local race = UnitRace and ns.SafeString(UnitRace("player"), "Human") or "Human"
    local cls, clsTok = UnitClass and UnitClass("player")
    cls = ns.SafeString(cls, "Adventurer")
    AddKVLine(secLeft, 12, -38, "Identity:", string.format("%s (Lv %d)", name, lvl), "accent")
    AddKVLine(secLeft, 12, -58, "Lineage / Calling:", race .. " " .. cls, "text")
    AddKVLine(secLeft, 12, -78, "Average Item Level:", tostring(GetAverageILvl()), "warning")

    local statNames = { "Strength", "Agility", "Stamina", "Intellect", "Spirit" }
    for i = 1, 5 do
        local cur = UnitStat and ns.SafeNumber(select(2, UnitStat("player", i)), 0) or 0
        AddKVLine(secLeft, 12, -88 - i * 22, statNames[i] .. ":", tostring(cur), "text")
    end

    local secRight = ns.UI.CreateSection(pane, "Combat Power & Defenses", 355)
    secRight:SetSize(355, 225)
    secRight:SetPoint("TOPLEFT", secLeft, "TOPRIGHT", 12, 0)

    local apBase, apPos, apNeg = 0, 0, 0
    if UnitAttackPower then apBase, apPos, apNeg = UnitAttackPower("player") end
    local ap = ns.SafeNumber(apBase, 0) + ns.SafeNumber(apPos, 0) + ns.SafeNumber(apNeg, 0)
    local sp = GetSpellBonusDamage and ns.SafeNumber(GetSpellBonusDamage(2), 0) or 0
    local heal = GetSpellBonusHealing and ns.SafeNumber(GetSpellBonusHealing(), 0) or 0
    local crit = GetCritChance and ns.SafeNumber(GetCritChance(), 0) or 0
    local scrit = GetSpellCritChance and ns.SafeNumber(GetSpellCritChance(2), 0) or 0
    local _, armor = 0, 0
    if UnitArmor then _, armor = UnitArmor("player") end
    local dodge = GetDodgeChance and ns.SafeNumber(GetDodgeChance(), 0) or 0
    local parry = GetParryChance and ns.SafeNumber(GetParryChance(), 0) or 0
    local block = GetBlockChance and ns.SafeNumber(GetBlockChance(), 0) or 0

    AddKVLine(secRight, 12, -38, "Melee Attack Power:", tostring(ap), "text")
    AddKVLine(secRight, 12, -58, "Spell Power / Healing:", string.format("%d / %d", sp, heal), "mana")
    AddKVLine(secRight, 12, -78, "Melee / Spell Crit:", string.format("%.2f%% / %.2f%%", crit, scrit), "accent")
    AddKVLine(secRight, 12, -98, "Armor:", tostring(ns.SafeNumber(armor, 0)), "text")
    AddKVLine(secRight, 12, -118, "Dodge / Parry / Block:", string.format("%.1f%% / %.1f%% / %.1f%%", dodge, parry, block), "text")

    local secRes = ns.UI.CreateSection(pane, "Elemental & Eldritch Resistances", 712)
    secRes:SetSize(712, 130)
    secRes:SetPoint("TOPLEFT", secLeft, "BOTTOMLEFT", 0, -12)
    local resList = {
        { idx = 2, name = "Fire" }, { idx = 3, name = "Nature" },
        { idx = 4, name = "Frost" }, { idx = 5, name = "Shadow" }, { idx = 6, name = "Arcane" },
    }
    for i, r in ipairs(resList) do
        local _, totalRes = 0, 0
        if UnitResistance then _, totalRes = UnitResistance("player", r.idx) end
        local colX = 12 + ((i - 1) % 3) * 230
        local rowY = -42 - math.floor((i - 1) / 3) * 32
        AddKVLine(secRes, colX, rowY, r.name .. " Resistance:", tostring(ns.SafeNumber(totalRes, 0)), "accent")
    end
end

local function RenderWealthTab(pane)
    local secGold = ns.UI.CreateSection(pane, "Account Treasury Across Characters", 345)
    secGold:SetSize(345, 360)
    secGold:SetPoint("TOPLEFT", 0, 0)

    local y = -38
    local total = 0
    if ns.rootDB and ns.rootDB.realmGold then
        local keys = {}
        for k in pairs(ns.rootDB.realmGold) do keys[#keys + 1] = k end
        table.sort(keys)
        for _, k in ipairs(keys) do
            if y > -305 then
                local g = ns.rootDB.realmGold[k].gold or 0
                total = total + g
                AddKVLine(secGold, 12, y, k, ns.FormatMoney(g), "text")
                y = y - 22
            end
        end
    end
    AddKVLine(secGold, 12, -326, "Combined Wealth:", ns.FormatMoney(total), "warning")

    local secSess = ns.UI.CreateSection(pane, "Session & Inventory Telemetry", 355)
    secSess:SetSize(355, 360)
    secSess:SetPoint("TOPLEFT", secGold, "TOPRIGHT", 12, 0)

    local elapsed = math.max(1, (GetTime and GetTime() or 1) - (ns.sessionStart or 0))
    local gainedXP = ns.sessionGainedXP or 0
    local xph = math.floor((gainedXP / elapsed) * 3600 + 0.5)
    local curMoney = GetMoney and ns.SafeNumber(GetMoney(), 0) or 0
    local netGold = curMoney - (ns.sessionStartGold or curMoney)

    AddKVLine(secSess, 12, -38, "Session Duration:", ns.FormatDuration(elapsed), "text")
    AddKVLine(secSess, 12, -60, "Session XP Gained:", ns.FormatNumber(gainedXP, "full") or "0", "accent")
    AddKVLine(secSess, 12, -82, "XP Per Hour:", ns.FormatNumber(xph, "full") or "0", "accent")
    AddKVLine(secSess, 12, -104, "Session Gold Delta:", (netGold >= 0 and "+" or "-") .. ns.FormatMoney(math.abs(netGold)), netGold >= 0 and "success" or "danger")

    local free, tot, junk = 0, 0, 0
    if C_Container and C_Container.GetContainerNumSlots then
        for b = 0, 4 do
            local n = C_Container.GetContainerNumSlots(b) or 0
            tot = tot + n
            if C_Container.GetContainerNumFreeSlots then
                free = free + (C_Container.GetContainerNumFreeSlots(b) or 0)
            end
            for s = 1, n do
                local info = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(b, s)
                if info and info.itemID and C_Item and C_Item.GetItemInfo then
                    local _, _, q, _, _, _, _, _, _, _, sp = C_Item.GetItemInfo(info.itemID)
                    if q == 0 and sp and sp > 0 then junk = junk + sp * (info.stackCount or 1) end
                end
            end
        end
    end
    AddKVLine(secSess, 12, -138, "Bag Space (Free / Total):", string.format("%d / %d", free, tot), "text")
    AddKVLine(secSess, 12, -160, "Vendorable Gray Junk:", ns.FormatMoney(junk), "warning")
end

local function RenderWorldTab(pane)
    local secWp = ns.UI.CreateSection(pane, "Eldritch Waymarks (Personal Map Pins)", 340)
    secWp:SetSize(340, 365)
    secWp:SetPoint("TOPLEFT", 0, 0)

    local _, wpEdit = ns.UI.CreateEditBox(secWp, 210, 22, false)
    wpEdit:GetParent():SetPoint("TOPLEFT", 12, -36)
    wpEdit:SetText("Obelisk Point")

    local saveBtn = ns.UI.CreateButton(secWp, "Save Pos", 98, 22, function()
        local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        local pos = mapID and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
        local x, y = 50, 50
        if pos and pos.GetXY then
            local px, py = pos:GetXY()
            x, y = math.floor((px or 0.5) * 1000) / 10, math.floor((py or 0.5) * 1000) / 10
        end
        local zone = ns.SafeString(GetZoneText and GetZoneText(), "Unknown")
        local title = wpEdit:GetText()
        if not title or title == "" then title = zone .. " Pin" end
        ns.rootDB.waypoints = ns.rootDB.waypoints or {}
        table.insert(ns.rootDB.waypoints, 1, { name = title, zone = zone, mapID = mapID or 0, x = x, y = y })
        Hub:RenderCurrentTab()
    end)
    saveBtn:SetPoint("LEFT", wpEdit:GetParent(), "RIGHT", 8, 0)

    local list = ns.rootDB and ns.rootDB.waypoints or {}
    for i = 1, math.min(9, #list) do
        local wp = list[i]
        local ry = -70 - (i - 1) * 30
        local lbl = secWp:CreateFontString(nil, "OVERLAY")
        ns.UI.SetFont(lbl, 10, "")
        lbl:SetPoint("TOPLEFT", 12, ry)
        lbl:SetWidth(190)
        lbl:SetJustifyH("LEFT")
        lbl:SetText(string.format("%s (%.1f, %.1f)", wp.name, wp.x or 0, wp.y or 0))

        local pinBtn = ns.UI.CreateButton(secWp, "Pin", 52, 20, function()
            if C_Map and C_Map.SetUserWaypoint and UiMapPoint and CreateVector2D then
                local mid = wp.mapID and wp.mapID > 0 and wp.mapID or C_Map.GetBestMapForUnit("player")
                if mid then
                    C_Map.SetUserWaypoint(UiMapPoint.CreateFromVector2D(mid, CreateVector2D((wp.x or 50) / 100, (wp.y or 50) / 100)))
                    ns:Print(string.format("Pinned '%s' (%.1f, %.1f) to World Map.", wp.name, wp.x or 0, wp.y or 0))
                end
            else
                ns:Print(string.format("Waymark '%s': %s (%.1f, %.1f)", wp.name, wp.zone or "", wp.x or 0, wp.y or 0))
            end
        end)
        pinBtn:SetPoint("TOPLEFT", 210, ry + 4)

        local delBtn = ns.UI.CreateButton(secWp, "X", 26, 20, function()
            table.remove(ns.rootDB.waypoints, i)
            Hub:RenderCurrentTab()
        end)
        delBtn:SetPoint("LEFT", pinBtn, "RIGHT", 4, 0)
    end

    local secDung = ns.UI.CreateSection(pane, "WoW Forever Dungeons & Raids Atlas", 360)
    secDung:SetSize(360, 365)
    secDung:SetPoint("TOPLEFT", secWp, "TOPRIGHT", 12, 0)

    local _, searchEdit = ns.UI.CreateEditBox(secDung, 336, 22, false)
    searchEdit:GetParent():SetPoint("TOPLEFT", 12, -36)
    searchEdit:SetText(dungeonFilter)
    searchEdit:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        if txt ~= dungeonFilter then
            dungeonFilter = txt
            Hub:RenderCurrentTab()
        end
    end)

    local sf, sc = ns.UI.CreateScrollFrame(secDung, 340, 292)
    sf:SetPoint("TOPLEFT", 10, -64)
    local q = dungeonFilter:lower()
    local dy = 0
    for _, d in ipairs(FOREVER_DUNGEONS) do
        if q == "" or d.name:lower():find(q, 1, true) or d.loc:lower():find(q, 1, true) or d.lvl:lower():find(q, 1, true) then
            local row = CreateFrame("Frame", nil, sc)
            row:SetSize(320, 22)
            row:SetPoint("TOPLEFT", 2, -dy)
            local nFS = row:CreateFontString(nil, "OVERLAY")
            ns.UI.SetFont(nFS, 10, "OUTLINE")
            nFS:SetPoint("LEFT", 2, 0)
            local isF = d.kind:find("Forever")
            local r, g, b = ns.Theme:GetColor(isF and "accent" or "text")
            nFS:SetTextColor(r, g, b)
            nFS:SetText(d.name)

            local lvlFS = row:CreateFontString(nil, "OVERLAY")
            ns.UI.SetFont(lvlFS, 10, "")
            lvlFS:SetPoint("RIGHT", -2, 0)
            local mr, mg, mb = ns.Theme:GetColor("muted")
            lvlFS:SetTextColor(mr, mg, mb)
            lvlFS:SetText(d.lvl .. " · " .. d.loc)
            dy = dy + 23
        end
    end
    sc:SetHeight(math.max(100, dy + 8))
end

local function RenderNotesTab(pane)
    local sec = ns.UI.CreateSection(pane, "Cultist Field Notes (Saved Across Sessions)", 712)
    sec:SetSize(712, 365)
    sec:SetPoint("TOPLEFT", 0, 0)

    local btnChar = ns.UI.CreateButton(sec, "Character Notes", 140, 22, function()
        noteScope = "char"; Hub:RenderCurrentTab()
    end)
    btnChar:SetPoint("TOPLEFT", 12, -36)
    local btnAcct = ns.UI.CreateButton(sec, "Account Notes", 140, 22, function()
        noteScope = "account"; Hub:RenderCurrentTab()
    end)
    btnAcct:SetPoint("LEFT", btnChar, "RIGHT", 8, 0)

    local _, noteEdit = ns.UI.CreateEditBox(sec, 530, 24, false)
    noteEdit:GetParent():SetPoint("TOPLEFT", 12, -68)

    local function GetList()
        if noteScope == "account" then
            ns.rootDB.accountNotes = ns.rootDB.accountNotes or {}
            return ns.rootDB.accountNotes
        else
            ns.charDB.charNotes = ns.charDB.charNotes or {}
            return ns.charDB.charNotes
        end
    end

    local function AddNote()
        local t = noteEdit:GetText()
        if not t or t == "" then return end
        local stamp = date and date("[%m/%d %H:%M] ") or ""
        table.insert(GetList(), 1, stamp .. t)
        noteEdit:SetText("")
        Hub:RenderCurrentTab()
    end

    local addBtn = ns.UI.CreateButton(sec, "Inscribe Note", 146, 24, AddNote)
    addBtn:SetPoint("LEFT", noteEdit:GetParent(), "RIGHT", 10, 0)
    noteEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus(); AddNote() end)

    local notes = GetList()
    local sf, sc = ns.UI.CreateScrollFrame(sec, 688, 250)
    sf:SetPoint("TOPLEFT", 12, -102)
    local ny = 0
    for i, line in ipairs(notes) do
        local row = CreateFrame("Frame", nil, sc)
        row:SetSize(668, 24)
        row:SetPoint("TOPLEFT", 0, -ny)
        local fs = row:CreateFontString(nil, "OVERLAY")
        ns.UI.SetFont(fs, 11, "")
        fs:SetPoint("LEFT", 4, 0)
        fs:SetPoint("RIGHT", -36, 0)
        fs:SetJustifyH("LEFT")
        fs:SetText(line)

        local del = ns.UI.CreateButton(row, "X", 24, 18, function()
            table.remove(notes, i)
            Hub:RenderCurrentTab()
        end)
        del:SetPoint("RIGHT", -4, 0)
        ny = ny + 26
    end
    sc:SetHeight(math.max(60, ny + 8))
end

local function RenderToolsTab(pane)
    local secTools = ns.UI.CreateSection(pane, "Quick Command Tools", 345)
    secTools:SetSize(345, 360)
    secTools:SetPoint("TOPLEFT", 0, 0)

    local btns = {
        { "Open Eldritch Grimoire (/rlyeh)", function() if ns.ConfigUI then ns.ConfigUI:Open() end end },
        { "Toggle Astral Unlock Mode (/rlyeh move)", function() if ns.Mover then ns.Mover:Toggle() end end },
        { "Toggle Quick Hover-Bind (/rlyeh keys)", function()
            local ab = ns.modules.ActionBars and ns.modules.ActionBars.mod
            if ab and ab.ToggleKeybindMode then ab:ToggleKeybindMode() end
        end },
        { "Start 10s Ritual Pull Timer", function() StartLocalPullTimer(10) end },
        { "Initiate Ready Check", function() if DoReadyCheck then pcall(DoReadyCheck) else ns:Print("Ready check triggered.") end end },
        { "Run WoW Forever API Probe", function() ns:RunProbe(); Hub:RenderCurrentTab() end },
        { "Reload User Interface (/reload)", function() if ReloadUI then ReloadUI() end end },
    }
    for i, b in ipairs(btns) do
        local btn = ns.UI.CreateButton(secTools, b[1], 320, 26, b[2])
        btn:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 34)
    end

    local secDiag = ns.UI.CreateSection(pane, "WoW Forever Environment & Error Log", 355)
    secDiag:SetSize(355, 360)
    secDiag:SetPoint("TOPLEFT", secTools, "TOPRIGHT", 12, 0)

    local e = ns.Env
    AddKVLine(secDiag, 12, -38, "Build / Interface:", string.format("%s / %s", ns.SafeString(e.build, "?"), ns.SafeString(e.interfaceVersion, "?")), "accent")
    AddKVLine(secDiag, 12, -58, "Project ID:", string.format("%s (%s)", ns.SafeString(e.projectId, "?"), e.isForever and "Camelot" or "Mainline"), "text")
    AddKVLine(secDiag, 12, -78, "Secret Values API:", tostring(e.hasSecrets), "text")
    AddKVLine(secDiag, 12, -98, "TooltipDataProcessor:", tostring(e.hasTooltipProcessor), "text")
    AddKVLine(secDiag, 12, -118, "Recorded Errors:", tostring(#ns.errors), #ns.errors > 0 and "danger" or "success")

    local logBox, logEdit = ns.UI.CreateEditBox(secDiag, 330, 198, true)
    logBox:SetPoint("TOPLEFT", 12, -148)
    if #ns.errors == 0 then
        logEdit:SetText("0 errors recorded. All modules operating within R'lyeh parameters.")
    else
        local lines = {}
        for _, err in ipairs(ns.errors) do
            lines[#lines + 1] = string.format("[%s] %s.%s: %s", err.time, err.module, err.phase, err.err)
        end
        logEdit:SetText(table.concat(lines, "\n"))
    end
end

function Hub:RenderCurrentTab()
    if not contentArea then return end
    ClearChildren(contentArea)
    for _, btn in ipairs(tabButtons) do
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
    if activeTab == "character" then RenderCharacterTab(contentArea)
    elseif activeTab == "wealth" then RenderWealthTab(contentArea)
    elseif activeTab == "world" then RenderWorldTab(contentArea)
    elseif activeTab == "notes" then RenderNotesTab(contentArea)
    elseif activeTab == "tools" then RenderToolsTab(contentArea)
    end
end

local function EnsureHubFrame()
    if hubFrame then return hubFrame end
    local f = CreateFrame("Frame", "RlyehUI_InfoHub", UIParent, "BackdropTemplate")
    f:SetSize(752, 470)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    ns.SkinFrame(f, { bgKey = "bg", borderKey = "border", cornerSize = 26 })
    if UISpecialFrames then
        table.insert(UISpecialFrames, "RlyehUI_InfoHub")
    end

    local sigil = f:CreateTexture(nil, "ARTWORK")
    sigil:SetTexture(ns.MediaPath("ElderSign.tga"))
    sigil:SetSize(28, 28)
    sigil:SetPoint("TOPLEFT", 14, -10)

    local title = f:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(title, 15, "OUTLINE")
    title:SetPoint("LEFT", sigil, "RIGHT", 10, 0)
    local ar, ag, ab = ns.Theme:GetColor("accent")
    title:SetTextColor(ar, ag, ab)
    title:SetText("The Necronomicon — Information Hub")

    local closeBtn = ns.UI.CreateButton(f, "X", 24, 22, function() f:Hide() end)
    closeBtn:SetPoint("TOPRIGHT", -12, -12)

    local tabBar = CreateFrame("Frame", nil, f)
    tabBar:SetPoint("TOPLEFT", 16, -46)
    tabBar:SetPoint("TOPRIGHT", -16, -46)
    tabBar:SetHeight(26)

    for i, t in ipairs(TABS) do
        local tb = ns.UI.CreateButton(tabBar, t.label, 138, 24, function()
            activeTab = t.id
            if ns.db and ns.db.infoHub then ns.db.infoHub.activeTab = t.id end
            Hub:RenderCurrentTab()
        end)
        tb.tabId = t.id
        tb:SetPoint("LEFT", (i - 1) * 144, 0)
        tabButtons[#tabButtons + 1] = tb
    end

    contentArea = CreateFrame("Frame", nil, f)
    contentArea:SetPoint("TOPLEFT", 20, -82)
    contentArea:SetPoint("BOTTOMRIGHT", -20, 16)

    f:Hide()
    hubFrame = f
    return f
end

function Hub:Open(tabId)
    if not ns:IsModuleEnabled("InfoHub") then
        ns:Print("InfoHub module is disabled.")
        return
    end
    EnsureHubFrame()
    if tabId then activeTab = tabId end
    ns.RestyleFrame(hubFrame)
    self:RenderCurrentTab()
    hubFrame:Show()
end

function Hub:Toggle(tabId)
    EnsureHubFrame()
    if hubFrame:IsShown() and not tabId then
        hubFrame:Hide()
    else
        self:Open(tabId)
    end
end

function Hub:Init()
    ns:On("THEME_CHANGED", function()
        if hubFrame and hubFrame:IsShown() then
            ns.RestyleFrame(hubFrame)
            Hub:RenderCurrentTab()
        end
    end)
end

function Hub:Enable()
end

function Hub:Disable()
    if hubFrame then hubFrame:Hide() end
end

function Hub:Apply()
    if ns.db and ns.db.infoHub and ns.db.infoHub.activeTab then
        activeTab = ns.db.infoHub.activeTab
    end
    if hubFrame and hubFrame:IsShown() then
        ns.RestyleFrame(hubFrame)
        self:RenderCurrentTab()
    end
end

ns:RegisterModule("InfoHub", {
    title = "Necronomicon Information Hub",
    desc = "All-in-one Stats, Wealth Ledger, Eldritch Waymarks, WoW Forever 35-Dungeon Atlas, Field Notes, and Diagnostics (/rlyeh hub).",
    order = 55,
    defaultEnabled = true,
}, Hub)
