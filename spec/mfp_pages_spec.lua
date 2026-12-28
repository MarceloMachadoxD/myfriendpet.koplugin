-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests for mfp_pages: the page counting rule.
local Pages = require("mfp_pages")
local G = require("helpers.generator")

local NOW = 1700000000

-- Returns the expected result from a plain restatement of the rule.
local function reference(previous, page, last, now)
    if previous == nil then return false, last end
    local step = page - previous
    local enough = last == nil or (now - last) >= 5
    if (step == 1 or step == 2) and enough then return true, now end
    return false, last
end

describe("mfp_pages", function()
    it("exposes a 5 second minimum", function()
        assert.are.equal(5, Pages.MIN_SECONDS)
    end)

    it("does not count the first page after opening", function()
        local counted, last = Pages.evaluate(nil, 10, nil, NOW)
        assert.is_false(counted)
        assert.is_nil(last)
    end)

    it("counts the first forward page when nothing was counted yet", function()
        local counted, last = Pages.evaluate(10, 11, nil, NOW)
        assert.is_true(counted)
        assert.are.equal(NOW, last)
    end)

    it("counts steps of 1 and 2 after 5 seconds", function()
        for step = 1, 2 do
            local counted, last = Pages.evaluate(10, 10 + step, NOW - 5, NOW)
            assert.is_true(counted)
            assert.are.equal(NOW, last)
        end
    end)

    it("does not count steps of 0, -1 and 3", function()
        for _, step in ipairs({ 0, -1, 3 }) do
            local counted, last = Pages.evaluate(10, 10 + step, NOW - 100, NOW)
            assert.is_false(counted)
            assert.are.equal(NOW - 100, last)
        end
    end)

    it("does not count after 4 seconds and keeps last_counted", function()
        local counted, last = Pages.evaluate(10, 11, NOW - 4, NOW)
        assert.is_false(counted)
        assert.are.equal(NOW - 4, last)
    end)

    -- Feature: test-coverage, Property 13: Page counting matches the reference
    -- **Validates: Requirements 5.1, 5.2, 5.3, 5.4, 5.5**
    it("matches the reference implementation", function()
        G.property("pages reference", 200, function(rng)
            local previous = rng(4) == 1 and nil or rng(0, 1000)
            local page = rng(0, 1000)
            if previous and rng(2) == 1 then page = previous + rng(-2, 4) end
            local last = rng(4) == 1 and nil or NOW - rng(0, 12)
            local counted, new_last = Pages.evaluate(previous, page, last, NOW)
            local want, want_last = reference(previous, page, last, NOW)
            assert.are.equal(want, counted)
            assert.are.equal(want_last, new_last)
            if previous and (page - previous < 1 or page - previous > 2) then
                assert.is_false(counted)
            end
            if not counted then assert.are.equal(last, new_last) end
        end)
    end)

    -- Feature: test-coverage, Property 14: Counted pages are bounded by time
    -- **Validates: Requirements 5.7**
    it("never counts more than floor(elapsed / 5) + 1 pages", function()
        G.property("pages bound", 200, function(rng)
            local steps = rng(1, 60)
            local now, page, last = NOW, rng(0, 100), nil
            local previous, total = nil, 0
            for _ = 1, steps do
                now = now + rng(0, 8)
                page = page + rng(-1, 3)
                local counted
                counted, last = Pages.evaluate(previous, page, last, now)
                previous = page
                if counted then total = total + 1 end
            end
            assert.is_true(total <= math.floor((now - NOW) / 5) + 1)
        end)
    end)
end)
