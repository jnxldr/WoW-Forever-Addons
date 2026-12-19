-- Cinematic names (was jnxldrCinematicNames 1.0.0): all names above heads off while the UI is hidden with Toggle User
-- Interface (Alt+Z), and your own settings back when the UI returns (Alt+Z again, or Escape).
--
-- The TOGGLEUI binding calls SetUIVisibility(false) to hide the UI and SetUIVisibility(true) to show it; Escape with the
-- UI hidden also calls SetUIVisibility(true). The feature hooks that function, so cinematics and full-screen frames
-- that hide UIParent some other way don't touch your names.
--
-- Names come from the UnitName* CVars below. CVars this client doesn't have are skipped. Nameplates need nothing: the
-- game hides them with the UI.
local _, ns = ...
local KEY = "cinematic"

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

-- db().saved = { cvar = value } while names are off; saved account-wide, so a /reload, logout or crash with the UI
-- hidden still gives your names back at the next login.
local function db() return ns.DB(KEY) end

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
    if d.saved then return end
    d.saved = {}
    for _, name in ipairs(CVARS) do
        local v = current(name)
        if v ~= nil then d.saved[name] = v end
    end
    namesOff()
    ns.Changed(KEY)
end

-- UI shown: put the remembered values back.
local function restore()
    local d = db()
    if not d.saved then return false end
    for name, v in pairs(d.saved) do setOne(name, v) end
    d.saved = nil
    ns.Changed(KEY)
    return true
end

-- Hooked once at load; does nothing while the feature is off (a hook can't be removed).
hooksecurefunc("SetUIVisibility", function(shown)
    if not ns.running[KEY] then return end
    if shown then restore() else hide() end
end)

-- Other add-ons and features may switch names back on while the UI is hidden (City names does on zone and resting
-- changes). Switch them off again one frame later, after those have handled the same event.
local f = CreateFrame("Frame")
f:SetScript("OnEvent", function()
    if db().saved then
        C_Timer.After(0, function()
            if ns.running[KEY] and db().saved then namesOff() end
        end)
    end
end)
local EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_UPDATE_RESTING", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
                 "ZONE_CHANGED_INDOORS", "PLAYER_REGEN_ENABLED" }

local function statusLine()
    if db().saved then return "Names off now (UI hidden); your values are saved." end
    return "UI shown: names as you set them."
end

ns.RegisterFeature(KEY, {
    title = "Cinematic names",
    description = "All names above heads go off while the UI is hidden with Alt+Z (Toggle User Interface), and your "
        .. "own name settings come back when it returns (Alt+Z again, or Escape).",
    defaults = { account = {} },
    slash = { "cinames" },
    migrate = {
        addon = "jnxldrCinematicNames",
        account = "jnxldrCinematicNamesDB",
        -- Its on/off was account-wide: becomes the default. Saved values are left to the old add-on, which still runs
        -- this session and gives them back itself.
        importAccount = function(old, _, root)
            if old.enabled == false then root.defaults[KEY] = false end
        end,
    },
    -- The UI always starts shown, so values still saved are from a session that ended with the UI hidden.
    OnLogin = function()
        if restore() then ns.say("names from before the UI was hidden restored.", KEY) end
    end,
    OnEnable = function()
        for _, e in ipairs(EVENTS) do f:RegisterEvent(e) end
    end,
    OnDisable = function()
        f:UnregisterAllEvents()
        restore()
    end,
    Status = statusLine,
    Command = function(msg)
        local cmd = (msg or ""):lower():match("^%s*(%S*)")
        if cmd == "status" or cmd == "" then
            ns.say(statusLine(), KEY)
            local d = db()
            for _, name in ipairs(CVARS) do
                local v = current(name)
                if v ~= nil then
                    print(("  %s = %s%s"):format(name, v,
                        d.saved and d.saved[name] and (" (saved " .. d.saved[name] .. ")") or ""))
                end
            end
        else
            ns.say("/cinames status | on | off", KEY)
        end
    end,
    BuildPage = function(page)
        page:Header("Now")
        page:Status(function()
            if not ns.running[KEY] then return "Off on this character: Alt+Z leaves names alone." end
            return statusLine()
        end)
        page:Header("Names it switches")
        page:Text("Own name, NPC names (all, hostile, interactive, quest), non-combat creatures, and friendly and enemy "
            .. "players, minions, pets, guardians and totems.")
    end,
})
