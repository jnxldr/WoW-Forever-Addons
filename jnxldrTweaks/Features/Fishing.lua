-- Quiet fishing (was jnxldrQuietFishing 1.1.0): while a fishing pole is in the main hand
--   Space        casts Fishing; once the line is out and soft interact targets the bobber, it reels in
--                (Interact With Target); if the bobber isn't targeted, it casts again
--   Shift+Space  jumps (Space is taken)
--   sound        music, ambience and speech off, effects on and at least 90 %, so the splash stands out
-- Everything is undone when the pole comes off, or when the feature is switched off.
--
-- Key bindings are temporary override bindings on our own frame: the game's own bindings are never edited.
-- They can only change out of combat, so they are dropped as combat starts (Space jumps again in a fight)
-- and put back when it ends. Changed CVars are recorded in the account data (held) with the value before; a
-- value is only put back if it still has the value we set (a change you made in the meantime wins), and
-- whatever a crash or logout left held is settled at the next login.
local _, ns = ...
local KEY = "fishing"

local CAST_KEY, JUMP_KEY = "SPACE", "SHIFT-SPACE"
local BOBBER = 35591                         -- the fishing bobber's game object ID
local FISHING_RANKS = { 18248, 7732, 7731, 7620 } -- Artisan, Expert, Journeyman, Apprentice

-- CVar -> function(current value) returning the value while fishing.
local SOUND = {
    Sound_EnableAllSound = function() return 1 end,
    Sound_EnableSFX      = function() return 1 end,
    Sound_MusicVolume    = function() return 0 end,
    Sound_AmbienceVolume = function() return 0 end,
    Sound_DialogVolume   = function() return 0 end,
    Sound_SFXVolume      = function(v) return math.max(v, 0.9) end,
}
-- Soft interact must reach the bobber for Space to reel in.
local INTERACT = {
    SoftTargetInteract      = function() return 3 end,            -- on for mouse/keyboard and gamepad
    SoftTargetInteractArc   = function(v) return math.max(v, 2) end,
    SoftTargetInteractRange = function(v) return math.max(v, 30) end,
}

local C = C_CVar or {}
local GetCV, SetCV = C.GetCVar or GetCVar, C.SetCVar or SetCVar

local owner = CreateFrame("Frame", "jnxldrTweaksFishingBindings", UIParent)
local fishingName      -- name of the highest Fishing rank known, nil if none
local poleOn = false   -- pole in the main hand (last check)
local lineOut = false  -- the Fishing channel runs
local reeling = false  -- Space is bound to Interact With Target
local bound = false    -- our override bindings are set
local pending = false  -- a binding change waits for combat to end
local waitRelease = false -- the line ended while Space was held: Space stays on Interact until it is let go
local RELEASE_TIMEOUT = 5 -- seconds; give up waiting after this (Space reads as held for too long)

local function say(msg) ns.say(msg, KEY) end
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) end

local function db() return ns.DB(KEY) end

-------------------------------------------------------------------------------
-- Held CVars
-------------------------------------------------------------------------------
local function same(a, b)
    local x, y = tonumber(a), tonumber(b)
    if x and y then return math.abs(x - y) < 0.001 end
    return a == b
end

local function text(v) return v % 1 == 0 and tostring(v) or string.format("%.2f", v) end

local function hold(set, rules)
    local held = db().held
    held[set] = held[set] or {}
    local mine = held[set]
    for name, rule in pairs(rules) do
        local cur = GetCV(name)
        if cur ~= nil and not secret(cur) then
            local entry = mine[name]
            if entry and not same(cur, entry.applied) then
                mine[name], entry = nil, nil -- changed since we set it: that value is the new "before"
            end
            if not entry then
                local want = text(rule(tonumber(cur) or 0))
                if not same(cur, want) then
                    pcall(SetCV, name, want)
                    local now = GetCV(name)
                    if same(now, want) then mine[name] = { old = cur, applied = now } end
                end
            end
        end
    end
    if next(mine) == nil then held[set] = nil end
end

local function release(set)
    local held = db().held
    local mine = held[set]
    if not mine then return end
    for name, entry in pairs(mine) do
        if type(entry) == "table" and same(GetCV(name), entry.applied) then pcall(SetCV, name, entry.old) end
    end
    held[set] = nil
end

-------------------------------------------------------------------------------
-- Pole, spell, bobber
-------------------------------------------------------------------------------
local function poleInHand()
    local id = GetInventoryItemID("player", INVSLOT_MAINHAND or 16)
    if not id then return false end
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
    return classID == Enum.ItemClass.Weapon and subClassID == Enum.ItemWeaponSubclass.Fishingpole
end

local function resolveFishing()
    fishingName = nil
    for _, id in ipairs(FISHING_RANKS) do
        if IsPlayerSpell(id) then
            fishingName = C_Spell.GetSpellName(id)
            return
        end
    end
end

-- The object ID field of "GameObject-0-<server>-<instance>-<zone>-<ID>-<spawn>"; other fields may be obfuscated.
local function isBobber(guid)
    if type(guid) ~= "string" or secret(guid) then return false end
    return tonumber(guid:match("^GameObject%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)%-")) == BOBBER
end

local function bobberTargeted()
    if not UnitGUID then return false end
    local ok, guid = pcall(UnitGUID, "softinteract")
    return ok and isBobber(guid)
end

-------------------------------------------------------------------------------
-- Bindings (out of combat only)
-------------------------------------------------------------------------------
local function bindSpace()
    if reeling then
        SetOverrideBinding(owner, true, CAST_KEY, "INTERACTTARGET")
    elseif fishingName then
        SetOverrideBindingSpell(owner, true, CAST_KEY, fishingName)
    else
        SetOverrideBinding(owner, true, CAST_KEY, nil) -- no Fishing known: Space keeps its own binding
    end
end

local function applyBindings()
    if InCombatLockdown() then pending = true; return end
    pending, waitRelease = false, false
    ClearOverrideBindings(owner)
    bound = false
    if not poleOn then reeling = false; return end
    reeling = lineOut and bobberTargeted()
    bindSpace()
    SetOverrideBinding(owner, true, JUMP_KEY, "JUMP")
    bound = true
end

local function setReeling(on)
    if not on and waitRelease then return end -- the watcher switches back once Space is let go
    if on == reeling or not bound then return end
    if InCombatLockdown() then pending = true; return end
    reeling = on
    bindSpace()
end

-- A fish that gets away ends the line while the reeling press is still down. The game sends that press's
-- release to whatever Space is bound to by then, so switching Space back to Fishing at once casts again on
-- the release (seen in game with ActionButtonUseKeyDown 1). Keep Interact With Target, which does nothing
-- without a bobber, until Space is let go. Own frame without a parent: its OnUpdate runs with the UI hidden.
local watcher = CreateFrame("Frame")
local waitedSince = 0
local function watchRelease()
    if IsKeyDown(CAST_KEY) and GetTime() - waitedSince < RELEASE_TIMEOUT then return end
    watcher:SetScript("OnUpdate", nil)
    if not waitRelease then return end
    waitRelease = false
    setReeling(lineOut and bobberTargeted())
end

local function lineEnded()
    lineOut = false
    if reeling and type(IsKeyDown) == "function" and IsKeyDown(CAST_KEY) then
        waitRelease, waitedSince = true, GetTime()
        watcher:SetScript("OnUpdate", watchRelease)
    else
        setReeling(false)
    end
end

-------------------------------------------------------------------------------
-- State
-------------------------------------------------------------------------------
local function update()
    poleOn = poleInHand()
    -- Sound CVars aren't protected: follow the pole at once, in combat too.
    if poleOn then hold("sound", SOUND) else release("sound") end
    if InCombatLockdown() then pending = true; ns.Changed(KEY) return end
    if poleOn then hold("interact", INTERACT) else release("interact") end
    applyBindings()
    ns.Changed(KEY)
end

local function bindingName(key)
    local a = GetBindingAction(key, true)
    return (a == nil or a == "") and "(none)" or a
end

local function stateLines()
    local lines = {
        ("Pole %s, Fishing %s, line %s, reeling %s%s"):format(poleOn and "on" or "off", fishingName or "not known",
            lineOut and "out" or "in", reeling and "yes" or "no",
            (pending and ", waiting for combat to end" or "") .. (waitRelease and ", waiting for Space to be let go" or "")),
        ("Space = %s, Shift+Space = %s"):format(bindingName(CAST_KEY), bindingName(JUMP_KEY)),
    }
    local any = false
    for set, mine in pairs(db().held) do
        for name, entry in pairs(mine) do
            any = true
            lines[#lines + 1] = ("  %s %s: %s (was %s)"):format(set, name, tostring(GetCV(name)), tostring(entry.old))
        end
    end
    if not any then lines[#lines + 1] = "  no settings held" end
    return lines
end

owner:SetScript("OnEvent", function(_, event, a1, a2, a3)
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        if a1 == (INVSLOT_MAINHAND or 16) then update() end
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
        -- a3: spell ID
        if fishingName and a3 and not secret(a3) and C_Spell.GetSpellName(a3) == fishingName then
            lineOut = true
            setReeling(bobberTargeted())
        end
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        lineEnded()
    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
        -- a2: the new soft interact target
        setReeling(lineOut and isBobber(a2))
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- Bindings can still change as this fires; give Space back for the fight.
        ClearOverrideBindings(owner)
        bound, reeling, pending = false, false, poleOn
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then update() end
    elseif event == "SPELLS_CHANGED" then
        local before = fishingName
        resolveFishing()
        if fishingName ~= before then applyBindings() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        resolveFishing()
        update()
    end
end)

local EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
                 "SPELLS_CHANGED", "PLAYER_SOFT_INTERACT_CHANGED" }

ns.RegisterFeature(KEY, {
    title = "Quiet fishing",
    description = "With a fishing pole in the main hand, Space casts Fishing and reels in the bobber, Shift+Space "
        .. "jumps, and music, ambience and speech go off with effects up so the splash stands out. All undone when "
        .. "the pole comes off.",
    defaults = { account = { held = {} } },
    secure = true, -- override bindings: switching on or off waits for the end of combat
    slash = { "qfish" },
    migrate = {
        addon = "jnxldrQuietFishing",
        account = "jnxldrQuietFishingDB",
        -- Settings the old add-on holds (a pole was on at logout or is on now) and the values to put back. Without
        -- them a reload with the pole on would keep music at 0 for good.
        importAccount = function(old, new)
            if type(old.held) == "table" then new.held = ns.copy(old.held) end
        end,
    },
    -- Off on this character (and not left to the old add-on this session): give back what an earlier session held.
    OnLogin = function()
        if not ns.WantsOn(KEY) and not ns.blocked[KEY] then
            release("sound")
            release("interact")
        end
    end,
    OnEnable = function()
        for _, e in ipairs(EVENTS) do owner:RegisterEvent(e) end
        owner:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
        owner:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
        resolveFishing()
        update()
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ForeverFishing") then
            say("Forever Fishing is also loaded and binds Space and changes the sound too: disable one of them.")
        end
    end,
    OnDisable = function()
        owner:UnregisterAllEvents()
        watcher:SetScript("OnUpdate", nil)
        ClearOverrideBindings(owner)
        release("sound")
        release("interact")
        poleOn, lineOut, reeling, bound, pending, waitRelease = false, false, false, false, false, false
    end,
    Status = function()
        return poleInHand() and "pole on" or "pole off"
    end,
    Command = function()
        for _, line in ipairs(stateLines()) do say(line) end
    end,
    BuildPage = function(page)
        page:Header("Now")
        page:Status(function()
            if not ns.running[KEY] then return "Off on this character: Space and your sound are left alone." end
            return table.concat(stateLines(), "\n")
        end, 10)
        page:Header("How it works")
        page:Text("Space casts Fishing; when the line is out and the bobber is your soft interact target, Space reels "
            .. "in. Shift+Space jumps while a pole is on. In combat Space jumps again until the fight ends.")
        page:Text("Sound: music, ambience and speech 0, effects on and at least 90 %. Soft interact is widened so the "
            .. "bobber is found. Each value goes back when the pole comes off, unless you changed it meanwhile.")
    end,
})
