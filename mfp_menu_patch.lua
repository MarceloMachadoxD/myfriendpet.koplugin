-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet
-- Wallpaper menu decisions: where to insert the radio item and how to run a call
-- with a temporary sleep-screen type. Pure: no KOReader requires, so it runs under busted.
--
-- Credit: wrapping `dofile` once while `screensaver_menu.lua` loads, to add a
-- radio item to the Wallpaper list, is also done by RandomImage (Marcelo Machado,
-- AGPL-3.0-or-later, https://github.com/MarceloMachadoxD/randomimage.koplugin)
-- and by WeatherLockscreen (Andreas Loesel, AGPL-3.0,
-- https://github.com/loeffner/WeatherLockscreen). Only the idea is reused. The
-- code is original.
local MenuPatch = {}

-- Value stored in the KOReader setting `screensaver_type` when the plugin is chosen.
MenuPatch.TYPE = "myfriendpet"

-- KOReader type "Leave screen as-is". KOReader's own setup does nothing for it,
-- so it is the safe value to hand over while the plugin draws the screen itself.
MenuPatch.HARMLESS_TYPE = "disable"

-- Field set on the plugin item, used to detect it and avoid a second insertion.
MenuPatch.MARK = "myfriendpet_item"

-- The Wallpaper list sits at most this deep below the menu table.
local MAX_DEPTH = 3

-- Returns true when `screensaver_type` is the plugin type.
function MenuPatch.isSelected(screensaver_type)
    return screensaver_type == MenuPatch.TYPE
end

-- Returns the settings key KOReader reads for `event`: "<event>_screensaver_type"
-- when `has` says it exists, otherwise "screensaver_type".
function MenuPatch.typeKey(has, event)
    if type(event) == "string" and event ~= "" and type(has) == "function" then
        local key = event .. "_screensaver_type"
        local ok, found = pcall(has, key)
        if ok and found then return key end
    end
    return "screensaver_type"
end

-- Returns the effective type for `event`. `has(key)` and `read(key)` are injected.
-- An error in either falls back to nil, so the plugin stays out of the way.
function MenuPatch.effectiveType(has, read, event)
    if type(read) ~= "function" then return nil end
    local ok, value = pcall(read, MenuPatch.typeKey(has, event))
    if ok then return value end
    return nil
end

local function isRadio(item)
    return type(item) == "table" and item.radio == true
end

-- Returns the first list under `node` (depth-first) whose first item is a radio item.
-- `seen` guards against cycles.
local function search(node, depth, seen)
    if type(node) ~= "table" or seen[node] then return nil end
    seen[node] = true
    local sub = node.sub_item_table
    if type(sub) == "table" and isRadio(sub[1]) then return sub end
    if depth >= MAX_DEPTH then return nil end
    if type(sub) == "table" then
        local found = search(sub, depth + 1, seen)
        if found then return found end
    end
    for _, item in ipairs(node) do
        local found = search(item, depth + 1, seen)
        if found then return found end
    end
    return nil
end

-- Returns the Wallpaper list (a table), or nil when the menu has none. Never raises.
function MenuPatch.findWallpaperList(menu)
    local ok, list = pcall(search, menu, 0, {})
    if ok then return list end
    return nil
end

local function hasMark(list)
    for _, item in ipairs(list) do
        if type(item) == "table" and item[MenuPatch.MARK] then return true end
    end
    return false
end

-- Inserts `item` after the last radio item of the leading run of radio items.
-- KOReader draws a divider under that last item ("Leave screen as-is"), so the
-- divider moves to `item` and the new entry stays inside the wallpaper group.
-- Returns "injected", "already" (a plugin item exists) or "not_found" (no
-- Wallpaper list, or `item` is not a table). The only field changed on another
-- item is that `separator`. Never raises.
function MenuPatch.inject(menu, item)
    local ok, result = pcall(function()
        if type(item) ~= "table" then return "not_found" end
        local list = search(menu, 0, {})
        if not list then return "not_found" end
        if hasMark(list) then return "already" end
        local last = 0
        for i, entry in ipairs(list) do
            if not isRadio(entry) then break end
            last = i
        end
        item[MenuPatch.MARK] = true
        local previous = list[last]
        if previous and previous.separator and item.separator == nil then
            previous.separator = nil
            item.separator = true
        end
        table.insert(list, last + 1, item)
        return "injected"
    end)
    if ok then return result end
    return "not_found"
end

-- Runs fn(...) with store[key] set to `temp`, then restores the previous value,
-- also when fn raises (a nil previous value deletes the key). `store` has
-- readSetting, saveSetting and delSetting. Returns pcall's results: ok, ...
function MenuPatch.callWithType(store, key, temp, fn, ...)
    local okRead, previous = pcall(store.readSetting, store, key)
    if not okRead then return false, previous end
    local okSet, errSet = pcall(store.saveSetting, store, key, temp)
    if not okSet then return false, errSet end
    local function restore(...)
        if previous == nil then
            pcall(store.delSetting, store, key)
        else
            pcall(store.saveSetting, store, key, previous)
        end
        return ...
    end
    return restore(pcall(fn, ...))
end

-- Returns a `dofile` replacement that calls `original` and, for every load of
-- screensaver_menu.lua, injects `makeItem()` into the result. KOReader reloads
-- that file for each new reader or library menu, so the wrapper must stay
-- installed for the whole session. inject is idempotent. `warn(msg, err)` logs
-- failures. The loaded values are always returned unchanged in count.
function MenuPatch.wrapDofile(original, makeItem, warn)
    local unpack_ = unpack or table.unpack
    return function(path, ...)
        local results = table.pack(original(path, ...))
        if type(path) == "string" and path:match("screensaver_menu%.lua$") then
            local ok, status = pcall(function() return MenuPatch.inject(results[1], makeItem()) end)
            if not ok then
                pcall(warn, "MyFriendPet: wallpaper menu patch failed", status)
            elseif status == "not_found" then
                pcall(warn, "MyFriendPet: wallpaper menu patch failed: Wallpaper list not found")
            end
        end
        return unpack_(results, 1, results.n)
    end
end

return MenuPatch
