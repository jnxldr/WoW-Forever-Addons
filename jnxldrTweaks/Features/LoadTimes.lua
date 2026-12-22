-- Load times: how long each loading screen and each /reload takes, kept with the number of add-ons that were loaded,
-- so you can compare the same trips with more or fewer add-ons.
--
-- Loading screen = LOADING_SCREEN_ENABLED to LOADING_SCREEN_DISABLED (zone changes, instances, boats, hearth).
-- /reload = PLAYER_LOGOUT of the old UI to LOADING_SCREEN_DISABLED of the new one: saving, loading every add-on and
-- entering the world. The start is kept in the saved data over the reload; GetTime() is the computer's clock, so it
-- carries over. A first login isn't timed: its start (the Enter World click) happens before any add-on runs.
local _, ns = ...
local KEY = "loadtimes"
local KEEP = 50          -- records kept (account-wide)
local SHOW = 12          -- lines on the page
local MAX_RELOAD = 300   -- a reload start older than this (seconds) is ignored

local function db() return ns.DB(KEY) end

local function addonCounts()
    local n, eui = 0, false
    local A = C_AddOns
    for i = 1, A.GetNumAddOns() do
        if A.IsAddOnLoaded(i) then
            n = n + 1
            local name = A.GetAddOnInfo(i)
            if name == "EllesmereUI" then eui = true end
        end
    end
    return n, eui
end

local function charName()
    local name, realm = UnitFullName("player")
    return (name or "?") .. "-" .. (realm or GetRealmName() or "?")
end

local function zone()
    local z = GetRealZoneText and GetRealZoneText() or ""
    return z ~= "" and z or (GetZoneText and GetZoneText() or "?")
end

local function fmtRecord(r)
    return ("%s  %-6s %5.1f s  %s  (%d add-ons%s)"):format(date("%m-%d %H:%M", r.t), r.kind, r.s,
        r.zone or "?", r.n or 0, r.eui and ", EUI" or "")
end

local function add(kind, seconds, endedBy)
    if not seconds or seconds < 0 or seconds > 3600 then return end
    local n, eui = addonCounts()
    local r = { kind = kind, s = seconds, t = time(), zone = zone(), char = charName(), n = n, eui = eui, endedBy = endedBy }
    local list = db().history
    table.insert(list, 1, r)
    while #list > KEEP do table.remove(list) end
    if db().chat then ns.say(fmtRecord(r), KEY) end
    ns.Changed(KEY)
end

-- ===== Timing =====
local loadStart       -- GetTime() at LOADING_SCREEN_ENABLED
local reloadStart     -- GetTime() at the old UI's PLAYER_LOGOUT, while waiting for this UI's loading screen to end
local f = CreateFrame("Frame")

local function finishReload(endedBy)
    if not reloadStart then return end
    local s = GetTime() - reloadStart
    reloadStart = nil
    add("reload", s, endedBy)
end

f:SetScript("OnEvent", function(_, event, isInitialLogin, isReloadingUi)
    if event == "LOADING_SCREEN_ENABLED" then
        loadStart = GetTime()
    elseif event == "LOADING_SCREEN_DISABLED" then
        if reloadStart then
            finishReload()
        elseif loadStart then
            add("load", GetTime() - loadStart)
        end
        loadStart = nil
    elseif event == "PLAYER_LOGOUT" then
        -- Also fires on a logout or quit; only a reload uses it (checked at the next PLAYER_ENTERING_WORLD).
        db().logoutAt, db().logoutEpoch = GetTime(), time()
    elseif event == "PLAYER_ENTERING_WORLD" then
        local at, epoch = db().logoutAt, db().logoutEpoch
        db().logoutAt, db().logoutEpoch = nil, nil
        if isReloadingUi and at and epoch then
            local now = GetTime()
            local s = now - at
            -- Both clocks must agree (a restarted computer resets GetTime()).
            if s >= 0 and s < MAX_RELOAD and math.abs((time() - epoch) - s) <= 2 then
                reloadStart = at
                -- If the loading screen's end event doesn't come, count up to entering the world.
                C_Timer.After(15, function()
                    if reloadStart == at then
                        reloadStart = nil
                        add("reload", now - at, "entering world")
                    end
                end)
            end
        end
    end
end)

local EVENTS = { "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD" }

-- ===== Summary =====
local function summary()
    local groups = {}   -- kind .. eui -> { sum, n, min, max }
    for _, r in ipairs(db().history) do
        local g = r.kind .. (r.eui and "+" or "-")
        local x = groups[g] or { sum = 0, n = 0, min = r.s, max = r.s }
        x.sum, x.n = x.sum + r.s, x.n + 1
        x.min, x.max = math.min(x.min, r.s), math.max(x.max, r.s)
        groups[g] = x
    end
    local lines = {}
    for _, kind in ipairs({ "load", "reload" }) do
        for _, eui in ipairs({ "+", "-" }) do
            local x = groups[kind .. eui]
            if x then
                lines[#lines + 1] = ("%s, EUI %s: average %.1f s (%.1f to %.1f) over %d"):format(
                    kind == "load" and "Loading screens" or "Reloads", eui == "+" and "on" or "off",
                    x.sum / x.n, x.min, x.max, x.n)
            end
        end
    end
    if not lines[1] then return "Nothing timed yet." end
    return table.concat(lines, "\n")
end

local function recent()
    local lines = {}
    for i, r in ipairs(db().history) do
        if i > SHOW then break end
        lines[#lines + 1] = fmtRecord(r)
    end
    return lines[1] and table.concat(lines, "\n") or "Nothing timed yet: take a portal, a boat or /reload."
end

-- ===== Memory =====
-- UpdateAddOnMemoryUsage() freezes the game for a moment (up to ~0.1 s with many add-ons), so only on request.
local function measureMemory()
    UpdateAddOnMemoryUsage()
    local A = C_AddOns
    local total, eui, n, top = 0, 0, 0, {}
    for i = 1, A.GetNumAddOns() do
        local kb = GetAddOnMemoryUsage(i) or 0
        if kb > 0 then
            local name = A.GetAddOnInfo(i)
            total, n = total + kb, n + 1
            if name:find("^EllesmereUI") then eui = eui + kb end
            top[#top + 1] = { name = name, kb = kb }
        end
    end
    table.sort(top, function(a, b) return a.kb > b.kb end)
    local m = { t = time(), mb = total / 1024, n = n, euiMb = eui / 1024 }
    db().memory = m
    ns.say(("add-on memory %.1f MB in %d add-ons%s."):format(m.mb, n,
        eui > 0 and (", EllesmereUI %.1f MB"):format(m.euiMb) or ""), KEY)
    for i = 1, math.min(5, #top) do print(("  %s %.1f MB"):format(top[i].name, top[i].kb / 1024)) end
    ns.Changed(KEY)
end

local function memoryLine()
    local m = db().memory
    if not m then return "Not measured yet." end
    return ("%.1f MB in %d add-ons%s (%s)"):format(m.mb, m.n,
        m.euiMb > 0 and (", EllesmereUI %.1f MB"):format(m.euiMb) or "", date("%m-%d %H:%M", m.t))
end

local function clear()
    wipe(db().history)
    db().memory = nil
    ns.say("history cleared.", KEY)
    ns.Changed(KEY)
end

local function statusLine()
    local r = db().history[1]
    if not r then return "Nothing timed yet." end
    return ("Last: %s %.1f s (%d add-ons%s)"):format(r.kind, r.s, r.n or 0, r.eui and ", EUI" or "")
end

ns.RegisterFeature(KEY, {
    title = "Load Times",
    description = "Times each loading screen and each /reload, with the number of add-ons loaded, so you can compare "
        .. "the same trips with more or fewer add-ons. Nothing to set up; results on this page and in /jt loadtimes.",
    defaults = { account = { history = {}, chat = false } },
    OnEnable = function()
        for _, e in ipairs(EVENTS) do f:RegisterEvent(e) end
    end,
    OnDisable = function()
        f:UnregisterAllEvents()
        loadStart, reloadStart = nil, nil
    end,
    Status = statusLine,
    Command = function(msg)
        local cmd = (msg or ""):lower():match("^%s*(%S*)")
        if cmd == "" or cmd == "list" or cmd == "status" then
            ns.say(statusLine(), KEY)
            for line in summary():gmatch("[^\n]+") do print("  " .. line) end
            for line in recent():gmatch("[^\n]+") do print("  " .. line) end
        elseif cmd == "memory" then
            measureMemory()
        elseif cmd == "chat" then
            db().chat = not db().chat
            ns.say("a chat line after each load " .. (db().chat and "on." or "off."), KEY)
            ns.Changed(KEY)
        elseif cmd == "clear" then
            clear()
        else
            ns.say("/jt loadtimes [list] | memory | chat | clear | on | off", KEY)
        end
    end,
    BuildPage = function(page)
        page:Header("Averages")
        page:Status(function()
            if not ns.running[KEY] then return "Off on this character: nothing is timed." end
            return summary()
        end, 4)
        page:Text("The first trips after starting WoW are slower (files not cached yet): compare later trips, and "
            .. "the same places each time.")
        page:Header("Last " .. SHOW)
        page:Status(recent, SHOW)
        page:Check("Print each time in chat", function() return db().chat end,
            function(v) db().chat = v and true or false end)
        page:Header("Add-on memory")
        page:Status(memoryLine)
        page:Buttons({
            { "Measure memory", measureMemory, "Adds up every add-on's memory and prints the top 5 in chat. The game "
                .. "pauses for a moment while it counts. Same as /jt loadtimes memory." },
            { "Clear history", clear, "Forgets every time and the memory reading (all characters)." },
        })
    end,
})
