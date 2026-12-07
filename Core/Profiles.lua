local addonName, ns = ...

local Profiles = {}
ns.Profiles = Profiles

local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_INV = {}
for i = 1, #B64_CHARS do
    B64_INV[B64_CHARS:sub(i, i)] = i - 1
end

local function ToHex8(num)
    local hex = "0123456789abcdef"
    local out = {}
    local n = math.floor(num)
    for i = 8, 1, -1 do
        local nib = n % 16
        out[i] = hex:sub(nib + 1, nib + 1)
        n = math.floor(n / 16)
    end
    return table.concat(out)
end

local function Adler32(str)
    local s1 = 1
    local s2 = 0
    for i = 1, #str do
        s1 = (s1 + str:byte(i)) % 65521
        s2 = (s2 + s1) % 65521
    end
    return ToHex8(s2 * 65536 + s1)
end

local function Base64Encode(data)
    local out = {}
    local len = #data
    local i = 1
    while i <= len do
        local b1 = data:byte(i) or 0
        local b2 = data:byte(i + 1)
        local b3 = data:byte(i + 2)
        local n = b1 * 65536 + (b2 or 0) * 256 + (b3 or 0)

        local c1 = math.floor(n / 262144) % 64
        local c2 = math.floor(n / 4096) % 64
        local c3 = math.floor(n / 64) % 64
        local c4 = n % 64

        out[#out + 1] = B64_CHARS:sub(c1 + 1, c1 + 1)
        out[#out + 1] = B64_CHARS:sub(c2 + 1, c2 + 1)
        out[#out + 1] = b2 and B64_CHARS:sub(c3 + 1, c3 + 1) or "="
        out[#out + 1] = b3 and B64_CHARS:sub(c4 + 1, c4 + 1) or "="
        i = i + 3
    end
    return table.concat(out)
end

local function Base64Decode(data)
    local clean = data:gsub("%s+", "")
    if (#clean % 4) ~= 0 then
        return nil, "Invalid Base64 length"
    end
    local out = {}
    local i = 1
    while i <= #clean do
        local s1 = clean:sub(i, i)
        local s2 = clean:sub(i + 1, i + 1)
        local s3 = clean:sub(i + 2, i + 2)
        local s4 = clean:sub(i + 3, i + 3)

        local c1 = B64_INV[s1]
        local c2 = B64_INV[s2]
        local c3 = (s3 == "=") and 0 or B64_INV[s3]
        local c4 = (s4 == "=") and 0 or B64_INV[s4]
        if not c1 or not c2 or (s3 ~= "=" and not c3) or (s4 ~= "=" and not c4) then
            return nil, "Invalid Base64 character"
        end
        local n = c1 * 262144 + c2 * 4096 + c3 * 64 + c4
        local b1 = math.floor(n / 65536) % 256
        local b2 = math.floor(n / 256) % 256
        local b3 = n % 256
        out[#out + 1] = string.char(b1)
        if s3 ~= "=" then
            out[#out + 1] = string.char(b2)
        end
        if s4 ~= "=" then
            out[#out + 1] = string.char(b3)
        end
        i = i + 4
    end
    return table.concat(out)
end

local function EscapeStr(s)
    s = tostring(s)
    s = s:gsub("\\", "\\\\")
    s = s:gsub("\r", "")
    s = s:gsub("\n", "\\n")
    return s
end

local function UnescapeStr(s)
    local out = {}
    local i = 1
    local len = #s
    while i <= len do
        local ch = s:sub(i, i)
        if ch == "\\" and i < len then
            local nxt = s:sub(i + 1, i + 1)
            if nxt == "n" then
                out[#out + 1] = "\n"
                i = i + 2
            elseif nxt == "\\" then
                out[#out + 1] = "\\"
                i = i + 2
            else
                out[#out + 1] = nxt
                i = i + 2
            end
        else
            out[#out + 1] = ch
            i = i + 1
        end
    end
    return table.concat(out)
end

local function FormatNumberCanonical(val)
    if val == math.floor(val) then
        return tostring(val)
    end
    local s = string.format("%.4f", val)
    s = s:gsub("0+$", ""):gsub("%.$", "")
    if s == "-0" then s = "0" end
    return s
end

local function FlattenTable(tbl, prefix, lines)
    for k, v in pairs(tbl) do
        local ks = tostring(k)
        if not ks:find("[=\n]") then
            local full = prefix and (prefix .. "." .. ks) or ks
            local tv = type(v)
            if tv == "table" then
                FlattenTable(v, full, lines)
            elseif tv == "boolean" then
                lines[#lines + 1] = full .. "=b:" .. (v and "1" or "0")
            elseif tv == "number" then
                lines[#lines + 1] = full .. "=n:" .. FormatNumberCanonical(v)
            elseif tv == "string" then
                lines[#lines + 1] = full .. "=s:" .. EscapeStr(v)
            end
        end
    end
end

local function SetByPath(root, path, val)
    local cur = root
    local parts = {}
    for seg in path:gmatch("[^%.]+") do
        parts[#parts + 1] = seg
    end
    if #parts == 0 or #parts > 8 then return end
    for i = 1, #parts - 1 do
        local seg = parts[i]
        local key = seg:match("^%d+$") and tonumber(seg) or seg
        if type(cur[key]) ~= "table" then
            cur[key] = {}
        end
        cur = cur[key]
    end
    local last = parts[#parts]
    local lastKey = last:match("^%d+$") and tonumber(last) or last
    cur[lastKey] = val
end

function Profiles:GetCharacterKey()
    local name = ns.SafeString(UnitName and UnitName("player"), "Cultist")
    local realm = ns.SafeString(GetRealmName and GetRealmName(), "Azeroth")
    return name .. " - " .. realm
end

function Profiles:Load()
    RlyehUIDB = RlyehUIDB or {}
    RlyehUICharDB = RlyehUICharDB or {}

    local root = RlyehUIDB
    root.profiles = root.profiles or {}
    root.profileKeys = root.profileKeys or {}
    root.realmGold = root.realmGold or {}
    root.flightTimes = root.flightTimes or {}
    root.accountNotes = root.accountNotes or {}
    root.waypoints = root.waypoints or {}

    RlyehUICharDB.charNotes = RlyehUICharDB.charNotes or {}
    RlyehUICharDB.session = RlyehUICharDB.session or { logins = 0 }
    RlyehUICharDB.session.logins = (RlyehUICharDB.session.logins or 0) + 1

    local charKey = self:GetCharacterKey()
    local profileName = root.profileKeys[charKey] or "Default"
    if not root.profiles[profileName] then
        root.profiles[profileName] = ns.DeepCopy(ns.Defaults)
    else
        ns.MergeDefaults(root.profiles[profileName], ns.Defaults)
    end
    root.profileKeys[charKey] = profileName

    ns.rootDB = root
    ns.charDB = RlyehUICharDB
    ns.activeProfile = profileName
    ns.db = root.profiles[profileName]
end

function Profiles:GetActiveProfileName()
    return ns.activeProfile or "Default"
end

function Profiles:GetProfileList()
    local out = {}
    if ns.rootDB and ns.rootDB.profiles then
        for name in pairs(ns.rootDB.profiles) do
            out[#out + 1] = name
        end
        table.sort(out)
    end
    return out
end

function Profiles:SetProfile(name)
    if not ns.rootDB or not name or name == "" then return false end
    if not ns.rootDB.profiles[name] then
        ns.rootDB.profiles[name] = ns.DeepCopy(ns.Defaults)
    else
        ns.MergeDefaults(ns.rootDB.profiles[name], ns.Defaults)
    end
    ns.rootDB.profileKeys[self:GetCharacterKey()] = name
    ns.activeProfile = name
    ns.db = ns.rootDB.profiles[name]
    ns:Fire("PROFILE_CHANGED", name)
    if ns.RefreshAll then
        ns:RefreshAll()
    end
    return true
end

function Profiles:CreateProfile(name, copyFrom)
    if not ns.rootDB or not name or name == "" then return false end
    local source = (copyFrom and ns.rootDB.profiles[copyFrom]) or ns.db or ns.Defaults
    ns.rootDB.profiles[name] = ns.DeepCopy(source)
    ns.MergeDefaults(ns.rootDB.profiles[name], ns.Defaults)
    return self:SetProfile(name)
end

function Profiles:DeleteProfile(name)
    if not ns.rootDB or not name or name == "Default" or name == ns.activeProfile then
        return false
    end
    ns.rootDB.profiles[name] = nil
    for ck, pk in pairs(ns.rootDB.profileKeys) do
        if pk == name then
            ns.rootDB.profileKeys[ck] = "Default"
        end
    end
    ns:Fire("PROFILE_CHANGED", ns.activeProfile)
    return true
end

function Profiles:ResetProfile()
    if not ns.rootDB then return end
    local name = self:GetActiveProfileName()
    ns.rootDB.profiles[name] = ns.DeepCopy(ns.Defaults)
    ns.db = ns.rootDB.profiles[name]
    ns:Fire("PROFILE_CHANGED", name)
    if ns.RefreshAll then
        ns:RefreshAll()
    end
end

function Profiles:ApplyLayoutPreset(presetKey)
    local preset = ns.LayoutPresets and ns.LayoutPresets[presetKey]
    if not preset or not ns.db then return false end
    for section, patchData in pairs(preset.patch) do
        if type(patchData) == "table" then
            ns.db[section] = ns.db[section] or {}
            for k, v in pairs(patchData) do
                ns.db[section][k] = ns.DeepCopy(v)
            end
        end
    end
    ns:Fire("PROFILE_CHANGED", self:GetActiveProfileName())
    if ns.RefreshAll then
        ns:RefreshAll()
    end
    return true
end

function Profiles:Export(profileName)
    local tbl = (profileName and ns.rootDB and ns.rootDB.profiles[profileName]) or ns.db or ns.Defaults
    local lines = {}
    FlattenTable(tbl, nil, lines)
    table.sort(lines)
    local raw = table.concat(lines, "\n")
    local checksum = Adler32(raw)
    local b64 = Base64Encode(raw)
    return "RLYEH1:" .. checksum .. ":" .. b64
end

function Profiles:Import(str, targetName)
    if type(str) ~= "string" then
        return false, "Input must be a profile string."
    end
    local trimmed = str:match("^%s*(.-)%s*$")
    local checksum, b64 = trimmed:match("^RLYEH1:([0-9a-fA-F]+):([A-Za-z0-9+/=]+)$")
    if not checksum or not b64 then
        return false, "Invalid RLYEH1 header format."
    end
    local raw, err = Base64Decode(b64)
    if not raw then
        return false, err or "Base64 decode failed."
    end
    if Adler32(raw) ~= checksum:lower() then
        return false, "Checksum mismatch: string was modified or truncated."
    end

    local parsed = {}
    local count = 0
    for line in (raw .. "\n"):gmatch("([^\n]*)\n") do
        if line ~= "" then
            local k, t, v = line:match("^([^=]+)=([bns]):(.*)$")
            if k and t and v ~= nil then
                local decoded
                if t == "b" then
                    decoded = (v == "1")
                elseif t == "n" then
                    decoded = tonumber(v)
                elseif t == "s" then
                    decoded = UnescapeStr(v)
                end
                if decoded ~= nil then
                    SetByPath(parsed, k, decoded)
                    count = count + 1
                end
            end
        end
    end

    if count == 0 then
        return false, "No valid settings found in profile payload."
    end

    ns.MergeDefaults(parsed, ns.Defaults)
    local destName = (targetName and targetName ~= "") and targetName or self:GetActiveProfileName()
    if ns.rootDB then
        ns.rootDB.profiles[destName] = parsed
        self:SetProfile(destName)
    else
        ns.db = parsed
    end
    return true, count
end
