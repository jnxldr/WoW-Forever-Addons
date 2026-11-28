-- jnxldrNoCityNames: friendly player names off while resting (cities and inns) or in an extra area (Deeprun Tram, your own
-- list); on everywhere else, dungeons and raids included. Two kinds of name are switched together:
--   UnitNameFriendlyPlayerName      the game's own name above the head (blue)
--   nameplateShowFriendlyPlayers    friendly player nameplates, which EllesmereUI draws as its styled names
--                                   (older clients call it nameplateShowFriends; whichever exists is used)
local CVARS = { "UnitNameFriendlyPlayerName", "nameplateShowFriendlyPlayers", "nameplateShowFriends" }

-- Built-in extra areas (names hidden), by instance map ID (GetInstanceInfo's 8th value). Yours go to jnxldrNoCityNamesDB.
local BUILTIN_INSTANCES = {
    [369] = "Deeprun Tram",
}

local C = C_CVar or {}
local SetCV, GetCV = C.SetCVar or SetCVar, C.GetCVar or GetCVar

local enabled = true -- false after /nocitynames off, until /nocitynames on or the next login
local pending = false -- a change waiting for combat to end (nameplate CVars are protected in combat)
local refused = {}    -- CVar name -> true when the game refused our last write

local function say(msg) print("|cff66ccffjnxldrNoCityNames|r: " .. msg) end

-- Up to 1.3 the area list meant "names on here"; from 2.0 it means "names off here", so the old list is dropped once.
local function db()
    if type(jnxldrNoCityNamesDB) ~= "table" then jnxldrNoCityNamesDB = {} end
    local d = jnxldrNoCityNamesDB
    if d.version ~= 2 then
        d.maps, d.instances, d.inInstances, d.version = {}, {}, nil, 2
    end
    if type(d.maps) ~= "table" then d.maps = {} end           -- uiMapID -> name
    if type(d.instances) ~= "table" then d.instances = {} end -- instance map ID -> name
    return d
end

local function current(name)
    local ok, v = pcall(GetCV, name)
    if ok then return v end
end

-- Where the player is: uiMapID (may be nil, e.g. on maps without a world map), instance map ID, zone name.
local function here()
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local instanceID = select(8, GetInstanceInfo())
    return mapID, instanceID, GetZoneText() or "?"
end

-- Name of the extra area the player is in, or nil.
local function extraArea()
    local mapID, instanceID = here()
    local d = db()
    if mapID and d.maps[mapID] then return d.maps[mapID] end
    if instanceID and (BUILTIN_INSTANCES[instanceID] or d.instances[instanceID]) then
        return BUILTIN_INSTANCES[instanceID] or d.instances[instanceID]
    end
end

-- EllesmereUI hides friendly player plates in follower dungeons and delves and restores them on exit; leave those to it.
local function followerDungeon()
    if C_LFGInfo and C_LFGInfo.IsInLFGFollowerDungeon and C_LFGInfo.IsInLFGFollowerDungeon() then return true end
    return select(3, GetInstanceInfo()) == 208
end

-- Why names are hidden here, or nil when they should show.
local function reason()
    if IsResting() then return "resting" end
    local area = extraArea()
    if area then return "area: " .. area end
end

local function wanted() return reason() and "0" or "1" end

-- Writes value to every CVar this client has; returns true if they all hold it now.
local function setAll(value)
    local all = true
    for _, name in ipairs(CVARS) do
        if current(name) ~= nil and current(name) ~= value then
            local ok, res = pcall(SetCV, name, value)
            if ok and res ~= false and current(name) == value then
                refused[name] = nil
            else
                if not refused[name] then say(("the game refused %s = %s. /nocitynames status"):format(name, value)) end
                refused[name] = true
                all = false
            end
        end
    end
    return all
end

local function inSync(value)
    for _, name in ipairs(CVARS) do
        local v = current(name)
        if v ~= nil and v ~= value then return false end
    end
    return true
end

local function update()
    if not enabled or followerDungeon() then pending = false return end
    local want = wanted()
    if inSync(want) then pending = false return end
    if InCombatLockdown() then pending = true return end
    pending = false
    setAll(want)
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_UPDATE_RESTING", "ZONE_CHANGED_NEW_AREA",
                     "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_REGEN_ENABLED" }) do
    f:RegisterEvent(e)
end
f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" and not pending then return end
    update()
end)

-- /nocitynames add: the current map if it has a uiMapID, else the current instance map.
-- Continents are refused so a whole continent can't be added by accident.
local CONTINENT_INSTANCES = { [0] = true, [1] = true, [530] = true, [571] = true }

local function addHere()
    local mapID, instanceID, zone = here()
    local d = db()
    if mapID then
        d.maps[mapID] = zone
        say(("added %s (map %d): names hidden there."):format(zone, mapID))
    elseif instanceID and not CONTINENT_INSTANCES[instanceID] then
        d.instances[instanceID] = zone
        say(("added %s (instance %d): names hidden there."):format(zone, instanceID))
    else
        say("can't tell where you are; nothing added.")
        return
    end
    update()
end

local function removeHere()
    local mapID, instanceID, zone = here()
    local d, removed = db(), false
    if mapID and d.maps[mapID] then d.maps[mapID] = nil; removed = true end
    if instanceID and d.instances[instanceID] then d.instances[instanceID] = nil; removed = true end
    if removed then say("removed " .. zone .. ".") update()
    elseif instanceID and BUILTIN_INSTANCES[instanceID] then say(zone .. " is built in; it can't be removed here.")
    else say(zone .. " isn't in your list.") end
end

local function list()
    local d = db()
    say("extra areas where names are hidden (besides resting):")
    for id, name in pairs(BUILTIN_INSTANCES) do print(("  %s (instance %d, built in)"):format(name, id)) end
    for id, name in pairs(d.instances) do print(("  %s (instance %d)"):format(name, id)) end
    for id, name in pairs(d.maps) do print(("  %s (map %d)"):format(name, id)) end
end

SLASH_NOCITYNAMES1 = "/nocitynames"
SlashCmdList.NOCITYNAMES = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "off" then
        enabled, pending = false, false
        if InCombatLockdown() then say("in combat: names stay as they are until you leave combat and /nocitynames on.")
        else setAll("1") end
        say("off: names shown, no switching until /nocitynames on or your next login.")
    elseif cmd == "on" then
        enabled = true
        update()
        say("on: names " .. (wanted() == "0" and ("hidden (" .. reason() .. ").") or "shown."))
    elseif cmd == "add" then addHere()
    elseif cmd == "remove" then removeHere()
    elseif cmd == "list" then list()
    elseif cmd == "status" then
        local mapID, instanceID, zone = here()
        local _, iType = GetInstanceInfo()
        say(("%s (map %s, instance %s, type %s) | names %s | %s%s"):format(zone, tostring(mapID), tostring(instanceID),
            tostring(iType),
            reason() and ("hidden: " .. reason()) or "shown",
            enabled and "switching on" or "switching off (/nocitynames on)",
            pending and " | waiting for combat to end" or ""))
        if followerDungeon() then print("  follower dungeon/delve: left to EllesmereUI") end
        for _, name in ipairs(CVARS) do
            local v = current(name)
            if v ~= nil then
                print(("  %s = %s%s"):format(name, v, refused[name] and "  |cffff5555last write refused|r" or ""))
            end
        end
    else
        say("/nocitynames status | add | remove | list | on | off")
    end
end
