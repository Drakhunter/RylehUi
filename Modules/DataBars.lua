local addonName, ns = ...

local DB = {}
ns.DataBars = DB

local topBar = nil
local bottomBar = nil
local ticker = nil
local DURABILITY_SLOTS = { 1, 3, 5, 6, 7, 8, 9, 10, 16, 17, 18 }

local function RecordGold()
    if not (ns.rootDB and ns.rootDB.realmGold and GetMoney) then return end
    local money = ns.SafeNumber(GetMoney(), nil)
    if money == nil then return end
    local key = ns.Profiles:GetCharacterKey()
    local _, cls = UnitClass("player")
    ns.rootDB.realmGold[key] = {
        gold = money,
        class = ns.SafeString(cls, "WARRIOR"),
        updated = time and time() or 0,
    }
end

local function ScanBagsStats()
    local free, total, junkVal = 0, 0, 0
    if C_Container and C_Container.GetContainerNumSlots then
        for bag = 0, 4 do
            local num = C_Container.GetContainerNumSlots(bag) or 0
            if C_Container.GetContainerNumFreeSlots then
                local f = C_Container.GetContainerNumFreeSlots(bag) or 0
                free = free + f
            end
            total = total + num
            for slot = 1, num do
                local info = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
                if info and info.itemID and C_Item and C_Item.GetItemInfo then
                    local _, _, quality, _, _, _, _, _, _, _, sellPrice = C_Item.GetItemInfo(info.itemID)
                    if quality == 0 and sellPrice and sellPrice > 0 then
                        junkVal = junkVal + sellPrice * (info.stackCount or 1)
                    end
                end
            end
        end
    end
    return free, total, junkVal
end

local function ScanDurability()
    local lowest, sumPct, count = 100, 0, 0
    if GetInventoryItemDurability then
        for _, slotId in ipairs(DURABILITY_SLOTS) do
            local cur, maxv = GetInventoryItemDurability(slotId)
            cur = ns.SafeNumber(cur, nil)
            maxv = ns.SafeNumber(maxv, nil)
            if cur and maxv and maxv > 0 then
                local pct = math.floor((cur / maxv) * 100 + 0.5)
                sumPct = sumPct + pct
                count = count + 1
                if pct < lowest then lowest = pct end
            end
        end
    end
    local avg = count > 0 and math.floor(sumPct / count + 0.5) or 100
    return avg, lowest, count
end

DB.RUNE_ORDER = {
    "zone", "coords", "gold", "bags", "durability", "xprep", "perf",
    "clock", "stats", "session", "social", "professions", "mail", "ruleset", "suite", "hub",
}

DB.RUNES = {
    zone = {
        label = "Zone & Subzone",
        text = function()
            local z = ns.SafeString(GetMinimapZoneText and GetMinimapZoneText(), ns.SafeString(GetZoneText and GetZoneText(), "Azeroth"))
            return "|cff" .. ns.Theme:GetHex("accent") .. z .. "|r"
        end,
        tooltip = function(tt)
            local z = ns.SafeString(GetZoneText and GetZoneText(), "Unknown")
            local sz = ns.SafeString(GetSubZoneText and GetSubZoneText(), "")
            local pvp = GetZonePVPInfo and ns.SafeString(GetZonePVPInfo(), "contested") or "contested"
            tt:AddLine("Current Territory", 0.18, 0.83, 0.75)
            tt:AddDoubleLine("Zone:", z, 0.7, 0.75, 0.8, 1, 1, 1)
            if sz ~= "" then tt:AddDoubleLine("Subzone:", sz, 0.7, 0.75, 0.8, 0.9, 0.9, 0.9) end
            tt:AddDoubleLine("Status:", pvp:upper(), 0.7, 0.75, 0.8, 0.95, 0.75, 0.3)
            tt:AddLine("Click: Open World & Dungeons Hub", 0.6, 0.7, 0.75)
        end,
        onClick = function() if ns.InfoHub then ns.InfoHub:Open("world") end end,
    },
    coords = {
        label = "Map Coordinates",
        text = function()
            if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
                local mapID = C_Map.GetBestMapForUnit("player")
                local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
                if pos and pos.GetXY then
                    local x, y = pos:GetXY()
                    if x and y and (x > 0 or y > 0) then
                        return string.format("Pos: |cff2dd4bf%.1f, %.1f|r", x * 100, y * 100)
                    end
                end
            end
            return "Pos: |cff64748bInstanced|r"
        end,
        tooltip = function(tt)
            tt:AddLine("Eldritch Cartography", 0.18, 0.83, 0.75)
            local wpCount = (ns.rootDB and ns.rootDB.waypoints and #ns.rootDB.waypoints) or 0
            tt:AddDoubleLine("Saved Waymarks:", tostring(wpCount), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddLine("Left-Click: Drop Map Pin at current position", 0.6, 0.7, 0.75)
            tt:AddLine("Right-Click: Open Waymark Manager", 0.6, 0.7, 0.75)
        end,
        onClick = function(_, btn)
            if btn == "RightButton" then
                if ns.InfoHub then ns.InfoHub:Open("world") end
                return
            end
            if C_Map and C_Map.GetBestMapForUnit and C_Map.SetUserWaypoint and UiMapPoint then
                local mapID = C_Map.GetBestMapForUnit("player")
                if mapID and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(mapID)) then
                    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
                    if pos then
                        C_Map.SetUserWaypoint(UiMapPoint.CreateFromVector2D(mapID, pos))
                        local x, y = pos:GetXY()
                        ns:Print(string.format("Dropped user map pin at %.1f, %.1f", (x or 0) * 100, (y or 0) * 100))
                    end
                end
            end
        end,
    },
    gold = {
        label = "Wealth & Gold",
        text = function()
            RecordGold()
            local m = GetMoney and ns.SafeNumber(GetMoney(), 0) or 0
            return ns.FormatMoney(m)
        end,
        tooltip = function(tt)
            RecordGold()
            tt:AddLine("Account Treasury", 0.96, 0.75, 0.28)
            local total = 0
            if ns.rootDB and ns.rootDB.realmGold then
                local keys = {}
                for k in pairs(ns.rootDB.realmGold) do keys[#keys + 1] = k end
                table.sort(keys)
                for _, k in ipairs(keys) do
                    local entry = ns.rootDB.realmGold[k]
                    total = total + (entry.gold or 0)
                    tt:AddDoubleLine(k, ns.FormatMoney(entry.gold or 0), 0.85, 0.9, 0.92, 1, 1, 1)
                end
            end
            tt:AddLine(" ")
            tt:AddDoubleLine("Total Across Characters:", ns.FormatMoney(total), 0.18, 0.83, 0.75, 1, 1, 1)
            local cur = GetMoney and ns.SafeNumber(GetMoney(), 0) or 0
            local delta = cur - (ns.sessionStartGold or cur)
            local sign = delta >= 0 and "+" or "-"
            tt:AddDoubleLine("Session Net:", sign .. ns.FormatMoney(math.abs(delta)), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddLine("Click: Open Wealth Ledger", 0.6, 0.7, 0.75)
        end,
        onClick = function() if ns.InfoHub then ns.InfoHub:Open("wealth") end end,
    },
    bags = {
        label = "Bag Space & Junk",
        text = function()
            local free, total = ScanBagsStats()
            local col = free <= 5 and "f43f5e" or (free <= 12 and "f59e0b" or "e2f1f2")
            return string.format("Bags: |cff%s%d/%d|r", col, free, total)
        end,
        tooltip = function(tt)
            local free, total, junk = ScanBagsStats()
            tt:AddLine("Inventory Vessel", 0.18, 0.83, 0.75)
            tt:AddDoubleLine("Free Slots:", string.format("%d / %d", free, total), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("Gray Junk Value:", ns.FormatMoney(junk), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddLine("Click: Toggle All Bags", 0.6, 0.7, 0.75)
        end,
        secureClick = { LeftButton = "MainMenuBarBackpackButton" },
    },
    durability = {
        label = "Armor Durability",
        text = function()
            local avg, lowest = ScanDurability()
            local col = lowest < 30 and "f43f5e" or (lowest < 70 and "f59e0b" or "34d399")
            return string.format("Armor: |cff%s%d%%|r", col, avg)
        end,
        tooltip = function(tt)
            local avg, lowest, count = ScanDurability()
            tt:AddLine("Gear Integrity", 0.18, 0.83, 0.75)
            tt:AddDoubleLine("Average Durability:", avg .. "%", 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("Lowest Item:", lowest .. "%", 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("Tracked Slots:", tostring(count), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddLine("Click: Open Character Panel", 0.6, 0.7, 0.75)
        end,
        secureClick = { LeftButton = "CharacterMicroButton" },
    },
    xprep = {
        label = "XP / Reputation",
        text = function()
            local lvl = UnitLevel and ns.SafeNumber(UnitLevel("player"), 1) or 1
            local maxLvl = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
            if lvl < maxLvl and UnitXP and UnitXPMax then
                local cur = ns.SafeNumber(UnitXP("player"), 0)
                local mx = math.max(1, ns.SafeNumber(UnitXPMax("player"), 1))
                return string.format("XP: |cffc084fc%.1f%%|r", (cur / mx) * 100)
            elseif GetWatchedFactionInfo then
                local name, _, minV, maxV, val = GetWatchedFactionInfo()
                if name and maxV and maxV > minV then
                    return string.format("%s: |cff34d399%.0f%%|r", ns.SafeString(name, "Rep"), ((val - minV) / (maxV - minV)) * 100)
                end
            end
            return "Level " .. tostring(lvl)
        end,
        tooltip = function(tt)
            tt:AddLine("Ascension & Standing", 0.65, 0.55, 0.98)
            local cur = UnitXP and ns.SafeNumber(UnitXP("player"), 0) or 0
            local mx = UnitXPMax and math.max(1, ns.SafeNumber(UnitXPMax("player"), 1)) or 1
            local rest = GetXPExhaustion and ns.SafeNumber(GetXPExhaustion(), 0) or 0
            tt:AddDoubleLine("Current XP:", string.format("%s / %s", ns.FormatNumber(cur, "short") or "0", ns.FormatNumber(mx, "short") or "0"), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("Rested Bonus:", ns.FormatNumber(rest, "short") or "0", 0.7, 0.75, 0.8, 0.35, 0.75, 1)
        end,
        onClick = function() if ns.InfoHub then ns.InfoHub:Open("wealth") end end,
    },
    perf = {
        label = "FPS & Latency",
        text = function()
            local fps = GetFramerate and math.floor((GetFramerate() or 60) + 0.5) or 60
            local _, _, home, world = 0, 0, 0, 0
            if GetNetStats then _, _, home, world = GetNetStats() end
            local ms = math.max(ns.SafeNumber(home, 0), ns.SafeNumber(world, 0))
            local col = ms > 150 and "f43f5e" or (ms > 80 and "f59e0b" or "34d399")
            return string.format("%dfps |cff%s%dms|r", fps, col, ms)
        end,
        tooltip = function(tt)
            tt:AddLine("System Conduit", 0.18, 0.83, 0.75)
            local fps = GetFramerate and math.floor((GetFramerate() or 60) + 0.5) or 60
            local _, _, home, world = 0, 0, 0, 0
            if GetNetStats then _, _, home, world = GetNetStats() end
            tt:AddDoubleLine("Framerate:", fps .. " fps", 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("Home / World MS:", string.format("%d / %d ms", ns.SafeNumber(home, 0), ns.SafeNumber(world, 0)), 0.7, 0.75, 0.8, 1, 1, 1)
            if UpdateAddOnMemoryUsage and GetAddOnMemoryUsage then
                UpdateAddOnMemoryUsage()
                local mem = GetAddOnMemoryUsage(addonName) or 0
                tt:AddDoubleLine("R'lyeh Memory:", string.format("%.1f KB", mem), 0.7, 0.75, 0.8, 0.18, 0.83, 0.75)
            end
            tt:AddLine("Click: Run WoW Forever API Probe", 0.6, 0.7, 0.75)
        end,
        onClick = function() ns:RunProbe() end,
    },
    clock = {
        label = "Clock & Timer",
        text = function()
            return (date and date("%H:%M")) or "00:00"
        end,
        tooltip = function(tt)
            tt:AddLine("Astral Chronometer", 0.18, 0.83, 0.75)
            local elapsed = (GetTime and GetTime() or 0) - (ns.sessionStart or 0)
            tt:AddDoubleLine("Session Uptime:", ns.FormatDuration(elapsed), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddLine("Left-Click: Toggle Unlock Mode", 0.6, 0.7, 0.75)
            tt:AddLine("Right-Click: Open Tools Hub", 0.6, 0.7, 0.75)
        end,
        onClick = function(_, btn)
            if btn == "RightButton" then
                if ns.InfoHub then ns.InfoHub:Open("tools") end
            elseif ns.Mover then
                ns.Mover:Toggle()
            end
        end,
    },
    stats = {
        label = "Character Power & iLvl",
        text = function()
            local crit = GetCritChance and GetCritChance() or 0
            local sp = GetSpellBonusDamage and GetSpellBonusDamage(2) or 0
            local base, pos, neg = 0, 0, 0
            if UnitAttackPower then base, pos, neg = UnitAttackPower("player") end
            local ap = (ns.SafeNumber(base, 0) + ns.SafeNumber(pos, 0) + ns.SafeNumber(neg, 0))
            if sp > ap then
                return string.format("SP:%d Crit:%.1f%%", math.floor(sp + 0.5), crit)
            end
            return string.format("AP:%d Crit:%.1f%%", math.floor(ap + 0.5), crit)
        end,
        tooltip = function(tt)
            tt:AddLine("Combat Attributes", 0.18, 0.83, 0.75)
            local crit = GetCritChance and GetCritChance() or 0
            local scrit = GetSpellCritChance and GetSpellCritChance(2) or 0
            local _, effArmor = 0, 0
            if UnitArmor then _, effArmor = UnitArmor("player") end
            tt:AddDoubleLine("Melee Crit:", string.format("%.2f%%", crit), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("Spell Crit:", string.format("%.2f%%", scrit), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("Armor:", tostring(ns.SafeNumber(effArmor, 0)), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddLine("Click: Open Character Stats Hub", 0.6, 0.7, 0.75)
        end,
        onClick = function() if ns.InfoHub then ns.InfoHub:Open("character") end end,
    },
    session = {
        label = "Session XP/hr",
        text = function()
            local elapsed = math.max(1, (GetTime and GetTime() or 1) - (ns.sessionStart or 0))
            local gained = ns.sessionGainedXP or 0
            local xph = math.floor((gained / elapsed) * 3600 + 0.5)
            return "XP/h: |cff2dd4bf" .. (ns.FormatNumber(xph, "short") or "0") .. "|r"
        end,
        tooltip = function(tt)
            local elapsed = math.max(1, (GetTime and GetTime() or 1) - (ns.sessionStart or 0))
            local gained = ns.sessionGainedXP or 0
            local xph = math.floor((gained / elapsed) * 3600 + 0.5)
            tt:AddLine("Session Telemetry", 0.18, 0.83, 0.75)
            tt:AddDoubleLine("Duration:", ns.FormatDuration(elapsed), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("XP Gained:", ns.FormatNumber(gained, "full") or "0", 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("XP / Hour:", ns.FormatNumber(xph, "full") or "0", 0.7, 0.75, 0.8, 0.18, 0.83, 0.75)
        end,
        onClick = function() if ns.InfoHub then ns.InfoHub:Open("wealth") end end,
    },
    social = {
        label = "Friends & Guild",
        text = function()
            local gOnline = 0
            if IsInGuild and IsInGuild() and GetNumGuildMembers then
                local _, online = GetNumGuildMembers()
                gOnline = ns.SafeNumber(online, 0)
            end
            local fOnline = 0
            if C_FriendList and C_FriendList.GetNumOnlineFriends then
                fOnline = ns.SafeNumber(C_FriendList.GetNumOnlineFriends(), 0)
            end
            return string.format("Guild:%d Fr:%d", gOnline, fOnline)
        end,
        tooltip = function(tt)
            tt:AddLine("Coven & Allies", 0.18, 0.83, 0.75)
            tt:AddLine("Left-Click: Toggle Friends", 0.6, 0.7, 0.75)
            tt:AddLine("Right-Click: Toggle Guild", 0.6, 0.7, 0.75)
        end,
        secureClick = { LeftButton = "QuickJoinToastButton", RightButton = "GuildMicroButton" },
    },
    professions = {
        label = "Professions",
        text = function()
            if GetProfessions and GetProfessionInfo then
                local p1, p2 = GetProfessions()
                if p1 then
                    local name, _, rank, maxRank = GetProfessionInfo(p1)
                    if name then
                        return string.format("%s %d/%d", name:sub(1, 5), rank or 0, maxRank or 0)
                    end
                end
            end
            return "Professions"
        end,
        tooltip = function(tt)
            tt:AddLine("Arcane Crafts", 0.18, 0.83, 0.75)
            if GetProfessions and GetProfessionInfo then
                local profs = { GetProfessions() }
                for _, idx in ipairs(profs) do
                    if idx then
                        local name, _, rank, maxRank = GetProfessionInfo(idx)
                        if name then
                            tt:AddDoubleLine(name, string.format("%d / %d", rank or 0, maxRank or 0), 0.85, 0.9, 0.92, 0.18, 0.83, 0.75)
                        end
                    end
                end
            end
            tt:AddLine("Click: Open Professions / Spellbook", 0.6, 0.7, 0.75)
        end,
        secureClick = { LeftButton = "ProfessionMicroButton" },
    },
    mail = {
        label = "Mail Status",
        text = function()
            local hasMail = HasNewMail and ns.SafeBool(HasNewMail(), false)
            return hasMail and "|cff34d399New Mail!|r" or "|cff64748bNo Mail|r"
        end,
        tooltip = function(tt)
            tt:AddLine("Postal Pigeon", 0.18, 0.83, 0.75)
            tt:AddLine(HasNewMail and ns.SafeBool(HasNewMail(), false) and "You have unread correspondence." or "Inbox is empty.", 0.85, 0.9, 0.92)
        end,
    },
    ruleset = {
        label = "Forever Ruleset",
        text = function()
            local hc = C_GameRules and C_GameRules.IsHardcoreActive and ns.SafeBool(C_GameRules.IsHardcoreActive(), false)
            if hc then return "|cfff43f5eHARDCORE|r" end
            if ns.Env.isForever then return "|cff2dd4bfForever 1.60|r" end
            return "|cff2dd4bfMythos HUD|r"
        end,
        tooltip = function(tt)
            tt:AddLine("Client & Ruleset", 0.18, 0.83, 0.75)
            tt:AddDoubleLine("Client Build:", tostring(ns.Env.build), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("Interface:", tostring(ns.Env.interfaceVersion), 0.7, 0.75, 0.8, 1, 1, 1)
            tt:AddDoubleLine("Profile:", ns.Profiles:GetActiveProfileName(), 0.7, 0.75, 0.8, 0.18, 0.83, 0.75)
            tt:AddLine("Click: Open Eldritch Grimoire (/rlyeh)", 0.6, 0.7, 0.75)
        end,
        onClick = function() if ns.ConfigUI then ns.ConfigUI:Toggle() end end,
    },
    suite = {
        label = "ForeverSuite",
        text = function()
            local S = ns.Suite or _G.ForeverSuite
            local addons = (S and type(S.GetAddons) == "function") and S:GetAddons() or nil
            local count = type(addons) == "table" and #addons or 0
            if count > 1 then
                return "|cff2dd4bfSuite:" .. tostring(count) .. "|r"
            end
            return "|cff64748bR'lyeh|r"
        end,
        tooltip = function(tt)
            tt:AddLine("Forever Suite Ecosystem", 0.18, 0.83, 0.75)
            local S = ns.Suite or _G.ForeverSuite
            if not S then
                tt:AddLine("Standalone Mode (ForeverSuite inactive)", 0.6, 0.7, 0.75)
            else
                local addons = type(S.GetAddons) == "function" and S:GetAddons() or {}
                if #addons > 0 then
                    tt:AddLine(" ")
                    tt:AddLine("Registered Addons:", 0.85, 0.9, 0.92)
                    for _, rec in ipairs(addons) do
                        local hex = tostring(rec.colorHex or "2dd4bf"):gsub("^#", "")
                        if #hex ~= 6 or not hex:match("^[0-9a-fA-F]+$") then
                            hex = "2dd4bf"
                        end
                        local left = string.format("|cff%s%s|r", hex, tostring(rec.id or rec.name or "?"))
                        local sumText = ""
                        if type(rec.getSummary) == "function" then
                            local ok, sum = pcall(rec.getSummary)
                            if ok and type(sum) == "table" and type(sum.text) == "string" and sum.text ~= "" then
                                sumText = sum.text
                            elseif ok and type(sum) == "string" and sum ~= "" then
                                sumText = sum
                            end
                        end
                        local slashStr = (type(rec.slash) == "string" and rec.slash ~= "") and rec.slash or ""
                        local right = ""
                        if sumText ~= "" and slashStr ~= "" then
                            right = sumText .. " |cff64748b" .. slashStr .. "|r"
                        elseif sumText ~= "" then
                            right = sumText
                        elseif slashStr ~= "" then
                            right = "|cff64748b" .. slashStr .. "|r"
                        end
                        tt:AddDoubleLine(left, right, 1, 1, 1, 0.85, 0.9, 0.92)
                    end
                end

                local claims = type(S.GetAllClaims) == "function" and S:GetAllClaims() or {}
                if #claims > 0 then
                    tt:AddLine(" ")
                    tt:AddLine("Active Feature Owners:", 0.85, 0.9, 0.92)
                    for _, c in ipairs(claims) do
                        local ownerRec = type(S.GetAddon) == "function" and S:GetAddon(c.owner)
                        local oHex = tostring((ownerRec and ownerRec.colorHex) or "34d399"):gsub("^#", "")
                        if #oHex ~= 6 or not oHex:match("^[0-9a-fA-F]+$") then
                            oHex = "34d399"
                        end
                        local val = string.format("-> |cff%s%s|r (p%s)", oHex, tostring(c.owner), tostring(c.priority or 0))
                        if type(c.contenders) == "table" and #c.contenders > 1 then
                            local yielded = {}
                            for _, cont in ipairs(c.contenders) do
                                if cont.owner ~= c.owner then
                                    yielded[#yielded + 1] = tostring(cont.owner)
                                end
                            end
                            if #yielded > 0 then
                                val = val .. " |cff64748b(yielded: " .. table.concat(yielded, ",") .. ")|r"
                            end
                        end
                        tt:AddDoubleLine("  " .. tostring(c.key), val, 0.7, 0.75, 0.8, 1, 1, 1)
                    end
                end

                local tp = type(S.GetDetectedThirdPartyList) == "function" and S:GetDetectedThirdPartyList() or {}
                if #tp > 0 then
                    local names = {}
                    for _, item in ipairs(tp) do
                        names[#names + 1] = tostring(item.label or item.id)
                    end
                    tt:AddLine(" ")
                    tt:AddDoubleLine("3rd-Party Detected:", table.concat(names, ", "), 0.65, 0.85, 0.95, 0.85, 0.9, 0.92)
                end
            end
            tt:AddLine(" ")
            tt:AddLine("Left-Click: Open Eldritch Grimoire", 0.6, 0.7, 0.75)
            tt:AddLine("Right-Click: Toggle Necronomicon Info Hub", 0.6, 0.7, 0.75)
        end,
        onClick = function(_, btn)
            if btn == "RightButton" then
                if ns.InfoHub and ns.InfoHub.Toggle then
                    ns.InfoHub:Toggle()
                end
            elseif ns.ConfigUI then
                if ns.ConfigUI.ShowTab then
                    ns.ConfigUI:ShowTab("general")
                elseif ns.ConfigUI.Toggle then
                    ns.ConfigUI:Toggle()
                end
            end
        end,
    },
    hub = {
        label = "Necronomicon Hub",
        text = function()
            return "|cff" .. ns.Theme:GetHex("accent") .. "[Info Hub]|r"
        end,
        tooltip = function(tt)
            tt:AddLine("The Necronomicon Hub", 0.18, 0.83, 0.75)
            tt:AddLine("Left-Click: Open Information Center (/rlyeh hub)", 0.85, 0.9, 0.92)
            tt:AddLine("Right-Click: Open Eldritch Grimoire (/rlyeh)", 0.85, 0.9, 0.92)
            tt:AddLine("Shift+Click: Astral Unlock Mode (/rlyeh move)", 0.85, 0.9, 0.92)
            local S = ns.Suite or _G.ForeverSuite
            local addons = (S and type(S.GetAddons) == "function") and S:GetAddons() or {}
            if type(addons) == "table" and #addons > 1 then
                local siblings = {}
                for _, rec in ipairs(addons) do
                    if rec.id ~= "RlyehUI" then
                        local hex = tostring(rec.colorHex or "2dd4bf"):gsub("^#", "")
                        if #hex ~= 6 or not hex:match("^[0-9a-fA-F]+$") then
                            hex = "2dd4bf"
                        end
                        siblings[#siblings + 1] = string.format("|cff%s%s|r", hex, tostring(rec.shortLabel or rec.name or rec.id))
                    end
                end
                if #siblings > 0 then
                    tt:AddLine(" ")
                    tt:AddDoubleLine("ForeverSuite:", table.concat(siblings, ", "), 0.65, 0.85, 0.95, 1, 1, 1)
                end
            end
        end,
        onClick = function(_, btn)
            if IsShiftKeyDown and IsShiftKeyDown() and ns.Mover then
                ns.Mover:Toggle()
            elseif btn == "RightButton" and ns.ConfigUI then
                ns.ConfigUI:Toggle()
            elseif ns.InfoHub then
                ns.InfoHub:Toggle()
            end
        end,
    },
}

local function BuildDataBar(name, moverId, label)
    local bar = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    bar:SetSize(1024, 22)
    bar:SetClampedToScreen(true)
    ns.SkinFrame(bar, { bgKey = "bg", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })
    bar.buttons = {}
    ns.Mover:Register(moverId, label, bar, nil, nil, "dataBars")
    return bar
end

local SECURE_MOUSE_BUTTONS = {
    { mouse = "LeftButton", suffix = "1" },
    { mouse = "RightButton", suffix = "2" },
}

local function ApplyRuneSecureAttributes(btn, rune)
    if not btn or not btn.SetAttribute then return end
    for i = 1, #SECURE_MOUSE_BUTTONS do
        local entry = SECURE_MOUSE_BUTTONS[i]
        local targetName = rune and rune.secureClick and rune.secureClick[entry.mouse]
        local target = targetName and _G[targetName]
        if target then
            btn:SetAttribute("type" .. entry.suffix, "click")
            btn:SetAttribute("clickbutton" .. entry.suffix, target)
        else
            btn:SetAttribute("type" .. entry.suffix, nil)
            btn:SetAttribute("clickbutton" .. entry.suffix, nil)
        end
    end
end

local function RefreshBarTexts(bar, cfg)
    if not bar or not cfg or not cfg.enabled or not ns:IsModuleEnabled("DataBars") then return end
    if bar.IsShown and not bar:IsShown() then return end
    local activeCount = bar._activeCount or 0
    for i = 1, activeCount do
        local btn = bar.buttons and bar.buttons[i]
        if btn and btn.txt then
            local rune = DB.RUNES[btn._runeId]
            if rune and rune.text then
                local ok, txt = pcall(rune.text)
                btn.txt:SetText(ok and txt or "--")
            else
                btn.txt:SetText("--")
            end
        end
    end
end

local function LayoutBar(bar, cfg, deferKey)
    if not bar then return end
    ns.DeferCombat(deferKey, function()
        if not bar then return end
        local curCfg = (ns.db and ns.db.dataBars and (bar == topBar and ns.db.dataBars.topBar or ns.db.dataBars.bottomBar)) or cfg
        if not curCfg or not curCfg.enabled or not ns:IsModuleEnabled("DataBars") then
            bar:Hide()
            return
        end
        bar:Show()
        ns.RestyleFrame(bar)
        local h = curCfg.height or 22
        local w = (curCfg.width and curCfg.width > 0) and curCfg.width or ((UIParent and UIParent:GetWidth()) or 1400) - 8
        bar:SetSize(w, h)
        bar:SetAlpha(curCfg.opacity or 0.92)

        local count = ns.Clamp(curCfg.slotCount or 7, 3, 9)
        local slotW = math.floor(w / count)
        local slots = curCfg.slots or {}

        for i = count + 1, #bar.buttons do
            if bar.buttons[i] then
                bar.buttons[i]:Hide()
            end
        end

        for i = 1, count do
            local btn = bar.buttons[i]
            if not btn then
                btn = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate")
                btn:RegisterForClicks("AnyUp")
                if btn.SetAttribute then
                    btn:SetAttribute("useOnKeyDown", false)
                end
                btn.txt = btn:CreateFontString(nil, "OVERLAY")
                ns.UI.SetFont(btn.txt, 11, "OUTLINE")
                btn.txt:SetPoint("CENTER", 0, 0)
                btn.sep = btn:CreateTexture(nil, "ARTWORK")
                btn.sep:SetTexture("Interface\\Buttons\\WHITE8X8")
                btn.sep:SetPoint("TOPRIGHT", 0, -4)
                btn.sep:SetPoint("BOTTOMRIGHT", 0, 4)
                btn.sep:SetWidth(1)
                btn:SetScript("OnEnter", function(self)
                    local rune = DB.RUNES[self._runeId]
                    if rune and rune.tooltip and GameTooltip then
                        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                        GameTooltip:ClearLines()
                        ns.SafeCall("DataBarTip", self._runeId, rune.tooltip, GameTooltip)
                        GameTooltip:Show()
                    end
                end)
                btn:SetScript("OnLeave", function()
                    if GameTooltip then GameTooltip:Hide() end
                end)
                if btn.HookScript then
                    btn:HookScript("PostClick", function(self, mouseBtn)
                        local rune = DB.RUNES[self._runeId]
                        if rune and rune.secureClick and rune.secureClick[mouseBtn] then
                            return
                        end
                        if rune and rune.onClick then
                            ns.SafeCall("DataBarClick", self._runeId, rune.onClick, self, mouseBtn)
                        end
                    end)
                end
                bar.buttons[i] = btn
            end
            btn._runeId = slots[i] or DB.RUNE_ORDER[((i - 1) % #DB.RUNE_ORDER) + 1]
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", bar, "TOPLEFT", (i - 1) * slotW, 0)
            btn:SetSize(slotW, h)
            local br, bg, bb = ns.Theme:GetColor("borderMuted")
            btn.sep:SetVertexColor(br, bg, bb, 0.7)
            if i == count then btn.sep:Hide() else btn.sep:Show() end
            local rune = DB.RUNES[btn._runeId]
            ApplyRuneSecureAttributes(btn, rune)
            ns.UI.SetFont(btn.txt, 11, "OUTLINE")
            btn:Show()
        end

        bar._activeCount = count
        bar._laidOut = true
        RefreshBarTexts(bar, curCfg)
    end)
end

function DB:Refresh()
    if not ns:IsModuleEnabled("DataBars") then return end
    local cfg = ns.db and ns.db.dataBars
    if not cfg then return end
    local inCombat = InCombatLockdown and InCombatLockdown()
    if topBar then
        if not topBar._laidOut and not inCombat then
            LayoutBar(topBar, cfg.topBar, "DB_Layout_Top")
        else
            RefreshBarTexts(topBar, cfg.topBar)
        end
    end
    if bottomBar then
        if not bottomBar._laidOut and not inCombat then
            LayoutBar(bottomBar, cfg.bottomBar, "DB_Layout_Bottom")
        else
            RefreshBarTexts(bottomBar, cfg.bottomBar)
        end
    end
end

function DB:Init()
    topBar = BuildDataBar("RlyehUI_TopDataBar", "TopDataBar", "Top Info DataBar")
    bottomBar = BuildDataBar("RlyehUI_BottomDataBar", "BottomDataBar", "Bottom Info DataBar")
end

function DB:Enable()
    ns:RegisterEvent("PLAYER_MONEY", function() RecordGold(); DB:Refresh() end)
    ns:RegisterEvent("BAG_UPDATE_DELAYED", function() DB:Refresh() end)
    ns:RegisterEvent("PLAYER_XP_UPDATE", function() DB:Refresh() end)
    ns:RegisterEvent("UPDATE_INVENTORY_DURABILITY", function() DB:Refresh() end)
    ns:RegisterEvent("ZONE_CHANGED_NEW_AREA", function() DB:Refresh() end)
    ns:RegisterEvent("UPDATE_PENDING_MAIL", function() DB:Refresh() end)
    if C_Timer and C_Timer.NewTicker and not ticker then
        ticker = C_Timer.NewTicker(1.5, function() DB:Refresh() end)
    end
end

function DB:Disable()
    if ticker and ticker.Cancel then
        ticker:Cancel()
        ticker = nil
    end
    ns.DeferCombat("DB_Disable", function()
        if topBar then topBar:Hide() end
        if bottomBar then bottomBar:Hide() end
    end)
end

function DB:Apply()
    RecordGold()
    local cfg = ns.db and ns.db.dataBars
    if not cfg then return end
    LayoutBar(topBar, cfg.topBar, "DB_Layout_Top")
    LayoutBar(bottomBar, cfg.bottomBar, "DB_Layout_Bottom")
end

ns:RegisterModule("DataBars", {
    title = "Top & Bottom Info DataBars",
    desc = "Two customizable telemetry strips with 16 swappable Information Runes (Gold, Bags, Durability, Coords, Stats, Suite, Hub & more).",
    order = 50,
    defaultEnabled = true,
}, DB)
