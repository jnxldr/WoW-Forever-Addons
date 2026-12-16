-- jnxldrPlainsrunning: switch the Tauren racial Plainsrunning on or off.
-- Off = the speed buff it builds while you move is removed as soon as it appears (outside combat; the game
-- doesn't let add-ons remove buffs in combat, so it goes when combat ends).
--
-- Forever data (client 1.60.1.71427): the racial passive 1259918 gives +2% movement speed every 5 s spent moving,
-- up to 60%, as stacks of the buff 1299038 (2% each, 30 stacks). Only that buff is removed; the passive is left
-- alone. Older spells with the same name (12566-12568, 12821) aren't used by Forever.
local addonName, ns = ...

local BUFF = 1299038
local PASSIVE = 1259918
local PCT_PER_STACK = 2
local ICON = "Interface\\Icons\\Achievement_Zone_Barrens_01"
local RETRY = 0.5           -- seconds between removal attempts
local BRIEF_SECONDS = 2.5   -- how long the status box stays up after a toggle in "brief" mode

local PREFIX = "|cff66ccffjnxldrPlainsrunning|r: "
local function say(msg) print(PREFIX .. msg) end

local db
local active = false        -- this character has Plainsrunning (Tauren)
local method = "instance"   -- "instance" = C_UnitAuras.CancelAuraByInstanceID, "index" = CancelUnitBuff
local blocked = false       -- the game blocked both ways; stop trying until /reload
local lastTry = -100
local retryPending = false
local tried = false         -- an attempt is waiting to be confirmed by the buff going away
local dismissed = 0         -- buffs removed this session

local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
local DBIcon = LibStub and LibStub("LibDBIcon-1.0", true)
local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version") or ""
local launcher, box

local function secret(v)
    return issecretvalue and issecretvalue(v)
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
    if not active or not db or db.on or blocked then return end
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
-- then stop instead of filling BugSack.
local function OnBlocked(func)
    tried = false
    if method == "instance" then
        method = "index"
        say("the game blocked " .. tostring(func) .. "; trying CancelUnitBuff instead.")
        ScheduleRetry(RETRY)
    else
        blocked = true
        say("the game blocked " .. tostring(func) .. " too, so add-ons can't remove Plainsrunning here. Stopped until /reload.")
    end
end

-- Status box ------------------------------------------------------------------------------------------------

local function PlaceBox()
    box:ClearAllPoints()
    box:SetPoint("CENTER", UIParent, "CENTER", db.boxX or 0, db.boxY or -160)
end

local function UpdateBox(justToggled)
    if not box then return end
    box.fade:Stop()
    box:SetAlpha(1)
    if db.on then
        box.label:SetText("Plainsrunning ON")
        box.label:SetTextColor(0.45, 1, 0.45)
        box.edge:SetColorTexture(0.25, 0.6, 0.25, 0.9)
    else
        box.label:SetText("Plainsrunning OFF")
        box.label:SetTextColor(1, 0.35, 0.3)
        box.edge:SetColorTexture(0.65, 0.22, 0.22, 0.9)
    end
    box:SetWidth(math.max(box.label:GetStringWidth() + 28, 150))
    if not active or db.box == "off" then
        box:Hide()
    elseif db.box == "always" then
        if db.on then box:Hide() else box:Show() end   -- only while it's switched off, as a reminder
    elseif justToggled then
        box:Show()
        box.hideAt = GetTime() + BRIEF_SECONDS
    elseif not box.moving then
        box:Hide()
    end
end

local function CreateBox()
    box = CreateFrame("Frame", "jnxldrPlainsrunningBox", UIParent)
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
        if self.hideAt and GetTime() >= self.hideAt and not self:IsMouseOver() and not self.moving then
            self.hideAt = nil
            self.fade:Play()
        end
    end)
    box:SetScript("OnDragStart", function(self)
        self.moving = true
        self:StartMoving()
    end)
    box:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.moving = nil
        local x, y = self:GetCenter()
        local cx, cy = UIParent:GetCenter()
        local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        db.boxX = math.floor(x * scale - cx + 0.5)
        db.boxY = math.floor(y * scale - cy + 0.5)
        PlaceBox()
        if db.box == "brief" then self.hideAt = GetTime() + BRIEF_SECONDS end
    end)
    box:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(addonName)
        GameTooltip:AddLine("Drag to move. /plains box brief | always | off", 1, 1, 1)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)
    PlaceBox()
end

-- Minimap button and compartment ---------------------------------------------------------------------------

local function UpdateLauncher()
    if launcher then launcher.text = db.on and "Plainsrunning ON" or "Plainsrunning OFF" end
    local button = DBIcon and DBIcon.GetMinimapButton and DBIcon:GetMinimapButton(addonName)
    if button and button.icon then
        button.icon:SetDesaturated(not db.on)
        local v = db.on and 1 or 0.6
        button.icon:SetVertexColor(v, v, v)
    end
end

local function FillTooltip(tt)
    tt:AddDoubleLine(addonName, version, 0.4, 0.8, 1, 0.6, 0.6, 0.6)
    if not active then
        tt:AddLine("This character has no Plainsrunning (Tauren only).", 1, 1, 1, true)
        return
    end
    if db.on then
        tt:AddLine("Plainsrunning: ON (kept)", 0.45, 1, 0.45)
    else
        tt:AddLine("Plainsrunning: OFF (removed outside combat)", 1, 0.35, 0.3)
    end
    local bonus = SpeedBonus()
    tt:AddDoubleLine("Speed bonus now", bonus and (bonus .. "%") or "hidden in combat", 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine("Removed this session", tostring(dismissed), 1, 1, 1, 1, 1, 1)
    if blocked then tt:AddLine("The game blocked removal; /reload to try again.", 1, 0.5, 0.3, true) end
    tt:AddLine(" ")
    tt:AddLine("Click: switch on/off", 0.6, 0.6, 0.6)
    tt:AddLine("Right-click: status box " .. db.box .. " (click to change)", 0.6, 0.6, 0.6)
end

-- Public actions --------------------------------------------------------------------------------------------

local function SetOn(on)
    if not active then
        say("this character has no Plainsrunning (Tauren only).")
        return
    end
    db.on = on
    tried = false
    UpdateLauncher()
    UpdateBox(true)
    if on then
        say("Plainsrunning |cff73ff73ON|r: kept (it builds up again as you move).")
    else
        say("Plainsrunning |cffff5a4dOFF|r: removed whenever it appears" .. (InCombatLockdown() and " (after this fight)." or "."))
        Check()
    end
end

local function Toggle() SetOn(not (db and db.on)) end

local BOX_MODES = { brief = "always", always = "off", off = "brief" }
local BOX_TEXT = {
    brief = "shows for a moment when you switch",
    always = "stays up while Plainsrunning is OFF",
    off = "never shows",
}

local function SetBox(mode)
    db.box = mode
    UpdateBox(mode ~= "off")
    say("status box: " .. mode .. " (" .. BOX_TEXT[mode] .. ").")
end

local function OnClick(_, button)
    if button == "RightButton" then
        if active then SetBox(BOX_MODES[db.box] or "brief") end
    else
        Toggle()
    end
end

-- Key binding (Bindings.xml) and compartment (.toc).
BINDING_HEADER_JNXLDRPLAINSRUNNING = "jnxldrPlainsrunning"
BINDING_NAME_JNXLDRPLAINSRUNNING_TOGGLE = "Switch Plainsrunning on/off"
function jnxldrPlainsrunning_Toggle() if db then Toggle() end end

function jnxldrPlainsrunning_OnAddonCompartmentClick(_, button)
    if db then OnClick(nil, button) end
end

function jnxldrPlainsrunning_OnAddonCompartmentEnter(_, menuButton)
    if not db then return end
    GameTooltip:SetOwner(menuButton or AddonCompartmentFrame or UIParent, "ANCHOR_LEFT")
    FillTooltip(GameTooltip)
    GameTooltip:Show()
end

function jnxldrPlainsrunning_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

-- Slash command ---------------------------------------------------------------------------------------------

local function Status()
    if not active then
        say("this character has no Plainsrunning (Tauren only); the add-on does nothing here.")
        return
    end
    local bonus = SpeedBonus()
    say(("Plainsrunning %s; speed bonus now %s; removed this session %d; status box %s; minimap button %s.%s"):format(
        db.on and "|cff73ff73ON|r" or "|cffff5a4dOFF|r",
        bonus and (bonus .. "%") or "hidden in combat",
        dismissed, db.box, db.minimap.hide and "hidden" or "shown",
        blocked and " |cffff8040Removal blocked by the game; /reload to try again.|r" or ""))
end

SLASH_JNXLDRPLAINSRUNNING1 = "/plains"
SlashCmdList.JNXLDRPLAINSRUNNING = function(msg)
    if not db then return end
    local cmd, arg = strtrim(msg or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "" or cmd == "toggle" then
        Toggle()
    elseif cmd == "on" then
        SetOn(true)
    elseif cmd == "off" then
        SetOn(false)
    elseif cmd == "status" then
        Status()
    elseif cmd == "box" and BOX_TEXT[arg] then
        SetBox(arg)
    elseif cmd == "box" and arg == "reset" then
        db.boxX, db.boxY = 0, -160
        PlaceBox()
        UpdateBox(true)
        say("status box back in its default place.")
    elseif cmd == "minimap" and (arg == "on" or arg == "off") then
        db.minimap.hide = (arg == "off") or nil
        if DBIcon and launcher then
            if arg == "on" then DBIcon:Show(addonName) else DBIcon:Hide(addonName) end
        end
        say(arg == "on" and "minimap button shown." or "minimap button hidden (the add-on compartment entry stays).")
    else
        say("commands:")
        print("  /plains - switch Plainsrunning on/off (also a key binding: Key Bindings > AddOns)")
        print("  /plains on | off - keep it / remove it whenever it appears")
        print("  /plains status - state, current speed bonus, removals this session")
        print("  /plains box brief | always | off | reset - status box in the middle of the screen")
        print("  /plains minimap on | off - minimap button")
    end
end

-- Events ----------------------------------------------------------------------------------------------------

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then return end
        jnxldrPlainsrunningDB = jnxldrPlainsrunningDB or {}
        db = jnxldrPlainsrunningDB
        if db.on == nil then db.on = false end   -- installed to switch it off
        if not BOX_TEXT[db.box] then db.box = "brief" end
        db.minimap = db.minimap or {}
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_LOGIN" then
        local _, race = UnitRace("player")
        active = race == "Tauren" or (IsPlayerSpell and IsPlayerSpell(PASSIVE)) or false
        if not active then return end   -- no button, box or events on other races
        CreateBox()
        if LDB and DBIcon then
            launcher = LDB:NewDataObject(addonName, {
                type = "launcher",
                label = addonName,
                icon = ICON,
                OnClick = OnClick,
                OnTooltipShow = FillTooltip,
            })
            DBIcon:Register(addonName, launcher, db.minimap)
        end
        UpdateLauncher()
        UpdateBox(false)
        self:RegisterUnitEvent("UNIT_AURA", "player")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("ADDON_ACTION_BLOCKED")
        self:RegisterEvent("ADDON_ACTION_FORBIDDEN")
        Check()
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if arg1 == addonName then OnBlocked(arg2) end
    else
        Check()
    end
end)
