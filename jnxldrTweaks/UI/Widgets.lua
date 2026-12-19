-- Page building blocks for the settings window. A page is a scroll frame; each call adds a row under the last one.
--
--   local page = ns.Widgets.NewPage(parent, width)
--   page:Title(text, description)
--   page:Header(text)
--   page:Text(text)
--   page:Status(fn, lines)            text from fn(), refreshed whenever the page refreshes
--   page:Check(label, get, set, tooltip)
--   page:Buttons({ { text, onClick, tooltip, width }, ... })
--   page:List(getItems, rows, buttonText, onButton, emptyText)
--   page:KeyBind({ icon, label, get, set, note })
--   page:Space(h)
--   page:Refresh()
--
-- get/fn are called on every refresh; set(value) is called on a click and the page refreshes after it.
local _, ns = ...

local W = {}
ns.Widgets = W

local P = {}
P.__index = P

local GREY = { 0.82, 0.82, 0.82 }
local PAD = 12

function W.NewPage(parent, width)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -6)
    scroll:SetPoint("BOTTOMRIGHT", -28, 6)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(width, 10)
    scroll:SetScrollChild(content)
    return setmetatable({ frame = scroll, content = content, width = width, y = -6, refreshers = {} }, P)
end

function P:Advance(h)
    self.y = self.y - h
    self.content:SetHeight(-self.y + PAD)
end

function P:Space(h) self:Advance(h or 8) end

local function tooltip(frame, text)
    if not text then return end
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
end

local function wrapped(self, font, text, color)
    local fs = self.content:CreateFontString(nil, "ARTWORK", font)
    fs:SetPoint("TOPLEFT", PAD, self.y)
    fs:SetWidth(self.width - 2 * PAD)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    if color then fs:SetTextColor(unpack(color)) end
    fs:SetText(text or "")
    return fs
end

function P:Title(text, description)
    local fs = wrapped(self, "GameFontNormalHuge", text)
    self:Advance(fs:GetStringHeight() + 6)
    if description and description ~= "" then
        local d = wrapped(self, "GameFontHighlight", description, GREY)
        self:Advance(d:GetStringHeight() + 10)
    end
    return fs
end

function P:Header(text)
    self:Advance(8)
    local fs = wrapped(self, "GameFontNormal", text)
    local line = self.content:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
    line:SetPoint("RIGHT", self.content, "RIGHT", -PAD, 0)
    self:Advance(fs:GetStringHeight() + 10)
    return fs
end

function P:Text(text)
    local fs = wrapped(self, "GameFontHighlightSmall", text, GREY)
    self:Advance(fs:GetStringHeight() + 6)
    return fs
end

-- A text line (or block of `lines` lines) filled from fn() on every refresh.
function P:Status(fn, lines)
    local fs = wrapped(self, "GameFontHighlightSmall", "")
    local h = (lines or 1) * 13
    fs:SetHeight(h)
    self.refreshers[#self.refreshers + 1] = function() fs:SetText(fn() or "") end
    self:Advance(h + 6)
    return fs
end

function P:Check(label, get, set, tip)
    local cb = CreateFrame("CheckButton", nil, self.content, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", PAD - 4, self.y + 2)
    local text = self.content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    text:SetPoint("RIGHT", self.content, "RIGHT", -PAD, 0)
    text:SetJustifyH("LEFT")
    text:SetText(label)
    cb:SetScript("OnClick", function(b)
        set(b:GetChecked() and true or false)
        self:Refresh()
    end)
    tooltip(cb, tip)
    self.refreshers[#self.refreshers + 1] = function()
        cb:SetChecked(get() and true or false)
    end
    self:Advance(26)
    cb.label = text
    return cb
end

-- A whole number with - and + buttons: label, then [-] value [+]. set(n) gets min..max; Shift-click steps by 5.
function P:Stepper(label, get, set, min, max, tip)
    local text = self.content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("TOPLEFT", PAD + 24, self.y - 4)
    text:SetJustifyH("LEFT")
    text:SetText(label)
    local minus = CreateFrame("Button", nil, self.content, "UIPanelButtonTemplate")
    minus:SetSize(24, 22)
    minus:SetPoint("LEFT", text, "RIGHT", 10, 0)
    minus:SetText("-")
    local value = self.content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    value:SetPoint("LEFT", minus, "RIGHT", 4, 0)
    value:SetWidth(30)
    value:SetJustifyH("CENTER")
    local plus = CreateFrame("Button", nil, self.content, "UIPanelButtonTemplate")
    plus:SetSize(24, 22)
    plus:SetPoint("LEFT", value, "RIGHT", 4, 0)
    plus:SetText("+")
    local function step(d)
        local n = (tonumber(get()) or min) + d * (IsShiftKeyDown() and 5 or 1)
        set(math.max(min, math.min(max, n)))
        self:Refresh()
    end
    minus:SetScript("OnClick", function() step(-1) end)
    plus:SetScript("OnClick", function() step(1) end)
    tooltip(minus, tip)
    tooltip(plus, tip)
    local row = { text = text, minus = minus, plus = plus, value = value, enabled = true }
    local function update()
        local n = tonumber(get()) or min
        value:SetText(n)
        minus:SetEnabled(row.enabled and n > min)
        plus:SetEnabled(row.enabled and n < max)
        local font = row.enabled and "GameFontHighlight" or "GameFontDisable"
        text:SetFontObject(font)
        value:SetFontObject(font)
    end
    function row:SetEnabled(on)
        row.enabled = on and true or false
        update()
    end
    self.refreshers[#self.refreshers + 1] = update
    self:Advance(28)
    return row
end

function P:Buttons(list)
    local x = PAD
    local made = {}
    for _, spec in ipairs(list) do
        local b = CreateFrame("Button", nil, self.content, "UIPanelButtonTemplate")
        b:SetText(spec[1])
        b:SetSize(spec[4] or math.max(90, b:GetFontString():GetStringWidth() + 24), 22)
        b:SetPoint("TOPLEFT", x, self.y)
        b:SetScript("OnClick", function()
            spec[2]()
            self:Refresh()
        end)
        tooltip(b, spec[3])
        x = x + b:GetWidth() + 6
        made[#made + 1] = b
    end
    self:Advance(28)
    return unpack(made)
end

-- A list of up to `rows` lines from getItems() = { { text = ..., value = ... }, ... }, each with a small button that
-- calls onButton(value). Lines past `rows` are counted in an "and N more" line; empty shows `emptyText`.
function P:List(getItems, rows, buttonText, onButton, emptyText)
    local ROW = 22
    local lines = {}
    for i = 1, rows do
        local y = self.y - (i - 1) * ROW
        local b = CreateFrame("Button", nil, self.content, "UIPanelButtonTemplate")
        b:SetText(buttonText)
        b:SetSize(math.max(70, b:GetFontString():GetStringWidth() + 20), 20)
        b:SetPoint("TOPRIGHT", self.content, "TOPRIGHT", -PAD, y)
        local fs = self.content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        fs:SetPoint("TOPLEFT", PAD, y - 3)
        fs:SetPoint("RIGHT", b, "LEFT", -8, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        b:SetScript("OnClick", function()
            if b.value ~= nil then onButton(b.value) end
            self:Refresh()
        end)
        lines[i] = { text = fs, button = b }
    end
    local more = wrapped(self, "GameFontHighlightSmall", "", GREY)
    more:ClearAllPoints()
    more:SetPoint("TOPLEFT", PAD, self.y - rows * ROW - 2)
    self.refreshers[#self.refreshers + 1] = function()
        local items = getItems() or {}
        for i, line in ipairs(lines) do
            local it = items[i]
            line.text:SetText(it and it.text or "")
            line.button.value = it and it.value
            line.button:SetShown(it ~= nil)
        end
        if #items == 0 then
            lines[1].text:SetText(emptyText or "")
            more:SetText("")
        elseif #items > rows then
            more:SetText("and " .. (#items - rows) .. " more")
        else
            more:SetText("")
        end
    end
    self:Advance(rows * ROW + 18)
end

-- ===== Key capture =====
-- page:KeyBind({ icon, label, get = fn() -> key or false, set = fn(key or false) -> ok, why, note = fn() -> text, r, g, b })
-- Click the box, then press a key: Shift/Ctrl/Alt combinations, mouse buttons 3-5 and the wheel over the box work.
-- Escape or a left/right click cancels; right-click (not capturing) unbinds. W.StopCapture() cancels from outside
-- (window closed, combat started).
local IGNORE = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true }
local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
local capturing -- { button, page, onKey, onWheel } waiting for a key

-- The game gives a key press to one frame only: the topmost one with keyboard input on, wherever the mouse is. A box
-- in this window can sit under another add-on's frame (the window isn't raised like the game's Settings panel), so
-- while a box waits, an invisible frame in the top layer takes the keys and the wheel instead.
local catcher = CreateFrame("Frame", nil, UIParent)
catcher:SetAllPoints(UIParent)
catcher:SetFrameStrata("FULLSCREEN_DIALOG")
catcher:SetFrameLevel(9000)
catcher:Hide()
catcher:SetScript("OnKeyDown", function(_, key)
    if capturing then capturing.onKey(key) end
end)
catcher:SetScript("OnMouseWheel", function(_, delta)
    if capturing then capturing.onWheel(delta) end
end)

local function modifiers()
    return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
end

function W.KeyText(key)
    if not key then return "Not bound" end
    local t = GetBindingText and GetBindingText(key)
    return (t and t ~= "") and t or key
end

function W.StopCapture()
    if not capturing then return end
    local c = capturing
    capturing = nil
    catcher:EnableKeyboard(false)
    catcher:EnableMouseWheel(false)
    catcher:Hide()
    c.button:UnlockHighlight()
    c.page:Refresh()
end

function P:KeyBind(spec)
    local page = self
    local icon = self.content:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("TOPLEFT", PAD, self.y)
    icon:SetTexture(spec.icon)
    local label = self.content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    label:SetWidth(130)
    label:SetJustifyH("LEFT")
    label:SetText(spec.label)

    local b = CreateFrame("Button", nil, self.content, "UIPanelButtonTemplate")
    b:SetSize(150, 24)
    b:SetPoint("LEFT", icon, "RIGHT", 144, 0)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp", "Button4Up", "Button5Up")
    -- Clear: the same as a right-click on the box, but visible.
    local clear = CreateFrame("Button", nil, self.content, "UIPanelButtonTemplate")
    clear:SetSize(56, 24)
    clear:SetPoint("LEFT", b, "RIGHT", 6, 0)
    clear:SetText("Clear")
    -- Note: an icon after Clear (grey "i" = info, orange alert = warning); the text is in its tooltip.
    local note = CreateFrame("Frame", nil, self.content)
    note:SetSize(20, 20)
    note:SetPoint("LEFT", clear, "RIGHT", 8, 0)
    note.icon = note:CreateTexture(nil, "ARTWORK")
    note.icon:SetAllPoints()
    note:Hide()
    note:SetScript("OnEnter", function(self)
        if not self.title then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.title, self.r, self.g, self.b)
        if self.body then GameTooltip:AddLine(self.body, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    note:SetScript("OnLeave", GameTooltip_Hide)
    -- While waiting for a key, a hint sits where the icon goes.
    local hint = self.content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("LEFT", clear, "RIGHT", 10, 0)
    hint:SetPoint("RIGHT", self.content, "RIGHT", -PAD, 0)
    hint:SetJustifyH("LEFT")
    hint:SetTextColor(0.82, 0.82, 0.82)

    local function finish(key)
        W.StopCapture()
        local ok, why = spec.set(key)
        if ok == false and why then ns.say(why) end
        page:Refresh()
    end
    local function start()
        if InCombatLockdown() then ns.say("key bindings can't change in combat.") return end
        W.StopCapture()
        capturing = {
            button = b, page = page,
            onKey = function(key)
                if IGNORE[key] then return end
                if key == "ESCAPE" then return W.StopCapture() end
                finish(modifiers() .. key)
            end,
            -- The wheel counts only over the box, as before (scrolling elsewhere does nothing while it waits).
            onWheel = function(delta)
                if b:IsMouseOver() then finish(modifiers() .. (delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")) end
            end,
        }
        b:SetText("|cffffd100Press a key...|r")
        b:LockHighlight()
        catcher:Show()
        catcher:SetPropagateKeyboardInput(false)
        catcher:EnableKeyboard(true)
        catcher:EnableMouseWheel(true)
        note:Hide()
        hint:SetText("Escape or a left/right click cancels.")
    end
    local function mine() return capturing and capturing.button == b end

    b:SetScript("OnClick", function(_, button)
        if mine() then
            if MOUSE[button] then finish(modifiers() .. MOUSE[button]) else W.StopCapture() end
        elseif button == "RightButton" then
            W.StopCapture()
            if spec.get() then finish(false) end
        elseif button == "LeftButton" then
            start()
        end
    end)

    clear:SetScript("OnClick", function()
        W.StopCapture()
        if spec.get() then finish(false) end
    end)
    clear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Unbind this key")
        GameTooltip:AddLine("Right-click on the key box does the same.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    clear:SetScript("OnLeave", GameTooltip_Hide)

    self.refreshers[#self.refreshers + 1] = function()
        clear:SetEnabled(spec.get() and true or false)
        if mine() then return end
        local key = spec.get()
        b:SetText(key and W.KeyText(key) or "|cff808080Not bound|r")
        hint:SetText("")
        local title, body, kind
        if spec.note then title, body, kind = spec.note() end
        if title then
            local warn = kind == "warn"
            note.icon:SetTexture(warn and "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew"
                or "Interface\\FriendsFrame\\InformationIcon")
            note.icon:SetDesaturated(not warn)
            note.title, note.body = title, body
            if warn then note.r, note.g, note.b = 1, 0.5, 0.25 else note.r, note.g, note.b = 1, 0.82, 0 end
            note:Show()
        else
            note.title = nil
            note:Hide()
        end
    end
    self:Advance(32)
    return b
end

-- Runs a function on every refresh (to enable/disable controls, for instance).
function P:OnRefresh(fn)
    self.refreshers[#self.refreshers + 1] = fn
end

function P:Refresh()
    for _, fn in ipairs(self.refreshers) do
        local ok, err = pcall(fn)
        if not ok then ns.say("page refresh: " .. tostring(err)) end
    end
end
