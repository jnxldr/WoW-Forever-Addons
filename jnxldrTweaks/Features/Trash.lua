-- Trash button (was jnxldrTrash 1.0.0): one movable button that deletes the cheapest grey item in your bags.
-- Shift+left-click destroys it, right-click skips that item (per character), Ctrl+right-click clears the skips.
-- "Cheapest" = stack count x vendor price, so a whole stack is weighed, not one piece.
--
-- Saved: account = { point = { point, relPoint, x, y }, hidden }, character = { skip = { [itemID] = true } }.
local _, ns = ...
local KEY = "trash"
local MAX_LIST = 15
local ICON_EMPTY = "Interface\\Icons\\INV_Misc_Bag_10"

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local RequestItem = C_Item and C_Item.RequestLoadItemDataByID
local NUM_BAGS = NUM_BAG_SLOTS or 4

local function db() return ns.DB(KEY) end
local function chardb() return ns.CharDB(KEY) end

local button
local items = {}       -- current list, cheapest first
local loading = 0      -- grey items whose price isn't known yet

local function say(msg) ns.say(msg, KEY) end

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

local function itemLabel(id)
    local name, link = GetItemInfo(id)
    if not name and RequestItem then RequestItem(id) end
    return link or name or ("item " .. id)
end

------------------------------------------------------------------------------------------------------------------------
-- Item list
------------------------------------------------------------------------------------------------------------------------

local function scan()
    wipe(items)
    loading = 0
    local skip = chardb().skip
    for bag = 0, NUM_BAGS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == 0 and info.itemID and not skip[info.itemID] then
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
    for _ in pairs(chardb().skip) do n = n + 1 end
    return n
end

local function total()
    local sum = 0
    for _, it in ipairs(items) do sum = sum + it.value end
    return sum
end

------------------------------------------------------------------------------------------------------------------------
-- Tooltip
------------------------------------------------------------------------------------------------------------------------

local function showTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Trash button")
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
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("All grey items", money(total()), 0.8, 0.8, 0.8, 1, 1, 1)
    else
        GameTooltip:AddLine("No grey items to delete", 0.8, 0.8, 0.8)
    end
    if loading > 0 then
        GameTooltip:AddLine(loading .. " grey item(s) still loading their price", 0.8, 0.8, 0.8)
    end
    local skips = countSkips()
    if skips > 0 then
        GameTooltip:AddLine(skips .. " item(s) skipped. Ctrl+right-click clears; /jt lists them", 0.8, 0.8, 0.8, true)
    end
    GameTooltip:AddLine("Drag to move", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

------------------------------------------------------------------------------------------------------------------------
-- Button
------------------------------------------------------------------------------------------------------------------------

local function refresh()
    scan()
    if button then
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
    ns.Changed(KEY) -- the page, if open, shows the new list
end

-- Coalesces bursts of events (GET_ITEM_INFO_RECEIVED fires once per item) into one refresh.
local pending = false
local function refreshSoon()
    if pending then return end
    pending = true
    C_Timer.After(0.1, function()
        pending = false
        if ns.running[KEY] then refresh() end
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
    chardb().skip[it.itemID] = true
    say("skipping " .. (it.link or grey(it.name)) .. " on this character. Unskip it in /jt or /trash unskip "
        .. it.itemID .. ".")
    refresh()
end

local function unskip(id)
    if not chardb().skip[id] then return false end
    chardb().skip[id] = nil
    say("no longer skipping " .. itemLabel(id) .. ".")
    refresh()
    return true
end

local function clearSkips()
    local n = countSkips()
    wipe(chardb().skip)
    say("cleared " .. n .. " skipped item(s).")
    refresh()
end

local function savePosition()
    local point, _, relPoint, x, y = button:GetPoint(1)
    db().point = { point, relPoint, x, y }
end

local function placeButton()
    if not button then return end
    button:ClearAllPoints()
    local p = db().point
    if p then
        button:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        button:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local function createButton()
    button = CreateFrame("Button", "jnxldrTweaksTrashButton", UIParent)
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
    button:SetScript("OnClick", function(_, mouse)
        if mouse == "LeftButton" and IsShiftKeyDown() then
            destroyFirst()
        elseif mouse == "RightButton" and IsControlKeyDown() then
            clearSkips()
        elseif mouse == "RightButton" then
            skipFirst()
        end
    end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    placeButton()
end

local function setShown(show)
    db().hidden = not show
    if button then button:SetShown(show and ns.running[KEY] == true) end
end

local function reset()
    db().point = nil
    placeButton()
    setShown(true)
end

------------------------------------------------------------------------------------------------------------------------
-- Feature
------------------------------------------------------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:SetScript("OnEvent", refreshSoon)

local function statusLine()
    scan()
    local text = #items .. " grey stack(s) worth " .. money(total()) .. ", " .. countSkips() .. " skipped"
    if loading > 0 then text = text .. ", " .. loading .. " still loading" end
    return text
end

local function nextLine()
    local it = items[1]
    if not it then return "Next: nothing to delete." end
    return "Next: " .. it.count .. " " .. (it.link or grey(it.name)) .. " (" .. money(it.value) .. ")"
end

ns.RegisterFeature(KEY, {
    title = "Trash button",
    description = "One movable button showing the cheapest grey item in your bags (stack x vendor price). "
        .. "Shift-click destroys it, right-click skips it on this character, Ctrl+right-click clears the skips.",
    defaults = { account = {}, char = { skip = {} } },
    slash = { "trash" },
    migrate = {
        addon = "jnxldrTrash",
        account = "jnxldrTrashDB",
        char = "jnxldrTrashCharDB",
        importAccount = function(old, new)
            if type(old.point) == "table" then new.point = ns.copy(old.point) end
            if old.hidden ~= nil then new.hidden = old.hidden end
        end,
        importChar = function(old, new)
            if type(old.skip) == "table" then
                for id, v in pairs(old.skip) do new.skip[id] = v end
            end
        end,
    },
    OnEnable = function()
        if not button then createButton() end
        button:SetShown(not db().hidden)
        events:RegisterEvent("PLAYER_ENTERING_WORLD")
        events:RegisterEvent("BAG_UPDATE_DELAYED")
        events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
        refresh()
    end,
    OnDisable = function()
        events:UnregisterAllEvents()
        if button then button:Hide() end
    end,
    Status = function()
        return statusLine()
    end,
    Command = function(msg)
        local cmd, arg = strtrim(msg or ""):lower():match("^(%S*)%s*(.-)$")
        if cmd == "show" then
            setShown(true)
            say("button shown.")
        elseif cmd == "hide" then
            setShown(false)
            say("button hidden; /trash show brings it back.")
        elseif cmd == "reset" then
            reset()
            say("button back in its default place.")
        elseif cmd == "skips" then
            local n = 0
            for id in pairs(chardb().skip) do
                n = n + 1
                say("skipped: " .. itemLabel(id) .. " (" .. id .. ")")
            end
            if n == 0 then say("no skipped items on this character.") end
        elseif cmd == "unskip" then
            if arg == "all" then
                clearSkips()
            elseif not unskip(tonumber(arg)) then
                say("usage: /trash unskip <item ID>|all (IDs from /trash skips)")
            end
        elseif cmd == "" or cmd == "status" then
            say(statusLine() .. "; button " .. (db().hidden and "hidden" or "shown") .. ".")
            if items[1] then say(nextLine()) end
        else
            say("/trash [status] | show | hide | reset | skips | unskip <id>|all")
        end
    end,
    BuildPage = function(page)
        page:Header("Button")
        page:Check("Show the button", function() return not db().hidden end, setShown,
            "Hidden, the feature stays on: /trash show or this box brings the button back.")
        page:Buttons({ { "Reset position", reset, "Back to the centre of the screen (and shown)." } })
        page:Header("In your bags")
        page:Status(function()
            if not ns.running[KEY] then return "Off on this character." end
            return statusLine() .. "\n" .. nextLine()
        end, 2)
        page:Header("Skipped on this character")
        page:List(function()
            local list = {}
            for id in pairs(chardb().skip) do list[#list + 1] = { text = itemLabel(id) .. "  (" .. id .. ")", value = id } end
            table.sort(list, function(a, b) return a.value < b.value end)
            return list
        end, 8, "Unskip", unskip, "Nothing skipped.")
        page:Buttons({ { "Unskip all", clearSkips } })
    end,
})
