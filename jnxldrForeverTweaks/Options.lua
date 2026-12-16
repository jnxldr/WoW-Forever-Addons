-- Settings panel in Options > AddOns: profile picker and one control per CVar (Blizzard Settings, canvas layout).
-- All changes go through the same functions as the slash commands (jnxldrForeverTweaks.lua).
local addonName, ns = ...

-- Slider ranges. The game ignores a value below a CVar's minimum, so the grass sliders start at the engine defaults;
-- "No ground clutter" goes lower than that.
local ROWS = {
    { head = "Ground clutter" },
    { cvar = "groundEffectDensity", label = "Grass density", min = 16, max = 256, step = 8 },
    { cvar = "groundEffectDist", label = "Grass distance", min = 70, max = 500, step = 10 },
    { cvar = "groundEffectFade", label = "Grass starts fading at", min = 0, max = 500, step = 10 },
    { head = "Weather and camera" },
    { cvar = "weatherDensity", label = "Weather density", min = 0, max = 3, step = 1 },
    { cvar = "cameraDistanceMaxZoomFactor", label = "Camera max distance", min = 1, max = 4, step = 0.1, decimals = 1 },
    { cvar = "cameraZoomSpeed", label = "Camera zoom speed", min = 1, max = 50, step = 1 },
    { cvar = "ResampleAlwaysSharpen", label = "Sharpening", kind = "check" },
    { head = "Screenshots" },
    { cvar = "screenshotFormat", label = "Format", kind = "choice", choices = { "jpeg", "png", "tga" } },
    { cvar = "screenshotQuality", label = "JPEG quality", min = 1, max = 10, step = 1 },
    { head = "NPC names", keep = { "UnitNameFriendlySpecialNPCName", "UnitNameInteractiveNPC", "UnitNameHostleNPC", "UnitNameNPC" },
      hint = "Any mix (the game's NPC Names list only has presets). Unless the profile sets one, the game's setting stays." },
    { cvar = "UnitNameFriendlySpecialNPCName", label = "Quest NPCs", kind = "check" },
    { cvar = "UnitNameInteractiveNPC", label = "Interactive NPCs (vendors etc.)", kind = "check" },
    { cvar = "UnitNameHostleNPC", label = "Hostile NPCs", kind = "check" },
    { cvar = "UnitNameNPC", label = "All NPCs", kind = "check" },
    { head = "Past the game's graphics menu (Max profile; highest FPS cost first)",
      hint = "Unless the profile sets one, the game's own value stays (from its graphics settings). Reset gives it back." },
    { cvar = "lodObjectMinSize", label = "Smallest object drawn", min = 0, max = 50, step = 1 },
    { cvar = "lodObjectCullSize", label = "Object cull size", min = 0, max = 35, step = 1 },
    { cvar = "shadowTextureSize", label = "Shadow map size", kind = "choice", choices = { "1024", "2048", "4096" } },
    { cvar = "horizonStart", label = "Horizon starts at", min = 1000, max = 10000, step = 250 },
    { cvar = "terrainLodDist", label = "Terrain detail distance", min = 200, max = 1500, step = 50 },
    { cvar = "wmoLodDist", label = "Building detail distance", min = 100, max = 1500, step = 50 },
    { cvar = "doodadLodScale", label = "Small object detail distance", min = 50, max = 300, step = 10 },
    { cvar = "lodObjectFadeScale", label = "Object fade distance", min = 50, max = 300, step = 10 },
}
local LABEL_X, CONTROL_X, CONTROL_W, ROW_H = 24, 220, 250, 40

local panel = CreateFrame("Frame")
panel.name = addonName
local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 0, -4)
scroll:SetPoint("BOTTOMRIGHT", -28, 4)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(640, 760)
scroll:SetScrollChild(content)
scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)

local category
local refreshers = {} -- load the profile's values into the controls
local filling = false -- true while refreshers run, so control callbacks don't write back

local function Hint(text, point)
    local fs = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    fs:SetTextColor(0.82, 0.82, 0.82)
    fs:SetPoint(unpack(point))
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function Label(text, y)
    local fs = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", LABEL_X, y)
    fs:SetWidth(CONTROL_X - LABEL_X - 8)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function Button(text, width, point, onClick)
    local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetPoint(unpack(point))
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

local function Dropdown(width, point, setup)
    local dd = CreateFrame("DropdownButton", nil, content, "WowStyle1DropdownTemplate")
    dd:SetWidth(width)
    dd:SetPoint(unpack(point))
    dd:SetupMenu(setup)
    return dd
end

local function Regenerate(dd) if dd.GenerateMenu then dd:GenerateMenu() end end

local function Check(point, onClick)
    local cb = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint(unpack(point))
    cb:SetScript("OnClick", function(self) if not filling then onClick(self:GetChecked()) end end)
    return cb
end

local function Show(v, decimals)
    if type(v) ~= "number" then return tostring(v) end
    if decimals then return ("%." .. decimals .. "f"):format(v) end
    return tostring(math.floor(v + 0.5))
end

local function Snap(row, v)
    v = row.min + math.floor((v - row.min) / row.step + 0.5) * row.step
    if row.decimals then v = tonumber(("%." .. row.decimals .. "f"):format(v)) end
    return math.max(row.min, math.min(row.max, v))
end

local function Refresh()
    if not panel:IsVisible() then return end
    filling = true
    for _, fn in ipairs(refreshers) do pcall(fn) end
    filling = false
end
ns.Refresh = Refresh

-- ===== Popups =====
local function PopupEditBox(popup) return popup.GetEditBox and popup:GetEditBox() or popup.EditBox or popup.editBox end
local function Report(msg, err) ns.say(msg or err) end

StaticPopupDialogs.JNXLDRFOREVERTWEAKS_NEW = {
    text = "Name of the new profile (a copy of %s):",
    button1 = ACCEPT,
    button2 = CANCEL,
    hasEditBox = true,
    maxLetters = 32,
    OnShow = function(self) local box = PopupEditBox(self) box:SetText("") box:SetFocus() end,
    OnAccept = function(self) Report(ns.newProfile(PopupEditBox(self):GetText())) end,
    EditBoxOnEnterPressed = function(box)
        Report(ns.newProfile(box:GetText()))
        box:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs.JNXLDRFOREVERTWEAKS_COPY = {
    text = "Copy profile %s into %s? This replaces all of its values.", -- StaticPopup fills two %s only
    button1 = ACCEPT,
    button2 = CANCEL,
    OnAccept = function(_, name) Report(ns.copyFrom(name)) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs.JNXLDRFOREVERTWEAKS_DELETE = {
    text = "Delete profile %s? This character and any that used it go back to Default.",
    button1 = ACCEPT,
    button2 = CANCEL,
    OnAccept = function(_, name) Report(ns.deleteProfile(name, true)) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- ===== Rows =====
-- The note at the right of a row: why the game shows something other than the profile's value.
local function NoteText(row)
    local cvar = row.cvar
    local now = ns.current(cvar)
    if now == nil then return "|cffff5555not on this client|r" end
    if ns.clutterOff() and ns.CLUTTER_OFF[cvar] then
        local kept = ns.chosen[cvar]
        return kept and ("off: %s (lowest the game keeps)"):format(kept) or "|cffff5555the game kept no low value|r"
    end
    if not ns.managed(cvar) then return "game's own value" end
    local want = ns.profileValue(cvar)
    local x, y = tonumber(now), tonumber(want)
    if (x and y and math.abs(x - y) < 1e-4) or tostring(now) == tostring(want) then return "" end
    return ("|cffffaa00game holds %s|r"):format(Show(x or now, row.decimals))
end

local function AddRow(row, y)
    local label = Label(row.label, y - 5)
    local note = Hint("", { "TOPLEFT", LABEL_X, y - 21 }) -- under the label
    local reset = Button("Reset", 80, { "TOPLEFT", CONTROL_X + CONTROL_W + 12, y - 1 }, function()
        Report(ns.setValue(row.cvar, nil))
    end)
    reset:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if ns.TWEAKS[row.cvar] == nil then
            GameTooltip:SetText("Back to the game's own value (its own settings)", 1, 1, 1)
        else
            GameTooltip:SetText(("Back to the built-in %s"):format(Show(ns.TWEAKS[row.cvar], row.decimals)), 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    reset:SetScript("OnLeave", GameTooltip_Hide)
    local setEnabled -- enables/disables the control (grass rows while ground clutter is off)

    if row.kind == "check" then
        local cb = Check({ "TOPLEFT", CONTROL_X - 4, y - 1 }, function(on) ns.setValue(row.cvar, on and 1 or 0) end)
        refreshers[#refreshers + 1] = function() cb:SetChecked(tonumber(ns.shownValue(row.cvar)) == 1) end
        setEnabled = function(on) cb:SetEnabled(on) end
    elseif row.kind == "choice" then
        local dd = Dropdown(CONTROL_W - 60, { "TOPLEFT", CONTROL_X, y + 2 }, function(_, root)
            for _, c in ipairs(row.choices) do
                root:CreateRadio(c, function() return tostring(ns.shownValue(row.cvar)) == c end,
                    function() ns.setValue(row.cvar, c) end)
            end
        end)
        refreshers[#refreshers + 1] = function() Regenerate(dd) end
        setEnabled = function(on) dd:SetEnabled(on) end
    else
        local Mixin = MinimalSliderWithSteppersMixin
        local ms = CreateFrame("Frame", nil, content, "MinimalSliderWithSteppersTemplate")
        ms:SetPoint("TOPLEFT", CONTROL_X, y + 2)
        ms:SetSize(CONTROL_W, 28)
        if ms.Slider.SetObeyStepOnDrag then ms.Slider:SetObeyStepOnDrag(true) end
        local steps = math.floor((row.max - row.min) / row.step + 0.5)
        local start = Snap(row, tonumber(ns.shownValue(row.cvar)) or row.min)
        ms:Init(start, row.min, row.max, steps, {
            [Mixin.Label.Right] = function(v) return Show(Snap(row, v), row.decimals) end,
        })
        -- Dragging fires many changes: save and apply 0.25 s after the last one.
        local pending, token = nil, 0
        ms:RegisterCallback(Mixin.Event.OnValueChanged, function(_, v)
            if filling then return end
            v = Snap(row, v)
            if v == tonumber(ns.shownValue(row.cvar)) then pending = nil return end
            pending, token = v, token + 1
            local mine = token
            C_Timer.After(0.25, function()
                if mine ~= token or pending == nil then return end
                local value = pending
                pending = nil
                ns.setValue(row.cvar, value)
            end)
        end, ms)
        refreshers[#refreshers + 1] = function()
            if pending ~= nil then return end -- keep the thumb where the user is dragging it
            local v = tonumber(ns.shownValue(row.cvar)) or row.min
            ms:SetValue(Snap(row, v))
        end
        setEnabled = function(on) (ms.SetEnabled and ms or ms.Slider):SetEnabled(on) end
    end

    refreshers[#refreshers + 1] = function()
        local own = ns.active().values[row.cvar] ~= nil
        label:SetText(row.label .. (own and " |cff66ccff*|r" or ""))
        local grassOff = ns.clutterOff() and ns.CLUTTER_OFF[row.cvar] ~= nil
        setEnabled(not grassOff)
        reset:SetEnabled(own)
        note:SetText(NoteText(row))
    end
end

local function Build()
    local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("jnxldrForeverTweaks")
    local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")
    Hint(version or "", { "LEFT", title, "RIGHT", 8, 0 })

    -- Profile
    local y = -50
    local head = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    head:SetPoint("TOPLEFT", 16, y)
    head:SetText("Profile")
    y = y - 26
    Label("This character uses", y - 5)
    local pick = Dropdown(CONTROL_W - 60, { "TOPLEFT", CONTROL_X, y + 2 }, function(_, root)
        for _, n in ipairs(ns.profileNames()) do
            root:CreateRadio(n, function() return ns.activeName() == n end, function() Report(ns.useProfile(n)) end)
        end
    end)
    Button("New", 70, { "LEFT", pick, "RIGHT", 10, 0 }, function()
        StaticPopup_Show("JNXLDRFOREVERTWEAKS_NEW", ns.activeName())
    end)
    local delete = Button("Delete", 70, { "LEFT", pick, "RIGHT", 84, 0 }, function()
        StaticPopup_Show("JNXLDRFOREVERTWEAKS_DELETE", ns.activeName(), nil, ns.activeName())
    end)
    y = y - ROW_H
    Label("Copy values from", y - 5)
    local copy = Dropdown(CONTROL_W - 60, { "TOPLEFT", CONTROL_X, y + 2 }, function(_, root)
        local any = false
        for _, n in ipairs(ns.profileNames()) do
            if n ~= ns.activeName() then
                any = true
                root:CreateButton(n, function()
                    StaticPopup_Show("JNXLDRFOREVERTWEAKS_COPY", n, ns.activeName(), n)
                end)
            end
        end
        if not any then root:CreateTitle("no other profile yet") end
    end)
    if copy.SetDefaultText then copy:SetDefaultText("choose a profile") end
    y = y - ROW_H
    Hint("Profiles are shared by all characters on this account; each character remembers its own. A changed value is\n"
        .. "marked |cff66ccff*|r; Reset puts it back to the built-in value.", { "TOPLEFT", LABEL_X, y })
    refreshers[#refreshers + 1] = function()
        Regenerate(pick)
        Regenerate(copy)
        delete:SetEnabled(ns.activeName() ~= ns.DEFAULT_PROFILE)
    end
    y = y - 40

    -- Minimap button
    if ns.setMinimapShown then
        local mm = Check({ "TOPLEFT", LABEL_X - 4, y }, function(on) Report(ns.setMinimapShown(on)) end)
        local mmLabel = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        mmLabel:SetPoint("LEFT", mm, "RIGHT", 2, 0)
        mmLabel:SetText("Show minimap button (the add-on compartment entry stays either way)")
        refreshers[#refreshers + 1] = function() mm:SetChecked(ns.minimapShown()) end
        y = y - 30
    end

    -- Ground clutter switch, then the rows
    local cb = Check({ "TOPLEFT", LABEL_X - 4, y }, function(on) Report(ns.setClutterOff(on)) end)
    local cbLabel = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    cbLabel:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cbLabel:SetText("No ground clutter (grass as low as the game allows; the grass sliders wait)")
    refreshers[#refreshers + 1] = function() cb:SetChecked(ns.clutterOff()) end
    y = y - 34

    for _, row in ipairs(ROWS) do
        if row.head then
            local h = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
            h:SetPoint("TOPLEFT", 16, y - 6)
            h:SetText(row.head)
            if row.keep then
                -- Save the game's current values of this section into the profile in one go.
                local keep = Button("Save current to profile", 170, { "TOPLEFT", CONTROL_X, y - 1 }, function()
                    for _, cvar in ipairs(row.keep) do
                        local now = ns.current(cvar)
                        if now ~= nil then ns.setValue(cvar, now) end
                    end
                    ns.say(("NPC names saved in profile %s."):format(ns.activeName()))
                end)
                keep:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText("Store the NPC names the game shows now in this profile", 1, 1, 1)
                    GameTooltip:Show()
                end)
                keep:SetScript("OnLeave", GameTooltip_Hide)
            end
            y = y - 30
            if row.hint then
                Hint(row.hint, { "TOPLEFT", LABEL_X, y + 2 })
                y = y - 22
            end
        else
            AddRow(row, y)
            y = y - ROW_H
        end
    end

    y = y - 8
    Hint("The game's own Ground Clutter slider (Graphics) changes the grass while these settings are open; your values\n"
        .. "come back when the settings close. The same goes for the View Distance and Environment Detail sliders and the\n"
        .. "values past the menu, and the NPC Names list. /ftweaks status lists requested / current / game default.",
        { "TOPLEFT", LABEL_X, y })
    content:SetHeight(-y + 50)
end

panel:SetScript("OnShow", function()
    if not panel.built then
        Build()
        panel.built = true
    end
    Refresh()
end)

if Settings and Settings.RegisterCanvasLayoutCategory and MinimalSliderWithSteppersMixin then
    category = Settings.RegisterCanvasLayoutCategory(panel, addonName)
    Settings.RegisterAddOnCategory(category)
    ns.OpenOptions = function()
        if InCombatLockdown() then return ns.say("the settings can't be opened in combat.") end
        Settings.OpenToCategory(category:GetID())
    end
end
