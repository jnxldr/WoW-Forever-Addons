-- jnxldrTrash: one movable button that deletes the cheapest grey item in your bags.
-- Shift+left-click destroys it, right-click skips that item (per character), Ctrl+right-click clears the skips.
-- "Cheapest" = stack count x vendor price, so a whole stack is weighed, not one piece.
local ADDON = ...
local MAX_LIST = 15
local ICON_EMPTY = "Interface\\Icons\\INV_Misc_Bag_10"

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local RequestItem = C_Item and C_Item.RequestLoadItemDataByID
local NUM_BAGS = NUM_BAG_SLOTS or 4

local db, chardb
local button
local items = {}       -- current list, cheapest first
local loading = 0      -- grey items whose price isn't known yet

local function say(msg) print("|cff66ccffjnxldrTrash|r: " .. msg) end

-- 1g 2s 3c with coloured unit letters, as the game's own money text.
local function money(c)
    c = c or 0
    local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. "|cffffd700g|r" end
    if s > 0 then parts[#parts + 1] = s .. "|cffc7c7cfs|r" end
    if cp > 0 or #parts == 0 then parts[#parts + 1] = cp .. "|cffeda55fc|r" end
    return table.concat(parts, " ")
end

local function grey(text) return "|cff9d9d9d" .. (text or "?") .. "|r" end

------------------------------------------------------------------------------------------------------------------------
-- Item list
------------------------------------------------------------------------------------------------------------------------

local function scan()
    wipe(items)
    loading = 0
    for bag = 0, NUM_BAGS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == 0 and info.itemID and not chardb.skip[info.itemID] then
                local name, _, _, _, _, _, _, _, _, _, sellPrice = GetItemInfo(info.itemID)
                if info.hasNoValue then sellPrice = 0 end
                if sellPrice then
                    local count = info.stackCount or 1
                    items[#items + 1] = {
                        bag = bag, slot = slot, itemID = info.itemID, count = count,
                        name = name or info.itemName, link = info.hyperlink, icon = info.iconFileID,
                        value = count * sellPrice,
                    }
                else
                    -- Not cached yet: left out until GET_ITEM_INFO_RECEIVED brings its price, so an item of unknown
                    -- value is never the one offered for deletion.
                    loading = loading + 1
                    if RequestItem then RequestItem(info.itemID) end
                end
            end
        end
    end
    table.sort(items, function(a, b)
        if a.value ~= b.value then return a.value < b.value end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
end

local function countSkips()
    local n = 0
    for _ in pairs(chardb.skip) do n = n + 1 end
    return n
end

------------------------------------------------------------------------------------------------------------------------
-- Tooltip
------------------------------------------------------------------------------------------------------------------------

local function showTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("jnxldrTrash")
    local first = items[1]
    if first then
        GameTooltip:AddLine("Shift-click to destroy:", 1, 0.82, 0)
        GameTooltip:AddDoubleLine(first.count .. " " .. grey(first.name), money(first.value), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddLine("Right-click to skip this item", 1, 0.82, 0)
        if #items > 1 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("More deletable items:", 1, 0.82, 0)
            local last = math.min(#items, MAX_LIST + 1)
            for i = 2, last do
                local it = items[i]
                GameTooltip:AddDoubleLine(it.count .. " " .. grey(it.name), money(it.value), 1, 1, 1, 1, 1, 1)
            end
            if #items > last then
                GameTooltip:AddLine("and " .. (#items - last) .. " more", 0.8, 0.8, 0.8)
            end
        end
        local total = 0
        for _, it in ipairs(items) do total = total + it.value end
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("All grey items", money(total), 0.8, 0.8, 0.8, 1, 1, 1)
    else
        GameTooltip:AddLine("No grey items to delete", 0.8, 0.8, 0.8)
    end
    if loading > 0 then
        GameTooltip:AddLine(loading .. " grey item(s) still loading their price", 0.8, 0.8, 0.8)
    end
    local skips = countSkips()
    if skips > 0 then
        GameTooltip:AddLine(skips .. " item(s) skipped. Ctrl+right-click clears, /trash skips lists them", 0.8, 0.8, 0.8, true)
    end
    GameTooltip:AddLine("Drag to move", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

------------------------------------------------------------------------------------------------------------------------
-- Button
------------------------------------------------------------------------------------------------------------------------

local function refresh()
    if not button then return end
    scan()
    local first = items[1]
    if first then
        button.icon:SetTexture(first.icon or ICON_EMPTY)
        button.icon:SetDesaturated(false)
        button.count:SetText(first.count > 1 and first.count or "")
        button.value:SetText(money(first.value))
    else
        button.icon:SetTexture(ICON_EMPTY)
        button.icon:SetDesaturated(true)
        button.count:SetText("")
        button.value:SetText("")
    end
    if GameTooltip:IsOwned(button) then showTooltip(button) end
end

-- Coalesces bursts of events (GET_ITEM_INFO_RECEIVED fires once per item) into one refresh.
local pending = false
local function refreshSoon()
    if pending then return end
    pending = true
    C_Timer.After(0.1, function()
        pending = false
        refresh()
    end)
end

local function destroyFirst()
    if InCombatLockdown() then say("not in combat.") return end
    if GetCursorInfo() then say("your cursor is holding something; put it down first.") return end
    scan()
    local it = items[1]
    if not it then return end
    -- The slot must still hold the same grey item: bags can change between the tooltip and the click.
    local info = C_Container.GetContainerItemInfo(it.bag, it.slot)
    if not info or info.itemID ~= it.itemID or info.quality ~= 0 or info.isLocked then
        refresh()
        return
    end
    C_Container.PickupContainerItem(it.bag, it.slot)
    local kind, id = GetCursorInfo()
    if kind ~= "item" or id ~= it.itemID then
        ClearCursor()
        say("couldn't pick up " .. (it.link or it.name or it.itemID) .. "; nothing deleted.")
        return
    end
    DeleteCursorItem()
    say("deleted " .. it.count .. " " .. (it.link or grey(it.name)) .. " (" .. money(it.value) .. ").")
end

local function skipFirst()
    local it = items[1]
    if not it then return end
    chardb.skip[it.itemID] = true
    say("skipping " .. (it.link or grey(it.name)) .. " on this character. /trash unskip " .. it.itemID .. " to undo.")
    refresh()
end

local function savePosition()
    local point, _, relPoint, x, y = button:GetPoint(1)
    db.point = { point, relPoint, x, y }
end

local function placeButton()
    button:ClearAllPoints()
    local p = db.point
    if p then
        button:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        button:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local function createButton()
    button = CreateFrame("Button", "jnxldrTrashButton", UIParent)
    button:SetSize(36, 36)
    button:SetFrameStrata("MEDIUM")
    button:SetClampedToScreen(true)
    button:SetMovable(true)
    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    border:SetPoint("TOPLEFT", -15, 15)
    border:SetPoint("BOTTOMRIGHT", 15, -15)

    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")

    button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    button.count:SetPoint("BOTTOMRIGHT", -2, 2)

    button.value = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.value:SetPoint("TOP", button, "BOTTOM", 0, -2)

    button:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then return end
        self:StartMoving()
    end)
    button:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition()
    end)
    button:SetScript("OnClick", function(self, mouse)
        if mouse == "LeftButton" and IsShiftKeyDown() then
            destroyFirst()
        elseif mouse == "RightButton" and IsControlKeyDown() then
            local n = countSkips()
            wipe(chardb.skip)
            say("cleared " .. n .. " skipped item(s).")
            refresh()
        elseif mouse == "RightButton" then
            skipFirst()
        end
    end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    placeButton()
    button:SetShown(not db.hidden)
end

------------------------------------------------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------------------------------------------------

local function itemLabel(id)
    local name, link = GetItemInfo(id)
    return link or name or ("item " .. id)
end

SLASH_JNXLDRTRASH1 = "/trash"
SlashCmdList.JNXLDRTRASH = function(msg)
    local cmd, arg = strtrim(msg or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "show" then
        db.hidden = false
        button:Show()
        say("button shown.")
    elseif cmd == "hide" then
        db.hidden = true
        button:Hide()
        say("button hidden; /trash show brings it back.")
    elseif cmd == "reset" then
        db.point = nil
        placeButton()
        db.hidden = false
        button:Show()
        say("button back in its default place.")
    elseif cmd == "skips" then
        local n = 0
        for id in pairs(chardb.skip) do
            n = n + 1
            say("skipped: " .. itemLabel(id) .. " (" .. id .. ")")
        end
        if n == 0 then say("no skipped items on this character.") end
    elseif cmd == "unskip" then
        if arg == "all" then
            local n = countSkips()
            wipe(chardb.skip)
            say("cleared " .. n .. " skipped item(s).")
        else
            local id = tonumber(arg)
            if id and chardb.skip[id] then
                chardb.skip[id] = nil
                say("no longer skipping " .. itemLabel(id) .. ".")
            else
                say("usage: /trash unskip <item ID>|all (IDs from /trash skips)")
            end
        end
        refresh()
    elseif cmd == "" or cmd == "status" then
        scan()
        local total = 0
        for _, it in ipairs(items) do total = total + it.value end
        say(#items .. " grey item stack(s) worth " .. money(total) .. "; " .. countSkips() .. " skipped; "
            .. (loading > 0 and (loading .. " still loading; ") or "") .. "button " .. (db.hidden and "hidden" or "shown") .. ".")
        if items[1] then say("next: " .. items[1].count .. " " .. (items[1].link or grey(items[1].name)) .. " (" .. money(items[1].value) .. ")") end
    else
        say("/trash [status] | show | hide | reset | skips | unskip <id>|all")
    end
end

------------------------------------------------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        jnxldrTrashDB = jnxldrTrashDB or {}
        jnxldrTrashCharDB = jnxldrTrashCharDB or {}
        jnxldrTrashCharDB.skip = jnxldrTrashCharDB.skip or {}
        db, chardb = jnxldrTrashDB, jnxldrTrashCharDB
        createButton()
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("BAG_UPDATE_DELAYED")
        self:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    else
        refreshSoon()
    end
end)
