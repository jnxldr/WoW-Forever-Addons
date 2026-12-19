-- Graphics page in the jnxldrTweaks window (was jnxldrForeverTweaks' Options.lua panel): profile picker and one
-- control per CVar. All changes go through the same functions as the slash commands (Graphics.lua, table G).
local _, ns = ...
local G = ns.Graphics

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
local LABEL_X, CONTROL_X, CONTROL_W, RESET_W, ROW_H = 12, 210, 200, 64, 40
local TEXT_W = 530 -- wrapped help text

local content -- the page's content frame, set in BuildPage
local refreshers = {} -- load the profile's values into the controls
local filling = false -- true while refreshers run, so control callbacks don't write back

local function Hint(text, point, wrap)
    local fs = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    fs:SetTextColor(0.82, 0.82, 0.82)
    fs:SetPoint(unpack(point))
    fs:SetJustifyH("LEFT")
    if wrap then fs:SetWidth(TEXT_W) end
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
    filling = true
    for _, fn in ipairs(refreshers) do pcall(fn) end
    filling = false
end

-- ===== Popups =====
local function PopupEditBox(popup) return popup.GetEditBox and popup:GetEditBox() or popup.EditBox or popup.editBox end
local function Report(msg, err) G.say(msg or err) end

StaticPopupDialogs.JNXLDRTWEAKS_GRAPHICS_NEW = {
    text = "Name of the new profile (a copy of %s):",
    button1 = ACCEPT,
    button2 = CANCEL,
    hasEditBox = true,
    maxLetters = 32,
    OnShow = function(self) local box = PopupEditBox(self) box:SetText("") box:SetFocus() end,
    OnAccept = function(self) Report(G.newProfile(PopupEditBox(self):GetText())) end,
    EditBoxOnEnterPressed = function(box)
        Report(G.newProfile(box:GetText()))
        box:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs.JNXLDRTWEAKS_GRAPHICS_COPY = {
    text = "Copy profile %s into %s? This replaces all of its values.", -- StaticPopup fills two %s only
    button1 = ACCEPT,
    button2 = CANCEL,
    OnAccept = function(_, name) Report(G.copyFrom(name)) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs.JNXLDRTWEAKS_GRAPHICS_DELETE = {
    text = "Delete profile %s? This character and any that used it go back to Default.",
    button1 = ACCEPT,
    button2 = CANCEL,
    OnAccept = function(_, name) Report(G.deleteProfile(name, true)) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- ===== Rows =====
-- The note at the right of a row: why the game shows something other than the profile's value.
local function NoteText(row)
    local cvar = row.cvar
    local now = G.current(cvar)
    if now == nil then return "|cffff5555not on this client|r" end
    if G.clutterOff() and G.CLUTTER_OFF[cvar] then
        local kept = G.chosen[cvar]
        return kept and ("off: %s (lowest the game keeps)"):format(kept) or "|cffff5555the game kept no low value|r"
    end
    if not G.managed(cvar) then return "game's own value" end
    local want = G.profileValue(cvar)
    local x, y = tonumber(now), tonumber(want)
    if (x and y and math.abs(x - y) < 1e-4) or tostring(now) == tostring(want) then return "" end
    return ("|cffffaa00game holds %s|r"):format(Show(x or now, row.decimals))
end

local function AddRow(row, y)
    local label = Label(row.label, y - 5)
    local note = Hint("", { "TOPLEFT", LABEL_X, y - 21 }) -- under the label
    local reset = Button("Reset", RESET_W, { "TOPLEFT", CONTROL_X + CONTROL_W + 10, y - 1 }, function()
        Report(G.setValue(row.cvar, nil))
    end)
    reset:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if G.TWEAKS[row.cvar] == nil then
            GameTooltip:SetText("Back to the game's own value (its own settings)", 1, 1, 1)
        else
            GameTooltip:SetText(("Back to the built-in %s"):format(Show(G.TWEAKS[row.cvar], row.decimals)), 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    reset:SetScript("OnLeave", GameTooltip_Hide)
    local setEnabled -- enables/disables the control (grass rows while ground clutter is off)

    if row.kind == "check" then
        local cb = Check({ "TOPLEFT", CONTROL_X - 4, y - 1 }, function(on) G.setValue(row.cvar, on and 1 or 0) end)
        refreshers[#refreshers + 1] = function() cb:SetChecked(tonumber(G.shownValue(row.cvar)) == 1) end
        setEnabled = function(on) cb:SetEnabled(on) end
    elseif row.kind == "choice" then
        local dd = Dropdown(CONTROL_W - 60, { "TOPLEFT", CONTROL_X, y + 2 }, function(_, root)
            for _, c in ipairs(row.choices) do
                root:CreateRadio(c, function() return tostring(G.shownValue(row.cvar)) == c end,
                    function() G.setValue(row.cvar, c) end)
            end
        end)
        refreshers[#refreshers + 1] = function() Regenerate(dd) end
        setEnabled = function(on) dd:SetEnabled(on) end
    else
        local Mixin = MinimalSliderWithSteppersMixin
        local ms = CreateFrame("Frame", nil, content, "MinimalSliderWithSteppersTemplate")
        ms:SetPoint("TOPLEFT", CONTROL_X, y + 2)
        ms:SetSize(CONTROL_W - 50, 28) -- the value text sits right of the slider: leave it room before Reset
        if ms.Slider.SetObeyStepOnDrag then ms.Slider:SetObeyStepOnDrag(true) end
        local steps = math.floor((row.max - row.min) / row.step + 0.5)
        local start = Snap(row, tonumber(G.shownValue(row.cvar)) or row.min)
        ms:Init(start, row.min, row.max, steps, {
            [Mixin.Label.Right] = function(v) return Show(Snap(row, v), row.decimals) end,
        })
        -- Dragging fires many changes: save and apply 0.25 s after the last one.
        local pending, token = nil, 0
        ms:RegisterCallback(Mixin.Event.OnValueChanged, function(_, v)
            if filling then return end
            v = Snap(row, v)
            if v == tonumber(G.shownValue(row.cvar)) then pending = nil return end
            pending, token = v, token + 1
            local mine = token
            C_Timer.After(0.25, function()
                if mine ~= token or pending == nil then return end
                local value = pending
                pending = nil
                G.setValue(row.cvar, value)
            end)
        end, ms)
        refreshers[#refreshers + 1] = function()
            if pending ~= nil then return end -- keep the thumb where the user is dragging it
            local v = tonumber(G.shownValue(row.cvar)) or row.min
            ms:SetValue(Snap(row, v))
        end
        setEnabled = function(on) (ms.SetEnabled and ms or ms.Slider):SetEnabled(on) end
    end

    refreshers[#refreshers + 1] = function()
        local own = G.active().values[row.cvar] ~= nil
        label:SetText(row.label .. (own and " |cff66ccff*|r" or ""))
        local grassOff = G.clutterOff() and G.CLUTTER_OFF[row.cvar] ~= nil
        setEnabled(not grassOff)
        reset:SetEnabled(own)
        note:SetText(NoteText(row))
    end
end

-- Draws everything from y down on the page's content frame; returns the y under the last row.
local function Build(y)
    -- Profile
    local head = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    head:SetPoint("TOPLEFT", LABEL_X, y)
    head:SetText("Profile")
    y = y - 26
    Label("This character uses", y - 5)
    local pick = Dropdown(CONTROL_W - 60, { "TOPLEFT", CONTROL_X, y + 2 }, function(_, root)
        for _, n in ipairs(G.profileNames()) do
            root:CreateRadio(n, function() return G.activeName() == n end, function() Report(G.useProfile(n)) end)
        end
    end)
    Button("New", 70, { "LEFT", pick, "RIGHT", 10, 0 }, function()
        StaticPopup_Show("JNXLDRTWEAKS_GRAPHICS_NEW", G.activeName())
    end)
    local delete = Button("Delete", 70, { "LEFT", pick, "RIGHT", 84, 0 }, function()
        StaticPopup_Show("JNXLDRTWEAKS_GRAPHICS_DELETE", G.activeName(), nil, G.activeName())
    end)
    y = y - ROW_H
    Label("Copy values from", y - 5)
    local copy = Dropdown(CONTROL_W - 60, { "TOPLEFT", CONTROL_X, y + 2 }, function(_, root)
        local any = false
        for _, n in ipairs(G.profileNames()) do
            if n ~= G.activeName() then
                any = true
                root:CreateButton(n, function()
                    StaticPopup_Show("JNXLDRTWEAKS_GRAPHICS_COPY", n, G.activeName(), n)
                end)
            end
        end
        if not any then root:CreateTitle("no other profile yet") end
    end)
    if copy.SetDefaultText then copy:SetDefaultText("choose a profile") end
    y = y - ROW_H
    local shared = Hint("Profiles are shared by all characters on this account; each character remembers its own. A "
        .. "changed value is marked |cff66ccff*|r; Reset puts it back to the built-in value.", { "TOPLEFT", LABEL_X, y }, true)
    refreshers[#refreshers + 1] = function()
        Regenerate(pick)
        Regenerate(copy)
        delete:SetEnabled(G.activeName() ~= G.DEFAULT_PROFILE)
    end
    y = y - shared:GetStringHeight() - 14

    -- Ground clutter switch, then the rows
    local cb = Check({ "TOPLEFT", LABEL_X - 4, y }, function(on) Report(G.setClutterOff(on)) end)
    local cbLabel = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    cbLabel:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cbLabel:SetText("No ground clutter (grass as low as the game allows; the grass sliders wait)")
    refreshers[#refreshers + 1] = function() cb:SetChecked(G.clutterOff()) end
    y = y - 34

    for _, row in ipairs(ROWS) do
        if row.head then
            local h = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
            h:SetPoint("TOPLEFT", LABEL_X, y - 6)
            if row.keep then h:SetPoint("RIGHT", content, "LEFT", CONTROL_X - 8, 0) end
            h:SetJustifyH("LEFT")
            h:SetText(row.head)
            if row.keep then
                -- Save the game's current values of this section into the profile in one go.
                local keep = Button("Save current to profile", 170, { "TOPLEFT", CONTROL_X, y - 1 }, function()
                    for _, cvar in ipairs(row.keep) do
                        local now = G.current(cvar)
                        if now ~= nil then G.setValue(cvar, now) end
                    end
                    G.say(("NPC names saved in profile %s."):format(G.activeName()))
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
                local fs = Hint(row.hint, { "TOPLEFT", LABEL_X, y + 2 }, true)
                y = y - fs:GetStringHeight() - 10
            end
        else
            AddRow(row, y)
            y = y - ROW_H
        end
    end

    y = y - 8
    local last = Hint("The game's own Ground Clutter slider (Graphics) changes the grass while its settings are open; your "
        .. "values come back when they close. The same goes for the View Distance and Environment Detail sliders, the "
        .. "values past the menu and the NPC Names list. /jt graphics status lists requested / current / game default.",
        { "TOPLEFT", LABEL_X, y }, true)
    return y - last:GetStringHeight() - 12
end

function G.BuildPage(page)
    content = page.content
    if not MinimalSliderWithSteppersMixin then
        page:Text("This client has no slider template; use /jt graphics set <cvar> <value> and /jt graphics status.")
        return
    end
    local bottom = Build(page.y - 4)
    page:Advance(page.y - bottom)
    page:OnRefresh(Refresh)
end
