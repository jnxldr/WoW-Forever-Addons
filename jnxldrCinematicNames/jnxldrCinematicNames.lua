-- jnxldrCinematicNames: all names above heads off while the UI is hidden with Toggle User Interface (Alt+Z), and your
-- own settings back when the UI returns (Alt+Z again, or Escape).
--
-- The TOGGLEUI binding calls SetUIVisibility(false) to hide the UI and SetUIVisibility(true) to show it; Escape with the
-- UI hidden also calls SetUIVisibility(true). The add-on hooks that function, so cinematics and full-screen frames that
-- hide UIParent some other way don't touch your names.
--
-- Names come from the UnitName* CVars below (Options > Interface > Names). CVars this client doesn't have are skipped.
-- Nameplates need nothing: the game hides them with the UI.
local CVARS = {
    "UnitNameOwn",
    "UnitNameNPC", "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName",
    "UnitNameNonCombatCreatureName",
    "UnitNameFriendlyPlayerName", "UnitNameEnemyPlayerName",
    "UnitNameFriendlyMinionName", "UnitNameEnemyMinionName",
    "UnitNameFriendlyPetName", "UnitNameEnemyPetName",
    "UnitNameFriendlyGuardianName", "UnitNameEnemyGuardianName",
    "UnitNameFriendlyTotemName", "UnitNameEnemyTotemName",
}

local C = C_CVar or {}
local SetCV, GetCV = C.SetCVar or SetCVar, C.GetCVar or GetCVar

local function say(msg) print("|cff66ccffjnxldrCinematicNames|r: " .. msg) end

-- jnxldrCinematicNamesDB.saved = { cvar = value } while names are off; kept in SavedVariables so a /reload, logout or
-- crash with the UI hidden still gives your names back at the next login.
local function db()
    if type(jnxldrCinematicNamesDB) ~= "table" then jnxldrCinematicNamesDB = {} end
    local d = jnxldrCinematicNamesDB
    if d.enabled == nil then d.enabled = true end
    return d
end

local function current(name)
    local ok, v = pcall(GetCV, name)
    if ok then return v end
end

local function setOne(name, value)
    if current(name) ~= nil and current(name) ~= value then pcall(SetCV, name, value) end
end

local function namesOff()
    for name in pairs(db().saved) do setOne(name, "0") end
end

-- UI hidden: remember the current values (once), then switch every name off.
local function hide()
    local d = db()
    if not d.enabled or d.saved then return end
    d.saved = {}
    for _, name in ipairs(CVARS) do
        local v = current(name)
        if v ~= nil then d.saved[name] = v end
    end
    namesOff()
end

-- UI shown: put the remembered values back.
local function restore()
    local d = db()
    if not d.saved then return end
    for name, v in pairs(d.saved) do setOne(name, v) end
    d.saved = nil
end

hooksecurefunc("SetUIVisibility", function(shown)
    if shown then restore() else hide() end
end)

-- Other add-ons may switch names back on while the UI is hidden (jnxldrNoCityNames does on zone and resting changes).
-- Switch them off again one frame later, after those add-ons have handled the same event.
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_UPDATE_RESTING", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
                     "ZONE_CHANGED_INDOORS", "PLAYER_REGEN_ENABLED" }) do
    f:RegisterEvent(e)
end
f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        -- The UI always starts shown, so anything still saved is from a session that ended with the UI hidden.
        if db().saved then
            restore()
            say("names from before the UI was hidden restored.")
        end
        return
    end
    if db().saved then
        C_Timer.After(0, function()
            if db().saved then namesOff() end
        end)
    end
end)

SLASH_JNXLDRCINEMATICNAMES1 = "/cinames"
SlashCmdList.JNXLDRCINEMATICNAMES = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    local d = db()
    if cmd == "on" or cmd == "off" then
        d.enabled = (cmd == "on")
        say(d.enabled and "on: names go off with Alt+Z." or "off: Alt+Z leaves names alone.")
    elseif cmd == "status" then
        say((d.enabled and "on" or "off") .. (d.saved and " | names off, values saved" or ""))
        for _, name in ipairs(CVARS) do
            local v = current(name)
            if v ~= nil then
                print(("  %s = %s%s"):format(name, v, d.saved and d.saved[name] and (" (saved " .. d.saved[name] .. ")") or ""))
            end
        end
    else
        say("/cinames status | on | off")
    end
end
