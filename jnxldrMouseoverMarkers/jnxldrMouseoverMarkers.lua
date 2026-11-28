-- jnxldrMouseoverMarkers: target-marker keys that mark the unit under the mouse, else your target.
-- Pressing the key again on a unit that already has that marker removes it (like the game's own marker keys).
-- ===== Edit here: key -> marker. 1 Star, 2 Circle, 3 Diamond, 4 Triangle, 5 Moon, 6 Square, 7 Cross, 8 Skull =====
local KEYS = {
    { key = "F1", mark = 8 }, -- Skull
    { key = "F2", mark = 7 }, -- Cross
    { key = "F3", mark = 6 }, -- Square
    { key = "F4", mark = 5 }, -- Moon
    { key = "F5", mark = 4 }, -- Triangle
    { key = "F6", mark = 3 }, -- Diamond
}

local NAMES = { [0] = "clear", "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }

-- How it works (SetRaidTarget is forbidden to add-on code on Forever, so everything runs in Blizzard's secure code):
-- * Each key clicks a hidden SecureActionButton with type "raidtarget" (Blizzard's SECURE_ACTIONS.raidtarget, SecureTemplates.lua):
--   its default action "toggle" clears the marker if the unit has it, else sets it.
-- * A secure pre-click snippet sets the button's unit at the moment of the press: the mouseover if there is one, else the target.
--   Secure snippets run in combat too.
-- * Both click edges are registered; useOnKeyDown (matching "cast on key down") makes it act once per press.
local PICK_UNIT = [[ self:SetAttribute("unit", SecureCmdOptionParse("[@mouseover,exists] mouseover; target")) ]]

local owner = CreateFrame("Frame", "jnxldrMouseoverMarkersHeader", UIParent, "SecureHandlerBaseTemplate")
local buttons = {}
local pending = false -- setup waiting for combat to end (secure buttons and bindings can't change in combat)

local function say(msg) print("|cff66ccffjnxldrMouseoverMarkers|r: " .. msg) end

local function setup()
    if InCombatLockdown() then pending = true return end
    pending = false
    local keyDown = GetCVarBool("ActionButtonUseKeyDown") and true or false
    ClearOverrideBindings(owner)
    for i, k in ipairs(KEYS) do
        local name = "jnxldrMouseoverMarkersButton" .. i
        local b = buttons[i]
        if not b then
            b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
            b:Hide()
            b:RegisterForClicks("AnyDown", "AnyUp")
            b:SetAttribute("type", "raidtarget")
            b:SetAttribute("action", "toggle")
            SecureHandlerWrapScript(b, "OnClick", owner, PICK_UNIT)
            buttons[i] = b
        end
        b:SetAttribute("marker", k.mark)
        b:SetAttribute("useOnKeyDown", keyDown)
        -- Override bindings sit on top of your own: the RAIDTARGET bindings come back when the add-on is disabled.
        SetOverrideBindingClick(owner, true, k.key, name)
    end
end

owner:RegisterEvent("PLAYER_LOGIN")
owner:RegisterEvent("PLAYER_REGEN_ENABLED")
owner:RegisterEvent("CVAR_UPDATE")
owner:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then setup()
    elseif event == "PLAYER_REGEN_ENABLED" then if pending then setup() end
    elseif event == "CVAR_UPDATE" then
        if type(arg1) == "string" and arg1:lower() == "actionbuttonusekeydown" then setup() end
    end
end)

SLASH_MOUSEOVERMARKERS1 = "/mmarkers"
SlashCmdList.MOUSEOVERMARKERS = function()
    say(("cast on key down: %s%s"):format(GetCVarBool("ActionButtonUseKeyDown") and "on" or "off",
        pending and " | setup waiting for combat to end" or ""))
    for i, k in ipairs(KEYS) do
        local action = GetBindingAction(k.key, true)
        local ok = action == "CLICK jnxldrMouseoverMarkersButton" .. i .. ":LeftButton"
        print(("  %s: %s %s"):format(k.key, NAMES[k.mark] or tostring(k.mark),
            ok and "|cff55ff55ok|r" or ("|cffff5555bound to " .. tostring(action) .. "|r")))
    end
end
