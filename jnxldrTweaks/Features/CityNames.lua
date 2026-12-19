-- City names (was jnxldrNoCityNames 2.2.0): friendly player names off while resting (cities and inns) or in an extra
-- area (Deeprun Tram, your own list); on everywhere else, dungeons and raids included. Two kinds of name are switched
-- together:
--   UnitNameFriendlyPlayerName      the game's own name above the head (blue)
--   nameplateShowFriendlyPlayers    friendly player nameplates, which EllesmereUI draws as its styled names
--                                   (older clients call it nameplateShowFriends; whichever exists is used)
--
-- Friendly player minions (pets, totems, guardians): hidden in the same places, but outside, the values from before
-- are put back (kept in the account data as minionsSaved, so it survives a logout in a city). Can be left alone.
--   UnitNameFriendlyMinionName          the game's own minion name above the head
--   nameplateShowFriendlyPlayerMinions  minion nameplates (nameplateShowFriendlyMinions on other clients)
--
-- Switching the feature off shows names again (as /nocitynames off did); it now stays off for the character until
-- switched on, instead of until the next login.
local _, ns = ...
local KEY = "citynames"

local CVARS = { "UnitNameFriendlyPlayerName", "nameplateShowFriendlyPlayers", "nameplateShowFriends" }
local MINION_CVARS = { "UnitNameFriendlyMinionName", "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyMinions" }

-- Built-in extra areas (names hidden), by instance map ID (GetInstanceInfo's 8th value). Yours go to the saved data.
local BUILTIN_INSTANCES = {
    [369] = "Deeprun Tram",
}

-- "Add this area" refuses continents, so a whole continent can't be added by accident.
local CONTINENT_INSTANCES = { [0] = true, [1] = true, [530] = true, [571] = true }

local C = C_CVar or {}
local SetCV, GetCV = C.SetCVar or SetCVar, C.GetCVar or GetCVar

local pending = false -- a change waiting for combat to end (nameplate CVars are protected in combat)
local refused = {}    -- CVar name -> true when the game refused our last write

local function say(msg) ns.say(msg, KEY) end

-- maps: uiMapID -> name; instances: instance map ID -> name; minions: switch minion names too;
-- minionsSaved: CVar -> value before we hid it.
local function db() return ns.DB(KEY) end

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

-- Writes value to one CVar if this client has it; returns false if the game refused.
local function setOne(name, value)
    if current(name) == nil or current(name) == value then return true end
    local ok, res = pcall(SetCV, name, value)
    if ok and res ~= false and current(name) == value then
        refused[name] = nil
        return true
    end
    if not refused[name] then say(("the game refused %s = %s. /nocitynames status"):format(name, value)) end
    refused[name] = true
    return false
end

-- Minions: hide (remembering the old values) or put the remembered values back.
local function hideMinions()
    local saved = db().minionsSaved
    for _, name in ipairs(MINION_CVARS) do
        local v = current(name)
        if v ~= nil and v ~= "0" and saved[name] == nil then saved[name] = v end
        setOne(name, "0")
    end
end

local function restoreMinions()
    local saved = db().minionsSaved
    for name, v in pairs(saved) do
        if setOne(name, v) or current(name) == nil then saved[name] = nil end
    end
end

-- Writes value to every player CVar this client has, and hides or restores minion names to match.
local function setAll(value)
    for _, name in ipairs(CVARS) do setOne(name, value) end
    if value == "0" and db().minions then hideMinions() else restoreMinions() end
end

local function inSync(value)
    for _, name in ipairs(CVARS) do
        local v = current(name)
        if v ~= nil and v ~= value then return false end
    end
    if value == "0" and db().minions then
        for _, name in ipairs(MINION_CVARS) do
            local v = current(name)
            if v ~= nil and v ~= "0" then return false end
        end
    elseif next(db().minionsSaved) then
        return false
    end
    return true
end

local function update()
    if not ns.running[KEY] or followerDungeon() then pending = false return end
    local want = wanted()
    if inSync(want) then pending = false ns.Changed(KEY) return end
    if InCombatLockdown() then pending = true ns.Changed(KEY) return end
    pending = false
    setAll(want)
    ns.Changed(KEY)
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" and not pending then return end
    update()
end)
local EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_UPDATE_RESTING", "ZONE_CHANGED_NEW_AREA",
                 "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_REGEN_ENABLED" }

-- ===== Areas =====
-- The current map if it has a uiMapID, else the current instance map.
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

local function removeArea(kind, id)
    local d = db()
    local list = kind == "map" and d.maps or d.instances
    local name = list[id]
    if not name then return false end
    list[id] = nil
    say("removed " .. name .. ".")
    update()
    return true
end

local function removeHere()
    local mapID, instanceID, zone = here()
    local d, removed = db(), false
    if mapID and d.maps[mapID] then d.maps[mapID] = nil; removed = true end
    if instanceID and d.instances[instanceID] then d.instances[instanceID] = nil; removed = true end
    if removed then say("removed " .. zone .. ".") update()
    elseif instanceID and BUILTIN_INSTANCES[instanceID] then say(zone .. " is built in; it can't be removed.")
    else say(zone .. " isn't in your list.") end
end

local function ownAreas()
    local d, out = db(), {}
    for id, name in pairs(d.maps) do out[#out + 1] = { text = ("%s  (map %d)"):format(name, id), value = { "map", id } } end
    for id, name in pairs(d.instances) do
        out[#out + 1] = { text = ("%s  (instance %d)"):format(name, id), value = { "instance", id } }
    end
    table.sort(out, function(a, b) return a.text < b.text end)
    return out
end

local function builtinText()
    local names = {}
    for id, name in pairs(BUILTIN_INSTANCES) do names[#names + 1] = ("%s (instance %d)"):format(name, id) end
    table.sort(names)
    return table.concat(names, ", ")
end

local function setMinions(on)
    db().minions = on and true or false
    if InCombatLockdown() then
        pending = true
    else
        if not on then restoreMinions() end
        update()
    end
    say("minion names (pets, totems) " .. (on and "switched with player names." or "left alone."))
end

-- ===== Status =====
local function hereLine()
    local mapID, instanceID, zone = here()
    local _, iType = GetInstanceInfo()
    local text = ("%s (map %s, instance %s, type %s): names %s"):format(zone, tostring(mapID), tostring(instanceID),
        tostring(iType), reason() and ("hidden, " .. reason()) or "shown")
    if followerDungeon() then text = text .. "; follower dungeon/delve: left to EllesmereUI" end
    if pending then text = text .. "; waiting for combat to end" end
    return text
end

local function cvarLines()
    local lines = {}
    local saved = db().minionsSaved
    local names = {}
    for _, name in ipairs(CVARS) do names[#names + 1] = name end
    for _, name in ipairs(MINION_CVARS) do names[#names + 1] = name end
    for _, name in ipairs(names) do
        local v = current(name)
        if v ~= nil then
            lines[#lines + 1] = ("  %s = %s%s%s"):format(name, v,
                saved[name] and (" (was " .. saved[name] .. ")") or "",
                refused[name] and "  |cffff5555last write refused|r" or "")
        end
    end
    return lines
end

ns.RegisterFeature(KEY, {
    title = "City names",
    description = "Friendly player names (and their pets' and totems') go off while you rest in a city or inn and in "
        .. "the areas listed below, and come back everywhere else, dungeons and raids included. EllesmereUI's styled "
        .. "names follow, as they are friendly nameplates.",
    defaults = { account = { maps = {}, instances = {}, minions = true, minionsSaved = {} } },
    secure = true, -- nameplate CVars can't change in combat: on/off waits for the end of combat
    slash = { "nocitynames" },
    migrate = {
        addon = "jnxldrNoCityNames",
        account = "jnxldrNoCityNamesDB",
        importAccount = function(old, new)
            if old.version ~= 2 then return end -- older lists meant "names on here"; the old add-on drops them too
            if type(old.maps) == "table" then new.maps = ns.copy(old.maps) end
            if type(old.instances) == "table" then new.instances = ns.copy(old.instances) end
            if old.minions ~= nil then new.minions = old.minions end
            -- Minion values the old add-on hid in a city, and what to put back.
            if type(old.minionsSaved) == "table" then new.minionsSaved = ns.copy(old.minionsSaved) end
        end,
    },
    OnEnable = function()
        for _, e in ipairs(EVENTS) do f:RegisterEvent(e) end
        update()
    end,
    OnDisable = function()
        f:UnregisterAllEvents()
        pending = false
        setAll("1") -- names shown, minions back
    end,
    Status = function()
        return reason() and ("hidden, " .. reason()) or "names shown"
    end,
    Command = function(msg)
        local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(%S*)")
        if cmd == "minions" then
            if arg == "on" or arg == "off" then
                setMinions(arg == "on")
            else
                say("minion names are " .. (db().minions and "switched with player names" or "left alone")
                    .. ". /nocitynames minions on | off")
            end
        elseif cmd == "add" then addHere()
        elseif cmd == "remove" then removeHere()
        elseif cmd == "list" then
            say("extra areas where names are hidden (besides resting): " .. builtinText() .. " (built in)")
            for _, it in ipairs(ownAreas()) do print("  " .. it.text) end
        elseif cmd == "status" or cmd == "" then
            say(hereLine())
            for _, line in ipairs(cvarLines()) do print(line) end
            print("  minion names: " .. (db().minions and "switched" or "left alone (/nocitynames minions on)"))
        else
            say("/nocitynames status | add | remove | list | minions on|off | on | off")
        end
    end,
    BuildPage = function(page)
        page:Header("Here")
        page:Status(function()
            if not ns.running[KEY] then return "Off on this character: names are left as you set them." end
            return hereLine() .. "\n" .. table.concat(cvarLines(), "\n")
        end, 8)
        page:Header("Where names are hidden")
        page:Text("While resting (cities and inns), and in these areas. Built in: " .. builtinText() .. ".")
        page:Buttons({ { "Add this area", addHere, "Adds the zone or instance you're in now (not a whole continent)." } })
        page:List(ownAreas, 8, "Remove", function(v) removeArea(v[1], v[2]) end, "No areas of your own.")
        page:Header("Pets and totems")
        page:Check("Hide friendly minion names too (pets, totems, guardians)", function() return db().minions end,
            setMinions, "Outside, the values from before are put back, not forced on.")
    end,
})
