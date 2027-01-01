-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet
-- Monsters.load against a large virtual folder (about 3000 monsters), with fake
-- KOReader modules and no real files. Measures Lua memory, file opens and PNG
-- decodes. CPU time only catches quadratic behavior: the device is slower.
-- Set MFP_REPORT=1 to print the measurements.
-- The drawings are solid fills with about 70 blocks per frame, close to the
-- bundled monsters (about 63 blocks per frame, about 63 KB of Lua heap each).
local Large = require("helpers.large_catalog")

local N = 3000
local PNG_EVERY = 10 -- every 10th monster is drawn as a PNG strip
local FOLDER = "/virtual/monsters"
-- Generous ceilings. Memory is in KB of Lua heap after the load.
local TIME_LIMIT = 30
local MEMORY_LIMIT_KB_PER_MONSTER = 100

local FAKE_MODULES = { "ffi/blitbuffer", "ui/renderimage", "libkoreader-lfs", "logger" }

local function isPng(i) return i % PNG_EVERY == 0 end

-- Returns the text of the .txt file of monster i: metadata plus six 32x32 frames.
local function txtContent(i, defs)
    local def = defs[i]
    local fill = ({ "=", "-", "o", "#" })[i % 4 + 1]
    local rows = {}
    for y = 0, 31 do
        if y % 4 == 0 then
            rows[#rows + 1] = string.rep(".", 32)
        else
            rows[#rows + 1] = "..##" .. string.rep(fill, 24) .. "##.."
        end
    end
    local lines = { "name: " .. def.name }
    if def.evolves_to then lines[#lines + 1] = "evolves_to: " .. def.evolves_to end
    if def.evolves_bad then lines[#lines + 1] = "evolves_bad: " .. def.evolves_bad end
    lines[#lines + 1] = "evolves_with: " .. def.evolves_with
    lines[#lines + 1] = "evolves_days: " .. def.evolves_days
    for _, pose in ipairs({ "normal", "normal", "happy", "sad", "sleeping", "eating" }) do
        lines[#lines + 1] = "[" .. pose .. "]"
        for _, row in ipairs(rows) do lines[#lines + 1] = row end
        lines[#lines + 1] = ""
    end
    return lines
end

-- Returns the metadata-only .txt of a PNG monster.
local function metaContent(i, defs)
    local def = defs[i]
    local lines = { "name: " .. def.name }
    if def.evolves_to then lines[#lines + 1] = "evolves_to: " .. def.evolves_to end
    if def.evolves_bad then lines[#lines + 1] = "evolves_bad: " .. def.evolves_bad end
    return lines
end

describe("mfp_monsters, large catalog", function()
    local Monsters, defs, stats
    local saved = {}
    local real_io_lines = io.lines

    setup(function()
        defs = Large.defs(N)
        stats = { opened = 0, decoded = 0, freed = 0 }
        local index = {}
        for i, def in ipairs(defs) do index[def.id] = i end

        for _, name in ipairs(FAKE_MODULES) do saved[name] = package.loaded[name] end
        saved.mfp_monsters = package.loaded.mfp_monsters

        local names = {}
        for i, def in ipairs(defs) do
            names[#names + 1] = def.id .. ".txt"
            if isPng(i) then names[#names + 1] = def.id .. ".png" end
        end

        package.loaded["libkoreader-lfs"] = nil
        package.loaded["libs/libkoreader-lfs"] = {
            attributes = function(path, what)
                if path == FOLDER and what == "mode" then return "directory" end
            end,
            dir = function()
                local i = 0
                return function() i = i + 1 return names[i] end
            end,
        }
        saved.lfs = package.loaded["libs/libkoreader-lfs"]
        package.loaded["ffi/blitbuffer"] = {
            COLOR_BLACK = 0, COLOR_GRAY_6 = 1, COLOR_LIGHT_GRAY = 2, COLOR_WHITE = 3,
        }
        package.loaded["logger"] = { warn = function() end, info = function() end, dbg = function() end }
        package.loaded["ui/renderimage"] = {
            renderImageFile = function()
                stats.decoded = stats.decoded + 1
                return {
                    getHeight = function() return 32 end,
                    getWidth = function() return 192 end,
                    getPixel = function(_, x, y)
                        local gray = ((math.floor((x % 32) / 8) + math.floor(y / 8)) % 4) * 80
                        return { getColorRGB32 = function() return { r = gray, g = gray, b = gray, alpha = 255 } end }
                    end,
                    free = function() stats.freed = stats.freed + 1 end,
                }
            end,
        }
        io.lines = function(path)
            stats.opened = stats.opened + 1
            local id = path:match("/([^/]+)%.txt$")
            local i = index[id]
            assert(i, "unexpected file: " .. tostring(path))
            local lines = isPng(i) and metaContent(i, defs) or txtContent(i, defs)
            local n = 0
            return function() n = n + 1 return lines[n] end
        end
        package.loaded.mfp_monsters = nil
        Monsters = require("mfp_monsters")
    end)

    teardown(function()
        io.lines = real_io_lines
        for _, name in ipairs(FAKE_MODULES) do package.loaded[name] = saved[name] end
        package.loaded["libs/libkoreader-lfs"] = saved.lfs
        package.loaded.mfp_monsters = saved.mfp_monsters
    end)

    it("loads every monster within the time and memory ceilings", function()
        collectgarbage() collectgarbage()
        local before = collectgarbage("count")
        local started = os.clock()
        local catalog = Monsters.load({ FOLDER })
        local elapsed = os.clock() - started
        collectgarbage() collectgarbage()
        local used = collectgarbage("count") - before

        local pngs = math.floor(N / PNG_EVERY)
        assert.are.same({}, catalog.errors)
        assert.are.equal(N, #catalog.ids)
        assert.are.equal(N, stats.opened)
        assert.are.equal(pngs, stats.decoded)
        assert.are.equal(pngs, stats.freed)

        if os.getenv("MFP_REPORT") then
            print(string.format("load: %d monsters, %.2f s CPU, %.0f KB (%.1f KB each), %d files opened, %d PNG decodes",
                N, elapsed, used, used / N, stats.opened, stats.decoded))
        end
        assert.is_true(elapsed < TIME_LIMIT)
        assert.is_true(used / N < MEMORY_LIMIT_KB_PER_MONSTER)
        catalog = nil
    end)

    it("puts every monster in exactly one family", function()
        local catalog = Monsters.load({ FOLDER })
        local seen, total = {}, 0
        for _, family in ipairs(catalog.families) do
            for _, id in ipairs(family) do
                assert.is_nil(seen[id])
                seen[id] = true
                total = total + 1
            end
        end
        assert.are.equal(N, total)
        assert.is_true(#catalog.starters > 0)
    end)

    it("keeps the PNG drawing rows and the poses of a PNG monster", function()
        local catalog = Monsters.load({ FOLDER })
        local m = catalog.by_id[Large.id(PNG_EVERY)]
        assert.is_not_nil(m.poses.normal)
        assert.is_not_nil(m.rows)
    end)
end)
