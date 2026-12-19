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
