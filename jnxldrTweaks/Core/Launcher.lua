-- One minimap button (LibDBIcon-1.0, in Libs\) and one add-on compartment entry (.toc AddonCompartmentFunc*).
-- Left-click: the settings window. Right-click: a menu to switch features on and off for this character.
local addonName, ns = ...

local ICON = "Interface\\Icons\\INV_Misc_Wrench_01" -- stock icon; the same file as ## IconTexture in the .toc

local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
local DBIcon = LibStub and LibStub("LibDBIcon-1.0", true)

local function OpenMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        ns.OpenWindow()
        return
    end
    MenuUtil.CreateContextMenu(owner or UIParent, function(_, root)
        root:CreateTitle("jnxldrTweaks: on for " .. (UnitName("player") or "this character"))
        for _, key in ipairs(ns.order) do
            local def = ns.features[key]
            if ns.IsAvailable(key) then
                root:CreateCheckbox(def.title,
                    function() return ns.WantsOn(key) end,
                    function() ns.say(ns.SetEnabled(key, not ns.WantsOn(key)), key) end)
            end
        end
        -- Features' own quick entries (def.Menu(root)), while they run.
        for _, key in ipairs(ns.order) do
            local def = ns.features[key]
            if def.Menu and ns.running[key] then
                root:CreateDivider()
                ns.safe(key, "menu", def.Menu, root)
            end
        end
        root:CreateDivider()
        root:CreateCheckbox("Unlock (move frames)", function() return ns.unlocked end,
            function() ns.SetUnlocked(not ns.unlocked) end)
        root:CreateButton("Settings...", function() ns.OpenWindow() end)
    end)
end

local function OnClick(owner, button)
    if button == "RightButton" then OpenMenu(owner) else ns.ToggleWindow() end
end

local function FillTooltip(tooltip)
    tooltip:AddDoubleLine(addonName, ns.version, 0.4, 0.8, 1, 0.6, 0.6, 0.6)
    for _, key in ipairs(ns.order) do
        if ns.IsAvailable(key) then
            local state = ns.State(key)
            local on = state == "on"
            local def = ns.features[key]
            local detail = on and def.Status and select(2, pcall(def.Status))
            tooltip:AddDoubleLine(def.title, type(detail) == "string" and detail or (on and "on" or state),
                1, 1, 1, on and 0.3 or 0.6, on and 0.9 or 0.6, on and 0.3 or 0.6)
        end
    end
    tooltip:AddLine(" ")
    tooltip:AddLine("Left-click: settings", 0.6, 0.6, 0.6)
    tooltip:AddLine("Right-click: switch features on or off", 0.6, 0.6, 0.6)
end

function ns.MinimapShown() return not jnxldrTweaksDB.minimap.hide end

-- Show or hide the minimap button (the compartment entry always stays). Returns a message for chat.
function ns.SetMinimapShown(show)
    jnxldrTweaksDB.minimap.hide = not show or nil
    if DBIcon then
        if show then DBIcon:Show(addonName) else DBIcon:Hide(addonName) end
    end
    ns.Changed()
    return show and "minimap button shown." or "minimap button hidden (the add-on compartment entry stays)."
end

ns.AfterLogin(function()
    if not (LDB and DBIcon) then return end
    local object = LDB:NewDataObject(addonName, {
        type = "launcher",
        label = addonName,
        icon = ICON,
        OnClick = OnClick,
        OnTooltipShow = FillTooltip,
    })
    -- Position and hidden state in jnxldrTweaksDB.minimap (LibDBIcon's own table, account-wide).
    DBIcon:Register(addonName, object, jnxldrTweaksDB.minimap)
end)

-- Add-on compartment (.toc). Blizzard calls these with (addonName, mouseButton) and (addonName, menuButtonFrame).
function jnxldrTweaks_OnAddonCompartmentClick(_, button)
    OnClick(AddonCompartmentFrame, button)
end

function jnxldrTweaks_OnAddonCompartmentEnter(_, menuButton)
    GameTooltip:SetOwner(menuButton or AddonCompartmentFrame or UIParent, "ANCHOR_LEFT")
    FillTooltip(GameTooltip)
    GameTooltip:Show()
end

function jnxldrTweaks_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
