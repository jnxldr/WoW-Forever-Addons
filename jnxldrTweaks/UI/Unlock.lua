-- Unlock mode: while unlocked, features' frames (def.Unlock(on)) show a green overlay and can be dragged; a bar at the
-- top of the screen says so and has a Lock button. Not saved: every session starts locked.
-- /jt unlock | lock, the minimap button's right-click menu, and the window's General page switch it.
local _, ns = ...

ns.unlocked = false
local bar

local function createBar()
    bar = CreateFrame("Frame", "jnxldrTweaksUnlockBar", UIParent, "BackdropTemplate")
    bar:SetFrameStrata("DIALOG")
    bar:SetPoint("TOP", UIParent, "TOP", 0, -60)
    bar:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    bar:SetBackdropColor(0, 0, 0, 0.85)
    local text = bar:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    text:SetPoint("LEFT", 12, 0)
    text:SetText("jnxldrTweaks unlocked: drag the green frames")
    local lock = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    lock:SetSize(70, 22)
    lock:SetPoint("RIGHT", -8, 0)
    lock:SetText("Lock")
    lock:SetScript("OnClick", function() ns.SetUnlocked(false) end)
    bar:SetSize(text:GetStringWidth() + 12 + 12 + 70 + 8, 34)
end

-- Tells one running feature (also used by Core when a feature starts while unlocked).
function ns.TellUnlock(key)
    local def = ns.features[key]
    if def.Unlock and ns.running[key] then
        ns.safe(key, ns.unlocked and "unlocking" or "locking", def.Unlock, ns.unlocked)
    end
end

function ns.SetUnlocked(on)
    on = on and true or false
    if on == ns.unlocked then return end
    ns.unlocked = on
    if on and not bar then createBar() end
    if bar then bar:SetShown(on) end
    for _, key in ipairs(ns.order) do ns.TellUnlock(key) end
    ns.say(on and "unlocked: drag the green frames, then click Lock (or /jt lock)." or "locked.")
    ns.Changed()
end

-- Green overlay with a name, for a feature's movable frame. Returns the overlay; show/hide it in def.Unlock.
function ns.UnlockOverlay(frame, label)
    local o = CreateFrame("Frame", nil, frame)
    o:SetAllPoints()
    o:SetFrameLevel(frame:GetFrameLevel() + 10)
    local bg = o:CreateTexture(nil, "OVERLAY")
    bg:SetAllPoints()
    bg:SetColorTexture(0.1, 0.8, 0.2, 0.35)
    local text = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("BOTTOM", o, "TOP", 0, 2)
    text:SetText(label)
    o:EnableMouse(false) -- clicks and drags go to the frame underneath
    o:Hide()
    return o
end
