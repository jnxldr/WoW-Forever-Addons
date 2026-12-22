-- /jt (and /jnxldrtweaks): the window, the feature list, and each feature's commands as /jt <feature> <command>.
local _, ns = ...

local function list()
    ns.say("features (on/off for " .. (UnitName("player") or "this character") .. "):")
    for _, key in ipairs(ns.order) do
        local def = ns.features[key]
        local extra = def.Status and select(2, pcall(def.Status)) or nil
        print(("  |cffffd100%s|r (/jt %s): %s%s"):format(def.title, key, ns.State(key),
            type(extra) == "string" and (" - " .. extra) or ""))
    end
end

local function help()
    ns.say("/jt - settings window | /jt list | /jt unlock | lock | /jt <feature> on|off | /jt <feature> <command>")
end

-- /jt <feature> on|off switches the feature for this character; anything else goes to the feature's own commands.
local function run(key, msg)
    local def = ns.features[key]
    local word = (msg or ""):lower():match("^%s*(%S*)")
    if word == "on" or word == "off" then
        ns.say(ns.SetEnabled(key, word == "on"), key)
    elseif word == "" and not def.Command then
        ns.OpenWindow(key)
    elseif def.Command then
        if ns.blocked[key] then
            ns.say(ns.blocked[key] .. " still runs this session; /reload first.", key)
        elseif not ns.running[key] and not def.commandsWhenOff then
            ns.say("off on this character (/jt " .. key .. " on).", key)
        else
            ns.safe(key, "command", def.Command, msg or "")
        end
    else
        ns.OpenWindow(key)
    end
end

SLASH_JNXLDRTWEAKS1 = "/jt"
SLASH_JNXLDRTWEAKS2 = "/jnxldrtweaks"
SlashCmdList.JNXLDRTWEAKS = function(msg)
    local word, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = (word or ""):lower()
    if word == "" then
        ns.ToggleWindow()
    elseif word == "list" or word == "status" then
        list()
    elseif word == "unlock" or word == "lock" then
        ns.SetUnlocked(word == "unlock")
    elseif word == "help" then
        help()
    elseif ns.features[word] then
        run(word, rest)
    else
        help()
    end
end

-- /rl = reload the UI, only if no other add-on (or the game) already has /rl. Checked once every add-on at login has
-- loaded, so add-ons that load before or after this one keep theirs (EllesmereUI, for one, brings its own /rl). Taken
-- or not, nothing else changes; the command runs inside the Enter key press, where reloading is allowed.
local function rlTaken()
    if hash_SlashCmdList and hash_SlashCmdList["/RL"] then return true end
    for key in pairs(SlashCmdList) do
        local i = 1
        local cmd = _G["SLASH_" .. key .. i]
        while cmd do
            if type(cmd) == "string" and cmd:lower() == "/rl" then return true end
            i = i + 1
            cmd = _G["SLASH_" .. key .. i]
        end
    end
    return false
end

local rlFrame = CreateFrame("Frame")
rlFrame:RegisterEvent("PLAYER_LOGIN")
rlFrame:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    if rlTaken() then return end
    SLASH_JNXLDRTWEAKS_RL1 = "/rl"
    SlashCmdList.JNXLDRTWEAKS_RL = function() ReloadUI() end
end)
