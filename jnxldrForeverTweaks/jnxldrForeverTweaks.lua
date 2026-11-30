-- jnxldrForeverTweaks: reapplies your graphics and screenshot CVars at login and after the graphics settings change.
-- ===== Edit your values here. Only the CVars in this table are ever touched. =====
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

-- Used instead of the values above while ground clutter is off (/ftweaks clutter off; saved per account).
-- The game ignores a write below a CVar's minimum (the old value stays), so each list is tried from the left
-- and the first value the game keeps is used. /ftweaks status shows which one that was.
local CLUTTER_OFF = {
    groundEffectDensity = { 0, 1, 2, 4, 8, 12, 16 },
    groundEffectDist    = { 0, 1, 2, 5, 10, 20, 40, 70 },
    groundEffectFade    = { 0, 1, 2, 5, 10, 20, 40, 70 },
}
local chosen = {} -- CVar -> the CLUTTER_OFF value the game accepted at the last apply

-- Prefer C_CVar; fall back to the old globals if a client lacks it.
local C = C_CVar or {}
local SetCV, GetCV, DefaultCV = C.SetCVar or SetCVar, C.GetCVar or GetCVar, C.GetCVarDefault or GetCVarDefault

local accepted = {}  -- what the game reported right after our last apply (clamped values show here)
local enabled = true -- false after /ftweaks reset: no auto-reapply until /ftweaks or next login
local applying = false
local queued         -- action waiting for combat to end
local timerPending = false
local watched = {}
for name in pairs(TWEAKS) do watched[name:lower()] = true end

local function clutterOff() return jnxldrForeverTweaksDB and jnxldrForeverTweaksDB.clutterOff end

-- The value we want for a CVar right now (for a clutter CVar: the accepted one, else the first to try).
local function wanted(name)
    if clutterOff() and CLUTTER_OFF[name] ~= nil then return chosen[name] or CLUTTER_OFF[name][1] end
    return TWEAKS[name]
end

local function say(msg) print("|cff66ccffjnxldrForeverTweaks|r: " .. msg) end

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

local function apply()
    local total, ok, clamped, missing = 0, 0, 0, 0
    applying = true
    for name in pairs(TWEAKS) do
        local want = wanted(name)
        total = total + 1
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
    applying = false
    local s = ("%d/%d applied"):format(ok, total)
    if ok < total then
        local failed = total - ok - clamped - missing
        s = s .. (" (%d clamped, %d missing, %d failed) - /ftweaks status"):format(clamped, missing, failed)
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
    applying = false
    say(("%d/%d reset to defaults. Auto-reapply is off until /ftweaks or your next login."):format(n, total))
end

local function status()
    local names = {}
    for name in pairs(TWEAKS) do names[#names + 1] = name end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    say("requested / current / default")
    for _, name in ipairs(names) do
        local want, now, def = wanted(name), safe(GetCV, name), safe(DefaultCV, name)
        local flag
        local tries = clutterOff() and CLUTTER_OFF[name]
        if now == nil then flag = "|cffff5555does not exist|r"
        elseif tries and chosen[name] == nil then
            flag = ("|cffff5555the game kept none of %s|r"):format(table.concat(tries, ", "))
        elseif same(now, want) then flag = tries and want ~= tries[1] and "|cff55ff55ok (lowest the game keeps)|r" or "|cff55ff55ok|r"
        elseif accepted[name] ~= nil and same(now, accepted[name]) then flag = "|cffffaa00clamped by the game|r"
        else flag = "|cffffaa00changed since last apply|r" end
        print(("  %s: %s / %s / %s  %s"):format(name, tostring(want), now or "-", def or "-", flag))
    end
    print("  Ground clutter: " .. (clutterOff() and "off (/ftweaks clutter on for your values)" or "your values (/ftweaks clutter off for none)"))
    if not enabled then print("  Auto-reapply is off (after /ftweaks reset).") end
end

-- action: "login" / "apply" (print result), "auto" (silent), "reset"
local function run(action)
    if InCombatLockdown() then
        if action ~= "auto" or not queued then queued = action end
        if action == "apply" or action == "reset" then say("in combat; will " .. action .. " when combat ends.") end
        return
    end
    if action == "reset" then return reset() end
    if action ~= "auto" then enabled = true end
    local result = apply()
    if action ~= "auto" then say(result) end
end

-- Reapply only if one of our CVars differs from what the game accepted last time.
-- Our own SetCVar calls are ignored (applying flag) and leave nothing to fix, so this can't loop.
local function changedSinceApply()
    for name in pairs(TWEAKS) do
        local now = safe(GetCV, name)
        if now ~= nil and not same(now, accepted[name]) then return true end
    end
end

local function scheduleReapply()
    if not enabled or applying or timerPending then return end
    timerPending = true
    C_Timer.After(1, function() -- let the client finish applying the slider/preset first
        timerPending = false
        if enabled and changedSinceApply() then run("auto") end
    end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "CVAR_UPDATE" then
        if type(arg1) == "string" then
            local n = arg1:lower()
            if watched[n] or n:find("graphics", 1, true) then scheduleReapply() end
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if queued then local a = queued; queued = nil; run(a) end
    elseif event == "PLAYER_LOGIN" then
        run("login")
        pcall(f.RegisterEvent, f, "CVAR_UPDATE") -- defensive: errors if the event doesn't exist
        for _, frameName in ipairs({ "SettingsPanel", "VideoOptionsFrame" }) do
            local panel = _G[frameName]
            if panel and panel.HookScript then panel:HookScript("OnHide", scheduleReapply) end
        end
    end
end)

SLASH_FOREVERTWEAKS1 = "/ftweaks"
SlashCmdList.FOREVERTWEAKS = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "" then run("apply")
    elseif cmd == "status" then status()
    elseif cmd == "reset" then run("reset")
    elseif cmd == "clutter" then
        local arg = (msg or ""):lower():match("^%s*%S+%s+(%S+)")
        if arg == "off" or arg == "0" or arg == "on" then
            jnxldrForeverTweaksDB = jnxldrForeverTweaksDB or {}
            jnxldrForeverTweaksDB.clutterOff = (arg ~= "on")
            say("ground clutter " .. (clutterOff() and "off" or "back to your values") .. ".")
            run("apply")
        else
            say("ground clutter is " .. (clutterOff() and "off" or "on (your values)") .. ". Usage: /ftweaks clutter off | on")
        end
    else say("usage: /ftweaks [status | reset | clutter off | clutter on]") end
end
