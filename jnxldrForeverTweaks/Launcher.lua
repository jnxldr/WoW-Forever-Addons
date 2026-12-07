-- Minimap button (LibDBIcon-1.0, embedded in Libs\) and the add-on compartment entry (.toc AddonCompartmentFunc*).
-- Click: opens the settings panel, or closes it if it is open. Tooltip: version and this character's profile.
local addonName, ns = ...

-- A stock game icon (gear); the same file as ## IconTexture in the .toc.
local ICON = "Interface\\Icons\\INV_Misc_Gear_01"

local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
local DBIcon = LibStub and LibStub("LibDBIcon-1.0", true)
local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version") or ""

local function OnClick()
    if SettingsPanel and SettingsPanel:IsShown() and not InCombatLockdown() then
        HideUIPanel(SettingsPanel)
    elseif ns.OpenOptions then
        ns.OpenOptions()
    else
        ns.say("no settings panel on this client.")
    end
end

local function FillTooltip(tooltip)
    tooltip:AddDoubleLine(addonName, version, 0.4, 0.8, 1, 0.6, 0.6, 0.6)
    tooltip:AddLine("Profile: " .. ns.activeName(), 1, 1, 1)
    tooltip:AddLine(" ")
    tooltip:AddLine("Click: settings", 0.6, 0.6, 0.6)
end

local function IsShown() return not ns.db().minimap.hide end

-- Show or hide the minimap button (the compartment entry always stays). Returns a message for chat.
local function SetShown(show)
    ns.db().minimap.hide = not show or nil
    if DBIcon then
        if show then DBIcon:Show(addonName) else DBIcon:Hide(addonName) end
    end
    if ns.Refresh then ns.Refresh() end
    return show and "minimap button shown." or "minimap button hidden (the add-on compartment entry stays; /ftweaks minimap brings it back)."
end

ns.minimapShown, ns.setMinimapShown = IsShown, SetShown

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    if not (LDB and DBIcon) then return end
    local object = LDB:NewDataObject(addonName, {
        type = "launcher",
        label = addonName,
        icon = ICON,
        OnClick = function() OnClick() end,
        OnTooltipShow = FillTooltip,
    })
    -- Position and hidden state live in jnxldrForeverTweaksDB.minimap (LibDBIcon's own table, account-wide).
    -- Not DBIcon:AddButtonToCompartment: the .toc entry is Blizzard's own and stays when the minimap button is hidden.
    DBIcon:Register(addonName, object, ns.db().minimap)
end)

-- Add-on compartment (.toc). Blizzard calls these with (addonName, mouseButton) and (addonName, menuButtonFrame).
function jnxldrForeverTweaks_OnAddonCompartmentClick()
    OnClick()
end

function jnxldrForeverTweaks_OnAddonCompartmentEnter(_, menuButton)
    GameTooltip:SetOwner(menuButton or AddonCompartmentFrame or UIParent, "ANCHOR_LEFT")
    FillTooltip(GameTooltip)
    GameTooltip:Show()
end

function jnxldrForeverTweaks_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
