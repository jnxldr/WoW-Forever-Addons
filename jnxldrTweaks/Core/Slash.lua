-- /jt (and /jnxldrtweaks): the window, the feature list, and each feature's commands as /jt <feature> <command>.
-- The old add-ons' commands (def.slash) stay as aliases. They are registered at login, after the takeover check: a
-- feature whose old add-on still runs this session leaves the command to it.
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
    ns.say("/jt - settings window | /jt list | /jt <feature> on|off | /jt <feature> <command>")
end

-- /jt <feature> on|off switches the feature for this character; anything else goes to the feature's own commands.
-- Through an old command (alias), on|off goes to the feature itself when def.aliasOnOff is set (e.g. /plains on|off
-- always meant the racial, not the add-on).
local function run(key, msg, alias)
    local def = ns.features[key]
    local word = (msg or ""):lower():match("^%s*(%S*)")
    if (word == "on" or word == "off") and not (alias and def.aliasOnOff) then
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
    elseif word == "help" then
        help()
    elseif ns.features[word] then
        run(word, rest)
    else
        help()
    end
end

ns.AfterLogin(function()
    for _, key in ipairs(ns.order) do
        local def = ns.features[key]
        if def.slash and not ns.blocked[key] then
            local id = "JNXLDRTWEAKS_" .. key:upper()
            for i, cmd in ipairs(def.slash) do _G["SLASH_" .. id .. i] = "/" .. cmd end
            SlashCmdList[id] = function(msg) run(key, msg, true) end
        end
    end
end)
