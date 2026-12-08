local addonName, ns = ...

local QoL = {}
ns.QoL = QoL

local flightFrame = nil
local flightBar = nil
local flightText = nil
local flightStart = nil
local flightDuration = nil
local flightRouteKey = nil
local flightPendingKey = nil
local flightTicker = nil
local taxiHooked = false

local reminderFrame = nil
local reminderText = nil
local trainAllBtn = nil
local errorHooked = false

local QUIET_PATTERNS = {
    "not ready yet",
    "another action is in progress",
    "not enough mana",
    "not enough rage",
    "not enough energy",
    "not enough focus",
    "out of range",
    "too far away",
    "must be in front",
    "can't do that while moving",
    "ability is not ready",
}

local function IsShiftPaused()
    return IsShiftKeyDown and IsShiftKeyDown() and true or false
end

local function IsOwnedElsewhere(featureId)
    local S = ns.Suite or _G.ForeverSuite
    return (S and type(S.IsFeatureOwnedByOther) == "function" and S:IsFeatureOwnedByOther(featureId, "RlyehUI")) and true or false
end

-- 1 & 2: Auto-Sell Gray Junk & Auto-Repair
local function HandleMerchant()
    local cfg = ns.db and ns.db.qol
    if not (cfg and ns:IsModuleEnabled("QoL")) then return end

    if cfg.autoSellJunk and not IsOwnedElsewhere("merchant.autoSellGreys") and C_Container and C_Container.GetContainerNumSlots then
        local totalEarned = 0
        local soldCount = 0
        for bag = 0, 4 do
            local numSlots = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                local info = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
                if info and not info.hasNoValue and info.itemID and C_Item and C_Item.GetItemInfo then
                    local _, _, quality, _, _, _, _, _, _, _, sellPrice = C_Item.GetItemInfo(info.itemID)
                    if quality == 0 and sellPrice and sellPrice > 0 then
                        totalEarned = totalEarned + sellPrice * (info.stackCount or 1)
                        soldCount = soldCount + (info.stackCount or 1)
                        if C_Container.UseContainerItem then
                            pcall(C_Container.UseContainerItem, bag, slot)
                        end
                    end
                end
            end
        end
        if soldCount > 0 then
            ns:Print(string.format("Sacrificed %d gray relic(s) to the merchant for %s.", soldCount, ns.FormatMoney(totalEarned)))
        end
    end

    if cfg.autoRepair and not IsOwnedElsewhere("merchant.autoRepair") and CanMerchantRepair and CanMerchantRepair() and GetRepairAllCost and RepairAllItems then
        local cost, canRepair = GetRepairAllCost()
        cost = ns.SafeNumber(cost, 0)
        if canRepair and cost > 0 then
            local usedGuild = false
            if cfg.autoRepairGuild and IsInGuild and IsInGuild() and CanGuildBankRepair and CanGuildBankRepair() then
                local limit = GetGuildBankWithdrawMoney and ns.SafeNumber(GetGuildBankWithdrawMoney(), 0) or 0
                local bank = GetGuildBankMoney and ns.SafeNumber(GetGuildBankMoney(), 0) or 0
                if limit >= cost and bank >= cost then
                    RepairAllItems(true)
                    usedGuild = true
                end
            end
            if not usedGuild then
                local money = GetMoney and ns.SafeNumber(GetMoney(), 0) or 0
                if money >= cost then
                    RepairAllItems(false)
                else
                    ns:Print("Insufficient gold for full repair (" .. ns.FormatMoney(cost) .. ").")
                    return
                end
            end
            ns:Print(string.format("Repaired gear%s for %s.", usedGuild and " (Guild Funds)" or "", ns.FormatMoney(cost)))
            local S = ns.Suite or _G.ForeverSuite
            if S and type(S.Emit) == "function" then
                S:Emit("REPAIR_EXECUTED", { source = "RlyehUI", cost = cost, usedGuild = usedGuild, guildBank = usedGuild })
            end
        end
    end
end

-- 3: Fast Auto-Loot
local function HandleLoot()
    local cfg = ns.db and ns.db.qol
    if not (cfg and cfg.fastLoot and ns:IsModuleEnabled("QoL")) then return end
    if IsOwnedElsewhere("loot.fasterAutoLoot") then return end
    if IsShiftPaused() then return end
    if GetNumLootItems and LootSlot then
        local count = GetNumLootItems() or 0
        for i = count, 1, -1 do
            pcall(LootSlot, i)
        end
    end
end

-- 4: Auto Quest
local function HandleQuestEvent(event)
    local cfg = ns.db and ns.db.qol
    if not (cfg and cfg.autoQuest and ns:IsModuleEnabled("QoL")) then return end
    if IsOwnedElsewhere("quest.autoAutomation") then return end
    if IsShiftPaused() then return end
    local S = ns.Suite or _G.ForeverSuite
    if event == "QUEST_DETAIL" and AcceptQuest then
        local ctx = { source = "RlyehUI", cancel = false }
        if S and type(S.Emit) == "function" then
            S:Emit("BEFORE_AUTO_QUEST_DETAIL", ctx)
            if not ctx.cancel then
                S:Emit("BEFORE_AUTO_QUEST_ACCEPT", ctx)
            end
        end
        if not ctx.cancel then
            pcall(AcceptQuest)
        end
    elseif event == "QUEST_PROGRESS" and IsQuestCompletable and IsQuestCompletable() and CompleteQuest then
        local ctx = { source = "RlyehUI", cancel = false }
        if S and type(S.Emit) == "function" then
            S:Emit("BEFORE_AUTO_QUEST_PROGRESS", ctx)
        end
        if not ctx.cancel then
            pcall(CompleteQuest)
        end
    elseif event == "QUEST_COMPLETE" and GetQuestReward then
        local choices = GetNumQuestChoices and GetNumQuestChoices() or 0
        if choices <= 1 then
            local ctx = { source = "RlyehUI", cancel = false }
            if S and type(S.Emit) == "function" then
                S:Emit("BEFORE_AUTO_QUEST_COMPLETE", ctx)
            end
            if not ctx.cancel then
                pcall(GetQuestReward, choices == 1 and 1 or nil)
            end
        end
    end
end

-- 7: Train All Button
local function UpdateTrainAllButton()
    local cfg = ns.db and ns.db.qol
    if not (cfg and cfg.trainAllButton and ClassTrainerFrame and ns:IsModuleEnabled("QoL")) then
        if trainAllBtn then trainAllBtn:Hide() end
        return
    end
    if not trainAllBtn then
        trainAllBtn = ns.UI.CreateButton(ClassTrainerFrame, "Train All", 92, 22, function()
            if not (GetNumTrainerServices and GetTrainerServiceInfo and BuyTrainerService) then return end
            local n = GetNumTrainerServices() or 0
            local bought = 0
            for i = n, 1, -1 do
                local _, _, status = GetTrainerServiceInfo(i)
                if status == "available" then
                    pcall(BuyTrainerService, i)
                    bought = bought + 1
                end
            end
            if bought > 0 then
                ns:Print(string.format("Trained %d available ability/rank(s).", bought))
            end
        end)
        trainAllBtn:SetPoint("TOPRIGHT", ClassTrainerFrame, "TOPRIGHT", -34, -28)
    end
    trainAllBtn:Show()
end

-- 13: PaperDoll Item Level Overlays
local PAPERDOLL_SLOTS = {
    "CharacterHeadSlot", "CharacterNeckSlot", "CharacterShoulderSlot",
    "CharacterBackSlot", "CharacterChestSlot", "CharacterWristSlot",
    "CharacterHandsSlot", "CharacterWaistSlot", "CharacterLegsSlot",
    "CharacterFeetSlot", "CharacterFinger0Slot", "CharacterFinger1Slot",
    "CharacterTrinket0Slot", "CharacterTrinket1Slot", "CharacterMainHandSlot",
    "CharacterSecondaryHandSlot", "CharacterRangedSlot",
}

local paperDollLabels = setmetatable({}, { __mode = "k" })

local function UpdatePaperDollOverlays()
    local cfg = ns.db and ns.db.qol
    local show = cfg and cfg.itemLevelOverlay and ns:IsModuleEnabled("QoL")
    for idx, slotName in ipairs(PAPERDOLL_SLOTS) do
        local btn = _G[slotName]
        if btn then
            local fs = paperDollLabels[btn]
            if not fs then
                fs = btn:CreateFontString(nil, "OVERLAY")
                ns.UI.SetFont(fs, 10, "OUTLINE")
                fs:SetPoint("BOTTOMRIGHT", -2, 2)
                paperDollLabels[btn] = fs
            end
            if show and GetInventoryItemLink and C_Item and C_Item.GetDetailedItemLevelInfo then
                local slotId = btn:GetID() or idx
                local link = GetInventoryItemLink("player", slotId)
                local ilvl = link and ns.SafeNumber(C_Item.GetDetailedItemLevelInfo(link), nil)
                if ilvl and ilvl > 0 then
                    fs:SetText(tostring(ilvl))
                    fs:SetTextColor(0.96, 0.78, 0.30)
                    fs:Show()
                else
                    fs:Hide()
                end
            else
                fs:Hide()
            end
        end
    end
end

-- 14: Flight Path Timer
local function EnsureFlightFrame()
    if flightFrame then return flightFrame end
    local f = CreateFrame("Frame", "RlyehUI_FlightTimer", UIParent, "BackdropTemplate")
    f:SetSize(280, 28)
    f:SetClampedToScreen(true)
    ns.SkinFrame(f, { bgKey = "bg", borderKey = "border", borderStyle = "clean", ornaments = false })

    flightBar = CreateFrame("StatusBar", nil, f)
    flightBar:SetPoint("TOPLEFT", 3, -3)
    flightBar:SetPoint("BOTTOMRIGHT", -3, 3)
    flightBar:SetStatusBarTexture(ns.Theme:GetBarTexture())
    local ar, ag, ab = ns.Theme:GetColor("accent")
    flightBar:SetStatusBarColor(ar, ag, ab, 1)

    flightText = flightBar:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(flightText, 11, "OUTLINE")
    flightText:SetPoint("CENTER", 0, 0)

    f:Hide()
    flightFrame = f
    ns.Mover:Register("FlightTimer", "Flight Path Timer", f, nil, nil, "qol")
    return f
end

local function UpdateFlightTick()
    if not flightFrame then return end
    local onTaxi = UnitOnTaxi and ns.SafeBool(UnitOnTaxi("player"), false)
    if onTaxi then
        if not flightStart then
            flightStart = GetTime and GetTime() or 0
            flightRouteKey = flightPendingKey
            flightDuration = (flightRouteKey and ns.rootDB and ns.rootDB.flightTimes and ns.rootDB.flightTimes[flightRouteKey]) or nil
        end
        local elapsed = (GetTime and GetTime() or 0) - flightStart
        if flightDuration and flightDuration > 0 then
            local rem = math.max(0, flightDuration - elapsed)
            flightBar:SetMinMaxValues(0, flightDuration)
            flightBar:SetValue(math.min(flightDuration, elapsed))
            flightText:SetText(string.format("%s · %s left", flightRouteKey or "Flight", ns.FormatDuration(rem)))
        else
            flightBar:SetMinMaxValues(0, 1)
            flightBar:SetValue(1)
            flightText:SetText(string.format("%s · %s", flightRouteKey or "Aerial Transit", ns.FormatDuration(elapsed)))
        end
        flightFrame:Show()
    elseif flightStart then
        local total = (GetTime and GetTime() or 0) - flightStart
        if total > 4 and flightRouteKey and ns.rootDB and ns.rootDB.flightTimes then
            ns.rootDB.flightTimes[flightRouteKey] = math.floor(total + 0.5)
        end
        flightStart = nil
        flightDuration = nil
        flightRouteKey = nil
        flightFrame:Hide()
    end
end

-- 15: Out-of-Combat Reminder
local function UpdateReminder()
    if not reminderFrame then return end
    local cfg = ns.db and ns.db.qol
    if not (cfg and cfg.consumableReminder and ns:IsModuleEnabled("QoL")) then
        reminderFrame:Hide()
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        reminderFrame:Hide()
        return
    end
    local _, cls = UnitClass and UnitClass("player")
    cls = ns.SafeString(cls, "")
    local msg = nil
    if cls == "HUNTER" and UnitExists and not ns.SafeBool(UnitExists("pet"), false) then
        msg = "Reminder: Your Hunter Beast is not summoned!"
    end
    if msg then
        reminderText:SetText(msg)
        reminderFrame:Show()
    else
        reminderFrame:Hide()
    end
end

function QoL:Init()
    EnsureFlightFrame()

    reminderFrame = CreateFrame("Frame", "RlyehUI_BuffReminder", UIParent, "BackdropTemplate")
    reminderFrame:SetSize(300, 26)
    ns.SkinFrame(reminderFrame, { bgKey = "card", borderKey = "warning", borderStyle = "clean", ornaments = false })
    reminderText = reminderFrame:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(reminderText, 11, "OUTLINE")
    reminderText:SetPoint("CENTER", 0, 0)
    local wr, wg, wb = ns.Theme:GetColor("warning")
    reminderText:SetTextColor(wr, wg, wb)
    reminderFrame:Hide()
    ns.Mover:Register("BuffReminder", "OOC Reminder Banner", reminderFrame, nil, nil, "qol")

    if not taxiHooked and hooksecurefunc and TakeTaxiNode then
        hooksecurefunc("TakeTaxiNode", function(slot)
            if TaxiNodeName and NumTaxiNodes then
                local origName = nil
                local n = NumTaxiNodes() or 0
                for i = 1, n do
                    if TaxiNodeGetType and TaxiNodeGetType(i) == "CURRENT" then
                        origName = TaxiNodeName(i)
                        break
                    end
                end
                local destName = TaxiNodeName(slot)
                if origName and destName then
                    flightPendingKey = tostring(origName) .. " -> " .. tostring(destName)
                end
            end
        end)
        taxiHooked = true
    end

    if not errorHooked and UIErrorsFrame and UIErrorsFrame.AddMessage then
        local origErr = UIErrorsFrame.AddMessage
        UIErrorsFrame.AddMessage = function(self, text, r, g, b, ...)
            if ns.db and ns.db.qol and ns.db.qol.quietErrors and ns:IsModuleEnabled("QoL") and type(text) == "string" and not ns.IsSecret(text) then
                local lower = text:lower()
                for _, pat in ipairs(QUIET_PATTERNS) do
                    if lower:find(pat, 1, true) then
                        return
                    end
                end
            end
            return origErr(self, text, r, g, b, ...)
        end
        errorHooked = true
    end
end

function QoL:Enable()
    ns:RegisterEvent("MERCHANT_SHOW", HandleMerchant)
    ns:RegisterEvent("LOOT_READY", HandleLoot)
    ns:RegisterEvent("QUEST_DETAIL", function() HandleQuestEvent("QUEST_DETAIL") end)
    ns:RegisterEvent("QUEST_PROGRESS", function() HandleQuestEvent("QUEST_PROGRESS") end)
    ns:RegisterEvent("QUEST_COMPLETE", function() HandleQuestEvent("QUEST_COMPLETE") end)
    ns:RegisterEvent("TRAINER_SHOW", UpdateTrainAllButton)
    ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", UpdatePaperDollOverlays)
    ns:RegisterEvent("UNIT_PET", UpdateReminder)
    ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        UpdatePaperDollOverlays()
        UpdateReminder()
    end)

    ns:RegisterEvent("CINEMATIC_START", function()
        if ns.db and ns.db.qol and ns.db.qol.skipCinematics and ns:IsModuleEnabled("QoL") and not IsShiftPaused() then
            if StopCinematic then pcall(StopCinematic) end
        end
    end)
    ns:RegisterEvent("PLAY_MOVIE", function()
        if ns.db and ns.db.qol and ns.db.qol.skipCinematics and ns:IsModuleEnabled("QoL") and not IsShiftPaused() then
            if MovieFrame and MovieFrame.StopMovie then pcall(function() MovieFrame:StopMovie() end) end
        end
    end)
    ns:RegisterEvent("DELETE_ITEM_CONFIRM", function()
        if ns.db and ns.db.qol and ns.db.qol.autoFillDelete and ns:IsModuleEnabled("QoL") then
            if StaticPopup1EditBox and StaticPopup1EditBox.SetText then
                StaticPopup1EditBox:SetText(DELETE_ITEM_CONFIRM_STRING or "DELETE")
            end
        end
    end)
    ns:RegisterEvent("PARTY_INVITE_REQUEST", function(_, inviter)
        if not (ns.db and ns.db.qol and ns.db.qol.autoAcceptFriendsGuild and ns:IsModuleEnabled("QoL")) then return end
        if IsOwnedElsewhere("social.autoAcceptGroupInvite") then return end
        local safeInv = ns.SafeString(inviter, nil)
        if not safeInv then return end
        local okAccept = false
        if C_FriendList and C_FriendList.IsFriend then
            okAccept = ns.SafeBool(C_FriendList.IsFriend(safeInv), false)
        end
        if not okAccept and IsGuildMember and GetNumGuildMembers then
            -- Simple safe guild roster check
            for i = 1, (GetNumGuildMembers() or 0) do
                local gName = GetGuildRosterInfo and GetGuildRosterInfo(i)
                if gName and gName:match("^[^%-]+") == safeInv:match("^[^%-]+") then
                    okAccept = true
                    break
                end
            end
        end
        if okAccept and AcceptGroup then
            pcall(AcceptGroup)
            if StaticPopup_Hide then pcall(StaticPopup_Hide, "PARTY_INVITE") end
        end
    end)
    ns:RegisterEvent("DUEL_REQUESTED", function(_, challenger)
        if ns.db and ns.db.qol and ns.db.qol.autoDeclineDuels and ns:IsModuleEnabled("QoL") and CancelDuel then
            pcall(CancelDuel)
            if StaticPopup_Hide then pcall(StaticPopup_Hide, "DUEL_REQUESTED") end
            ns:Print("Auto-declined duel from " .. ns.SafeString(challenger, "stranger") .. ".")
        end
    end)
    ns:RegisterEvent("PLAYER_DEAD", function()
        if ns.db and ns.db.qol and ns.db.qol.autoReleaseBG and ns:IsModuleEnabled("QoL") then
            local inBG = UnitInBattleground and ns.SafeBool(UnitInBattleground("player"), false)
            local hasSS = C_DeathInfo and C_DeathInfo.GetSelfResurrectOptions and #(C_DeathInfo.GetSelfResurrectOptions() or {}) > 0
            if inBG and not hasSS and RepopMe then
                pcall(RepopMe)
            end
        end
    end)
    ns:RegisterEvent("PLAYER_LEVEL_UP", function(_, lvl)
        if ns.db and ns.db.general and ns.db.general.lovecraftFlavor then
            ns:Print(string.format("The Elder Ones take notice of your ascension to Level %s.", tostring(lvl)))
        end
    end)

    if C_Timer and C_Timer.NewTicker and not flightTicker then
        flightTicker = C_Timer.NewTicker(0.25, UpdateFlightTick)
    end
end

function QoL:Disable()
    if flightTicker and flightTicker.Cancel then
        flightTicker:Cancel()
        flightTicker = nil
    end
    if flightFrame then flightFrame:Hide() end
    if reminderFrame then reminderFrame:Hide() end
    if trainAllBtn then trainAllBtn:Hide() end
    UpdatePaperDollOverlays()
    if ns.SuiteHost and type(ns.SuiteHost.SyncClaims) == "function" then
        ns.SuiteHost:SyncClaims()
    end
end

function QoL:Apply()
    local cfg = ns.db and ns.db.qol
    if not cfg then return end
    if flightFrame then
        ns.RestyleFrame(flightFrame)
        flightBar:SetStatusBarTexture(ns.Theme:GetBarTexture())
    end
    if reminderFrame then
        ns.RestyleFrame(reminderFrame)
    end
    if cfg.maxCameraZoom and SetCVar then
        ns.DeferCombat("QoL_CamZoom", function()
            pcall(SetCVar, "cameraDistanceMaxZoomFactor", tostring(cfg.cameraZoomFactor or 2.6))
        end)
    end
    UpdatePaperDollOverlays()
    UpdateReminder()
    if ns.SuiteHost and type(ns.SuiteHost.SyncClaims) == "function" then
        ns.SuiteHost:SyncClaims()
    end
end

ns:RegisterModule("QoL", {
    title = "Quality of Life Suite",
    desc = "16+ toggleable conveniences: Auto-Sell/Repair, Fast Loot, Train All, Flight Timer, Item Level badges, Quiet Errors & more.",
    order = 75,
    defaultEnabled = true,
}, QoL)
