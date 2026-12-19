-- Markers (was jnxldrMouseoverMarkers 2.0.0): target-marker keys that mark the unit under the mouse, else your
-- target. Pressing the key again on a unit that already has that marker removes it (like the game's own marker keys).
-- Keys are chosen on the feature's page in the jnxldrTweaks window and saved account-wide.
--
-- How it works (SetRaidTarget is forbidden to add-on code on Forever, so everything runs in Blizzard's secure code):
-- * Each key clicks a hidden SecureActionButton with type "raidtarget" (Blizzard's SECURE_ACTIONS.raidtarget,
--   SecureTemplates.lua): "toggle" clears the marker if the unit has it, else sets it; "clear" removes the unit's
--   marker; "clear-all" removes all.
-- * A secure pre-click snippet sets the button's unit at the moment of the press: the mouseover if there is one, else
--   the target. Secure snippets run in combat too.
-- * Both click edges are registered; useOnKeyDown (matching "cast on key down") makes it act once per press.
-- * The keys are override bindings on top of your own: unbinding a key here (or switching the feature off) brings
--   yours back.
local _, ns = ...
local KEY = "markers"

-- Everything a key can do. mark = marker index (1 Star ... 8 Skull); action = the raidtarget action (default "toggle").
local ACTIONS = {
    { id = "skull",    mark = 8, label = "Skull",    default = "F1" },
    { id = "cross",    mark = 7, label = "Cross",    default = "F2" },
    { id = "square",   mark = 6, label = "Square",   default = "F3" },
    { id = "moon",     mark = 5, label = "Moon",     default = "F4" },
    { id = "triangle", mark = 4, label = "Triangle", default = "F5" },
    { id = "diamond",  mark = 3, label = "Diamond",  default = "F6" },
    { id = "circle",   mark = 2, label = "Circle" },
    { id = "star",     mark = 1, label = "Star" },
    { id = "clear",    action = "clear",     label = "Remove marker" },
    { id = "clearall", action = "clear-all", label = "Remove all markers" },
}
for _, a in ipairs(ACTIONS) do
    a.button = "jnxldrTweaks_Marker_" .. a.id
    a.icon = a.mark and ("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. a.mark) or "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
end

local PICK_UNIT = [[ self:SetAttribute("unit", SecureCmdOptionParse("[@mouseover,exists] mouseover; target")) ]]

local owner = CreateFrame("Frame", "jnxldrTweaksMarkersHeader", UIParent, "SecureHandlerBaseTemplate")
local buttons = {}
local pending = false -- setup waiting for combat to end (secure buttons and bindings can't change in combat)

local function say(msg) ns.say(msg, KEY) end
local function db() return ns.DB(KEY) end
local keyText = function(key) return ns.Widgets.KeyText(key) end

local function defaults()
    local keys = {}
    for _, a in ipairs(ACTIONS) do keys[a.id] = a.default or false end
    return keys
end

local function ours(a) return "CLICK " .. a.button .. ":LeftButton" end

local function setup()
    if InCombatLockdown() then pending = true ns.Changed(KEY) return end
    pending = false
    local keyDown = GetCVarBool("ActionButtonUseKeyDown") and true or false
    ClearOverrideBindings(owner)
    for _, a in ipairs(ACTIONS) do
        local b = buttons[a.id]
        if not b then
            b = CreateFrame("Button", a.button, UIParent, "SecureActionButtonTemplate")
            b:Hide()
            b:RegisterForClicks("AnyDown", "AnyUp")
            b:SetAttribute("type", "raidtarget")
            b:SetAttribute("action", a.action or "toggle")
            if a.mark then b:SetAttribute("marker", a.mark) end
            SecureHandlerWrapScript(b, "OnClick", owner, PICK_UNIT)
            buttons[a.id] = b
        end
        b:SetAttribute("useOnKeyDown", keyDown)
        local key = db().keys[a.id]
        if key then SetOverrideBindingClick(owner, true, key, a.button) end
    end
    ns.Changed(KEY)
end

-- Key changes (shared by the page and the slash command). Return false with a reason when refused.
local function assign(a, key)
    if InCombatLockdown() then return false, "key bindings can't change in combat." end
    local keys = db().keys
    for _, other in ipairs(ACTIONS) do
        if other ~= a and key and keys[other.id] == key then
            keys[other.id] = false
            say(("%s moved from %s to %s."):format(keyText(key), other.label, a.label))
        end
    end
    keys[a.id] = key or false
    if ns.running[KEY] then setup() end
    return true
end

local function resetKeys()
    if InCombatLockdown() then return false, "key bindings can't change in combat." end
    db().keys = defaults()
    if ns.running[KEY] then setup() end
    return true
end

-- The note icon next to a key (title, tooltip text, kind): another add-on's override that wins,
-- or the own binding underneath.
local function note(a)
    local key = db().keys[a.id]
    if not key or not ns.running[KEY] then return nil end
    local name = keyText(key)
    local now = GetBindingAction(key, true)
    if not pending and now ~= ours(a) then
        return "Another add-on's key wins",
            ("%s runs %s, not %s. Unbind it in that add-on, or pick another key here."):format(
                name, tostring(now), a.label), "warn"
    end
    local own = GetBindingAction(key)
    if own and own ~= "" then
        return "Over your own key binding",
            ("%s is also bound to %s in the game's Key Bindings. %s wins while this feature is on; your "
                .. "binding returns when the key is cleared here."):format(name, _G["BINDING_NAME_" .. own] or own,
                a.label), "info"
    end
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_REGEN_DISABLED" then
        ns.Widgets.StopCapture()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then setup() end
    elseif event == "CVAR_UPDATE" then
        if type(arg1) == "string" and arg1:lower() == "actionbuttonusekeydown" then setup() end
    end
end)

ns.RegisterFeature(KEY, {
    title = "Markers",
    description = "Keys that put a target marker on the unit under the mouse, else on your target; pressing the key "
        .. "again on the same unit removes it. Works in combat.",
    defaults = { account = { keys = defaults() } },
    secure = true, -- secure buttons and override bindings: on/off waits for the end of combat
    slash = { "mmarkers" },
    migrate = {
        addon = "jnxldrMouseoverMarkers",
        account = "jnxldrMouseoverMarkersDB",
        importAccount = function(old, new)
            if type(old.keys) ~= "table" then return end
            for _, a in ipairs(ACTIONS) do
                local k = old.keys[a.id]
                if k == false or type(k) == "string" then new.keys[a.id] = k end
            end
        end,
    },
    OnEnable = function()
        local keys = db().keys
        for _, a in ipairs(ACTIONS) do if keys[a.id] == nil then keys[a.id] = false end end
        f:RegisterEvent("PLAYER_REGEN_DISABLED")
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
        f:RegisterEvent("CVAR_UPDATE")
        setup()
    end,
    OnDisable = function()
        f:UnregisterAllEvents()
        ClearOverrideBindings(owner) -- your own bindings are back; the hidden buttons stay, unused
        pending = false
    end,
    Status = function()
        local n = 0
        for _, a in ipairs(ACTIONS) do if db().keys[a.id] then n = n + 1 end end
        return n .. " keys bound"
    end,
    Command = function(msg)
        msg = (msg or ""):lower():match("^%s*(.-)%s*$")
        if msg == "status" then
            say(("cast on key down: %s%s"):format(GetCVarBool("ActionButtonUseKeyDown") and "on" or "off",
                pending and " | keys waiting for combat to end" or ""))
            for _, a in ipairs(ACTIONS) do
                local key = db().keys[a.id]
                local state = ""
                if key then
                    local now = GetBindingAction(key, true)
                    state = now == ours(a) and " |cff55ff55ok|r" or (" |cffff5555bound to " .. tostring(now) .. "|r")
                end
                print(("  %s: %s%s"):format(a.label, keyText(key), state))
            end
        elseif msg == "reset" then
            local ok, why = resetKeys()
            say(ok and "keys reset to F1-F6 (Skull, Cross, Square, Moon, Triangle, Diamond)." or why)
        elseif msg == "" then
            ns.OpenWindow(KEY)
        else
            say("/mmarkers = key settings, /mmarkers status = list the keys, /mmarkers reset = back to F1-F6.")
        end
    end,
    BuildPage = function(page)
        page:Header("Keys")
        page:Text("Click a box, then press a key: Shift, Ctrl and Alt combinations work, so do mouse buttons 3-5 and the "
            .. "wheel over the box. Clear (or a right-click on the box) unbinds one key. Your own key bindings stay underneath and return "
            .. "when a key is unbound here: a grey i after a key means it is over one of yours, an orange alert that "
            .. "another add-on's key wins. Hover the icon for details.")
        for _, a in ipairs(ACTIONS) do
            page:KeyBind({
                icon = a.icon,
                label = a.label,
                get = function() return db().keys[a.id] end,
                set = function(key) return assign(a, key) end,
                note = function() return note(a) end,
            })
        end
        page:Buttons({ { "Reset to F1-F6", function()
            ns.Widgets.StopCapture()
            local ok, why = resetKeys()
            if not ok then say(why) end
        end } })
        page:Status(function()
            if not ns.running[KEY] then return "Off on this character: the keys do nothing and your own bindings work." end
            return pending and "|cffff8040Keys are set when combat ends.|r" or ""
        end)
    end,
})
