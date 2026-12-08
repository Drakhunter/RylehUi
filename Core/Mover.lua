local addonName, ns = ...

local Mover = {}
ns.Mover = Mover

local movers = {}
local moverOrder = {}
local unlocked = false
local selectedId = nil
local gridFrame = nil
local toolbar = nil

local function ResolveAnchorFrame(anchorName)
    if not anchorName or anchorName == "UIParent" then
        return UIParent
    end
    local rec = movers[anchorName]
    if rec and rec.frame then
        return rec.frame
    end
    return UIParent
end

local function WouldCycle(id, targetAnchor)
    if not targetAnchor or targetAnchor == "UIParent" then return false end
    if targetAnchor == id then return true end
    local seen = { [id] = true }
    local cur = targetAnchor
    while cur and cur ~= "UIParent" do
        if seen[cur] then return true end
        seen[cur] = true
        local cfg = ns.db and ns.db.movers and ns.db.movers[cur]
        cur = cfg and cfg.anchorTo or "UIParent"
    end
    return false
end

function Mover:GetConfig(id)
    local rec = movers[id]
    local def = (ns.Defaults and ns.Defaults.movers and ns.Defaults.movers[id]) or (rec and rec.defaultPos) or {
        point = "CENTER", relPoint = "CENTER", x = 0, y = 0, scale = 1.0, anchorTo = "UIParent"
    }
    if ns.db then
        ns.db.movers = ns.db.movers or {}
        if not ns.db.movers[id] then
            ns.db.movers[id] = ns.DeepCopy(def)
        end
        return ns.db.movers[id], def
    end
    return def, def
end

function Mover:ApplyPosition(id)
    local rec = movers[id]
    if not rec or not rec.frame then return end
    local cfg, def = self:GetConfig(id)
    local anchorTo = cfg.anchorTo or "UIParent"
    if WouldCycle(id, anchorTo) then
        anchorTo = "UIParent"
        cfg.anchorTo = "UIParent"
    end
    local parentFrame = ResolveAnchorFrame(anchorTo)
    ns.DeferCombat("Mover_" .. id, function()
        local f = rec.frame
        if f.SetScale then
            f:SetScale(ns.Clamp(tonumber(cfg.scale) or def.scale or 1.0, 0.5, 2.0))
        end
        f:ClearAllPoints()
        f:SetPoint(cfg.point or def.point or "CENTER", parentFrame, cfg.relPoint or def.relPoint or "CENTER", cfg.x or 0, cfg.y or 0)
        if rec.overlay then
            rec.overlay:ClearAllPoints()
            rec.overlay:SetAllPoints(f)
        end
        if rec.onMove then
            ns.SafeCall("Mover", "onMove_" .. id, rec.onMove, cfg)
        end
    end)
end

function Mover:ApplyAll()
    for _, id in ipairs(moverOrder) do
        self:ApplyPosition(id)
    end
end

function Mover:Reset(id)
    local rec = movers[id]
    if not rec then return end
    local def = (ns.Defaults and ns.Defaults.movers and ns.Defaults.movers[id]) or rec.defaultPos
    if ns.db and def then
        ns.db.movers = ns.db.movers or {}
        ns.db.movers[id] = ns.DeepCopy(def)
    end
    self:ApplyPosition(id)
    if toolbar and toolbar:IsShown() and selectedId == id then
        toolbar:SyncSelection()
    end
end

function Mover:ResetAll()
    for _, id in ipairs(moverOrder) do
        self:Reset(id)
    end
    ns:Print("All frame anchors restored to profile defaults.")
end

local function RefreshGrid()
    if not gridFrame or not gridFrame:IsShown() then return end
    local w = UIParent:GetWidth() or 1920
    local h = UIParent:GetHeight() or 1080
    local step = (ns.db and ns.db.general and ns.db.general.gridSize) or 32
    if step < 12 then step = 32 end
    local lines = gridFrame.lines
    for _, ln in ipairs(lines) do ln:Hide() end
    local idx = 0
    local ar, ag, ab = ns.Theme:GetColor("accent")

    local function GetLine()
        idx = idx + 1
        local ln = lines[idx]
        if not ln then
            ln = gridFrame:CreateTexture(nil, "BACKGROUND")
            ln:SetTexture("Interface\\Buttons\\WHITE8X8")
            lines[idx] = ln
        end
        ln:ClearAllPoints()
        ln:Show()
        return ln
    end

    -- Vertical lines from center outward
    local halfW = w * 0.5
    local halfH = h * 0.5
    local countX = math.min(60, math.floor(halfW / step))
    for i = -countX, countX do
        local ln = GetLine()
        ln:SetPoint("TOP", gridFrame, "CENTER", i * step, halfH)
        ln:SetSize(i == 0 and 2 or 1, h)
        if i == 0 then
            ln:SetVertexColor(ar, ag, ab, 0.55)
        else
            ln:SetVertexColor(ar, ag, ab, 0.14)
        end
    end
    local countY = math.min(40, math.floor(halfH / step))
    for j = -countY, countY do
        local ln = GetLine()
        ln:SetPoint("LEFT", gridFrame, "CENTER", -halfW, j * step)
        ln:SetSize(w, j == 0 and 2 or 1)
        if j == 0 then
            ln:SetVertexColor(ar, ag, ab, 0.55)
        else
            ln:SetVertexColor(ar, ag, ab, 0.14)
        end
    end
end

local function EnsureGrid()
    if gridFrame then return gridFrame end
    gridFrame = CreateFrame("Frame", "RlyehUI_SnapGrid", UIParent)
    gridFrame:SetAllPoints(UIParent)
    gridFrame:SetFrameStrata("BACKGROUND")
    gridFrame.lines = {}
    gridFrame:Hide()
    return gridFrame
end

local function UpdateOverlayVisuals()
    local ar, ag, ab = ns.Theme:GetColor("accent")
    local wr, wg, wb = ns.Theme:GetColor("warning")
    for _, id in ipairs(moverOrder) do
        local rec = movers[id]
        if rec and rec.overlay then
            if id == selectedId then
                rec.overlay:SetBackdropBorderColor(wr, wg, wb, 1.0)
                rec.overlay:SetBackdropColor(wr, wg, wb, 0.22)
            else
                rec.overlay:SetBackdropBorderColor(ar, ag, ab, 0.90)
                rec.overlay:SetBackdropColor(ar, ag, ab, 0.12)
            end
        end
    end
end

local function ComputeSnapOffsets(movingId, left, right, top, bottom)
    if not (ns.db and ns.db.general and ns.db.general.snapEnabled) then
        return 0, 0
    end
    local thresh = (ns.db.general.snapThreshold) or 10
    local cx = (left + right) * 0.5
    local cy = (top + bottom) * 0.5
    local ucx, ucy = UIParent:GetCenter()
    local bestDx, bestDy = 0, 0
    local minDx, minDy = thresh + 1, thresh + 1

    if ucx and math.abs(cx - ucx) < minDx then
        minDx = math.abs(cx - ucx)
        bestDx = ucx - cx
    end
    if ucy and math.abs(cy - ucy) < minDy then
        minDy = math.abs(cy - ucy)
        bestDy = ucy - cy
    end

    for _, otherId in ipairs(moverOrder) do
        if otherId ~= movingId then
            local o = movers[otherId]
            if o and o.frame and o.frame:IsShown() then
                local ol, ob, ow, oh = o.frame:GetRect()
                if ol and ob and ow and oh then
                    local oright = ol + ow
                    local otop = ob + oh
                    local xPairs = {
                        { left, ol }, { left, oright }, { right, ol }, { right, oright }, { cx, (ol + oright) * 0.5 }
                    }
                    for _, pr in ipairs(xPairs) do
                        local d = math.abs(pr[1] - pr[2])
                        if d < minDx then
                            minDx = d
                            bestDx = pr[2] - pr[1]
                        end
                    end
                    local yPairs = {
                        { top, otop }, { top, ob }, { bottom, otop }, { bottom, ob }, { cy, (ob + otop) * 0.5 }
                    }
                    for _, pr in ipairs(yPairs) do
                        local d = math.abs(pr[1] - pr[2])
                        if d < minDy then
                            minDy = d
                            bestDy = pr[2] - pr[1]
                        end
                    end
                end
            end
        end
    end
    return bestDx, bestDy
end

local function SelectMover(id)
    selectedId = id
    UpdateOverlayVisuals()
    if toolbar then
        toolbar:SyncSelection()
    end
end

local function EnsureOverlay(id)
    local rec = movers[id]
    if not rec then return nil end
    if rec.overlay then return rec.overlay end

    local ov = CreateFrame("Button", "RlyehUI_Mover_" .. id, UIParent, "BackdropTemplate")
    ov:SetFrameStrata("DIALOG")
    ov:SetFrameLevel(50)
    ov:SetClampedToScreen(true)
    ov:EnableMouse(true)
    ov:RegisterForDrag("LeftButton")
    ov:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    ov:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    ov:SetAllPoints(rec.frame)

    local lbl = ov:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(lbl, 11, "OUTLINE")
    lbl:SetPoint("CENTER", 0, 0)
    lbl:SetText(rec.label)
    lbl:SetTextColor(1, 1, 1, 1)
    ov.label = lbl

    ov:SetScript("OnMouseDown", function(_, btn)
        if btn == "LeftButton" then
            SelectMover(id)
        end
    end)
    ov:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            if IsShiftKeyDown and IsShiftKeyDown() and rec.moduleTab and ns.ConfigUI then
                Mover:Lock()
                ns.ConfigUI:Open(rec.moduleTab)
            else
                Mover:Reset(id)
                ns:Print("Reset mover: " .. rec.label)
            end
        end
    end)
    ov:SetScript("OnDragStart", function(self)
        if InCombatLockdown and InCombatLockdown() then return end
        SelectMover(id)
        rec.frame:SetMovable(true)
        rec.frame:StartMoving()
    end)
    ov:SetScript("OnDragStop", function(self)
        rec.frame:StopMovingOrSizing()
        local cfg = Mover:GetConfig(id)
        local left, bottom, width, height = rec.frame:GetRect()
        local ucx, ucy = UIParent:GetCenter()
        if left and bottom and width and height and ucx and ucy then
            local dx, dy = ComputeSnapOffsets(id, left, left + width, bottom + height, bottom)
            local scale = rec.frame:GetScale() or 1
            local cx = left + width * 0.5 + dx
            local cy = bottom + height * 0.5 + dy
            cfg.point = "CENTER"
            cfg.relPoint = "CENTER"
            cfg.anchorTo = "UIParent"
            cfg.x = math.floor((cx - ucx) + 0.5)
            cfg.y = math.floor((cy - ucy) + 0.5)
        else
            local pt, _, relPt, x, y = rec.frame:GetPoint(1)
            cfg.point = pt or "CENTER"
            cfg.relPoint = relPt or "CENTER"
            cfg.anchorTo = "UIParent"
            cfg.x = math.floor((x or 0) + 0.5)
            cfg.y = math.floor((y or 0) + 0.5)
        end
        Mover:ApplyPosition(id)
        if toolbar then toolbar:SyncSelection() end
    end)

    ov:Hide()
    rec.overlay = ov
    return ov
end

local function NudgeSelected(dx, dy)
    if not selectedId then return end
    local cfg = Mover:GetConfig(selectedId)
    cfg.x = math.floor((cfg.x or 0) + dx + 0.5)
    cfg.y = math.floor((cfg.y or 0) + dy + 0.5)
    Mover:ApplyPosition(selectedId)
    if toolbar then toolbar:SyncSelection() end
end

local function EnsureToolbar()
    if toolbar then return toolbar end
    local tb = CreateFrame("Frame", "RlyehUI_MoverToolbar", UIParent, "BackdropTemplate")
    tb:SetSize(430, 210)
    tb:SetPoint("TOP", UIParent, "TOP", 0, -48)
    tb:SetFrameStrata("FULLSCREEN_DIALOG")
    tb:SetClampedToScreen(true)
    tb:SetMovable(true)
    tb:EnableMouse(true)
    tb:EnableKeyboard(true)
    tb:RegisterForDrag("LeftButton")
    tb:SetScript("OnDragStart", function(self) self:StartMoving() end)
    tb:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    ns.SkinFrame(tb, { bgKey = "bg", borderKey = "border", borderStyle = "eldritch", cornerSize = 22 })

    local title = tb:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(title, 13, "OUTLINE")
    title:SetPoint("TOPLEFT", 14, -10)
    local ar, ag, ab = ns.Theme:GetColor("accent")
    title:SetTextColor(ar, ag, ab)
    title:SetText("Astral Unlock Mode")

    local selTxt = tb:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(selTxt, 11, "")
    selTxt:SetPoint("TOPRIGHT", -14, -12)
    selTxt:SetText("Select a frame")
    tb.selTxt = selTxt

    local _, xEdit = ns.UI.CreateEditBox(tb, 70, 22, false)
    xEdit:GetParent():SetPoint("TOPLEFT", 32, -38)
    local xLbl = tb:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(xLbl, 11, "")
    xLbl:SetPoint("RIGHT", xEdit:GetParent(), "LEFT", -6, 0)
    xLbl:SetText("X:")
    xEdit:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if selectedId then
            local cfg = Mover:GetConfig(selectedId)
            local v = tonumber(self:GetText())
            if v then cfg.x = math.floor(v + 0.5); Mover:ApplyPosition(selectedId) end
        end
    end)
    tb.xEdit = xEdit

    local _, yEdit = ns.UI.CreateEditBox(tb, 70, 22, false)
    yEdit:GetParent():SetPoint("TOPLEFT", 136, -38)
    local yLbl = tb:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(yLbl, 11, "")
    yLbl:SetPoint("RIGHT", yEdit:GetParent(), "LEFT", -6, 0)
    yLbl:SetText("Y:")
    yEdit:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if selectedId then
            local cfg = Mover:GetConfig(selectedId)
            local v = tonumber(self:GetText())
            if v then cfg.y = math.floor(v + 0.5); Mover:ApplyPosition(selectedId) end
        end
    end)
    tb.yEdit = yEdit

    local scaleSlider = ns.UI.CreateSlider(tb, "Scale", "Adjust scale of selected frame", 0.5, 1.8, 0.05, "%.2f",
        function()
            if not selectedId then return 1.0 end
            local cfg = Mover:GetConfig(selectedId)
            return cfg.scale or 1.0
        end,
        function(v)
            if not selectedId then return end
            local cfg = Mover:GetConfig(selectedId)
            cfg.scale = v
            Mover:ApplyPosition(selectedId)
        end,
        1.0
    )
    scaleSlider:SetSize(195, 42)
    scaleSlider:SetPoint("TOPLEFT", 220, -32)
    tb.scaleSlider = scaleSlider

    local anchorDD = ns.UI.CreateDropdown(tb, "Anchor Parent", "Attach selected frame relative to UIParent or another mover",
        function()
            local opts = { { value = "UIParent", label = "Screen (UIParent)" } }
            for _, mid in ipairs(moverOrder) do
                if mid ~= selectedId then
                    opts[#opts + 1] = { value = mid, label = movers[mid].label }
                end
            end
            return opts
        end,
        function()
            if not selectedId then return "UIParent" end
            local cfg = Mover:GetConfig(selectedId)
            return cfg.anchorTo or "UIParent"
        end,
        function(v)
            if not selectedId then return end
            if WouldCycle(selectedId, v) then
                ns:Print("Cannot anchor frame in a loop.")
                return
            end
            local cfg = Mover:GetConfig(selectedId)
            cfg.anchorTo = v
            if v ~= "UIParent" then
                cfg.point = "TOP"
                cfg.relPoint = "BOTTOM"
                cfg.x = 0
                cfg.y = -6
            end
            Mover:ApplyPosition(selectedId)
            tb:SyncSelection()
        end,
        "UIParent"
    )
    anchorDD:SetSize(195, 44)
    anchorDD:SetPoint("TOPLEFT", 14, -74)
    tb.anchorDD = anchorDD

    local gridDD = ns.UI.CreateDropdown(tb, "Snap Grid", "Grid spacing in pixels",
        { { value = 16, label = "16 px Fine" }, { value = 32, label = "32 px Medium" }, { value = 64, label = "64 px Coarse" } },
        function() return (ns.db and ns.db.general and ns.db.general.gridSize) or 32 end,
        function(v)
            if ns.db and ns.db.general then ns.db.general.gridSize = v end
            RefreshGrid()
        end,
        32
    )
    gridDD:SetSize(195, 44)
    gridDD:SetPoint("TOPLEFT", 220, -78)
    tb.gridDD = gridDD

    local snapCB = ns.UI.CreateCheckbox(tb, "Magnetic Snapping", "Snap edges and center to grid/other frames",
        function() return ns.db and ns.db.general and ns.db.general.snapEnabled end,
        function(v) if ns.db and ns.db.general then ns.db.general.snapEnabled = v end end,
        true
    )
    snapCB:SetPoint("TOPLEFT", 14, -128)

    local nudgeHint = tb:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(nudgeHint, 10, "")
    local mr, mg, mb = ns.Theme:GetColor("muted")
    nudgeHint:SetTextColor(mr, mg, mb)
    nudgeHint:SetPoint("TOPLEFT", 220, -133)
    nudgeHint:SetText("Arrows: Nudge 1px | Shift+Arrow: 10px\nRight-Click handle: Reset")

    local btnResetOne = ns.UI.CreateButton(tb, "Reset Selected", 118, 24, function()
        if selectedId then Mover:Reset(selectedId) end
    end)
    btnResetOne:SetPoint("BOTTOMLEFT", 14, 14)

    local btnResetAll = ns.UI.CreateButton(tb, "Reset All", 96, 24, function()
        Mover:ResetAll()
    end)
    btnResetAll:SetPoint("LEFT", btnResetOne, "RIGHT", 8, 0)

    local btnLock = ns.UI.CreateButton(tb, "Lock Frames", 140, 24, function()
        Mover:Lock()
    end)
    btnLock:SetPoint("BOTTOMRIGHT", -14, 14)

    tb:SetScript("OnKeyDown", function(self, key)
        local inCombat = InCombatLockdown and InCombatLockdown()
        if key == "ESCAPE" then
            if not inCombat and self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
            Mover:Lock()
            return
        end
        local step = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
        if key == "LEFT" then NudgeSelected(-step, 0)
        elseif key == "RIGHT" then NudgeSelected(step, 0)
        elseif key == "UP" then NudgeSelected(0, step)
        elseif key == "DOWN" then NudgeSelected(0, -step)
        else
            if not inCombat and self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(true) end
            return
        end
        if not inCombat and self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
    end)

    function tb:SyncSelection()
        if not selectedId or not movers[selectedId] then
            selTxt:SetText("Click any glowing frame")
            xEdit:SetText("0")
            yEdit:SetText("0")
            return
        end
        local rec = movers[selectedId]
        local cfg = Mover:GetConfig(selectedId)
        selTxt:SetText("Selected: " .. rec.label)
        xEdit:SetText(tostring(math.floor((cfg.x or 0) + 0.5)))
        yEdit:SetText(tostring(math.floor((cfg.y or 0) + 0.5)))
        scaleSlider:Refresh()
        anchorDD:Refresh()
        gridDD:Refresh()
        snapCB:Refresh()
    end

    tb:Hide()
    toolbar = tb
    return tb
end

function Mover:Register(id, label, frame, defaultPos, onMove, moduleTab)
    if not id or not frame then return end
    movers[id] = {
        id = id,
        label = label or id,
        frame = frame,
        defaultPos = defaultPos or { point = "CENTER", relPoint = "CENTER", x = 0, y = 0, scale = 1.0, anchorTo = "UIParent" },
        onMove = onMove,
        moduleTab = moduleTab,
        overlay = nil,
    }
    local found = false
    for _, existing in ipairs(moverOrder) do
        if existing == id then found = true break end
    end
    if not found then
        table.insert(moverOrder, id)
    end
    self:ApplyPosition(id)
    if unlocked then
        local ov = EnsureOverlay(id)
        if ov then ov:Show() end
    end
end

function Mover:IsUnlocked()
    return unlocked
end

function Mover:Unlock()
    if InCombatLockdown and InCombatLockdown() then
        ns:Print("Cannot enter Astral Unlock Mode while in combat.")
        return
    end
    unlocked = true
    EnsureGrid():Show()
    RefreshGrid()
    for _, id in ipairs(moverOrder) do
        local ov = EnsureOverlay(id)
        if ov then
            ov:ClearAllPoints()
            ov:SetAllPoints(movers[id].frame)
            ov:Show()
        end
    end
    if not selectedId and moverOrder[1] then
        selectedId = moverOrder[1]
    end
    UpdateOverlayVisuals()
    local tb = EnsureToolbar()
    ns.RestyleFrame(tb)
    tb:SyncSelection()
    tb:Show()
end

function Mover:Lock()
    unlocked = false
    if gridFrame then gridFrame:Hide() end
    for _, id in ipairs(moverOrder) do
        local rec = movers[id]
        if rec and rec.overlay then
            rec.overlay:Hide()
        end
    end
    if toolbar then toolbar:Hide() end
end

function Mover:Toggle()
    if unlocked then
        self:Lock()
    else
        self:Unlock()
    end
end

function Mover:GetRegisteredList()
    return moverOrder, movers
end

ns:On("PROFILE_CHANGED", function()
    Mover:ApplyAll()
end)
