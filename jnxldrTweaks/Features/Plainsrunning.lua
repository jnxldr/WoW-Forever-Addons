-- Plainsrunning (was jnxldrPlainsrunning 1.0.0): switch the Tauren racial Plainsrunning on or off.
-- Off = the speed buff it builds while you move is removed as soon as it appears (outside combat; the game
-- doesn't let add-ons remove buffs in combat, so it goes when combat ends).
--
-- Forever data (client 1.60.1.71427): the racial passive 1259918 gives +2% movement speed every 5 s spent moving,
-- up to 60%, as stacks of the buff 1299038 (2% each, 30 stacks). Only that buff is removed; the passive is left
-- alone. Older spells with the same name (12566-12568, 12821) aren't used by Forever.
--
-- Two switches: the feature (on = this add-on looks after Plainsrunning on this character) and Plainsrunning itself
-- (db.on: kept, or removed whenever it appears). The second is the one you flip in play: key binding, the wrench's
-- right-click menu, /jt plainsrunning toggle | keep | remove. Its own minimap button and compartment entry are gone; the jnxldrTweaks ones have it.
-- While Plainsrunning is off its buff is also left out of EllesmereUI's player buff bar, so the bar doesn't grow and
-- shrink with each removal (the server grants the buff; an add-on can't prevent it).
-- The status box moves only in Unlock mode (/jt unlock), which also shows it whatever its mode. In "brief" mode it
-- also flashes at login and /reload.
local addonName, ns = ...
local KEY = "plainsrunning"

local BUFF = 1299038
local PASSIVE = 1259918
local PCT_PER_STACK = 2
local RETRY = 0.5           -- seconds between removal attempts
local BRIEF_SECONDS = 2.5   -- how long the status box stays up after a switch in "brief" mode
local BOX_X, BOX_Y = 0, -160

local function say(msg) ns.say(msg, KEY) end
local function db() return ns.DB(KEY) end

local method = "instance"   -- "instance" = C_UnitAuras.CancelAuraByInstanceID, "index" = CancelUnitBuff
local blocked = false       -- the game blocked both ways; stop trying until /reload
local lastTry = -100
local retryPending = false
local tried = false         -- an attempt is waiting to be confirmed by the buff going away
local dismissed = 0         -- buffs removed this session
local box

local function secret(v)
    return issecretvalue and issecretvalue(v)
end

local function isTauren()
    local _, race = UnitRace("player")
    return race == "Tauren" or (IsPlayerSpell and IsPlayerSpell(PASSIVE)) or false
end

-- The speed buff, or nil (also nil while aura data is secret, e.g. in combat).
local function GetBuff()
    if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return end
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, BUFF)
    if not ok or type(aura) ~= "table" or secret(aura.auraInstanceID) then return end
    return aura
end

local function BuffIndex()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or not aura then return end
        if not secret(aura.spellId) and aura.spellId == BUFF then return i end
    end
end

local function SpeedBonus()
    local aura = GetBuff()
    if not aura then return 0 end
    local stacks = aura.applications
    if secret(stacks) then return nil end
    return math.max(stacks or 1, 1) * PCT_PER_STACK
end

-- EllesmereUI's buff bar -------------------------------------------------------------------------------------
-- The buff goes on the Buffs bar's own blacklist while Plainsrunning is off. These are EllesmereUI internals
-- (10.2.3), so everything is checked first; without them the bar just shows the buff. An entry the player made in
-- EllesmereUI's options is left alone. Ours is taken out before EllesmereUI saves at logout (it copies its settings in
-- its own PLAYER_LOGOUT handler, before ours would run), so it never lands in the saved profile.

local hiddenIn              -- the bar settings our blacklist entry is in now
local logoutHooked = false

local function EUIFrames()
    local modules = type(EllesmereUI) == "table" and EllesmereUI._ModuleNS
    return type(modules) == "table" and modules.EllesmereUIUnitFrames or nil
end

local function BuffBarSettings()
    local eui = EUIFrames()
    local profile = eui and eui.PAB_ApplyLiveConfig and eui.db and eui.db.profile
    local bars = profile and profile.playerAuraBars
    if type(bars) ~= "table" or not bars.enabled then return end
    bars.defaultBuffs = bars.defaultBuffs or {}
    return bars.defaultBuffs
end

-- Redraw the bar with the changed blacklist; in combat, once the fight is over.
local refresher = CreateFrame("Frame")
local function RefreshBuffBar()
    if InCombatLockdown() then
        refresher:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    refresher:UnregisterEvent("PLAYER_REGEN_ENABLED")
    local eui = EUIFrames()
    if eui and eui.PAB_ApplyLiveConfig then pcall(eui.PAB_ApplyLiveConfig, true) end
end
refresher:SetScript("OnEvent", RefreshBuffBar)

local function UnhideBuff()
    local list = hiddenIn and hiddenIn.blacklist
    if list then
        list[BUFF] = nil
        if not next(list) then hiddenIn.blacklist = nil end
    end
    hiddenIn = nil
end

local function HookLogout()
    local lite = type(EllesmereUI) == "table" and EllesmereUI.Lite
    if not logoutHooked and lite and lite.RegisterPreLogout then
        lite.RegisterPreLogout(UnhideBuff)
        logoutHooked = true
    end
    return logoutHooked
end

local function SyncBuffBar(running)
    local bar = running and not db().on and not blocked and HookLogout() and BuffBarSettings() or nil
    if bar == hiddenIn and not (bar and not (bar.blacklist and bar.blacklist[BUFF])) then return end
    local changed = hiddenIn ~= nil
    UnhideBuff()                                      -- also after an EllesmereUI profile switch
    if bar and not (bar.blacklist and bar.blacklist[BUFF]) then
        bar.blacklist = bar.blacklist or {}
        bar.blacklist[BUFF] = true
        hiddenIn, changed = bar, true
    end
    if changed then RefreshBuffBar() end
end

-- Removing the buff -----------------------------------------------------------------------------------------

local Check

local function ScheduleRetry(delay)
    if retryPending then return end
    retryPending = true
    C_Timer.After(delay, function()
        retryPending = false
        Check()
    end)
end

-- Remove the buff if Plainsrunning is switched off and the game allows it now.
function Check()
    if not ns.running[KEY] or db().on or blocked then return end
    if InCombatLockdown() then return end   -- PLAYER_REGEN_ENABLED calls again
    local aura = GetBuff()
    if not aura then
        if tried then dismissed, tried = dismissed + 1, false end
        return
    end
    local now = GetTime()
    if now - lastTry < RETRY then
        ScheduleRetry(RETRY - (now - lastTry) + 0.05)
        return
    end
    lastTry, tried = now, true
    if method == "instance" and C_UnitAuras.CancelAuraByInstanceID then
        C_UnitAuras.CancelAuraByInstanceID("player", aura.auraInstanceID)
    else
        method = "index"
        local index = BuffIndex()
        if index and CancelUnitBuff then CancelUnitBuff("player", index, "HELPFUL") end
    end
    ScheduleRetry(RETRY + 0.05)   -- UNIT_AURA normally answers first; this catches a removal that didn't happen
end

-- A blocked call is no Lua error: the game fires ADDON_ACTION_BLOCKED/FORBIDDEN instead. Try the other way once,
-- then stop instead of filling BugSack. jnxldrTweaks has other features, so only blocks of our own cancel calls,
-- right after an attempt, count.
local function OnBlocked(func)
    if not tried or GetTime() - lastTry > 1 or not tostring(func):find("Cancel") then return end
    tried = false
    if method == "instance" then
        method = "index"
        say("the game blocked " .. tostring(func) .. "; trying CancelUnitBuff instead.")
        ScheduleRetry(RETRY)
    else
        blocked = true
        SyncBuffBar(true)   -- the buff stays, so show it
        say("the game blocked " .. tostring(func) .. " too, so add-ons can't remove Plainsrunning here. Stopped until /reload.")
    end
end

-- Status box ------------------------------------------------------------------------------------------------

local function PlaceBox()
    box:ClearAllPoints()
    box:SetPoint("CENTER", UIParent, "CENTER", db().boxX or BOX_X, db().boxY or BOX_Y)
end

local function UpdateBox(justSwitched)
    if not box then return end
    local d = db()
    box.fade:Stop()
    box:SetAlpha(1)
    if d.on then
        box.label:SetText("Plainsrunning ON")
        box.label:SetTextColor(0.45, 1, 0.45)
        box.edge:SetColorTexture(0.25, 0.6, 0.25, 0.9)
    else
        box.label:SetText("Plainsrunning OFF")
        box.label:SetTextColor(1, 0.35, 0.3)
        box.edge:SetColorTexture(0.65, 0.22, 0.22, 0.9)
    end
    box:SetWidth(math.max(box.label:GetStringWidth() + 28, 150))
    if not ns.running[KEY] then
        box:Hide()
    elseif ns.unlocked then
        box.hideAt = nil                               -- stays up to be placed, whatever the mode
        box:Show()
    elseif d.box == "off" then
        box:Hide()
    elseif d.box == "always" then
        if d.on then box:Hide() else box:Show() end   -- only while it's switched off, as a reminder
    elseif justSwitched then
        box:Show()
        box.hideAt = GetTime() + BRIEF_SECONDS
    elseif not box.moving then
        box:Hide()
    end
end

local function CreateBox()
    box = CreateFrame("Frame", "jnxldrTweaksPlainsrunningBox", UIParent)
    box:SetSize(180, 34)
    box:SetFrameStrata("HIGH")
    box:SetClampedToScreen(true)
    box:SetMovable(true)
    box:EnableMouse(true)
    box:RegisterForDrag("LeftButton")
    box:Hide()

    box.edge = box:CreateTexture(nil, "BACKGROUND", nil, 0)
    box.edge:SetAllPoints()
    local bg = box:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetPoint("TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", -1, 1)
    bg:SetColorTexture(0.04, 0.05, 0.07, 0.88)
    box.label = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    box.label:SetPoint("CENTER")

    box.fade = box:CreateAnimationGroup()
    local alpha = box.fade:CreateAnimation("Alpha")
    alpha:SetFromAlpha(1)
    alpha:SetToAlpha(0)
    alpha:SetDuration(0.4)
    box.fade:SetScript("OnFinished", function() box:Hide(); box:SetAlpha(1) end)

    box:SetScript("OnUpdate", function(self)
        if self.hideAt and GetTime() >= self.hideAt and not self:IsMouseOver() and not self.moving and not ns.unlocked then
            self.hideAt = nil
            self.fade:Play()
        end
    end)
    box.unlockOverlay = ns.UnlockOverlay(box, "Plainsrunning status box")
    box:SetScript("OnDragStart", function(self)
        if not ns.unlocked then return end
        self.moving = true
        self:StartMoving()
    end)
    box:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self:StopMovingOrSizing()
        self.moving = nil
        local x, y = self:GetCenter()
        local cx, cy = UIParent:GetCenter()
        local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        db().boxX = math.floor(x * scale - cx + 0.5)
        db().boxY = math.floor(y * scale - cy + 0.5)
        PlaceBox()
    end)
    box:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Plainsrunning")
        GameTooltip:AddLine(ns.unlocked and "Drag to move" or "/jt unlock to move it", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("/jt plainsrunning (settings)", 1, 1, 1)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)
    PlaceBox()
end

-- Switching -------------------------------------------------------------------------------------------------

local function SetOn(on)
    if not ns.running[KEY] then
        say(ns.IsAvailable(KEY) and "off on this character (/jt plainsrunning on)."
            or "this character has no Plainsrunning (Tauren only).")
        return
    end
    db().on = on
    tried = false
    SyncBuffBar(true)
    UpdateBox(true)
    if on then
        say("Plainsrunning |cff73ff73ON|r")
    else
        say("Plainsrunning |cffff5a4dOFF|r" .. (InCombatLockdown() and " (after this fight)." or ""))
        Check()
    end
    ns.Changed(KEY)
end

local function Toggle() SetOn(not db().on) end

local BOX_TEXT = {
    brief = "shows for a moment at login and when you switch",
    always = "stays up while Plainsrunning is OFF",
    off = "never shows",
}

local function SetBox(mode)
    db().box = mode
    UpdateBox(mode ~= "off")
    say("status box: " .. mode .. " (" .. BOX_TEXT[mode] .. ").")
end

local function ResetBox()
    db().boxX, db().boxY = BOX_X, BOX_Y
    if box then
        PlaceBox()
        UpdateBox(true)
    end
end

-- Key binding (Bindings.xml).
BINDING_HEADER_JNXLDRTWEAKS = "jnxldrTweaks"
BINDING_NAME_JNXLDRTWEAKS_PLAINSRUNNING = "Switch Plainsrunning on/off"
function jnxldrTweaks_PlainsrunningToggle() Toggle() end

local function statusLine()
    local d = db()
    local bonus = SpeedBonus()
    return ("Plainsrunning %s; speed bonus now %s; removed this session %d%s"):format(
        d.on and "|cff73ff73ON|r" or "|cffff5a4dOFF|r",
        bonus and (bonus .. "%") or "hidden in combat", dismissed,
        blocked and "; |cffff8040removal blocked by the game, /reload to try again|r" or "")
end

-- Events ----------------------------------------------------------------------------------------------------

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if arg1 == addonName then OnBlocked(arg2) end
    else
        SyncBuffBar(true)
        Check()
        if event == "UNIT_AURA" then ns.Changed(KEY) end
        -- At login and /reload (not on zoning) the box flashes as after a switch, so you see the state you start in.
        if event == "PLAYER_ENTERING_WORLD" and (arg1 or arg2) then
            UpdateBox(true)
            if hiddenIn then RefreshBuffBar() end   -- the bar may have been built before the entry was in
        end
    end
end)

ns.RegisterFeature(KEY, {
    title = "Plainsrunning Switch",
    description = "Switch the Tauren racial Plainsrunning on or off. While off, its movement speed buff is removed "
        .. "as soon as it appears (outside combat). Switch it with a key binding, the minimap button's right-click "
        .. "menu or /jt plainsrunning keep | remove.",
    available = isTauren,
    unavailableText = "This character has no Plainsrunning (Tauren only).",
    defaults = { account = { on = false, box = "brief" } }, -- a new install starts with Plainsrunning OFF
    migrate = {
        addon = "jnxldrPlainsrunning",
        account = "jnxldrPlainsrunningDB",
        importAccount = function(old, new)
            if old.on ~= nil then new.on = old.on end
            if BOX_TEXT[old.box] then new.box = old.box end
            new.boxX, new.boxY = old.boxX, old.boxY
        end,
        bindings = { JNXLDRPLAINSRUNNING_TOGGLE = "JNXLDRTWEAKS_PLAINSRUNNING" },
    },
    OnEnable = function()
        if not BOX_TEXT[db().box] then db().box = "brief" end
        if not box then CreateBox() end
        f:RegisterUnitEvent("UNIT_AURA", "player")
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
        f:RegisterEvent("PLAYER_ENTERING_WORLD")
        f:RegisterEvent("ADDON_ACTION_BLOCKED")
        f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
        SyncBuffBar(true)
        UpdateBox(false)
        Check()
    end,
    OnDisable = function()
        f:UnregisterAllEvents()
        SyncBuffBar(false)
        if box then
            box.unlockOverlay:Hide()
            box:Hide()
        end
        tried = false
    end,
    Status = function()
        return db().on and "Plainsrunning ON" or "Plainsrunning OFF"
    end,
    Unlock = function(on)
        if not box then CreateBox() end
        box.unlockOverlay:SetShown(on)
        UpdateBox(false)
    end,
    Menu = function(root)
        root:CreateCheckbox("Plainsrunning ON (keep the speed buff)",
            function() return db().on end,
            function() Toggle() end)
    end,
    Command = function(msg)
        local cmd, arg = strtrim(msg or ""):lower():match("^(%S*)%s*(.-)$")
        -- on|off never get here: /jt plainsrunning on|off switches the feature, like every feature.
        if cmd == "" then
            ns.OpenWindow(KEY)
        elseif cmd == "toggle" then
            Toggle()
        elseif cmd == "keep" then
            SetOn(true)
        elseif cmd == "remove" then
            SetOn(false)
        elseif cmd == "status" then
            say(statusLine() .. "; status box " .. db().box .. ".")
        elseif cmd == "box" and BOX_TEXT[arg] then
            SetBox(arg)
        elseif cmd == "box" and arg == "reset" then
            ResetBox()
            say("status box back in its default place.")
        else
            say("commands:")
            print("  /jt plainsrunning toggle - switch Plainsrunning ON/OFF (also a key binding: Key Bindings > AddOns > jnxldrTweaks)")
            print("  /jt plainsrunning keep | remove - keep the speed buff / remove it whenever it appears")
            print("  /jt plainsrunning status - state, current speed bonus, removals this session")
            print("  /jt plainsrunning box brief | always | off | reset - status box in the middle of the screen")
            print("  /jt plainsrunning on | off - the whole feature on this character, as for every feature")
        end
    end,
    BuildPage = function(page)
        page:Header("Plainsrunning")
        page:Check("Plainsrunning ON (keep the speed buff)", function() return db().on end, SetOn,
            "Off: the speed buff is removed as soon as it appears, outside combat, and EllesmereUI's buff bar "
            .. "doesn't show it. Also on a key binding (Key "
            .. "Bindings > AddOns > jnxldrTweaks) and in the minimap button's right-click menu.")
        page:Status(function()
            if not ns.running[KEY] then return "The feature is off or not available on this character." end
            return statusLine()
        end)
        page:Header("Status box")
        page:Text("A box in the middle of the screen that says ON or OFF. Move it in Unlock mode (/jt unlock), which "
            .. "shows it whatever the choice below.")
        for _, mode in ipairs({ "brief", "always", "off" }) do
            local label = (mode == "brief" and "Show it for a moment at login and when you switch")
                or (mode == "always" and "Keep it up while Plainsrunning is OFF") or "Never show it"
            page:Check(label, function() return db().box == mode end, function() SetBox(mode) end)
        end
        local _, unlock = page:Buttons({ { "Reset box position", ResetBox },
            { "Unlock to move", function() ns.SetUnlocked(not ns.unlocked) end,
                "Shows the box so you can drag it; Lock when done. Same as /jt unlock." } })
        page:OnRefresh(function() unlock:SetText(ns.unlocked and "Lock" or "Unlock to move") end)
    end,
})
