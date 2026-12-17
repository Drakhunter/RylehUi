local addonName, ns = ...

function ns.DeepCopy(src)
    if type(src) ~= "table" then return src end
    local copy = {}
    for k, v in pairs(src) do
        copy[k] = ns.DeepCopy(v)
    end
    return copy
end

function ns.MergeDefaults(dst, src)
    if type(dst) ~= "table" then dst = {} end
    if type(src) ~= "table" then return dst end
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then
                dst[k] = ns.DeepCopy(v)
            else
                ns.MergeDefaults(dst[k], v)
            end
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

ns.Defaults = {
    modules = {
        UnitFrames = true,
        CastBars = true,
        ActionBars = true,
        Minimap = true,
        DataBars = true,
        InfoHub = true,
        Tooltips = true,
        Chat = true,
        XPBar = true,
        QoL = true,
        BlizzardSkin = true,
        ConfigUI = true,
    },
    theme = {
        preset = "rlyeh",
        barTexture = "abyssal",
        borderStyle = "eldritch",
        ornaments = true,
        font = "friz",
        fontScale = 1.0,
        customColors = {},
    },
    general = {
        loginBanner = true,
        uiScaleOverride = 0, -- 0 = use client scale
        gridSize = 32,
        snapEnabled = true,
        snapThreshold = 10,
        lovecraftFlavor = false,
        suiteSkinning = true,
    },
    movers = {
        PlayerFrame = { point = "CENTER", relPoint = "CENTER", x = -230, y = -165, scale = 1.0, anchorTo = "UIParent" },
        TargetFrame = { point = "CENTER", relPoint = "CENTER", x = 230, y = -165, scale = 1.0, anchorTo = "UIParent" },
        TargetTargetFrame = { point = "CENTER", relPoint = "CENTER", x = 395, y = -165, scale = 1.0, anchorTo = "UIParent" },
        PetFrame = { point = "CENTER", relPoint = "CENTER", x = -395, y = -165, scale = 1.0, anchorTo = "UIParent" },
        FocusFrame = { point = "CENTER", relPoint = "CENTER", x = -395, y = -65, scale = 1.0, anchorTo = "UIParent" },
        PlayerCastBar = { point = "CENTER", relPoint = "CENTER", x = 0, y = -206, scale = 1.0, anchorTo = "UIParent" },
        TargetCastBar = { point = "CENTER", relPoint = "CENTER", x = 0, y = -110, scale = 1.0, anchorTo = "UIParent" },
        FocusCastBar = { point = "CENTER", relPoint = "CENTER", x = -395, y = -105, scale = 1.0, anchorTo = "UIParent" },
        Minimap = { point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -14, y = -34, scale = 1.0, anchorTo = "UIParent" },
        TopDataBar = { point = "TOP", relPoint = "TOP", x = 0, y = -2, scale = 1.0, anchorTo = "UIParent" },
        BottomDataBar = { point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 2, scale = 1.0, anchorTo = "UIParent" },
        XPBar = { point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 26, scale = 1.0, anchorTo = "UIParent" },
        TooltipAnchor = { point = "BOTTOMRIGHT", relPoint = "BOTTOMRIGHT", x = -18, y = 110, scale = 1.0, anchorTo = "UIParent" },
        FlightTimer = { point = "TOP", relPoint = "TOP", x = 0, y = -86, scale = 1.0, anchorTo = "UIParent" },
        BuffReminder = { point = "TOP", relPoint = "TOP", x = 0, y = -132, scale = 1.0, anchorTo = "UIParent" },
    },
    unitFrames = {
        hideBlizzardFrames = true,
        colorByClass = true,
        colorByReaction = true,
        showPortraits = true,
        showClassResources = true,
        showThreatGlow = true,
        showCombatEye = true,
        combatEyeOnlyPlayerTarget = true,
        showPetHappiness = true,
        fadeMode = "always", -- always, combat, target, mouseover
        fadeAlpha = 0.35,
        sanityVignette = false,
        sanityVignetteAlpha = 0.45,
        showAuras = true,
        showAuraTimerBar = true,
        colorDebuffsByType = true,
        onlyPlayerDebuffs = false,
        player = { enabled = true, width = 228, height = 56, powerHeight = 12, textMode = "curmaxpct", showName = true, showLevel = true, showDebuffs = true, showBuffs = false, maxDebuffs = 8, maxBuffs = 8, auraSize = 22 },
        target = { enabled = true, width = 228, height = 56, powerHeight = 12, textMode = "curpct", showName = true, showLevel = true, showDebuffs = true, showBuffs = true, maxDebuffs = 16, maxBuffs = 8, auraSize = 22 },
        targettarget = { enabled = true, width = 124, height = 34, powerHeight = 6, textMode = "pct", showName = true, showLevel = false, showDebuffs = true, showBuffs = false, maxDebuffs = 5, maxBuffs = 0, auraSize = 18 },
        pet = { enabled = true, width = 124, height = 36, powerHeight = 6, textMode = "curpct", showName = true, showLevel = false, showDebuffs = true, showBuffs = false, maxDebuffs = 5, maxBuffs = 0, auraSize = 18 },
        focus = { enabled = true, width = 172, height = 42, powerHeight = 8, textMode = "curpct", showName = true, showLevel = true, showDebuffs = true, showBuffs = true, maxDebuffs = 8, maxBuffs = 6, auraSize = 20 },
    },
    castBars = {
        hideBlizzardPlayerCast = true,
        hideBlizzardTargetCast = true,
        hideBlizzardFocusCast = true,
        showIcon = true,
        showTimer = true,
        showSpark = true,
        showUninterruptibleShield = true,
        showLatency = true,
        player = { enabled = true, width = 260, height = 22 },
        target = { enabled = true, width = 240, height = 20 },
        focus = { enabled = true, width = 172, height = 16 },
    },
    actionBars = {
        skinBlizzardBars = true,
        hideGryphons = true,
        hideBlizzardXP = true,
        optimizeLayout = true,
        tuckMicroAndBags = true,
        fadeMicroAndBags = true,
        barScale = 0.86,
        barSpacing = 4,
        cleanHotkeys = true,
        showMacroNames = false,
        fadeOutOfCombat = false,
        oocAlpha = 0.40,
        buttonPadding = 2,
    },
    minimap = {
        shape = "square", -- square, circle
        size = 168,
        hideBlizzardChrome = true,
        showTrackingIcon = true,
        showMailIcon = true,
        showHeader = true,
        showCoords = true,
        showClock = true,
        mouseWheelZoom = true,
        buttonDrawer = true,
        drawerOpen = false,
    },
    dataBars = {
        topBar = {
            enabled = true,
            height = 22,
            width = 0, -- 0 = full width
            opacity = 0.92,
            slotCount = 7,
            slots = { "zone", "coords", "ruleset", "hub", "stats", "perf", "clock" },
        },
        bottomBar = {
            enabled = true,
            height = 22,
            width = 0,
            opacity = 0.92,
            slotCount = 7,
            slots = { "gold", "bags", "durability", "xprep", "professions", "session", "social" },
        },
    },
    infoHub = {
        width = 760,
        height = 500,
        activeTab = "character",
    },
    tooltips = {
        skinTooltips = true,
        cursorAnchor = false,
        hideInCombat = false,
        shiftOverrideCombat = true,
        showTargetOfTarget = true,
        showGuildRank = true,
        showItemLevel = true,
        showItemID = true,
        showVendorPrice = true,
        showBagCount = true,
        showSpellID = true,
    },
    chat = {
        skinChat = true,
        shortChannels = true,
        timestamps = false,
        timestampColor = "64748b",
        editBoxTop = false,
        editBoxAlpha = 0.92,
        mouseWheelScroll = true,
        urlDetect = true,
        showCopyButton = true,
    },
    xpBar = {
        enabled = true,
        width = 460,
        height = 12,
        showRested = true,
        showReputation = true,
        showTextOnHover = false,
    },
    qol = {
        autoSellJunk = true,
        autoRepair = true,
        autoRepairGuild = false,
        fastLoot = true,
        autoQuest = false,
        skipCinematics = true,
        autoFillDelete = true,
        trainAllButton = true,
        autoAcceptFriendsGuild = false,
        autoDeclineDuels = false,
        quietErrors = true,
        maxCameraZoom = true,
        cameraZoomFactor = 2.6,
        autoReleaseBG = false,
        itemLevelOverlay = true,
        flightTimer = true,
        consumableReminder = true,
    },
    blizzardSkin = {
        skinGameMenu = true,
        skinPopups = true,
        skinReadyCheck = true,
        addMenuButton = true,
    },
}

ns.LayoutPresets = {
    balanced = {
        name = "Balanced Mythos",
        desc = "Centered combat HUD with Top/Bottom Info DataBars, flanking Player/Target frames, and square Minimap.",
        patch = {
            movers = {
                PlayerFrame = { point = "CENTER", relPoint = "CENTER", x = -230, y = -165, scale = 1.0, anchorTo = "UIParent" },
                TargetFrame = { point = "CENTER", relPoint = "CENTER", x = 230, y = -165, scale = 1.0, anchorTo = "UIParent" },
                TargetTargetFrame = { point = "CENTER", relPoint = "CENTER", x = 395, y = -165, scale = 1.0, anchorTo = "UIParent" },
                PetFrame = { point = "CENTER", relPoint = "CENTER", x = -395, y = -165, scale = 1.0, anchorTo = "UIParent" },
                PlayerCastBar = { point = "CENTER", relPoint = "CENTER", x = 0, y = -225, scale = 1.0, anchorTo = "UIParent" },
                TargetCastBar = { point = "CENTER", relPoint = "CENTER", x = 0, y = -110, scale = 1.0, anchorTo = "UIParent" },
                Minimap = { point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -14, y = -34, scale = 1.0, anchorTo = "UIParent" },
                XPBar = { point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 26, scale = 1.0, anchorTo = "UIParent" },
            },
            minimap = { shape = "square", size = 168 },
            unitFrames = { fadeMode = "always", showPortraits = true },
            actionBars = { fadeOutOfCombat = false },
        },
    },
    minimalist_raid = {
        name = "Minimalist Raid",
        desc = "Low-profile unit frames lowered for boss visibility, faded OOC action bars, compact minimap.",
        patch = {
            movers = {
                PlayerFrame = { point = "CENTER", relPoint = "CENTER", x = -195, y = -215, scale = 0.92, anchorTo = "UIParent" },
                TargetFrame = { point = "CENTER", relPoint = "CENTER", x = 195, y = -215, scale = 0.92, anchorTo = "UIParent" },
                TargetTargetFrame = { point = "CENTER", relPoint = "CENTER", x = 345, y = -215, scale = 0.88, anchorTo = "UIParent" },
                PetFrame = { point = "CENTER", relPoint = "CENTER", x = -345, y = -215, scale = 0.88, anchorTo = "UIParent" },
                PlayerCastBar = { point = "CENTER", relPoint = "CENTER", x = 0, y = -265, scale = 0.95, anchorTo = "UIParent" },
                TargetCastBar = { point = "CENTER", relPoint = "CENTER", x = 0, y = -150, scale = 0.95, anchorTo = "UIParent" },
                Minimap = { point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -10, y = -30, scale = 0.90, anchorTo = "UIParent" },
                XPBar = { point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 24, scale = 0.90, anchorTo = "UIParent" },
            },
            minimap = { shape = "square", size = 148 },
            unitFrames = { fadeMode = "combat", showPortraits = false },
            actionBars = { fadeOutOfCombat = true, oocAlpha = 0.25 },
        },
    },
    classic_inspired = {
        name = "Classic Sunken Temple",
        desc = "Traditional upper-left Player/Target placement with circular Elder Minimap ring and full portraits.",
        patch = {
            movers = {
                PlayerFrame = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 24, y = -42, scale = 1.0, anchorTo = "UIParent" },
                TargetFrame = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 276, y = -42, scale = 1.0, anchorTo = "UIParent" },
                TargetTargetFrame = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 516, y = -42, scale = 0.95, anchorTo = "UIParent" },
                PetFrame = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 24, y = -112, scale = 0.95, anchorTo = "UIParent" },
                PlayerCastBar = { point = "CENTER", relPoint = "CENTER", x = 0, y = -205, scale = 1.0, anchorTo = "UIParent" },
                TargetCastBar = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 276, y = -112, scale = 0.95, anchorTo = "UIParent" },
                Minimap = { point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -18, y = -38, scale = 1.0, anchorTo = "UIParent" },
                XPBar = { point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 26, scale = 1.0, anchorTo = "UIParent" },
            },
            minimap = { shape = "circle", size = 166 },
            unitFrames = { fadeMode = "always", showPortraits = true },
            actionBars = { fadeOutOfCombat = false },
        },
    },
    streamer_wide = {
        name = "Ultrawide Command",
        desc = "Wide center breathing room with prominent castbars, Sanity Vignette enabled, and crisp corner framing.",
        patch = {
            movers = {
                PlayerFrame = { point = "CENTER", relPoint = "CENTER", x = -280, y = -185, scale = 1.05, anchorTo = "UIParent" },
                TargetFrame = { point = "CENTER", relPoint = "CENTER", x = 280, y = -185, scale = 1.05, anchorTo = "UIParent" },
                TargetTargetFrame = { point = "CENTER", relPoint = "CENTER", x = 455, y = -185, scale = 1.0, anchorTo = "UIParent" },
                PetFrame = { point = "CENTER", relPoint = "CENTER", x = -455, y = -185, scale = 1.0, anchorTo = "UIParent" },
                PlayerCastBar = { point = "CENTER", relPoint = "CENTER", x = 0, y = -245, scale = 1.05, anchorTo = "UIParent" },
                TargetCastBar = { point = "CENTER", relPoint = "CENTER", x = 0, y = -95, scale = 1.05, anchorTo = "UIParent" },
                Minimap = { point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -20, y = -36, scale = 1.05, anchorTo = "UIParent" },
                XPBar = { point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 28, scale = 1.05, anchorTo = "UIParent" },
            },
            minimap = { shape = "square", size = 180 },
            unitFrames = { fadeMode = "always", showPortraits = true, sanityVignette = true },
            actionBars = { fadeOutOfCombat = false },
        },
    },
}
