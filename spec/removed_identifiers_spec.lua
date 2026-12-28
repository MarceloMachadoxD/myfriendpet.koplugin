-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Scan: the old sleep-screen toggle (setting key, constant, menu text) is gone everywhere.

local windows = package.config:sub(1, 1) == "\\"

local function list(dir, pattern)
    local cmd
    if windows then
        cmd = string.format('dir /b "%s\\%s" 2>nul', dir:gsub("/", "\\"), pattern)
    else
        cmd = string.format("ls %s/%s 2>/dev/null", dir, pattern)
    end
    local pipe = assert(io.popen(cmd))
    local files = {}
    for name in pipe:lines() do
        name = name:gsub("\r", ""):match("([^/\\]+)$")
        if name and name ~= "" then
            files[#files + 1] = dir == "." and name or (dir .. "/" .. name)
        end
    end
    pipe:close()
    return files
end

local function append(target, source)
    for _, v in ipairs(source) do target[#target + 1] = v end
end

-- This spec names the removed identifiers on purpose, so it does not scan itself.
local SELF = "spec/removed_identifiers_spec.lua"

local files = {}
append(files, list(".", "*.lua"))
append(files, list("spec", "*.lua"))
append(files, list("spec/helpers", "*.lua"))
append(files, list("l10n/templates", "*.pot"))
append(files, list("l10n/pt_BR", "*.po"))
append(files, list(".", "README*.md"))
append(files, list(".kiro/steering", "*.md"))
append(files, list("scripts", "*.ps1"))

-- Plain-text needles (no patterns).
local REMOVED = {
    "myfriendpet_sleep_screen",
    "KEY_SLEEP_SCREEN",
    "Show on sleep screen",
    -- Old wake-up code names and menu texts, replaced by the wake-cycle design.
    "scheduleWakeUp",
    "cancelWakeUp",
    "afterFire",
    "MIN_BATTERY",
    "KEY_INTERVAL",
    "Every hour",
    "Every 2 hours",
    "Every 4 hours",
}

-- True when needle appears in line and is not part of a longer identifier
-- (DEFAULT_MIN_BATTERY must not match MIN_BATTERY).
local function wholeWord(line, needle)
    local from = 1
    while true do
        local s, e = line:find(needle, from, true)
        if not s then return false end
        local before = line:sub(s - 1, s - 1)
        local after = line:sub(e + 1, e + 1)
        if not before:find("[%w_]") and not after:find("[%w_]") then
            return true
        end
        from = e + 1
    end
end

-- The wakeup spec asserts that these old names are gone, so it must name them.
local ALLOWED = {
    ["spec/mfp_wakeup_spec.lua"] = { afterFire = true, MIN_BATTERY = true },
}

local function allowed(path, needle)
    return ALLOWED[path] ~= nil and ALLOWED[path][needle] == true
end

local function readLines(path)
    local f = assert(io.open(path, "rb"))
    local lines = {}
    for line in f:lines() do lines[#lines + 1] = (line:gsub("\r$", "")) end
    f:close()
    return lines
end

describe("removed identifiers scan", function()
    it("finds the files to scan", function()
        assert.is_true(#files > 10)
    end)

    it("leaves no trace of the old sleep-screen toggle", function()
        local hits = {}
        for _, path in ipairs(files) do
            if path ~= SELF then
                for n, line in ipairs(readLines(path)) do
                    for _, needle in ipairs(REMOVED) do
                        if wholeWord(line, needle) and not allowed(path, needle) then
                            hits[#hits + 1] = string.format("%s:%d: %s", path, n, needle)
                        end
                    end
                end
            end
        end
        assert.are.equal("", table.concat(hits, "\n"))
    end)
end)
