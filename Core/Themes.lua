local addonName, ns = ...

local Theme = {}
ns.Theme = Theme

Theme.ORDER = { "rlyeh", "carcosa", "nyarlathotep", "innsmouth", "azathoth" }

Theme.PRESETS = {
    rlyeh = {
        name = "Sunken R'lyeh",
        subtitle = "Abyssal Obsidian & Bioluminescent Teal",
        bg = { 0.031, 0.047, 0.059, 0.94 },
        card = { 0.055, 0.082, 0.102, 0.96 },
        panel = { 0.024, 0.035, 0.045, 0.92 },
        border = { 0.176, 0.831, 0.749, 0.85 },
        borderMuted = { 0.118, 0.251, 0.243, 0.90 },
        accent = { 0.176, 0.831, 0.749, 1.0 },
        accentSoft = { 0.082, 0.369, 0.341, 0.45 },
        text = { 0.886, 0.941, 0.945, 1.0 },
        muted = { 0.502, 0.627, 0.651, 1.0 },
        danger = { 0.957, 0.247, 0.369, 1.0 },
        warning = { 0.961, 0.620, 0.043, 1.0 },
        success = { 0.204, 0.827, 0.600, 1.0 },
        mana = { 0.220, 0.650, 0.945, 1.0 },
        barTexture = "abyssal",
        ornaments = true,
        borderStyle = "eldritch",
    },
    carcosa = {
        name = "Yellow Sign of Carcosa",
        subtitle = "Imperial Parchment Gold & Ink Slate",
        bg = { 0.063, 0.051, 0.035, 0.94 },
        card = { 0.098, 0.078, 0.051, 0.96 },
        panel = { 0.047, 0.035, 0.024, 0.92 },
        border = { 0.851, 0.667, 0.290, 0.88 },
        borderMuted = { 0.333, 0.255, 0.133, 0.90 },
        accent = { 0.961, 0.749, 0.286, 1.0 },
        accentSoft = { 0.471, 0.345, 0.110, 0.45 },
        text = { 0.965, 0.922, 0.835, 1.0 },
        muted = { 0.659, 0.592, 0.486, 1.0 },
        danger = { 0.886, 0.267, 0.267, 1.0 },
        warning = { 0.984, 0.573, 0.235, 1.0 },
        success = { 0.518, 0.800, 0.086, 1.0 },
        mana = { 0.353, 0.678, 0.922, 1.0 },
        barTexture = "carcosa",
        ornaments = true,
        borderStyle = "eldritch",
    },
    nyarlathotep = {
        name = "Crawling Chaos",
        subtitle = "Nyarlathotep Void & Crimson Sigil",
        bg = { 0.047, 0.027, 0.039, 0.95 },
        card = { 0.082, 0.043, 0.067, 0.96 },
        panel = { 0.035, 0.020, 0.031, 0.93 },
        border = { 0.882, 0.212, 0.337, 0.88 },
        borderMuted = { 0.345, 0.110, 0.173, 0.90 },
        accent = { 0.957, 0.247, 0.369, 1.0 },
        accentSoft = { 0.478, 0.102, 0.184, 0.48 },
        text = { 0.969, 0.906, 0.925, 1.0 },
        muted = { 0.635, 0.478, 0.533, 1.0 },
        danger = { 0.992, 0.333, 0.247, 1.0 },
        warning = { 0.961, 0.620, 0.043, 1.0 },
        success = { 0.204, 0.827, 0.600, 1.0 },
        mana = { 0.545, 0.427, 0.945, 1.0 },
        barTexture = "void",
        ornaments = true,
        borderStyle = "glow",
    },
    innsmouth = {
        name = "Deep Innsmouth",
        subtitle = "Trench Fog & Phosphorescent Seafoam",
        bg = { 0.039, 0.063, 0.063, 0.94 },
        card = { 0.067, 0.102, 0.102, 0.96 },
        panel = { 0.027, 0.047, 0.047, 0.92 },
        border = { 0.396, 0.875, 0.569, 0.85 },
        borderMuted = { 0.149, 0.290, 0.239, 0.90 },
        accent = { 0.396, 0.875, 0.569, 1.0 },
        accentSoft = { 0.118, 0.388, 0.251, 0.45 },
        text = { 0.906, 0.957, 0.929, 1.0 },
        muted = { 0.518, 0.659, 0.592, 1.0 },
        danger = { 0.957, 0.349, 0.369, 1.0 },
        warning = { 0.918, 0.702, 0.031, 1.0 },
        success = { 0.290, 0.871, 0.502, 1.0 },
        mana = { 0.239, 0.722, 0.898, 1.0 },
        barTexture = "abyssal",
        ornaments = true,
        borderStyle = "clean",
    },
    azathoth = {
        name = "Dreamlands of Azathoth",
        subtitle = "Astral Indigo & Eldritch Amethyst",
        bg = { 0.047, 0.039, 0.086, 0.94 },
        card = { 0.075, 0.063, 0.137, 0.96 },
        panel = { 0.031, 0.027, 0.063, 0.92 },
        border = { 0.655, 0.545, 0.980, 0.86 },
        borderMuted = { 0.239, 0.184, 0.412, 0.90 },
        accent = { 0.655, 0.545, 0.980, 1.0 },
        accentSoft = { 0.298, 0.196, 0.576, 0.46 },
        text = { 0.933, 0.918, 0.988, 1.0 },
        muted = { 0.569, 0.537, 0.725, 1.0 },
        danger = { 0.969, 0.286, 0.443, 1.0 },
        warning = { 0.961, 0.620, 0.043, 1.0 },
        success = { 0.204, 0.827, 0.600, 1.0 },
        mana = { 0.329, 0.710, 0.988, 1.0 },
        barTexture = "void",
        ornaments = true,
        borderStyle = "eldritch",
    },
}

Theme.BAR_TEXTURES = {
    abyssal = { name = "Abyssal Tide", path = function() return ns.MediaPath("StatusBar_Abyssal.tga") end },
    carcosa = { name = "Carcosa Brushed Gold", path = function() return ns.MediaPath("StatusBar_Carcosa.tga") end },
    void = { name = "Non-Euclidean Void", path = function() return ns.MediaPath("StatusBar_Void.tga") end },
    flat = { name = "Modern Clean Flat", path = function() return ns.MediaPath("StatusBar_Flat.tga") end },
    blizzard = { name = "Blizzard Classic", path = function() return "Interface\\TargetingFrame\\UI-StatusBar" end },
}

Theme.FONTS = {
    friz = { name = "Friz Quadrata (Fantasy)", path = "Fonts\\FRIZQT__.TTF" },
    arial = { name = "Arial Narrow (Clean)", path = "Fonts\\ARIALN.TTF" },
    morpheus = { name = "Morpheus (Grimoire)", path = "Fonts\\MORPHEUS.TTF" },
    skurri = { name = "Skurri (Combat)", path = "Fonts\\SKURRI.TTF" },
}

function Theme:GetPresetKey()
    if ns.db and ns.db.theme and ns.db.theme.preset and Theme.PRESETS[ns.db.theme.preset] then
        return ns.db.theme.preset
    end
    return "rlyeh"
end

function Theme:Get()
    local key = self:GetPresetKey()
    local base = Theme.PRESETS[key] or Theme.PRESETS.rlyeh
    local custom = ns.db and ns.db.theme and ns.db.theme.customColors
    local out = {}
    for k, v in pairs(base) do
        if type(v) == "table" then
            local src = (custom and type(custom[k]) == "table") and custom[k] or v
            out[k] = { src[1] or v[1], src[2] or v[2], src[3] or v[3], src[4] or v[4] or 1 }
        else
            out[k] = v
        end
    end
    if ns.db and ns.db.theme then
        if ns.db.theme.ornaments ~= nil then
            out.ornaments = ns.db.theme.ornaments and true or false
        end
        if ns.db.theme.borderStyle then
            out.borderStyle = ns.db.theme.borderStyle
        end
        if ns.db.theme.barTexture then
            out.barTexture = ns.db.theme.barTexture
        end
        if ns.db.theme.font then
            out.font = ns.db.theme.font
        end
    end
    return out
end

function Theme:GetColor(key)
    local t = self:Get()
    local c = t[key] or t.accent
    return c[1], c[2], c[3], c[4] or 1
end

function Theme:GetHex(key)
    local r, g, b = self:GetColor(key)
    return string.format("%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

function Theme:GetBarTexture()
    local key = (ns.db and ns.db.theme and ns.db.theme.barTexture) or (Theme.PRESETS[self:GetPresetKey()].barTexture) or "abyssal"
    local entry = Theme.BAR_TEXTURES[key] or Theme.BAR_TEXTURES.abyssal
    return entry.path()
end

function Theme:GetFontPath()
    local key = (ns.db and ns.db.theme and ns.db.theme.font) or "friz"
    local entry = Theme.FONTS[key] or Theme.FONTS.friz
    return entry.path
end

function Theme:GetFontScale()
    return (ns.db and ns.db.theme and ns.db.theme.fontScale) or 1.0
end

function Theme:ApplyTheme(key)
    if not Theme.PRESETS[key] then return false end
    if ns.db and ns.db.theme then
        ns.db.theme.preset = key
        ns.db.theme.barTexture = Theme.PRESETS[key].barTexture
        ns.db.theme.borderStyle = Theme.PRESETS[key].borderStyle
        ns.db.theme.ornaments = Theme.PRESETS[key].ornaments
        ns.db.theme.customColors = {}
    end
    ns:Fire("THEME_CHANGED", key)
    if ns.RefreshAll then
        ns:RefreshAll()
    end
    return true
end

function Theme:SetCustomColor(colorKey, r, g, b, a)
    if not ns.db or not ns.db.theme then return end
    ns.db.theme.customColors = ns.db.theme.customColors or {}
    ns.db.theme.customColors[colorKey] = { r, g, b, a or 1 }
    ns:Fire("THEME_CHANGED", self:GetPresetKey())
    if ns.RefreshAll then
        ns:RefreshAll()
    end
end

function Theme:ClearCustomColors()
    if not ns.db or not ns.db.theme then return end
    ns.db.theme.customColors = {}
    ns:Fire("THEME_CHANGED", self:GetPresetKey())
    if ns.RefreshAll then
        ns:RefreshAll()
    end
end

function ns.GetClassColor(classToken)
    if classToken ~= nil and not ns.IsSecret(classToken) then
        local c = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[classToken]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[classToken])
        if c then
            return c.r, c.g, c.b
        end
    end
    return Theme:GetColor("accent")
end

function ns.GetReactionColor(unit)
    if not unit then return Theme:GetColor("accent") end
    local isPlayer = UnitIsPlayer and ns.SafeBool(UnitIsPlayer(unit), false)
    if isPlayer then
        local _, classToken = UnitClass(unit)
        return ns.GetClassColor(classToken)
    end
    local reaction = UnitReaction and ns.SafeNumber(UnitReaction(unit, "player"), nil)
    if reaction then
        if reaction <= 2 then
            return Theme:GetColor("danger")
        elseif reaction <= 4 then
            return Theme:GetColor("warning")
        else
            return Theme:GetColor("success")
        end
    end
    return Theme:GetColor("accent")
end
