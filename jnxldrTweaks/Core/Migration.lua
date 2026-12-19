-- Taking over from the separate jnxldr* add-ons.
--
-- The game loads a SavedVariables file only for the add-on of that name, so the old add-on's settings can only be read
-- while the old add-on itself is loaded. At login, for each feature with def.migrate = { addon = "...", account =
-- "<global>", char = "<global>", importAccount = fn(old, db, root), importChar = fn(old, charDB, charRoot) }:
--
--   * old add-on loaded on this character: its settings are copied once (account data once per account, character data
--     once per character), it is switched off for this character (as the AddOns list does: by the character's GUID),
--     and the feature stays off this session, so the two never run together. A /reload finishes the move.
--   * old add-on installed but switched off on this character: the feature starts off here too (once), so the move
--     keeps each character's on/off as it was.
--   * old add-on not installed: nothing to do.
local _, ns = ...

local A = C_AddOns or {}

local function exists(name)
    if A.DoesAddOnExist then return A.DoesAddOnExist(name) end
    local _, _, _, _, reason = (A.GetAddOnInfo or GetAddOnInfo)(name)
    return reason ~= "MISSING"
end

local function loaded(name)
    return (A.IsAddOnLoaded or IsAddOnLoaded)(name) and true or false
end

StaticPopupDialogs.JNXLDRTWEAKS_TAKEOVER = {
    text = "%s",
    button1 = RELOADUI or "Reload UI",
    button2 = LATER or "Later",
    OnAccept = function() ReloadUI() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- Bind the keys of each old binding to the new one, in the binding set in use (account or character), and save.
function ns.MoveBindings(map)
    if InCombatLockdown() then return end
    local moved = 0
    for old, new in pairs(map) do
        for _, k in ipairs({ GetBindingKey(old) }) do
            if SetBinding(k, new) then moved = moved + 1 end
        end
    end
    if moved > 0 then SaveBindings(GetCurrentBindingSet()) end
end

function ns.Migrate()
    local guid = UnitGUID("player")
    local root, charRoot = jnxldrTweaksDB, jnxldrTweaksCharDB
    local took, left = {}, {}

    for _, key in ipairs(ns.order) do
        local def = ns.features[key]
        local m = def.migrate
        if m and m.addon and exists(m.addon) then
            if loaded(m.addon) then
                ns.blocked[key] = m.addon
                if not root.imported[key] then
                    local old = m.account and _G[m.account]
                    if type(old) == "table" and m.importAccount then
                        ns.safe(key, "import", m.importAccount, old, ns.DB(key), root)
                    end
                    root.imported[key] = true
                end
                if not charRoot.imported[key] then
                    local old = m.char and _G[m.char]
                    if type(old) == "table" and m.importChar then
                        ns.safe(key, "import", m.importChar, old, ns.CharDB(key), charRoot)
                    end
                    charRoot.imported[key] = true
                end
                -- Key bindings of the old add-on move to the feature's (m.bindings = { OLD = "NEW" }).
                if m.bindings then ns.safe(key, "moving key bindings", ns.MoveBindings, m.bindings) end
                local ok = pcall(A.DisableAddOn or DisableAddOn, m.addon, guid)
                took[#took + 1] = ok and m.addon or (m.addon .. " (switch it off in the AddOns list)")
            elseif not charRoot.imported[key] then
                -- Installed but off on this character: keep this feature off here as well.
                if charRoot.enabled[key] == nil then
                    charRoot.enabled[key] = false
                    left[#left + 1] = def.title
                end
                charRoot.imported[key] = true
            end
        end
    end

    if #left > 0 then
        ns.say("off on this character, as their old add-ons were: " .. table.concat(left, ", ") .. ". Switch them on in /jt.")
    end
    if #took > 0 then
        local text = "jnxldrTweaks has taken over the settings of:\n\n" .. table.concat(took, "\n")
            .. "\n\nThe old add-ons are switched off for this character and still run until you reload. Reload now?"
        StaticPopup_Show("JNXLDRTWEAKS_TAKEOVER", text)
        ns.say("took over " .. table.concat(took, ", ") .. ". /reload to finish.")
    end
end
