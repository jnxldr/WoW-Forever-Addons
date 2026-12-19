-- jnxldrTweaks core: the feature registry, saved data and switching features on and off.
--
-- Each file in Features\ calls ns.RegisterFeature(key, def) when it loads. def fields (all optional but title):
--   title        name in the window's sidebar and in chat
--   description  one or two lines at the top of the feature's page
--   defaults     { account = {...}, char = {...} }: filled into the feature's saved tables where a key is missing
--   defaultOn    false = off until switched on (default: on)
--   available    function(): false = does nothing on this character (e.g. a racial for one race)
--   OnLogin      function(): runs at login whether the feature is on or not (cleanup of a previous session)
--   OnEnable     function(): start (events, frames). Runs at login, or when switched on
--   OnDisable    function(): stop. Without one, switching off takes effect after /reload
--   secure       true = OnEnable/OnDisable wait for the end of combat
--   BuildPage    function(page): adds the feature's own controls to its page (UI\Widgets.lua)
--   Status       function(): one line for the window's sidebar tooltip and /jt list
--   Command      function(msg): /jt <key> <msg> (on|off excepted: they switch the feature)
--   Unlock       function(on): Unlock mode switched (UI\Unlock.lua); also called after OnEnable while unlocked
--   migrate      import from the add-on this feature replaces (Core\Migration.lua)
local addonName, ns = ...

ns.name = addonName
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")) or ""
ns.features = {}  -- key -> def
ns.order = {}     -- keys in registration (.toc) order
ns.running = {}   -- key -> true while the feature is started
ns.blocked = {}   -- key -> name of the old add-on that still runs this session (the feature stays off until /reload)

local PREFIX = "|cff66ccffjnxldrTweaks|r"

function ns.say(msg, key)
    local def = key and ns.features[key]
    print(PREFIX .. (def and (" " .. def.title) or "") .. ": " .. msg)
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end
ns.copy = copy

local function fill(t, defaults)
    for k, v in pairs(defaults or {}) do
        if t[k] == nil then t[k] = copy(v) end
    end
    return t
end

function ns.RegisterFeature(key, def)
    if ns.features[key] then error("jnxldrTweaks: feature " .. key .. " registered twice") end
    def.key = key
    ns.features[key] = def
    ns.order[#ns.order + 1] = key
end

-- The feature's saved tables: account-wide and this character's.
function ns.DB(key) return jnxldrTweaksDB.features[key] end
function ns.CharDB(key) return jnxldrTweaksCharDB.features[key] end

-- Errors in one feature are reported (BugSack sees them) but don't stop the others.
local function safe(key, what, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        ns.say(what .. " failed: " .. tostring(err), key)
        local handler = geterrorhandler and geterrorhandler()
        if handler then handler(err) end
    end
    return ok
end
ns.safe = safe

-- ===== Change notifications (the window and the launcher listen) =====
local listeners = {}
function ns.OnChanged(fn) listeners[#listeners + 1] = fn end
function ns.Changed(key)
    for _, fn in ipairs(listeners) do pcall(fn, key) end
end

-- ===== Combat queue =====
local queue = {}
local combat = CreateFrame("Frame")
combat:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    local todo = queue
    queue = {}
    for _, fn in ipairs(todo) do fn() end
end)
function ns.AfterCombat(fn)
    if not InCombatLockdown() then fn() return end
    queue[#queue + 1] = fn
    combat:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- ===== On / off =====
function ns.IsAvailable(key)
    local def = ns.features[key]
    if not def.available then return true end
    local ok, yes = pcall(def.available)
    return ok and yes and true or false
end

-- This character's choice, else the account default, else the feature's own default.
function ns.WantsOn(key)
    local own = jnxldrTweaksCharDB.enabled[key]
    if own ~= nil then return own end
    local default = jnxldrTweaksDB.defaults[key]
    if default ~= nil then return default end
    return ns.features[key].defaultOn ~= false
end

function ns.DefaultOn(key)
    local default = jnxldrTweaksDB.defaults[key]
    if default ~= nil then return default end
    return ns.features[key].defaultOn ~= false
end

-- "on", "off", "unavailable", "blocked" (old add-on runs this session), "reload" (switched off, needs /reload),
-- "pending" (waits for combat to end).
local pendingState = {}
function ns.State(key)
    if ns.blocked[key] then return "blocked" end
    if not ns.IsAvailable(key) then return "unavailable" end
    if pendingState[key] then return "pending" end
    local wants, runs = ns.WantsOn(key), ns.running[key]
    if runs and not wants then return "reload" end
    return runs and "on" or "off"
end

local function start(key)
    local def = ns.features[key]
    if ns.running[key] or ns.blocked[key] or not ns.IsAvailable(key) then return end
    if def.OnEnable and not safe(key, "starting", def.OnEnable) then return end
    ns.running[key] = true
    if ns.unlocked and ns.TellUnlock then ns.TellUnlock(key) end
end

local function stop(key)
    local def = ns.features[key]
    if not ns.running[key] or not def.OnDisable then return end
    safe(key, "stopping", def.OnDisable)
    ns.running[key] = nil
end

local function apply(key)
    local def = ns.features[key]
    local fn = function()
        pendingState[key] = nil
        if ns.WantsOn(key) then start(key) else stop(key) end
        ns.Changed(key)
    end
    if def.secure and InCombatLockdown() then
        pendingState[key] = true
        ns.AfterCombat(fn)
        ns.Changed(key)
    else
        fn()
    end
end

-- Switch a feature on or off for this character. Returns a message for chat.
function ns.SetEnabled(key, on)
    local def = ns.features[key]
    jnxldrTweaksCharDB.enabled[key] = on and true or false
    apply(key)
    local state = ns.State(key)
    if state == "blocked" then return "on for this character; " .. ns.blocked[key] .. " still runs until /reload." end
    if state == "unavailable" then return (on and "on" or "off") .. " for this character, but it does nothing here." end
    if state == "reload" then return "off for this character after /reload." end
    if state == "pending" then return (on and "on" or "off") .. " after combat." end
    return (on and "on" or "off") .. " for this character."
end

-- The account default: used by characters that haven't switched the feature themselves.
function ns.SetDefault(key, on)
    jnxldrTweaksDB.defaults[key] = on and true or false
    if jnxldrTweaksCharDB.enabled[key] == nil then apply(key) else ns.Changed(key) end
end

-- Forget this character's own choice (follow the account default again).
function ns.FollowDefault(key)
    jnxldrTweaksCharDB.enabled[key] = nil
    apply(key)
end

-- ===== Loading =====
local loginHooks = {}
function ns.AfterLogin(fn) loginHooks[#loginHooks + 1] = fn end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= addonName then return end
        self:UnregisterEvent("ADDON_LOADED")
        if type(jnxldrTweaksDB) ~= "table" then jnxldrTweaksDB = {} end
        if type(jnxldrTweaksCharDB) ~= "table" then jnxldrTweaksCharDB = {} end
        local db, char = jnxldrTweaksDB, jnxldrTweaksCharDB
        fill(db, { version = 1, defaults = {}, features = {}, imported = {}, minimap = {} })
        fill(char, { enabled = {}, features = {}, imported = {} })
        for _, key in ipairs(ns.order) do
            local d = ns.features[key].defaults or {}
            db.features[key] = fill(type(db.features[key]) == "table" and db.features[key] or {}, d.account)
            char.features[key] = fill(type(char.features[key]) == "table" and char.features[key] or {}, d.char)
        end
        return
    end
    -- PLAYER_LOGIN: take over from old add-ons first, then cleanup hooks, then start what is on.
    if ns.Migrate then safe(nil, "taking over from the old add-ons", ns.Migrate) end
    for _, key in ipairs(ns.order) do
        local def = ns.features[key]
        if def.OnLogin then safe(key, "login", def.OnLogin) end
    end
    for _, key in ipairs(ns.order) do
        if ns.WantsOn(key) then apply(key) end
    end
    for _, fn in ipairs(loginHooks) do safe(nil, "setup", fn) end
end)
