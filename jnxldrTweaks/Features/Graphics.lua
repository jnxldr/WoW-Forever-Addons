-- Graphics (was jnxldrForeverTweaks 2.5.0): reapplies your graphics and screenshot CVars at login and after the
-- graphics settings change. Values come from named profiles (account-wide); each character picks one. A profile stores
-- only the values you changed with /jt graphics set or the feature's page (GraphicsOptions.lua); everything else comes
-- from the built-in values below.
--
-- Switching the feature off stops reapplying and gives the past-the-menu and NPC-name CVars back to the game's own
-- values; the built-in ones stay as they are until the game's settings change them (/jt graphics reset puts them back
-- to the engine defaults while the feature is on).
local _, ns = ...
local KEY = "graphics"
local G = {} -- shared with GraphicsOptions.lua
ns.Graphics = G
-- ===== Built-in values. Only the CVars in this table are ever touched. =====
local TWEAKS = {
    groundEffectDensity         = 256, -- grass/flora density (engine max)
    groundEffectDist            = 500, -- grass draw distance (engine max)
    groundEffectFade            = 370, -- grass starts fading here: soft edge before 500
    ResampleAlwaysSharpen       = 0,   -- sharpening at 100% render scale
    weatherDensity              = 3,   -- denser rain/snow
    cameraDistanceMaxZoomFactor = 4,   -- further camera zoom-out
    cameraZoomSpeed             = 35,  -- mouse-wheel zoom speed (default 20, max 50)
    screenshotFormat            = "png", -- lossless (default jpeg; tga is the documented lossless fallback)
    screenshotQuality           = 10,  -- JPEG quality 1-10 (default 3); only used if the format falls back to jpeg
}

-- ===== Past the game's graphics menu. These have no built-in value: the game's own value (from its graphics settings)
-- stays unless a profile sets one. The values here make up the Max profile, created once (delete it if you don't want it).
-- When the active profile no longer sets one, the value the game had before is put back. =====
local EXTRAS = {
    lodObjectMinSize   = 0,    -- objects smaller than this aren't drawn (the menu's highest Environment Detail leaves some out)
    lodObjectCullSize  = 8,    -- objects this small get culled at range (menu's highest: 14)
    shadowTextureSize  = 4096, -- sharper shadows (Ultra High shadows: 2048)
    horizonStart       = 6000, -- full-detail terrain before the low-detail horizon (menu's highest: 4000)
    terrainLodDist     = 1000, -- terrain stays detailed further out (menu's highest: 650)
    wmoLodDist         = 800,  -- buildings (WMOs) stay detailed further out (menu: 400)
    doodadLodScale     = 200,  -- small objects (doodads) stay detailed further out (menu's highest: 150)
    lodObjectFadeScale = 200,  -- objects fade out further away (menu's highest: 150)
}
local MAX_PROFILE = "Max"

-- ===== Ready-made profiles, each created once (a deleted one stays deleted). Values only where they differ from TWEAKS.
-- MidRange = the game's own look for these CVars on a mid-range setup: game defaults with the Ground Clutter slider at 4,
-- weather 1, the menu's highest camera distance (factor 2); past-the-menu CVars and NPC names left to the game.
-- Super = the built-in values plus most of Max, with the two costliest object CVars kept at the menu's level
-- (lodObjectMinSize 30, lodObjectCullSize 16), and NPC names for quest and interactive NPCs only. =====
local PRESETS = {
    { name = MAX_PROFILE, values = EXTRAS },
    { name = "Super", values = {
        lodObjectMinSize               = 30,
        lodObjectCullSize              = 16,
        shadowTextureSize              = 4096,
        horizonStart                   = 6000,
        terrainLodDist                 = 1000,
        wmoLodDist                     = 800,
        doodadLodScale                 = 200,
        lodObjectFadeScale             = 200,
        UnitNameFriendlySpecialNPCName = 1,
        UnitNameInteractiveNPC         = 1,
        UnitNameHostleNPC              = 0,
        UnitNameNPC                    = 0,
    } },
    { name = "MidRange", values = {
        groundEffectDensity         = 32,
        groundEffectDist            = 160,
        groundEffectFade            = 70,
        weatherDensity              = 1,
        cameraDistanceMaxZoomFactor = 2,
        cameraZoomSpeed             = 20,
        screenshotFormat            = "jpeg",
        screenshotQuality           = 3,
    } },
}

-- ===== NPC names (Options > Interface > Names > NPC Names). The game's dropdown only offers presets of these four
-- switches; a profile can set each one on its own (e.g. quest + interactive without hostile). Like EXTRAS they have no
-- built-in value: the game's setting stays unless the profile sets one, and is put back when it no longer does.
-- The numbers are only the type marker (0/1 switches). =====
local NPC_NAMES = {
    UnitNameFriendlySpecialNPCName = 1, -- quest NPCs
    UnitNameHostleNPC              = 1, -- hostile NPCs (the game's spelling)
    UnitNameInteractiveNPC         = 1, -- NPCs you can talk to: vendors and the like
    UnitNameNPC                    = 1, -- every NPC
}

-- CVars with no built-in value, left to the game unless the profile sets them.
local OPTIONAL = {}
for name, v in pairs(EXTRAS) do OPTIONAL[name] = v end
for name, v in pairs(NPC_NAMES) do OPTIONAL[name] = v end

-- Used instead of the profile's values while its ground clutter is off (/jt graphics clutter off).
-- The game ignores a write below a CVar's minimum (the old value stays), so each list is tried from the left
-- and the first value the game keeps is used. /jt graphics status shows which one that was.
local CLUTTER_OFF = {
    groundEffectDensity = { 0, 1, 2, 4, 8, 12, 16 },
    groundEffectDist    = { 0, 1, 2, 5, 10, 20, 40, 70 },
    groundEffectFade    = { 0, 1, 2, 5, 10, 20, 40, 70 },
}
local DEFAULT_PROFILE = "Default"
local chosen = {} -- CVar -> the CLUTTER_OFF value the game accepted at the last apply

-- Prefer C_CVar; fall back to the old globals if a client lacks it.
local C = C_CVar or {}
local SetCV, GetCV, DefaultCV = C.SetCVar or SetCVar, C.GetCVar or GetCVar, C.GetCVarDefault or GetCVarDefault

local accepted = {}  -- what the game reported right after our last apply (clamped values show here)
local enabled = true -- false after /jt graphics reset: no auto-reapply until /jt graphics or next login
local applying = false
local queued         -- action waiting for combat to end
local timerPending = false
local ALL = {} -- every CVar this add-on may touch
for name in pairs(TWEAKS) do ALL[name] = true end
for name in pairs(OPTIONAL) do ALL[name] = true end
local watched, canonical = {}, {} -- lower-case CVar name -> true / -> name as in TWEAKS or OPTIONAL
for name in pairs(ALL) do watched[name:lower()] = true; canonical[name:lower()] = name end

local function sortedNames()
    local names = {}
    for name in pairs(ALL) do names[#names + 1] = name end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

local function say(msg) ns.say(msg, KEY) end

-- ===== Saved data =====
-- account:   { version = 2, profiles = { [name] = { values = { [cvar] = value }, clutterOff = bool } },
--              gameValues = { [optional cvar] = the game's value before a profile took it over },
--              created = { [preset name] = true once that PRESETS profile was made } }
-- character: { profile = name }
local function db()
    local d = ns.DB(KEY)
    if type(d.profiles) ~= "table" then d.profiles = {} end
    if d.version ~= 2 then
        -- 1.2.x kept one account-wide clutter switch. It is dropped: Default starts with
        -- ground clutter on (the built-in values); turn it off per profile with /jt graphics clutter off.
        d.clutterOff, d.version = nil, 2
    end
    if type(d.profiles[DEFAULT_PROFILE]) ~= "table" then d.profiles[DEFAULT_PROFILE] = {} end
    if type(d.gameValues) ~= "table" then d.gameValues = {} end
    if type(d.created) ~= "table" then d.created = {} end
    if d.maxCreated then d.created[MAX_PROFILE], d.maxCreated = true, nil end -- 2.4.x kept one flag for Max
    for _, preset in ipairs(PRESETS) do
        if not d.created[preset.name] then -- once: a deleted preset stays deleted
            local taken = false
            for n in pairs(d.profiles) do if n:lower() == preset.name:lower() then taken = true end end
            if not taken then
                local values = {}
                for k, v in pairs(preset.values) do values[k] = v end
                d.profiles[preset.name] = { values = values }
            end
            d.created[preset.name] = true
        end
    end
    for _, p in pairs(d.profiles) do
        if type(p) == "table" and type(p.values) ~= "table" then p.values = {} end
    end
    return d
end

-- Name of an existing profile, matched without regard to case; nil if there is none.
local function findProfile(name)
    if not name or name == "" then return nil end
    local profiles = db().profiles
    if type(profiles[name]) == "table" then return name end
    local lower = name:lower()
    for n, p in pairs(profiles) do
        if type(p) == "table" and n:lower() == lower then return n end
    end
end

-- The active profile's name for this character (falls back to Default if its profile was deleted).
local function charDB() return ns.CharDB(KEY) end

local function activeName()
    local name = findProfile(charDB().profile) or DEFAULT_PROFILE
    charDB().profile = name
    return name
end

local function active() return db().profiles[activeName()] end

local function clutterOff() return active().clutterOff == true end

-- Whether the active profile sets this CVar (built-in ones always; an OPTIONAL one only if the profile has a value).
local function managed(name) return TWEAKS[name] ~= nil or active().values[name] ~= nil end

local function isNumber(name) return type(TWEAKS[name] or OPTIONAL[name]) == "number" end

-- The profile's value for a CVar (its own, else the built-in one; nil for an OPTIONAL CVar it doesn't set).
local function profileValue(name)
    local v = active().values[name]
    if v == nil then return TWEAKS[name] end
    return v
end

-- The value we want for a CVar right now (for a clutter CVar: the accepted one, else the first to try).
local function wanted(name)
    if clutterOff() and CLUTTER_OFF[name] ~= nil then return chosen[name] or CLUTTER_OFF[name][1] end
    return profileValue(name)
end

local function safe(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if ok then return v end
end

local function same(a, b)
    if a == nil or b == nil then return false end
    local x, y = tonumber(a), tonumber(b)
    if x and y then return math.abs(x - y) < 1e-4 end
    return tostring(a) == tostring(b)
end

local function trySet(name, value)
    local ok, res = pcall(SetCV, name, tostring(value))
    return ok and res ~= false -- C_CVar.SetCVar returns false on failure; the old global returns nothing
end

-- An OPTIONAL CVar the active profile doesn't set: put back the game's value from before we took it over.
local function giveBack(name)
    local d = db()
    local orig = d.gameValues[name]
    if orig ~= nil and safe(GetCV, name) ~= nil then trySet(name, orig) end
    d.gameValues[name] = nil
    accepted[name] = nil
end

-- Before writing an OPTIONAL CVar: remember the game's value the first time, and again whenever the game changed it
-- since our last write (its graphics menu and NPC Names dropdown set these), so giveBack restores the menu's current choice.
local function rememberGameValue(name)
    local d, now = db(), safe(GetCV, name)
    if now == nil then return end
    if d.gameValues[name] == nil or (accepted[name] ~= nil and not same(now, accepted[name])) then
        d.gameValues[name] = now
    end
end

local function apply()
    local total, ok, clamped, missing = 0, 0, 0, 0
    applying = true
    for name in pairs(ALL) do
        if not managed(name) then
            giveBack(name)
        else
            local want = wanted(name)
            total = total + 1
            if OPTIONAL[name] ~= nil then rememberGameValue(name) end
            local tries = clutterOff() and CLUTTER_OFF[name]
            if not tries then chosen[name] = nil end
            if safe(GetCV, name) == nil then
                missing = missing + 1
            elseif tries then
                chosen[name] = nil
                for _, v in ipairs(tries) do
                    if trySet(name, v) and same(safe(GetCV, name), v) then chosen[name] = v break end
                end
                accepted[name] = safe(GetCV, name)
                if chosen[name] ~= nil then ok = ok + 1 else clamped = clamped + 1 end
            elseif trySet(name, want) then
                local now = safe(GetCV, name)
                accepted[name] = now
                if same(now, want) then ok = ok + 1 else clamped = clamped + 1 end
            end
        end
    end
    applying = false
    local s = ("profile %s: %d/%d applied"):format(activeName(), ok, total)
    if ok < total then
        local failed = total - ok - clamped - missing
        s = s .. (" (%d clamped, %d missing, %d failed) - /jt graphics status"):format(clamped, missing, failed)
    end
    return s
end

local function reset()
    enabled = false
    applying = true
    local n, total = 0, 0
    for name in pairs(TWEAKS) do
        total = total + 1
        local def = safe(DefaultCV, name)
        if def ~= nil and trySet(name, def) then n = n + 1 end
    end
    for name in pairs(OPTIONAL) do -- back to the game's own values (its menus), not the engine defaults
        if db().gameValues[name] ~= nil then
            total = total + 1
            giveBack(name)
            n = n + 1
        end
    end
    applying = false
    say(("%d/%d reset to defaults. Auto-reapply is off until /jt graphics or your next login."):format(n, total))
end

local function status()
    say(("profile %s. requested / current / default (* = set in this profile)"):format(activeName()))
    local own = active().values
    local left = {}
    for _, name in ipairs(sortedNames()) do
        if not managed(name) then left[#left + 1] = ("%s %s"):format(name, safe(GetCV, name) or "-")
        else
            local want, now, def = wanted(name), safe(GetCV, name), safe(DefaultCV, name)
            local flag
            local tries = clutterOff() and CLUTTER_OFF[name]
            if now == nil then flag = "|cffff5555does not exist|r"
            elseif tries and chosen[name] == nil then
                flag = ("|cffff5555the game kept none of %s|r"):format(table.concat(tries, ", "))
            elseif same(now, want) then flag = tries and want ~= tries[1] and "|cff55ff55ok (lowest the game keeps)|r" or "|cff55ff55ok|r"
            elseif accepted[name] ~= nil and same(now, accepted[name]) then flag = "|cffffaa00clamped by the game|r"
            else flag = "|cffffaa00changed since last apply|r" end
            print(("  %s%s: %s / %s / %s  %s"):format(name, own[name] ~= nil and "*" or "", tostring(want), now or "-",
                def or "-", flag))
        end
    end
    if #left > 0 then print("  Left to the game's own settings: " .. table.concat(left, ", ")) end
    print("  Ground clutter: " .. (clutterOff() and "off (/jt graphics clutter on for your values)" or "your values (/jt graphics clutter off for none)"))
    if not enabled then print("  Auto-reapply is off (after /jt graphics reset).") end
end

-- action: "login" / "apply" (print result), "quiet" (apply silently, auto-reapply back on: the settings panel),
-- "auto" (silent), "reset"
local on = false -- the feature runs (set at the start of OnEnable, before the first apply)

local function run(action)
    if not on then ns.Changed(KEY) return end -- off: profile edits are saved, not applied
    if InCombatLockdown() then
        if action ~= "auto" or not queued then queued = action end
        if action == "apply" or action == "reset" then say("in combat; will " .. action .. " when combat ends.") end
        return
    end
    if action == "reset" then reset()
    else
        if action ~= "auto" then enabled = true end
        local result = apply()
        if action == "login" or action == "apply" then say(result) end
    end
    ns.Changed(KEY) -- the page, if open
end

-- Reapply only if one of our CVars differs from what the game accepted last time.
-- Our own SetCVar calls are ignored (applying flag) and leave nothing to fix, so this can't loop.
local function changedSinceApply()
    for name in pairs(ALL) do
        local now = managed(name) and safe(GetCV, name)
        if now and not same(now, accepted[name]) then return true end
    end
end

local function scheduleReapply()
    if not enabled or applying or timerPending then return end
    timerPending = true
    C_Timer.After(1, function() -- let the client finish applying the slider/preset first
        timerPending = false
        -- UI hidden (Alt+Z): leave everything alone. Cinematic names turns the NPC names off then and puts them
        -- back when the UI returns; reapplying here would bring them back mid-run.
        if UIParent and not UIParent:IsShown() then return end
        if ns.running[KEY] and enabled and changedSinceApply() then run("auto") end
    end)
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "CVAR_UPDATE" then
        if type(arg1) == "string" then
            local n = arg1:lower()
            if watched[n] or n:find("graphics", 1, true) then scheduleReapply() end
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if queued then local a = queued; queued = nil; run(a) end
    end
end)

-- The game's Ground Clutter slider fires no CVAR_UPDATE: reapply when its settings panel closes. Hooked once (a hook
-- can't be removed); scheduleReapply does nothing while the feature is off.
local hooked = false
local function hookPanels()
    if hooked then return end
    hooked = true
    for _, frameName in ipairs({ "SettingsPanel", "VideoOptionsFrame" }) do
        local panel = _G[frameName]
        if panel and panel.HookScript then panel:HookScript("OnHide", scheduleReapply) end
    end
end

-- ===== Profile and value changes (used by the slash commands and the settings panel) =====
-- Each returns a message for chat (or nil, message on refusal) and applies the result.
local function copyProfile(p)
    local values = {}
    for k, v in pairs(p.values) do values[k] = v end
    return { values = values, clutterOff = p.clutterOff }
end

local function profileNames()
    local names = {}
    for n, p in pairs(db().profiles) do if type(p) == "table" then names[#names + 1] = n end end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

local function useProfile(name)
    local found = findProfile(name)
    if not found then return nil, ("no profile '%s'. /jt graphics profile new %s creates it."):format(name, name) end
    charDB().profile = found
    run("quiet")
    return "this character now uses profile " .. found .. "."
end

local function newProfile(name)
    name = (name or ""):match("^%s*(.-)%s*$")
    if name == "" then return nil, "a profile needs a name." end
    if findProfile(name) then return nil, "profile " .. findProfile(name) .. " already exists." end
    local from = activeName()
    db().profiles[name] = copyProfile(active())
    charDB().profile = name
    run("quiet")
    return ("profile %s created as a copy of %s; this character now uses it."):format(name, from)
end

local function copyFrom(name)
    local found = findProfile(name)
    if not found then return nil, ("no profile '%s'."):format(name) end
    if found == activeName() then return nil, "that is this character's profile already." end
    db().profiles[activeName()] = copyProfile(db().profiles[found])
    run("quiet")
    return ("copied %s into %s."):format(found, activeName())
end

-- switchAway: delete the profile in use too, moving this character to Default (the panel's Delete button).
local function deleteProfile(name, switchAway)
    local found = findProfile(name)
    if not found then return nil, ("no profile '%s'."):format(name) end
    if found == DEFAULT_PROFILE then return nil, "the Default profile can't be deleted." end
    if found == activeName() then
        if not switchAway then return nil, "switch this character to another profile first." end
        charDB().profile = DEFAULT_PROFILE
    end
    db().profiles[found] = nil
    run("quiet")
    return ("deleted %s. This character and any that used it are on %s now."):format(found, activeName())
end

-- value nil = back to the built-in value. Returns the message, or nil + why.
local function setValue(name, value)
    name = name and canonical[name:lower()]
    if not name then return nil, "not one of this add-on's CVars." end
    local values = active().values
    if value == nil then
        values[name] = nil
        run("quiet")
        if TWEAKS[name] == nil then
            return ("%s back to the game's own value (%s) in profile %s."):format(name, safe(GetCV, name) or "-", activeName())
        end
        return ("%s back to the built-in %s in profile %s."):format(name, tostring(TWEAKS[name]), activeName())
    end
    local v = value
    if isNumber(name) then
        v = tonumber(value)
        if not v then return nil, name .. " takes a number." end
    else
        v = tostring(value)
    end
    if TWEAKS[name] ~= nil and same(v, TWEAKS[name]) then values[name] = nil else values[name] = v end
    run("quiet")
    return ("%s = %s in profile %s.%s"):format(name, tostring(v), activeName(),
        clutterOff() and CLUTTER_OFF[name] and " Ground clutter is off, so this shows after /jt graphics clutter on." or "")
end

local function setClutterOff(off)
    active().clutterOff = off and true or nil
    run("quiet")
    return ("ground clutter %s in profile %s."):format(off and "off" or "back to your values", activeName())
end

-- For the feature's page (GraphicsOptions.lua).
G.KEY = KEY
G.TWEAKS, G.EXTRAS, G.CLUTTER_OFF, G.DEFAULT_PROFILE = TWEAKS, EXTRAS, CLUTTER_OFF, DEFAULT_PROFILE
G.NPC_NAMES = NPC_NAMES
G.managed = managed
-- What a control shows: the profile's value, or the game's current one for an OPTIONAL CVar the profile leaves alone.
G.shownValue = function(name)
    if managed(name) then return profileValue(name) end
    return safe(GetCV, name)
end
G.say, G.db, G.activeName, G.active = say, db, activeName, active
G.clutterOff, G.profileValue, G.profileNames = clutterOff, profileValue, profileNames
G.useProfile, G.newProfile, G.copyFrom, G.deleteProfile = useProfile, newProfile, copyFrom, deleteProfile
G.setValue, G.setClutterOff = setValue, setClutterOff
G.current = function(name) return safe(GetCV, name) end
G.chosen = chosen -- clutter-off values the game kept

-- ===== Commands =====
local function report(msg, err) say(msg or err) end

local function listProfiles()
    say("profiles (account-wide):")
    for _, n in ipairs(profileNames()) do
        local p = db().profiles[n]
        local count = 0
        for _ in pairs(p.values) do count = count + 1 end
        print(("  %s%s: %d own value%s%s"):format(n, n == activeName() and " (this character)" or "", count,
            count == 1 and "" or "s", p.clutterOff and ", ground clutter off" or ""))
    end
    print("  /jt graphics profile use|new|copy|delete <name>")
end

local function profileCommand(rest)
    local sub, name = rest:match("^(%S*)%s*(.-)%s*$")
    sub = (sub or ""):lower()
    if sub == "" or sub == "list" then listProfiles()
    elseif sub == "use" then report(useProfile(name))
    elseif sub == "new" then
        if name == "" then say("usage: /jt graphics profile new <name>") return end
        report(newProfile(name))
    elseif sub == "copy" then report(copyFrom(name))
    elseif sub == "delete" then report(deleteProfile(name, false))
    else
        say("usage: /jt graphics profile [list | use <name> | new <name> | copy <name> | delete <name>]")
    end
end

local function setCommand(rest, unset)
    local cv, value = rest:match("^(%S*)%s*(.-)%s*$")
    local name = cv and canonical[cv:lower()]
    if not name then
        local names = sortedNames()
        say((unset and "usage: /jt graphics unset <cvar>" or "usage: /jt graphics set <cvar> <value>") .. ". CVars: "
            .. table.concat(names, ", "))
        return
    end
    if unset then return report(setValue(name, nil)) end
    if value == "" then say("usage: /jt graphics set " .. name .. " <value>") return end
    report(setValue(name, value))
end

local function command(msg)
    msg = msg or ""
    local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "" then run("apply")
    elseif cmd == "status" then status()
    elseif cmd == "reset" then run("reset")
    elseif cmd == "options" or cmd == "config" or cmd == "settings" then ns.OpenWindow(KEY)
    elseif cmd == "minimap" then say("the minimap button is jnxldrTweaks' now (General page in /jt).")
    elseif cmd == "profile" or cmd == "profiles" then profileCommand(rest)
    elseif cmd == "set" then setCommand(rest, false)
    elseif cmd == "unset" then setCommand(rest, true)
    elseif cmd == "clutter" then
        local arg = rest:lower()
        if arg == "off" or arg == "0" or arg == "on" then
            say(setClutterOff(arg ~= "on"))
        else
            say(("ground clutter is %s in profile %s. Usage: /jt graphics clutter off | on"):format(
                clutterOff() and "off" or "on (your values)", activeName()))
        end
    else say("usage: /jt graphics [options | status | reset | clutter off|on | set <cvar> <value> | unset <cvar> | profile ...]") end
end

ns.RegisterFeature(KEY, {
    title = "Graphics Profiles",
    description = "Your graphics, camera, screenshot and NPC-name settings in named profiles, applied at login and "
        .. "again whenever the game's settings change them. Profiles are shared by the account; each character picks one.",
    defaults = { account = {}, char = {} },
    migrate = {
        addon = "jnxldrForeverTweaks",
        account = "jnxldrForeverTweaksDB",
        char = "jnxldrForeverTweaksCharDB",
        importAccount = function(old, new)
            for k, v in pairs(old) do
                if k ~= "minimap" then new[k] = ns.copy(v) end
            end
        end,
        importChar = function(old, new)
            if type(old.profile) == "string" then new.profile = old.profile end
        end,
    },
    OnEnable = function()
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
        pcall(f.RegisterEvent, f, "CVAR_UPDATE") -- defensive: errors if the event doesn't exist
        hookPanels()
        on, enabled = true, true
        run("login")
    end,
    OnDisable = function()
        on = false
        f:UnregisterAllEvents()
        queued = nil
        if InCombatLockdown() then return end
        applying = true
        for name in pairs(OPTIONAL) do giveBack(name) end
        applying = false
    end,
    secure = true, -- the CVars are written out of combat only; switching waits for the end of combat
    Status = function() return "profile " .. activeName() end,
    Command = command,
    BuildPage = function(page) if G.BuildPage then G.BuildPage(page) end end,
})
