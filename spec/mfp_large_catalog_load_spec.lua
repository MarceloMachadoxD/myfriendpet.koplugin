-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet
-- Monsters.load against a large virtual folder (about 3000 monsters), with fake
-- KOReader modules and no real files. Measures Lua memory, file opens and PNG
-- decodes. CPU time only catches quadratic behavior: the device is slower.
-- Set MFP_REPORT=1 to print the measurements.
-- The load keeps only metadata. Drawings are decoded on first use and kept in a
-- small cache. The drawings are solid fills with about 70 blocks per frame,
-- close to the bundled monsters (about 63 blocks per frame). Before the lazy
-- load, every monster held its frames: about 63 KB of Lua heap each.
local Large = require("helpers.large_catalog")

local N = 3000
local PNG_EVERY = 10 -- every 10th monster is drawn as a PNG strip
local FOLDER = "/virtual/monsters"
-- Generous ceilings. Memory is in KB of Lua heap after the load.
local TIME_LIMIT = 30
local MEMORY_LIMIT_KB_PER_MONSTER = 5
local CACHE_MAX = 64 -- same value as in mfp_monsters

local FAKE_MODULES = { "ffi/blitbuffer", "ui/renderimage", "libkoreader-lfs", "logger" }

local function isPng(i) return i % PNG_EVERY == 0 end

-- PNG files that must be rejected at load, from their header alone.
local BAD_TALL = "bad_tall"
local BAD_WIDTH = "bad_width"

-- Returns a 4-byte big-endian integer, as stored in a PNG header.
local function pngInt(n)
    return string.char(math.floor(n / 16777216) % 256, math.floor(n / 65536) % 256,
        math.floor(n / 256) % 256, n % 256)
end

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
    local real_io_open = io.open

    setup(function()
        defs = Large.defs(N)
        stats = { opened = 0, decoded = 0, freed = 0, headers = 0 }
        local index = {}
        for i, def in ipairs(defs) do index[def.id] = i end

        for _, name in ipairs(FAKE_MODULES) do saved[name] = package.loaded[name] end
        saved.mfp_monsters = package.loaded.mfp_monsters

        local names = {}
        for i, def in ipairs(defs) do
            names[#names + 1] = def.id .. ".txt"
            if isPng(i) then names[#names + 1] = def.id .. ".png" end
        end

        names[#names + 1] = BAD_TALL .. ".png"
        names[#names + 1] = BAD_WIDTH .. ".png"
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
        io.open = function(path, mode)
            local id = tostring(path):match("/([^/]+)%.png$")
            if not id then return real_io_open(path, mode) end
            stats.headers = stats.headers + 1
            local width, height = 192, 32
            if id == BAD_TALL then width, height = 200, 100 end
            if id == BAD_WIDTH then width, height = 190, 32 end
            local head = "\137PNG\r\n\26\n" .. pngInt(13) .. "IHDR" .. pngInt(width) .. pngInt(height)
            return { read = function(_, n) return head:sub(1, n) end, close = function() end }
        end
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
        io.open = real_io_open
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
        assert.are.equal(2, #catalog.errors) -- the two bad PNG headers
        assert.are.equal(N, #catalog.ids)
        assert.are.equal(N, stats.opened)
        assert.are.equal(pngs + 2, stats.headers)
        assert.are.equal(0, stats.decoded) -- nothing is decoded at load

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

    it("names the bad PNG headers in the load errors", function()
        local catalog = Monsters.load({ FOLDER })
        local text = table.concat(catalog.errors, "\n")
        assert.is_truthy(text:find(BAD_TALL .. ": PNG too tall", 1, true))
        assert.is_truthy(text:find(BAD_WIDTH .. ": the width must be a multiple", 1, true))
        assert.is_nil(catalog.by_id[BAD_TALL])
    end)

    it("decodes a PNG monster once, on first use, and keeps its rows", function()
        local catalog = Monsters.load({ FOLDER })
        local before = stats.decoded
        local m = catalog.by_id[Large.id(PNG_EVERY)]
        assert.is_not_nil(m.poses.normal)
        assert.is_not_nil(m.rows)
        assert.are.equal(32, m.w)
        assert.are.equal(32, m.h)
        assert.are.equal(before + 1, stats.decoded)
        assert.are.equal(stats.decoded, stats.freed) -- every decoded buffer is freed
    end)

    it("draws a .txt monster on first use with the same shape as before", function()
        local catalog = Monsters.load({ FOLDER })
        local m = catalog.by_id[Large.id(1)]
        assert.is_not_nil(m.poses.normal)
        assert.are.equal(2, #m.poses.normal)
        assert.is_not_nil(m.poses.happy)
        assert.are.equal(32, m.rows.normal[1][1]:len())
        assert.are.equal(32, m.w)
        assert.is_nil(m.unknown_field)
    end)

    it("keeps at most CACHE_MAX drawings decoded and reloads an evicted one", function()
        local catalog = Monsters.load({ FOLDER })
        local before = stats.decoded
        local pngs = {}
        for i = PNG_EVERY, N, PNG_EVERY do pngs[#pngs + 1] = Large.id(i) end
        assert.is_true(#pngs > CACHE_MAX + 1)
        for _, id in ipairs(pngs) do local _ = catalog.by_id[id].poses end
        assert.are.equal(#pngs, stats.decoded - before)
        -- The first one was evicted: reading it again decodes it again.
        local _ = catalog.by_id[pngs[1]].poses
        assert.are.equal(#pngs + 1, stats.decoded - before)
        -- The last one is still cached: no new decode.
        _ = catalog.by_id[pngs[#pngs]].poses
        assert.are.equal(#pngs + 1, stats.decoded - before)
    end)

    it("shows a placeholder and keeps running when a drawing fails later", function()
        local catalog = Monsters.load({ FOLDER })
        local real_render = package.loaded["ui/renderimage"].renderImageFile
        package.loaded["ui/renderimage"].renderImageFile = function() return nil end
        local m = catalog.by_id[Large.id(PNG_EVERY * 2)]
        assert.is_not_nil(m.poses.normal)
        assert.are.equal(1, m.w)
        package.loaded["ui/renderimage"].renderImageFile = real_render
    end)
end)
