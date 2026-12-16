-- jnxldrMouseoverMarkers: target-marker keys that mark the unit under the mouse, else your target.
-- Pressing the key again on a unit that already has that marker removes it (like the game's own marker keys).
-- Keys are chosen in the settings panel (Options > AddOns > jnxldrMouseoverMarkers, or /mmarkers) and saved account-wide.
local addonName = ...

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
    a.button = "jnxldrMouseoverMarkers_" .. a.id
    a.icon = a.mark and ("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. a.mark) or "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
end

-- How it works (SetRaidTarget is forbidden to add-on code on Forever, so everything runs in Blizzard's secure code):
-- * Each key clicks a hidden SecureActionButton with type "raidtarget" (Blizzard's SECURE_ACTIONS.raidtarget, SecureTemplates.lua):
--   "toggle" clears the marker if the unit has it, else sets it; "clear" removes the unit's marker; "clear-all" removes all.
-- * A secure pre-click snippet sets the button's unit at the moment of the press: the mouseover if there is one, else the target.
--   Secure snippets run in combat too.
-- * Both click edges are registered; useOnKeyDown (matching "cast on key down") makes it act once per press.
-- * The keys are override bindings on top of your own: unbinding a key here (or disabling the add-on) brings yours back.
local PICK_UNIT = [[ self:SetAttribute("unit", SecureCmdOptionParse("[@mouseover,exists] mouseover; target")) ]]

local owner = CreateFrame("Frame", "jnxldrMouseoverMarkersHeader", UIParent, "SecureHandlerBaseTemplate")
local buttons = {}
local pending = false -- setup waiting for combat to end (secure buttons and bindings can't change in combat)
local db
local refresh = function() end -- set by the panel once it is built

local function say(msg) print("|cff66ccffjnxldrMouseoverMarkers|r: " .. msg) end

local function defaults()
    local keys = {}
    for _, a in ipairs(ACTIONS) do keys[a.id] = a.default or false end
    return keys
end

local function keyText(key)
    if not key then return "Not bound" end
    local t = GetBindingText and GetBindingText(key)
    return (t and t ~= "") and t or key
end

local function ours(a) return "CLICK " .. a.button .. ":LeftButton" end

local function setup()
    if InCombatLockdown() then pending = true return end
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
        local key = db.keys[a.id]
        if key then SetOverrideBindingClick(owner, true, key, a.button) end
    end
    refresh()
end

-- Key changes (shared by the panel and the slash command). Return false with a reason when refused.
local function assign(a, key)
    if InCombatLockdown() then return false, "key bindings can't change in combat." end
    for _, other in ipairs(ACTIONS) do
        if other ~= a and key and db.keys[other.id] == key then
            db.keys[other.id] = false
            say(("%s moved from %s to %s."):format(keyText(key), other.label, a.label))
        end
    end
    db.keys[a.id] = key or false
    setup()
    return true
end

local function resetKeys()
    if InCombatLockdown() then return false, "key bindings can't change in combat." end
    db.keys = defaults()
    setup()
    return true
end

-- ===== Settings panel =====
local panel = CreateFrame("Frame")
panel.name = addonName
local rows = {}
local capturing -- the row waiting for a key

local IGNORE = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true }
local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local function modifiers()
    return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
end

local function stopCapture()
    if not capturing then return end
    local b = capturing.bind
    capturing = nil
    b:EnableKeyboard(false)
    b:EnableMouseWheel(false)
    b:UnlockHighlight()
    refresh()
end

local function finish(row, key)
    stopCapture()
    local ok, why = assign(row.action, key)
    if not ok then say(why) end
end

local function startCapture(row)
    if InCombatLockdown() then return say("key bindings can't change in combat.") end
    stopCapture()
    capturing = row
    local b = row.bind
    b:SetText("|cffffd100Press a key...|r")
    b:LockHighlight()
    b:SetPropagateKeyboardInput(false)
    b:EnableKeyboard(true)
    b:EnableMouseWheel(true)
    row.note:SetText("Escape or a left/right click cancels.")
    row.note:SetTextColor(0.82, 0.82, 0.82)
end

local function Build()
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("jnxldrMouseoverMarkers")

    local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetTextColor(0.82, 0.82, 0.82)
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    hint:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetText("A key marks the unit under the mouse, else your target; pressing it again on the same unit removes the marker.\n"
        .. "Click a box, then press a key: Shift, Ctrl and Alt combinations work, so do mouse buttons 3-5 and the wheel over the box.\n"
        .. "Right-click a box to unbind it. Your own key bindings stay underneath and return when a key is unbound here.")

    local y = -96
    for _, a in ipairs(ACTIONS) do
        local row = { action = a }
        local icon = panel:CreateTexture(nil, "ARTWORK")
        icon:SetSize(22, 22)
        icon:SetPoint("TOPLEFT", 24, y)
        icon:SetTexture(a.icon)

        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetPoint("LEFT", icon, "RIGHT", 8, 0)
        label:SetWidth(140)
        label:SetJustifyH("LEFT")
        label:SetText(a.label)

        local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetSize(150, 24)
        b:SetPoint("LEFT", icon, "RIGHT", 160, 0)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp", "Button4Up", "Button5Up")
        b:SetScript("OnClick", function(_, button)
            if capturing == row then
                if MOUSE[button] then finish(row, modifiers() .. MOUSE[button]) else stopCapture() end
            elseif button == "RightButton" then
                stopCapture()
                if db.keys[a.id] then finish(row, false) end
            elseif button == "LeftButton" then
                startCapture(row)
            end
        end)
        b:SetScript("OnKeyDown", function(_, key)
            if capturing ~= row or IGNORE[key] then return end
            if key == "ESCAPE" then return stopCapture() end
            finish(row, modifiers() .. key)
        end)
        b:SetScript("OnMouseWheel", function(_, delta)
            if capturing == row then finish(row, modifiers() .. (delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")) end
        end)
        row.bind = b

        local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        note:SetPoint("LEFT", b, "RIGHT", 12, 0)
        note:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
        note:SetJustifyH("LEFT")
        note:SetWordWrap(false)
        row.note = note

        rows[#rows + 1] = row
        y = y - 32
    end

    local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reset:SetSize(170, 24)
    reset:SetPoint("TOPLEFT", 24, y - 12)
    reset:SetText("Reset to F1-F6")
    reset:SetScript("OnClick", function()
        stopCapture()
        local ok, why = resetKeys()
        if not ok then say(why) end
    end)

    panel.combat = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    panel.combat:SetPoint("LEFT", reset, "RIGHT", 12, 0)
    panel.combat:SetTextColor(1, 0.5, 0.25)
end

refresh = function()
    if not panel.built then return end
    for _, row in ipairs(rows) do
        if capturing ~= row then
            local a, key = row.action, db.keys[row.action.id]
            row.bind:SetText(key and keyText(key) or "|cff808080Not bound|r")
            local text, r, g, b = "", 0.82, 0.82, 0.82
            if key then
                local now = GetBindingAction(key, true)
                if not pending and now ~= ours(a) then
                    text, r, g, b = "another add-on's key wins: " .. tostring(now), 1, 0.5, 0.25
                else
                    local own = GetBindingAction(key)
                    if own and own ~= "" then text = "over your binding: " .. (_G["BINDING_NAME_" .. own] or own) end
                end
            end
            row.note:SetText(text)
            row.note:SetTextColor(r, g, b)
        end
    end
    panel.combat:SetText(pending and "Keys are set when combat ends." or "")
end

panel:SetScript("OnShow", function()
    if not panel.built then
        Build()
        panel.built = true
    end
    refresh()
end)
panel:SetScript("OnHide", stopCapture)

local category
if Settings and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(panel, addonName)
    Settings.RegisterAddOnCategory(category)
end

local function openPanel()
    if not category then return say("the settings panel isn't available; /mmarkers status lists the keys.") end
    if InCombatLockdown() then return say("the settings can't be opened in combat.") end
    if SettingsPanel and SettingsPanel:IsShown() and panel:IsVisible() then return HideUIPanel(SettingsPanel) end
    Settings.OpenToCategory(category:GetID())
end
jnxldrMouseoverMarkers_OnAddonCompartmentClick = openPanel -- add-on compartment entry (.toc)

-- ===== Events and slash command =====
owner:RegisterEvent("ADDON_LOADED")
owner:RegisterEvent("PLAYER_LOGIN")
owner:RegisterEvent("PLAYER_REGEN_DISABLED")
owner:RegisterEvent("PLAYER_REGEN_ENABLED")
owner:RegisterEvent("CVAR_UPDATE")
owner:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then return end
        jnxldrMouseoverMarkersDB = jnxldrMouseoverMarkersDB or {}
        db = jnxldrMouseoverMarkersDB
        if type(db.keys) ~= "table" then db.keys = defaults() end
        for _, a in ipairs(ACTIONS) do if db.keys[a.id] == nil then db.keys[a.id] = false end end
    elseif event == "PLAYER_LOGIN" then setup()
    elseif event == "PLAYER_REGEN_DISABLED" then stopCapture()
    elseif event == "PLAYER_REGEN_ENABLED" then if pending then setup() end
    elseif event == "CVAR_UPDATE" then
        if type(arg1) == "string" and arg1:lower() == "actionbuttonusekeydown" then setup() end
    end
end)

SLASH_MOUSEOVERMARKERS1 = "/mmarkers"
SlashCmdList.MOUSEOVERMARKERS = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "status" then
        say(("cast on key down: %s%s"):format(GetCVarBool("ActionButtonUseKeyDown") and "on" or "off",
            pending and " | keys waiting for combat to end" or ""))
        for _, a in ipairs(ACTIONS) do
            local key = db.keys[a.id]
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
        openPanel()
    else
        say("/mmarkers = key settings, /mmarkers status = list the keys, /mmarkers reset = back to F1-F6.")
    end
end
