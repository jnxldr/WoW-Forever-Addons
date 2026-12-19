-- The settings window: a sidebar with General and one row per feature, and the selected feature's page on the right.
-- Pages are built the first time they are shown. /jt, the minimap button, the compartment entry and Options > AddOns
-- open it.
local addonName, ns = ...

local WIDTH, HEIGHT, SIDE_W, ROW_H = 820, 580, 200, 24
local PAGE_W = WIDTH - SIDE_W - 24 - 36

local window, pageArea
local rows, pages = {}, {}
local selected

local STATE_COLOR = {
    on = { 0.3, 0.9, 0.3 },
    off = { 0.45, 0.45, 0.45 },
    unavailable = { 0.25, 0.25, 0.25 },
    blocked = { 1, 0.67, 0 },
    reload = { 1, 0.67, 0 },
    pending = { 1, 0.67, 0 },
}

local function charName()
    return UnitName("player") or "this character"
end

local function stateText(key)
    local def = ns.features[key]
    local state = ns.State(key)
    local text
    if state == "on" then
        text = "|cff55ff55Running.|r"
    elseif state == "off" then
        text = "Off."
    elseif state == "unavailable" then
        text = def.unavailableText or "Does nothing on this character."
    elseif state == "blocked" then
        text = ("|cffffaa00%s still runs this session; /reload to switch to jnxldrTweaks.|r"):format(ns.blocked[key])
    elseif state == "reload" then
        text = "|cffffaa00Switched off; takes effect after /reload.|r"
    else
        text = "|cffffaa00Waits for combat to end.|r"
    end
    if jnxldrTweaksCharDB.enabled[key] == nil then
        text = text .. "  (" .. charName() .. " follows the default)"
    end
    return text
end
ns.StateText = stateText

-- ===== Pages =====
local function BuildGeneral(page)
    page:Title("jnxldrTweaks " .. ns.version, "Small tweaks for WoW Forever in one add-on. Pick a feature on the left "
        .. "to switch it on or off for this character and change its settings.")
    page:Header("Features")
    for _, key in ipairs(ns.order) do
        local def = ns.features[key]
        page:Status(function() return ("|cffffd100%s|r: %s"):format(def.title, stateText(key)) end)
    end
    page:Header("Minimap")
    page:Check("Show the minimap button", function() return ns.MinimapShown and ns.MinimapShown() end,
        function(on) if ns.SetMinimapShown then ns.say(ns.SetMinimapShown(on)) end end,
        "Left-click opens this window, right-click switches features on and off. The entry in the add-on compartment "
        .. "(the button under the minimap) stays either way.")
    page:Header("Moving frames")
    page:Text("Unlock to drag the features' frames (e.g. the Trash Button), shown green while unlocked; then Lock. "
        .. "Also /jt unlock | lock and the minimap button's right-click menu. Every session starts locked.")
    local unlock = page:Buttons({ { "Unlock", function() ns.SetUnlocked(not ns.unlocked) end } })
    page:OnRefresh(function() unlock:SetText(ns.unlocked and "Lock" or "Unlock") end)
    page:Header("Commands")
    page:Text("/jt opens this window. /jt <feature> <command> runs a feature's command, /jt list shows every feature. "
        .. "/jt <feature> on | off switches a feature for this character.")
end

local function BuildFeature(page, key)
    local def = ns.features[key]
    page:Title(def.title, def.description)
    page:Header("On / off")
    page:Check("On for " .. charName(), function() return ns.WantsOn(key) end,
        function(on) ns.say(ns.SetEnabled(key, on), key) end,
        "Your choice for this character. Characters that haven't chosen follow the default below.")
    page:Check("On for characters that haven't chosen", function() return ns.DefaultOn(key) end,
        function(on) ns.SetDefault(key, on) end)
    page:Status(function() return stateText(key) end)
    local follow = page:Buttons({ { "Follow the default", function() ns.FollowDefault(key) end,
        "Forget this character's own choice; it then follows the default above." } })
    page:OnRefresh(function() follow:SetEnabled(jnxldrTweaksCharDB.enabled[key] ~= nil) end)
    if def.BuildPage then
        local ok, err = pcall(def.BuildPage, page)
        if not ok then page:Text("|cffff5555This page failed to build: " .. tostring(err) .. "|r") end
    end
end

local function Page(key)
    if pages[key] then return pages[key] end
    local page = ns.Widgets.NewPage(pageArea, PAGE_W)
    if key == "general" then BuildGeneral(page) else BuildFeature(page, key) end
    pages[key] = page
    return page
end

-- ===== Sidebar =====
local function RefreshRows()
    for key, row in pairs(rows) do
        if key ~= "general" then
            local c = STATE_COLOR[ns.State(key)] or STATE_COLOR.off
            row.dot:SetColorTexture(c[1], c[2], c[3])
            local dim = ns.State(key) == "unavailable"
            row.text:SetTextColor(dim and 0.5 or 1, dim and 0.5 or 1, dim and 0.5 or 1)
        end
        row.selected:SetShown(key == selected)
    end
end

local function Select(key)
    if key ~= "general" and not ns.features[key] then key = "general" end
    ns.Widgets.StopCapture()
    selected = key
    jnxldrTweaksDB.lastPage = key
    for k, page in pairs(pages) do page.frame:SetShown(k == key) end
    local page = Page(key)
    page.frame:Show()
    page:Refresh()
    RefreshRows()
end

local function MakeRow(parent, key, title, y)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", 6, y)
    row:SetPoint("RIGHT", parent, "RIGHT", -6, 0)
    row.selected = row:CreateTexture(nil, "BACKGROUND")
    row.selected:SetAllPoints()
    row.selected:SetColorTexture(1, 0.82, 0, 0.18)
    row.selected:Hide()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    row.dot = row:CreateTexture(nil, "ARTWORK")
    row.dot:SetSize(8, 8)
    row.dot:SetPoint("LEFT", 8, 0)
    row.text = row:CreateFontString(nil, "ARTWORK", key == "general" and "GameFontNormal" or "GameFontHighlight")
    row.text:SetPoint("LEFT", 24, 0)
    row.text:SetPoint("RIGHT", -4, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetText(title)
    if key == "general" then row.dot:Hide() end
    row:SetScript("OnClick", function() Select(key) end)
    if key ~= "general" then
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(title, 1, 1, 1)
            GameTooltip:AddLine(stateText(key), 0.82, 0.82, 0.82, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
    end
    rows[key] = row
end

local function Create()
    window = CreateFrame("Frame", "jnxldrTweaksWindow", UIParent, "ButtonFrameTemplate")
    ButtonFrameTemplate_HidePortrait(window)
    if window.SetTitle then window:SetTitle("jnxldrTweaks") end
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("HIGH")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    tinsert(UISpecialFrames, window:GetName()) -- Escape closes it

    local side = window.Inset
    side:ClearAllPoints()
    side:SetPoint("TOPLEFT", 8, -30)
    side:SetPoint("BOTTOMRIGHT", window, "BOTTOMLEFT", SIDE_W + 8, 26)

    pageArea = CreateFrame("Frame", nil, window, "InsetFrameTemplate")
    pageArea:SetPoint("TOPLEFT", SIDE_W + 16, -30)
    pageArea:SetPoint("BOTTOMRIGHT", -8, 26)

    MakeRow(side, "general", "General", -6)
    for i, key in ipairs(ns.order) do
        MakeRow(side, key, ns.features[key].title, -6 - i * ROW_H - 6)
    end

    local footer = window:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    footer:SetPoint("BOTTOMLEFT", 14, 8)
    footer:SetTextColor(0.82, 0.82, 0.82)
    footer:SetText("/jt  -  right-click the minimap button to switch features on and off")

    window:SetScript("OnHide", function() ns.Widgets.StopCapture() end)
    window:SetScript("OnShow", function()
        if selected and pages[selected] then pages[selected]:Refresh() end
        RefreshRows()
    end)
    Select(jnxldrTweaksDB.lastPage or "general")
end

ns.OnChanged(function()
    if not (window and window:IsShown()) then return end
    if selected and pages[selected] then pages[selected]:Refresh() end
    RefreshRows()
end)

-- Open the window, on a feature's page if given.
function ns.OpenWindow(key)
    if not window then Create() end
    window:Show()
    if key then Select(key) end
end

function ns.ToggleWindow()
    if window and window:IsShown() then window:Hide() else ns.OpenWindow() end
end

-- Refresh the open page (features call this after a change made outside the page, e.g. by a slash command).
function ns.RefreshWindow() ns.Changed() end

-- Options > AddOns: one small page that opens the window.
ns.AfterLogin(function()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local panel = CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("jnxldrTweaks " .. ns.version)
    local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    note:SetText("All settings are in the jnxldrTweaks window (/jt).")
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetSize(200, 24)
    open:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -12)
    open:SetText("Open jnxldrTweaks")
    open:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() and not InCombatLockdown() then HideUIPanel(SettingsPanel) end
        ns.OpenWindow()
    end)
    local category = Settings.RegisterCanvasLayoutCategory(panel, addonName)
    Settings.RegisterAddOnCategory(category)
end)
