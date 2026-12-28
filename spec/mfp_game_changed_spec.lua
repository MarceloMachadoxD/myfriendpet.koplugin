-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Property test for the `changed` flag returned by the pet actions.
local Game = require("mfp_game")
local G = require("helpers.generator")

-- Returns true when two values are deeply equal.
local function deepEqual(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do
        if not deepEqual(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = deepCopy(x) end
    return t
end

describe("Game actions changed flag", function()
    -- Feature: pending-fixes, Property 8: Changed flag matches state change
    -- **Validates: Requirements 6.2**
    it("returns changed == false if and only if the state is unchanged", function()
        G.property("changed flag", 200, function(rng)
            local s = G.newState(rng)
            local careMode = rng(2) == 1
            local actions = {
                function(st) return Game.feed(st, careMode) end,
                function(st) return Game.play(st) end,
                function(st) return Game.clean(st) end,
                function(st) return Game.sleep(st) end,
            }
            local run = actions[rng(#actions)]
            local before = deepCopy(s)
            local _, _, changed = run(s)
            assert(type(changed) == "boolean", "changed must be a boolean")
            local same = deepEqual(before, s)
            assert(changed == not same,
                string.format("changed=%s but state unchanged=%s", tostring(changed), tostring(same)))
        end)
    end)
end)
