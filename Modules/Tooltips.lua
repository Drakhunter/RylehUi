local addonName, ns = ...

local TT = {}
ns.Tooltips = TT

local anchorFrame = nil
local hookRegistered = false
local anchorHooked = false

local ALLOWED_TOOLTIPS = {
    GameTooltip = true,
    ItemRefTooltip = true,
    ShoppingTooltip1 = true,
    ShoppingTooltip2 = true,
}

local function IsAllowedTooltip(tt)
    if not tt then return false end
    local name = tt.GetName and tt:GetName()
    return name and ALLOWED_TOOLTIPS[name] or false
end

local function IsOwnedElsewhere(featureId)
    local S = ns.Suite or _G.ForeverSuite
    return (S and type(S.IsFeatureOwnedByOther) == "function" and S:IsFeatureOwnedByOther(featureId, "RlyehUI")) and true or false
end

local function StyleTooltip(tt)
    if not tt or (tt.IsForbidden and tt:IsForbidden()) or not IsAllowedTooltip(tt) then return end
    local cfg = ns.db and ns.db.tooltips
    if cfg and cfg.skinTooltips and ns:IsModuleEnabled("Tooltips") then
        ns.SkinBlizzardFrame(tt, { bgKey = "bg", borderKey = "border", borderStyle = "clean", ornaments = false })
    else
        ns.SetBlizzardSkinVisible(tt, false)
    end
end

local function OnUnitPostCall(tt, data)
    if not ns:IsModuleEnabled("Tooltips") or not tt or (tt.IsForbidden and tt:IsForbidden()) or not IsAllowedTooltip(tt) then return end
    local cfg = ns.db and ns.db.tooltips
    if not cfg then return end

    if cfg.hideInCombat and InCombatLockdown and InCombatLockdown() then
        if not (cfg.shiftOverrideCombat and IsShiftKeyDown and IsShiftKeyDown()) then
            tt:Hide()
            return
        end
    end

    local unit = nil
    if TooltipUtil and TooltipUtil.GetDisplayedUnit then
        local _, u = TooltipUtil.GetDisplayedUnit(tt)
        unit = u
    elseif tt.GetUnit then
        local _, u = tt:GetUnit()
        unit = u
    end
    if not unit then return end

    if cfg.showGuildRank and GetGuildInfo then
        local gName, gRank = GetGuildInfo(unit)
        gName = ns.SafeString(gName, nil)
        gRank = ns.SafeString(gRank, nil)
        if gName then
            local ar, ag, ab = ns.Theme:GetColor("accent")
            tt:AddLine(string.format("<%s> (%s)", gName, gRank or "Member"), ar, ag, ab)
        end
    end

    if cfg.showTargetOfTarget and UnitExists then
        local tUnit = unit .. "target"
        local hasT = ns.SafeBool(UnitExists(tUnit), false)
        if hasT then
            local tName = UnitName and UnitName(tUnit)
            if tName ~= nil then
                if ns.IsSecret(tName) then
                    tt:AddLine("Targeting: [Sealed]", 0.95, 0.45, 0.45)
                else
                    local tr, tg, tb = ns.GetReactionColor(tUnit)
                    tt:AddDoubleLine("Targeting:", tostring(tName), 0.70, 0.75, 0.80, tr, tg, tb)
                end
            end
        end
    end

    StyleTooltip(tt)
end

local function OnItemPostCall(tt, data)
    if not ns:IsModuleEnabled("Tooltips") or not tt or (tt.IsForbidden and tt:IsForbidden()) or not IsAllowedTooltip(tt) then return end
    local cfg = ns.db and ns.db.tooltips
    if not cfg then return end

    local itemLink, itemID = nil, nil
    if TooltipUtil and TooltipUtil.GetDisplayedItem then
        local _, link, id = TooltipUtil.GetDisplayedItem(tt)
        itemLink = link
        itemID = id
    elseif data then
        itemID = data.id
    end
    if not itemID and itemLink and C_Item and C_Item.GetItemInfoInstant then
        itemID = C_Item.GetItemInfoInstant(itemLink)
    end
    itemID = ns.SafeNumber(itemID, nil)
    if not itemID then return end

    local lookup = itemLink or itemID
    if cfg.showItemLevel and C_Item and C_Item.GetDetailedItemLevelInfo then
        local ilvl = ns.SafeNumber(C_Item.GetDetailedItemLevelInfo(lookup), nil)
        if ilvl and ilvl > 0 then
            tt:AddDoubleLine("Item Level:", tostring(ilvl), 0.65, 0.72, 0.78, 0.96, 0.75, 0.28)
        end
    end

    if cfg.showBagCount and not IsOwnedElsewhere("tooltip.altInventory") and C_Item and C_Item.GetItemCount then
        local bags = ns.SafeNumber(C_Item.GetItemCount(itemID, false), 0)
        local total = ns.SafeNumber(C_Item.GetItemCount(itemID, true), bags)
        if total > 0 then
            tt:AddDoubleLine("Owned:", string.format("%d (Bank: %d)", bags, math.max(0, total - bags)), 0.65, 0.72, 0.78, 0.85, 0.92, 0.95)
        end
    end

    if cfg.showVendorPrice and not IsOwnedElsewhere("tooltip.vendorPrice") and C_Item and C_Item.GetItemInfo then
        local _, _, _, _, _, _, _, _, _, _, sellPrice = C_Item.GetItemInfo(lookup)
        sellPrice = ns.SafeNumber(sellPrice, nil)
        if sellPrice and sellPrice > 0 then
            tt:AddDoubleLine("Vendor Value:", ns.FormatMoney(sellPrice), 0.65, 0.72, 0.78, 1, 1, 1)
        end
    end

    if cfg.showItemID then
        tt:AddDoubleLine("Item ID:", tostring(itemID), 0.50, 0.58, 0.65, 0.18, 0.83, 0.75)
    end

    StyleTooltip(tt)
end

local function OnSpellPostCall(tt, data)
    if not ns:IsModuleEnabled("Tooltips") or not tt or (tt.IsForbidden and tt:IsForbidden()) or not IsAllowedTooltip(tt) then return end
    local cfg = ns.db and ns.db.tooltips
    if not cfg then return end

    local spellID = nil
    if TooltipUtil and TooltipUtil.GetDisplayedSpell then
        local _, id = TooltipUtil.GetDisplayedSpell(tt)
        spellID = id
    elseif data then
        spellID = data.id
    end
    spellID = ns.SafeNumber(spellID, nil)
    if not spellID then return end

    if cfg.showSpellID then
        tt:AddDoubleLine("Spell ID:", tostring(spellID), 0.50, 0.58, 0.65, 0.18, 0.83, 0.75)
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        if info and not ns.IsSecret(info.castTime) and info.castTime and info.castTime > 0 then
            tt:AddDoubleLine("Cast Time:", string.format("%.2fs", info.castTime / 1000), 0.65, 0.72, 0.78, 0.85, 0.92, 0.95)
        end
    end
    StyleTooltip(tt)
end

function TT:Init()
    anchorFrame = CreateFrame("Frame", "RlyehUI_TooltipAnchor", UIParent)
    anchorFrame:SetSize(180, 28)
    ns.Mover:Register("TooltipAnchor", "Tooltip Anchor", anchorFrame, nil, nil, "tooltips")

    if not hookRegistered and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        if Enum.TooltipDataType.Unit then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnUnitPostCall)
        end
        if Enum.TooltipDataType.Item then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemPostCall)
        end
        if Enum.TooltipDataType.Spell then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, OnSpellPostCall)
        end
        hookRegistered = true
    end

    if not anchorHooked and hooksecurefunc and GameTooltip_SetDefaultAnchor then
        hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip, parent)
            if not ns:IsModuleEnabled("Tooltips") or not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) or not IsAllowedTooltip(tooltip) or not anchorFrame then return end
            local cfg = ns.db and ns.db.tooltips
            if not cfg then return end
            tooltip:ClearAllPoints()
            if cfg.cursorAnchor then
                tooltip:SetOwner(parent, "ANCHOR_CURSOR")
            else
                tooltip:SetPoint("BOTTOMRIGHT", anchorFrame, "BOTTOMRIGHT", 0, 0)
            end
        end)
        anchorHooked = true
    end
end

function TT:Enable()
end

function TT:Disable()
    for name in pairs(ALLOWED_TOOLTIPS) do
        local tt = _G[name]
        if tt then ns.SetBlizzardSkinVisible(tt, false) end
    end
    if ns.SuiteHost and type(ns.SuiteHost.SyncClaims) == "function" then
        ns.SuiteHost:SyncClaims()
    end
end

function TT:Apply()
    for name in pairs(ALLOWED_TOOLTIPS) do
        local tt = _G[name]
        if tt then StyleTooltip(tt) end
    end
    if ns.SuiteHost and type(ns.SuiteHost.SyncClaims) == "function" then
        ns.SuiteHost:SyncClaims()
    end
end

ns:RegisterModule("Tooltips", {
    title = "Eldritch Tooltips",
    desc = "TooltipDataProcessor post-calls with Item Level, Bag/Bank counts, Vendor Value, Spell ID, Guild Rank, Target-of-Target & Anchor.",
    order = 60,
    defaultEnabled = true,
}, TT)
