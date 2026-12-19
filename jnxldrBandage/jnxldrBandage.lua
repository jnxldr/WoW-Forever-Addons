-- jnxldrBandage: one macro, "jnxldrBandage", that always uses the best bandage in your bags that your First Aid skill
-- (and level) allows. The add-on rewrites the macro's text when your bags, skill or level change, so its icon and count
-- on the action bar show the bandage it will use.
--
-- Bandages on WoW Forever need a First Aid skill (skill line 2942, Forever's tier of First Aid 129), not a level; only
-- Dense Runecloth also needs level 50. The list is from the client's item data (build 1.60.1.71427), best first.
-- Battleground bandages (Warsong Gulch, Arathi Basin, Alterac, Darkspear Islands) are left out: they only work in their
-- battleground, and a macro that picks one outside it would do nothing.
local BANDAGES = {
    -- { itemID, First Aid skill, required level }
    { 232433, 300, 50 }, -- Dense Runecloth Bandage (425)
    { 14530, 225, 0 },   -- Heavy Runecloth Bandage (313)
    { 23684, 225, 0 },   -- Crystal Infused Bandage (313)
    { 14529, 200, 0 },   -- Runecloth Bandage (213)
    { 8545, 175, 0 },    -- Heavy Mageweave Bandage (173)
    { 8544, 150, 0 },    -- Mageweave Bandage (125)
    { 6451, 125, 0 },    -- Heavy Silk Bandage (100)
    { 6450, 100, 0 },    -- Silk Bandage (63)
    { 3531, 75, 0 },     -- Heavy Wool Bandage (54)
    { 3530, 50, 0 },     -- Wool Bandage (29)
    { 2581, 20, 0 },     -- Heavy Linen Bandage (24)
    { 1251, 1, 0 },      -- Linen Bandage (14)
}
local FIRST_AID_LINES = { [129] = true, [2942] = true }
local MACRO = "jnxldrBandage"
local ICON = "INV_MISC_QUESTIONMARK" -- the "?" icon lets #showtooltip pick the bandage's own icon

local function say(msg) print("|cff66ccffjnxldrBandage|r: " .. msg) end

local GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local RequestItem = C_Item and C_Item.RequestLoadItemDataByID

-- PLAYER_LEVEL_UP passes the new level; UnitLevel can still read the old one at that moment.
local knownLevel

local function playerLevel()
    return math.max(knownLevel or 0, UnitLevel("player") or 0)
end

-- Your First Aid skill: rank, or 0 without First Aid. GetProfessions can return nil for empty slots, so walk every
-- return value rather than ipairs.
local function firstAidSkill()
    if not (GetProfessions and GetProfessionInfo) then return nil end
    local profs = { n = 0 }
    local function collect(...) profs.n = select("#", ...); for i = 1, profs.n do profs[i] = (select(i, ...)) end end
    collect(GetProfessions())
    for i = 1, profs.n do
        local index = profs[i]
        if index then
            local _, _, rank, _, _, _, line = GetProfessionInfo(index)
            if FIRST_AID_LINES[line] then return rank or 0, line end
        end
    end
    return 0
end

local function count(itemID) return GetItemCount(itemID, false) or 0 end

-- The bandage to use: the best one you own that your skill and level allow. Without any, the best you could use, so
-- the button shows it greyed with 0; with no First Aid at all, Linen.
local function pick()
    local skill = firstAidSkill() or 0
    local level = playerLevel()
    local allowed
    for _, b in ipairs(BANDAGES) do
        if skill >= b[2] and level >= b[3] then
            allowed = allowed or b[1]
            if count(b[1]) > 0 then return b[1], true end
        end
    end
    return allowed or BANDAGES[#BANDAGES][1], false
end

local function body()
    local id = pick()
    return "#showtooltip item:" .. id .. "\n/use item:" .. id
end

local pending = false

-- Rewrite the macro if it exists and its text changed. Macros can't be edited in combat: then once at combat's end.
local function update()
    local index = GetMacroIndexByName(MACRO)
    if index == 0 then return end
    if InCombatLockdown() then pending = true return end
    pending = false
    local text = body()
    if select(3, GetMacroInfo(index)) ~= text then EditMacro(index, nil, nil, text) end
end

local function itemName(itemID)
    local name = GetItemInfo(itemID)
    if not name and RequestItem then RequestItem(itemID) end
    return name or ("item " .. itemID)
end

local function create()
    if InCombatLockdown() then say("not in combat, try again after the fight.") return end
    local index = GetMacroIndexByName(MACRO)
    if index == 0 then
        local account = GetNumMacros()
        if account >= (MAX_ACCOUNT_MACROS or 120) then
            say("no free general macro slot (" .. account .. " used). Delete one in /macro and try again.")
            return
        end
        index = CreateMacro(MACRO, ICON, body(), nil)
        if not index or index == 0 then say("the game refused to create the macro.") return end
        say("macro created (General macros). It's on your cursor: drop it on an action bar.")
    else
        update()
        say("macro already there; it's on your cursor: drop it on an action bar.")
    end
    PickupMacro(index)
end

local function status()
    local skill, line = firstAidSkill()
    if skill == nil then
        say("First Aid skill: unreadable (GetProfessions missing)")
    elseif line then
        say("First Aid skill: " .. skill .. " (skill line " .. line .. "), level " .. playerLevel())
    else
        say("First Aid skill: none found, level " .. playerLevel())
    end
    local id, owned = pick()
    say("uses: " .. itemName(id) .. (owned and (" (" .. count(id) .. " in bags)") or " (none in bags)"))
    for _, b in ipairs(BANDAGES) do
        local n = count(b[1])
        if n > 0 then
            local why = ((skill or 0) < b[2] and ("needs skill " .. b[2]))
                or (playerLevel() < b[3] and ("needs level " .. b[3])) or "usable"
            say("  " .. itemName(b[1]) .. " x" .. n .. ": " .. why)
        end
    end
    local index = GetMacroIndexByName(MACRO)
    if index == 0 then
        say("macro: not created yet (/bandage create)")
    else
        local text = select(3, GetMacroInfo(index)) or ""
        say("macro: " .. (text == body() and "up to date" or (pending and "update waits for combat to end" or "out of date"))
            .. " - " .. text:gsub("\n", " | "))
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:RegisterEvent("SKILL_LINES_CHANGED")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("UPDATE_MACROS")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LEVEL_UP" then knownLevel = arg1 end
    if event == "PLAYER_REGEN_ENABLED" and not pending then return end
    update()
end)

SLASH_JNXLDRBANDAGE1 = "/bandage"
SlashCmdList.JNXLDRBANDAGE = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "create" then
        create()
    elseif msg == "" or msg == "status" then
        status()
    else
        say("/bandage create - make the macro (or pick it up again) and put it on your cursor")
        say("/bandage status - First Aid skill, the bandage it uses, your bandages and the macro text")
    end
end
