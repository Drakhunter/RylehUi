local addonName, ns = ...

local Skin = {}
ns.Skin = Skin

local UI = {}
ns.UI = UI

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local skinnedFrames = setmetatable({}, { __mode = "k" })
local skinOptsByFrame = setmetatable({}, { __mode = "k" })
local cornersByFrame = setmetatable({}, { __mode = "k" })
local blizzSkinOverlays = setmetatable({}, { __mode = "k" })

function ns.Scale(px)
    local scale = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    if scale <= 0 then scale = 1 end
    local mult = 768 / 1080 / scale
    if type(GetPhysicalScreenSize) == "function" then
        local _, sh = GetPhysicalScreenSize()
        if sh and sh > 0 then
            mult = (768 / sh) / scale
        end
    end
    local val = math.floor((px / mult) + 0.5) * mult
    return val
end

local function IsOwnFrame(frame)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then
        return false
    end
    local fname = frame.GetName and frame:GetName()
    return (not fname) or (type(fname) == "string" and fname:sub(1, 8) == "RlyehUI_")
end

local function EnsureBackdrop(frame)
    if frame and not frame.SetBackdrop and BackdropTemplateMixin and Mixin and IsOwnFrame(frame) then
        Mixin(frame, BackdropTemplateMixin)
    end
end

local function ApplyCornerOrnaments(frame, size, color, show)
    local corners = cornersByFrame[frame]
    if not corners then
        if not show then return end
        local texPath = ns.MediaPath("TentacleCorner.tga")
        corners = {}
        local specs = {
            { name = "TL", point = "TOPLEFT", x = -2, y = 2, coords = { 0, 1, 0, 1 } },
            { name = "TR", point = "TOPRIGHT", x = 2, y = 2, coords = { 1, 0, 0, 1 } },
            { name = "BL", point = "BOTTOMLEFT", x = -2, y = -2, coords = { 0, 1, 1, 0 } },
            { name = "BR", point = "BOTTOMRIGHT", x = 2, y = -2, coords = { 1, 0, 1, 0 } },
        }
        for _, sp in ipairs(specs) do
            local t = frame:CreateTexture(nil, "OVERLAY", nil, 6)
            t:SetTexture(texPath)
            t:SetTexCoord(sp.coords[1], sp.coords[2], sp.coords[3], sp.coords[4])
            t:SetPoint(sp.point, frame, sp.point, sp.x, sp.y)
            t:SetSize(size, size)
            corners[#corners + 1] = t
        end
        cornersByFrame[frame] = corners
    end

    for _, t in ipairs(corners) do
        if show then
            t:SetSize(size, size)
            t:SetVertexColor(color[1], color[2], color[3], color[4] or 0.9)
            t:Show()
        else
            t:Hide()
        end
    end
end

function ns.RestyleFrame(frame)
    local opts = frame and skinOptsByFrame[frame]
    if not opts then return end
    local th = ns.Theme:Get()
    local bgKey = opts.bgKey or "bg"
    local borderKey = opts.borderKey or "border"
    local style = opts.borderStyle or th.borderStyle or "eldritch"

    local bg = th[bgKey] or th.bg
    local bd = th[borderKey] or th.border
    local bgAlpha = opts.alpha ~= nil and opts.alpha or (bg[4] or 0.94)

    EnsureBackdrop(frame)
    if frame.SetBackdrop then
        if style == "glow" then
            frame:SetBackdrop({
                bgFile = WHITE8X8,
                edgeFile = ns.MediaPath("GlowBorder.tga"),
                tile = false,
                edgeSize = 10,
                insets = { left = 4, right = 4, top = 4, bottom = 4 },
            })
            frame:SetBackdropColor(bg[1], bg[2], bg[3], bgAlpha)
            frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 0.9)
        elseif style == "none" then
            frame:SetBackdrop({ bgFile = WHITE8X8 })
            frame:SetBackdropColor(bg[1], bg[2], bg[3], bgAlpha)
        else
            local edgePx = ns.Scale(opts.edgeSize or 1)
            frame:SetBackdrop({
                bgFile = WHITE8X8,
                edgeFile = WHITE8X8,
                edgeSize = edgePx,
                insets = { left = edgePx, right = edgePx, top = edgePx, bottom = edgePx },
            })
            frame:SetBackdropColor(bg[1], bg[2], bg[3], bgAlpha)
            frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 0.88)
        end
    end

    local showCorners = (opts.ornaments ~= false) and th.ornaments and (style == "eldritch" or style == "glow") and (opts.cornerSize or 0) > 0
    ApplyCornerOrnaments(frame, opts.cornerSize or 20, th.accent, showCorners)
end

function ns.SkinFrame(frame, opts)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return frame end
    skinOptsByFrame[frame] = opts or {}
    skinnedFrames[frame] = true
    ns.RestyleFrame(frame)
    return frame
end

function ns.SkinBlizzardFrame(blizzFrame, opts)
    if not blizzFrame or (blizzFrame.IsForbidden and blizzFrame:IsForbidden()) then return nil end
    local skinOpts = opts or {}
    local overlay = blizzSkinOverlays[blizzFrame]
    if not overlay then
        overlay = CreateFrame("Frame", nil, blizzFrame, "BackdropTemplate")
        if overlay.EnableMouse then
            overlay:EnableMouse(false)
        end
        if overlay.ClearAllPoints then
            overlay:ClearAllPoints()
        end
        if skinOpts.inset and overlay.SetPoint then
            local inset = skinOpts.inset
            overlay:SetPoint("TOPLEFT", blizzFrame, "TOPLEFT", inset, -inset)
            overlay:SetPoint("BOTTOMRIGHT", blizzFrame, "BOTTOMRIGHT", -inset, inset)
        elseif overlay.SetAllPoints then
            overlay:SetAllPoints(blizzFrame)
        end
        blizzSkinOverlays[blizzFrame] = overlay
    end
    local lvl = (blizzFrame.GetFrameLevel and blizzFrame:GetFrameLevel()) or 1
    if overlay.SetFrameLevel then
        overlay:SetFrameLevel(math.max(0, lvl - 1))
    end
    ns.SkinFrame(overlay, skinOpts)
    if overlay.Show then
        overlay:Show()
    end
    return overlay
end

function ns.SetBlizzardSkinVisible(blizzFrame, visible)
    if not blizzFrame or (blizzFrame.IsForbidden and blizzFrame:IsForbidden()) then return end
    local overlay = blizzSkinOverlays[blizzFrame]
    if not overlay then return end
    if visible then
        ns.RestyleFrame(overlay)
        if overlay.Show then overlay:Show() end
    else
        if overlay.Hide then overlay:Hide() end
    end
end

function Skin:RestyleAll()
    for frame in pairs(skinnedFrames) do
        if frame and skinOptsByFrame[frame] then
            ns.SafeCall("Skin", "RestyleFrame", ns.RestyleFrame, frame)
        end
    end
end

ns:On("THEME_CHANGED", function()
    Skin:RestyleAll()
end)

-- Font Helper
function UI.SetFont(fs, size, flags)
    if not fs or not fs.SetFont then return end
    local path = ns.Theme:GetFontPath()
    local scale = ns.Theme:GetFontScale()
    local finalSize = math.max(8, math.floor((size or 12) * scale + 0.5))
    fs:SetFont(path, finalSize, flags or "")
end

function UI.AttachTooltip(widget, title, desc)
    if not widget or not widget.HookScript then return end
    widget._rlyehTipTitle = title
    widget._rlyehTipDesc = desc
    widget:HookScript("OnEnter", function(self)
        if not GameTooltip or not self._rlyehTipTitle then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:ClearLines()
        local r, g, b = ns.Theme:GetColor("accent")
        GameTooltip:AddLine(self._rlyehTipTitle, r, g, b)
        if self._rlyehTipDesc and self._rlyehTipDesc ~= "" then
            GameTooltip:AddLine(self._rlyehTipDesc, 0.85, 0.90, 0.92, true)
        end
        if self._rlyehHasDefault then
            GameTooltip:AddLine("Right-Click to reset to default.", 0.55, 0.65, 0.70)
        end
        GameTooltip:Show()
    end)
    widget:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

local escapeFrames = setmetatable({}, { __mode = "k" })
local escapeCombatRegistered = false

local function SyncEscapeKeyboard(f)
    if not f or (InCombatLockdown and InCombatLockdown()) then return end
    if f.IsShown and f:IsShown() then
        if f.SetPropagateKeyboardInput then pcall(f.SetPropagateKeyboardInput, f, true) end
        if f.EnableKeyboard then pcall(f.EnableKeyboard, f, true) end
    else
        if f.SetPropagateKeyboardInput then pcall(f.SetPropagateKeyboardInput, f, true) end
        if f.EnableKeyboard then pcall(f.EnableKeyboard, f, false) end
    end
end

function UI.EnableEscapeClose(frame)
    if not frame or escapeFrames[frame] then return end
    escapeFrames[frame] = true

    if not escapeCombatRegistered and ns and ns.On then
        escapeCombatRegistered = true
        ns:On("COMBAT_STATE", function(inCombat)
            if not inCombat then
                for f in pairs(escapeFrames) do
                    SyncEscapeKeyboard(f)
                end
            end
        end)
    end

    local function OnShowHandler(self)
        SyncEscapeKeyboard(self)
    end

    local function OnHideHandler(self)
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                SyncEscapeKeyboard(self)
            end)
        else
            SyncEscapeKeyboard(self)
        end
    end

    if frame.HookScript then
        pcall(frame.HookScript, frame, "OnShow", OnShowHandler)
        pcall(frame.HookScript, frame, "OnHide", OnHideHandler)
    elseif frame.SetScript then
        frame:SetScript("OnShow", OnShowHandler)
        frame:SetScript("OnHide", OnHideHandler)
    end

    if frame.SetScript then
        frame:SetScript("OnKeyDown", function(self, key)
            local inCombat = InCombatLockdown and InCombatLockdown()
            if key == "ESCAPE" then
                if not inCombat and self.SetPropagateKeyboardInput then
                    pcall(self.SetPropagateKeyboardInput, self, false)
                end
                self:Hide()
            else
                if not inCombat and self.SetPropagateKeyboardInput then
                    pcall(self.SetPropagateKeyboardInput, self, true)
                end
            end
        end)
    end

    SyncEscapeKeyboard(frame)
end

-- Reusable UI Widgets
function UI.CreateButton(parent, label, width, height, onClick)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 110, height or 24)
    ns.SkinFrame(btn, { bgKey = "card", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

    local fs = btn:CreateFontString(nil, "OVERLAY")
    UI.SetFont(fs, 11, "OUTLINE")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(label or "")
    local tr, tg, tb = ns.Theme:GetColor("text")
    fs:SetTextColor(tr, tg, tb)
    btn.label = fs

    btn:SetScript("OnEnter", function(self)
        local ar, ag, ab = ns.Theme:GetColor("accent")
        local sr, sg, sb, sa = ns.Theme:GetColor("accentSoft")
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(ar, ag, ab, 1) end
        if self.SetBackdropColor then self:SetBackdropColor(sr, sg, sb, math.max(sa, 0.6)) end
    end)
    btn:SetScript("OnLeave", function(self)
        ns.RestyleFrame(self)
    end)
    btn:SetScript("OnClick", function(self, mouseBtn)
        if PlaySound and SOUNDKIT then
            pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        end
        if onClick then onClick(self, mouseBtn) end
    end)
    return btn
end

function UI.CreateCheckbox(parent, label, tooltip, getter, setter, defaultVal)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(280, 24)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row._rlyehHasDefault = (defaultVal ~= nil)

    local box = CreateFrame("Frame", nil, row, "BackdropTemplate")
    box:SetSize(16, 16)
    box:SetPoint("LEFT", 0, 0)
    ns.SkinFrame(box, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

    local check = box:CreateTexture(nil, "OVERLAY")
    check:SetPoint("TOPLEFT", 3, -3)
    check:SetPoint("BOTTOMRIGHT", -3, 3)
    check:SetTexture(WHITE8X8)

    local fs = row:CreateFontString(nil, "OVERLAY")
    UI.SetFont(fs, 12, "")
    fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(label or "")

    row.box = box
    row.check = check
    row.label = fs

    function row:Refresh()
        local val = getter() and true or false
        local ar, ag, ab = ns.Theme:GetColor("accent")
        local tr, tg, tb = ns.Theme:GetColor("text")
        local mr, mg, mb = ns.Theme:GetColor("muted")
        check:SetVertexColor(ar, ag, ab, 1)
        if val then
            check:Show()
            fs:SetTextColor(tr, tg, tb)
        else
            check:Hide()
            fs:SetTextColor(mr, mg, mb)
        end
    end

    row:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" and defaultVal ~= nil then
            setter(defaultVal)
            ns:Print(string.format("Reset '%s' to default.", tostring(label)))
        else
            setter(not (getter() and true or false))
        end
        if PlaySound and SOUNDKIT then
            pcall(PlaySound, getter() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        end
        self:Refresh()
    end)

    UI.AttachTooltip(row, label, tooltip)
    row:Refresh()
    return row
end

function UI.CreateSlider(parent, label, tooltip, minVal, maxVal, step, fmt, getter, setter, defaultVal)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(280, 42)
    holder._rlyehHasDefault = (defaultVal ~= nil)

    local titleFS = holder:CreateFontString(nil, "OVERLAY")
    UI.SetFont(titleFS, 11, "")
    titleFS:SetPoint("TOPLEFT", 0, 0)
    titleFS:SetText(label or "")
    local tr, tg, tb = ns.Theme:GetColor("text")
    titleFS:SetTextColor(tr, tg, tb)

    local valFS = holder:CreateFontString(nil, "OVERLAY")
    UI.SetFont(valFS, 11, "OUTLINE")
    valFS:SetPoint("TOPRIGHT", 0, 0)
    local ar, ag, ab = ns.Theme:GetColor("accent")
    valFS:SetTextColor(ar, ag, ab)

    local slider = CreateFrame("Slider", nil, holder, "BackdropTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetHeight(12)
    slider:SetPoint("TOPLEFT", 0, -18)
    slider:SetPoint("TOPRIGHT", 0, -18)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step or 1)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end
    ns.SkinFrame(slider, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(WHITE8X8)
    thumb:SetSize(10, 16)
    thumb:SetVertexColor(ar, ag, ab, 1)
    slider:SetThumbTexture(thumb)

    local updating = false
    local function FormatVal(v)
        if type(fmt) == "function" then return fmt(v) end
        if type(fmt) == "string" then return string.format(fmt, v) end
        if (step or 1) < 1 then return string.format("%.2f", v) end
        return tostring(math.floor(v + 0.5))
    end

    function holder:Refresh()
        updating = true
        local v = tonumber(getter()) or minVal
        slider:SetValue(v)
        valFS:SetText(FormatVal(v))
        local lr, lg, lb = ns.Theme:GetColor("text")
        local cr, cg, cb = ns.Theme:GetColor("accent")
        titleFS:SetTextColor(lr, lg, lb)
        valFS:SetTextColor(cr, cg, cb)
        thumb:SetVertexColor(cr, cg, cb, 1)
        updating = false
    end

    slider:SetScript("OnValueChanged", function(_, v)
        if updating then return end
        local s = step or 1
        local snapped = math.floor((v - minVal) / s + 0.5) * s + minVal
        snapped = ns.Clamp(snapped, minVal, maxVal)
        valFS:SetText(FormatVal(snapped))
        setter(snapped)
    end)

    slider:SetScript("OnMouseUp", function(_, btn)
        if btn == "RightButton" and defaultVal ~= nil then
            setter(defaultVal)
            holder:Refresh()
            ns:Print(string.format("Reset '%s' to default.", tostring(label)))
        end
    end)

    UI.AttachTooltip(slider, label, tooltip)
    slider._rlyehHasDefault = (defaultVal ~= nil)
    holder.slider = slider
    holder:Refresh()
    return holder
end

-- Custom lightweight Dropdown menu (zero UIDropDownMenu taint)
local activePopupMenu = nil

local function GetPopupMenu()
    if activePopupMenu then return activePopupMenu end
    local menu = CreateFrame("Frame", "RlyehUI_DropdownPopup", UIParent, "BackdropTemplate")
    menu:SetFrameStrata("TOOLTIP")
    menu:SetClampedToScreen(true)
    ns.SkinFrame(menu, { bgKey = "card", borderKey = "border", borderStyle = "clean", ornaments = false })
    menu:Hide()
    menu.items = {}
    menu:SetScript("OnUpdate", function(self)
        if not self:IsShown() then return end
        if IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) then
            if not self:IsMouseOver() and (not self.owner or not self.owner:IsMouseOver()) then
                self:Hide()
            end
        end
    end)
    activePopupMenu = menu
    return menu
end

function UI.CreateDropdown(parent, label, tooltip, options, getter, setter, defaultVal)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(280, 44)

    local lbl = holder:CreateFontString(nil, "OVERLAY")
    UI.SetFont(lbl, 11, "")
    lbl:SetPoint("TOPLEFT", 0, 0)
    lbl:SetText(label or "")

    local btn = CreateFrame("Button", nil, holder, "BackdropTemplate")
    btn:SetHeight(22)
    btn:SetPoint("TOPLEFT", 0, -16)
    btn:SetPoint("TOPRIGHT", 0, -16)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    ns.SkinFrame(btn, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })
    btn._rlyehHasDefault = (defaultVal ~= nil)

    local valFS = btn:CreateFontString(nil, "OVERLAY")
    UI.SetFont(valFS, 11, "")
    valFS:SetPoint("LEFT", 8, 0)
    valFS:SetPoint("RIGHT", -20, 0)
    valFS:SetJustifyH("LEFT")

    local arrow = btn:CreateFontString(nil, "OVERLAY")
    UI.SetFont(arrow, 11, "")
    arrow:SetPoint("RIGHT", -6, 0)
    arrow:SetText("v")

    local function ResolveText(v)
        local list = type(options) == "function" and options() or options
        for _, opt in ipairs(list) do
            if opt.value == v then return opt.label or tostring(v) end
        end
        return tostring(v or "")
    end

    function holder:Refresh()
        local tr, tg, tb = ns.Theme:GetColor("text")
        local ar, ag, ab = ns.Theme:GetColor("accent")
        lbl:SetTextColor(tr, tg, tb)
        valFS:SetTextColor(tr, tg, tb)
        arrow:SetTextColor(ar, ag, ab)
        valFS:SetText(ResolveText(getter()))
    end

    btn:SetScript("OnClick", function(self, mouseBtn)
        if mouseBtn == "RightButton" and defaultVal ~= nil then
            setter(defaultVal)
            holder:Refresh()
            ns:Print(string.format("Reset '%s' to default.", tostring(label)))
            return
        end
        local menu = GetPopupMenu()
        if menu:IsShown() and menu.owner == self then
            menu:Hide()
            return
        end
        menu.owner = self
        local list = type(options) == "function" and options() or options
        for _, item in ipairs(menu.items) do
            item:Hide()
        end
        local w = math.max(150, self:GetWidth() or 180)
        local curVal = getter()
        for idx, opt in ipairs(list) do
            local item = menu.items[idx]
            if not item then
                item = CreateFrame("Button", nil, menu, "BackdropTemplate")
                item:SetHeight(20)
                item.txt = item:CreateFontString(nil, "OVERLAY")
                UI.SetFont(item.txt, 11, "")
                item.txt:SetPoint("LEFT", 8, 0)
                item.txt:SetPoint("RIGHT", -8, 0)
                item.txt:SetJustifyH("LEFT")
                menu.items[idx] = item
            end
            item:ClearAllPoints()
            item:SetPoint("TOPLEFT", 4, -4 - (idx - 1) * 21)
            item:SetSize(w - 8, 20)
            item.txt:SetText(opt.label or tostring(opt.value))
            if opt.value == curVal then
                local ar, ag, ab = ns.Theme:GetColor("accent")
                item.txt:SetTextColor(ar, ag, ab)
            else
                local tr, tg, tb = ns.Theme:GetColor("text")
                item.txt:SetTextColor(tr, tg, tb)
            end
            item:SetScript("OnEnter", function(it)
                local sr, sg, sb, sa = ns.Theme:GetColor("accentSoft")
                if it.SetBackdrop then
                    it:SetBackdrop({ bgFile = WHITE8X8 })
                    it:SetBackdropColor(sr, sg, sb, math.max(sa, 0.5))
                end
            end)
            item:SetScript("OnLeave", function(it)
                if it.SetBackdrop then it:SetBackdrop(nil) end
            end)
            item:SetScript("OnClick", function()
                setter(opt.value)
                holder:Refresh()
                menu:Hide()
            end)
            item:Show()
        end
        menu:SetSize(w, #list * 21 + 8)
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
        ns.RestyleFrame(menu)
        menu:Show()
    end)

    UI.AttachTooltip(btn, label, tooltip)
    holder.button = btn
    holder:Refresh()
    return holder
end

function UI.CreateColorSwatch(parent, label, tooltip, getter, setter, defaultColor)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(240, 24)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row._rlyehHasDefault = (defaultColor ~= nil)

    local swatch = CreateFrame("Frame", nil, row, "BackdropTemplate")
    swatch:SetSize(26, 16)
    swatch:SetPoint("LEFT", 0, 0)
    ns.SkinFrame(swatch, { bgKey = "panel", borderKey = "border", borderStyle = "clean", ornaments = false })

    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", -2, 2)
    fill:SetTexture(WHITE8X8)

    local fs = row:CreateFontString(nil, "OVERLAY")
    UI.SetFont(fs, 11, "")
    fs:SetPoint("LEFT", swatch, "RIGHT", 8, 0)
    fs:SetText(label or "")

    function row:Refresh()
        local r, g, b, a = getter()
        fill:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
        local tr, tg, tb = ns.Theme:GetColor("text")
        fs:SetTextColor(tr, tg, tb)
    end

    row:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" and defaultColor then
            setter(defaultColor[1], defaultColor[2], defaultColor[3], defaultColor[4] or 1)
            self:Refresh()
            ns:Print(string.format("Reset '%s' color.", tostring(label)))
            return
        end
        if not ColorPickerFrame then return end
        local oldR, oldG, oldB, oldA = getter()
        oldR, oldG, oldB, oldA = oldR or 1, oldG or 1, oldB or 1, oldA or 1
        local function Apply()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            local a = ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha() or oldA
            setter(r, g, b, a)
            self:Refresh()
        end
        if ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow({
                r = oldR,
                g = oldG,
                b = oldB,
                opacity = oldA,
                hasOpacity = true,
                swatchFunc = Apply,
                opacityFunc = Apply,
                cancelFunc = function(prev)
                    local pr = prev and prev.r or oldR
                    local pg = prev and prev.g or oldG
                    local pb = prev and prev.b or oldB
                    local pa = prev and prev.a or oldA
                    setter(pr, pg, pb, pa)
                    self:Refresh()
                end,
            })
        end
    end)

    UI.AttachTooltip(row, label, tooltip)
    row:Refresh()
    return row
end

function UI.CreateEditBox(parent, width, height, multiline)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetSize(width or 240, height or 24)
    ns.SkinFrame(box, { bgKey = "panel", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

    local eb = CreateFrame("EditBox", nil, box)
    eb:SetAutoFocus(false)
    UI.SetFont(eb, 11, "")
    local tr, tg, tb = ns.Theme:GetColor("text")
    eb:SetTextColor(tr, tg, tb)
    eb:SetPoint("TOPLEFT", 6, -4)
    eb:SetPoint("BOTTOMRIGHT", -6, 4)
    if multiline then
        eb:SetMultiLine(true)
        eb:SetMaxLetters(0)
    else
        eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    end
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box.editBox = eb
    return box, eb
end

function UI.CreateSection(parent, title, width)
    local sec = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    sec:SetSize(width or 560, 80)
    ns.SkinFrame(sec, { bgKey = "card", borderKey = "borderMuted", borderStyle = "clean", ornaments = false })

    local hdr = sec:CreateFontString(nil, "OVERLAY")
    UI.SetFont(hdr, 12, "OUTLINE")
    hdr:SetPoint("TOPLEFT", 12, -10)
    local ar, ag, ab = ns.Theme:GetColor("accent")
    hdr:SetTextColor(ar, ag, ab)
    hdr:SetText(title or "")
    sec.header = hdr

    local div = sec:CreateTexture(nil, "ARTWORK")
    div:SetTexture(WHITE8X8)
    div:SetHeight(1)
    div:SetPoint("TOPLEFT", 10, -28)
    div:SetPoint("TOPRIGHT", -10, -28)
    local br, bg, bb = ns.Theme:GetColor("borderMuted")
    div:SetVertexColor(br, bg, bb, 0.8)
    sec.divider = div

    return sec
end

function UI.CreateScrollFrame(parent, width, height)
    local sf = CreateFrame("ScrollFrame", nil, parent)
    sf:SetSize(width or 580, height or 400)
    sf:EnableMouseWheel(true)

    local content = CreateFrame("Frame", nil, sf)
    content:SetSize((width or 580) - 16, 1)
    sf:SetScrollChild(content)

    sf:SetScript("OnMouseWheel", function(self, delta)
        local cur = self:GetVerticalScroll() or 0
        local maxS = self:GetVerticalScrollRange() or 0
        local nxt = ns.Clamp(cur - delta * 34, 0, maxS)
        self:SetVerticalScroll(nxt)
    end)

    return sf, content
end
