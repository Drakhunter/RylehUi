local addonName, ns = ...

local ChatMod = {}
ns.ChatMod = ChatMod

local copyFrame = nil
local copyEdit = nil
local copyBtns = {}
local hookedFrames = setmetatable({}, { __mode = "k" })
local origAddMessage = setmetatable({}, { __mode = "k" })
local chatBgFrames = setmetatable({}, { __mode = "k" })
local chatEditBoxes = setmetatable({}, { __mode = "k" })
local urlCallbackRegistered = false

local URL_PATTERNS = {
    "(https?://[%w%.%-_~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+)",
    "(www%.[%w%.%-_~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+)",
}

local function EnsureCopyWindow()
    if copyFrame then return copyFrame end
    local f = CreateFrame("Frame", "RlyehUI_ChatCopyFrame", UIParent, "BackdropTemplate")
    f:SetSize(540, 360)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    ns.SkinFrame(f, { bgKey = "bg", borderKey = "border", cornerSize = 20 })
    if UISpecialFrames then
        table.insert(UISpecialFrames, "RlyehUI_ChatCopyFrame")
    end

    local title = f:CreateFontString(nil, "OVERLAY")
    ns.UI.SetFont(title, 13, "OUTLINE")
    title:SetPoint("TOPLEFT", 14, -12)
    local ar, ag, ab = ns.Theme:GetColor("accent")
    title:SetTextColor(ar, ag, ab)
    title:SetText("Obsidian Transcript (Press Ctrl+C to Copy)")

    local closeBtn = ns.UI.CreateButton(f, "Close", 72, 22, function() f:Hide() end)
    closeBtn:SetPoint("TOPRIGHT", -12, -10)

    local box, eb = ns.UI.CreateEditBox(f, 512, 304, true)
    box:SetPoint("TOPLEFT", 14, -42)
    box:SetPoint("BOTTOMRIGHT", -14, 14)

    copyEdit = eb
    copyFrame = f
    f:Hide()
    return f
end

function ChatMod:OpenCopy(textOrChatFrame)
    EnsureCopyWindow()
    ns.RestyleFrame(copyFrame)
    local out = ""
    if type(textOrChatFrame) == "string" then
        out = textOrChatFrame
    elseif textOrChatFrame and textOrChatFrame.GetNumMessages then
        local lines = {}
        local n = textOrChatFrame:GetNumMessages() or 0
        local start = math.max(1, n - 120)
        for i = start, n do
            local msg = textOrChatFrame:GetMessageInfo(i)
            if msg and not ns.IsSecret(msg) then
                lines[#lines + 1] = tostring(msg):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            end
        end
        out = table.concat(lines, "\n")
    end
    copyEdit:SetText(out)
    copyFrame:Show()
    copyEdit:SetFocus()
    copyEdit:HighlightText()
end

local function FormatChatMsg(msg)
    if type(msg) ~= "string" or ns.IsSecret(msg) then return msg end
    local cfg = ns.db and ns.db.chat
    if not cfg then return msg end

    local out = msg
    if cfg.shortChannels then
        out = out:gsub("|Hchannel:([^|]+)|h%[[^%]]*%]|h", function(ch)
            local label = ch
            if ch == "Guild" then label = "G"
            elseif ch == "Party" or ch == "PARTY" then label = "P"
            elseif ch == "Raid" or ch == "RAID" then label = "R"
            elseif ch == "INSTANCE_CHAT" then label = "I"
            elseif ch:find("Officer") then label = "O"
            end
            return "|Hchannel:" .. ch .. "|h[" .. label .. "]|h"
        end)
        out = out:gsub("%[(%d+)%. General[^%]]*%]", "[%1.Gen]")
        out = out:gsub("%[(%d+)%. Trade[^%]]*%]", "[%1.Trd]")
        out = out:gsub("%[(%d+)%. LocalDefense[^%]]*%]", "[%1.Def]")
        out = out:gsub("%[(%d+)%. LookingForGroup[^%]]*%]", "[%1.LFG]")
    end

    if cfg.urlDetect then
        for _, pat in ipairs(URL_PATTERNS) do
            out = out:gsub(pat, function(u)
                return "|cff2dd4bf|Hrlyehurl:" .. u .. "|h[" .. u .. "]|h|r"
            end)
        end
    end

    if cfg.timestamps and date then
        local col = cfg.timestampColor or "64748b"
        out = string.format("|cff%s[%s]|r %s", col, date("%H:%M"), out)
    end

    return out
end

local function SkinSingleChatFrame(cf)
    if not cf then return end
    local name = cf.GetName and cf:GetName()
    local cfg = ns.db and ns.db.chat
    if not cfg then return end

    if not hookedFrames[cf] then
        if cf.AddMessage then
            origAddMessage[cf] = cf.AddMessage
            cf.AddMessage = function(self, text, r, g, b, id, ...)
                if ns:IsModuleEnabled("Chat") then
                    text = FormatChatMsg(text)
                end
                return origAddMessage[self](self, text, r, g, b, id, ...)
            end
        end

        local bgFrame = CreateFrame("Frame", nil, cf, "BackdropTemplate")
        bgFrame:SetPoint("TOPLEFT", -6, 6)
        bgFrame:SetPoint("BOTTOMRIGHT", 6, -6)
        bgFrame:SetFrameLevel(math.max(0, (cf:GetFrameLevel() or 1) - 1))
        bgFrame:EnableMouse(false)
        ns.SkinFrame(bgFrame, { bgKey = "bg", borderKey = "borderMuted", borderStyle = "clean", ornaments = false, alpha = 0.85 })
        chatBgFrames[cf] = bgFrame

        if cf.SetMouseWheel or cf.EnableMouseWheel then
            pcall(function()
                cf:EnableMouseWheel(true)
                cf:SetScript("OnMouseWheel", function(self, delta)
                    if not (ns.db and ns.db.chat and ns.db.chat.mouseWheelScroll) then return end
                    local step = (IsShiftKeyDown and IsShiftKeyDown()) and 6 or 1
                    for _ = 1, step do
                        if delta > 0 and self.ScrollUp then self:ScrollUp()
                        elseif delta < 0 and self.ScrollDown then self:ScrollDown() end
                    end
                end)
            end)
        end

        if name == "ChatFrame1" then
            local cbtn = ns.UI.CreateButton(cf, "Copy", 42, 18, function()
                ChatMod:OpenCopy(cf)
            end)
            cbtn:SetPoint("TOPRIGHT", bgFrame, "TOPRIGHT", -4, -4)
            copyBtns[cf] = cbtn
        end

        hookedFrames[cf] = true
    end

    local bg = chatBgFrames[cf]
    if bg then
        if cfg.skinChat and ns:IsModuleEnabled("Chat") then
            bg:Show()
            ns.RestyleFrame(bg)
        else
            bg:Hide()
        end
    end

    if copyBtns[cf] then
        if cfg.showCopyButton and ns:IsModuleEnabled("Chat") then
            copyBtns[cf]:Show()
        else
            copyBtns[cf]:Hide()
        end
    end

    local eb = cf.editBox or (name and _G[name .. "EditBox"])
    if eb then
        chatEditBoxes[eb] = true
        if cfg.skinChat and ns:IsModuleEnabled("Chat") then
            ns.SkinBlizzardFrame(eb, { bgKey = "card", borderKey = "border", borderStyle = "clean", ornaments = false, alpha = cfg.editBoxAlpha or 0.92 })
            if eb.ClearAllPoints and eb.SetPoint then
                eb:ClearAllPoints()
                if cfg.editBoxTop then
                    eb:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", -4, 10)
                    eb:SetPoint("BOTTOMRIGHT", cf, "TOPRIGHT", 4, 10)
                else
                    eb:SetPoint("TOPLEFT", cf, "BOTTOMLEFT", -4, -10)
                    eb:SetPoint("TOPRIGHT", cf, "BOTTOMRIGHT", 4, -10)
                end
            end
        else
            ns.SetBlizzardSkinVisible(eb, false)
        end
    end
end

function ChatMod:Init()
    if not urlCallbackRegistered and EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        urlCallbackRegistered = true
        pcall(EventRegistry.RegisterCallback, EventRegistry, "SetItemRef", function(_, link)
            if not ns:IsModuleEnabled("Chat") then return end
            if type(link) == "string" and link:sub(1, 9) == "rlyehurl:" then
                local url = link:sub(10)
                ChatMod:OpenCopy(url)
            end
        end, ChatMod)
    end
end

function ChatMod:Enable()
end

function ChatMod:Disable()
    for cf in pairs(hookedFrames) do
        local bg = chatBgFrames[cf]
        if bg then bg:Hide() end
        if copyBtns[cf] then copyBtns[cf]:Hide() end
    end
    for eb in pairs(chatEditBoxes) do
        ns.SetBlizzardSkinVisible(eb, false)
    end
end

function ChatMod:Apply()
    local count = NUM_CHAT_WINDOWS or 10
    for i = 1, count do
        local cf = _G["ChatFrame" .. i]
        if cf then
            SkinSingleChatFrame(cf)
        end
    end
end

ns:RegisterModule("Chat", {
    title = "Obsidian Chat",
    desc = "Themed chat frame & EditBox, short channel tags, timestamps, clickable URLs, mousewheel scroll, and Copy Transcript button.",
    order = 65,
    defaultEnabled = true,
}, ChatMod)
