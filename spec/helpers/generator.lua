-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Seeded generator for the property tests. The clock is never read here, except in
-- seed(); game time always comes in as an argument.
local Game = require("mfp_game")

local G = {}

-- Where failure messages are written. Tests may replace it with a capture.
G.output = print

local MODULUS = 2147483647 -- 2^31 - 1, prime (Park-Miller)

-- Returns the base seed: the MFP_SEED variable, or os.time() when it is not set.
function G.seed()
    local env = tonumber(os.getenv("MFP_SEED") or "")
    return env and math.floor(env) or os.time()
end

-- Returns a generator in the style of math.random: rng() in [0,1), rng(n) in 1..n, rng(a,b) in a..b.
-- Park-Miller instead of math.random: same sequence on any Lua version, and
-- the product (< 2^46) fits easily in the 53 exact bits of a double.
function G.generator(seed)
    local state = math.floor(seed) % MODULUS
    if state == 0 then state = 1 end
    return function(a, b)
        state = (state * 16807) % MODULUS
        local f = (state - 1) / (MODULUS - 1)
        if a == nil then return f end
        if b == nil then a, b = 1, a end
        return a + math.floor(f * (b - a + 1))
    end
end

-- Returns a valid pet state, with the four needs between 0 and 100.
-- `now` is the state's instant (seconds); the default is a fixed constant.
function G.newState(rng, now)
    now = now or 1700000000
    local s = Game.new("gotinha", now)
    s.fullness, s.happiness = rng(0, 100), rng(0, 100)
    s.energy, s.hygiene = rng(0, 100), rng(0, 100)
    s.treats, s.pages = rng(0, 20), rng(0, 500)
    s.progress = rng(0, Game.PAGES_PER_TREAT - 1)
    s.form_pages = rng(0, s.pages)
    s.sleeping = rng(2) == 1
    s.neglect_hours = rng(0, 200)
    return s
end

-- Runs fn(rng, i) for at least 100 iterations, each with its own seed (base + i).
-- When one fails, writes the seed and the iteration and re-raises the error.
function G.property(name, n, fn)
    n = math.max(n or 100, 100)
    local base = G.seed()
    for i = 1, n do
        local seed = base + i
        local ok, err = pcall(fn, G.generator(seed), i)
        if not ok then
            G.output(string.format("Property '%s' failed: MFP_SEED=%d, iteration %d (iteration seed %d)",
                name, base, i, seed))
            error(err, 0)
        end
    end
end

return G
