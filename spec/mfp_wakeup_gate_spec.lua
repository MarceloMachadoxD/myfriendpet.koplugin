-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests that the wake-up gate follows the screensaver type (mfp_menu_patch + mfp_wakeup).
local Wakeup = require("mfp_wakeup")
local MenuPatch = require("mfp_menu_patch")
local G = require("spec.helpers.generator")

local OTHER_TYPES = { "disable", "cover", "random_image", "document", "bookstatus", "message", "readingprogress", "" }

describe("Wake-up gate", function()
    -- Feature: wallpaper-menu-entry, Property 6: Wake-up gate follows the type
    -- **Validates: Requirements 3.1, 3.2**
    it("property: schedules only when the type is ours and every other condition holds", function()
        G.property("wakeup gate follows type", 300, function(rng)
            local function bool() return rng(2) == 1 end
            local t
            local pick = rng(3)
            if pick == 1 then
                t = MenuPatch.TYPE
            elseif pick == 2 then
                t = OTHER_TYPES[rng(#OTHER_TYPES)]
            else
                t = nil
            end
            local a = {
                supported = bool(),
                selected = MenuPatch.isSelected(t),
                interval = rng(-10, 10) * 60,
                battery = rng(10) == 1 and nil or rng(0, 100),
                threshold = rng(0, 100),
                charging = bool(),
            }
            local others = a.supported and a.interval > 0 and a.battery ~= nil
                and (a.charging or a.battery >= a.threshold)
            local expected = t == "myfriendpet" and others and true or false
            assert.are.equal(expected, Wakeup.shouldSchedule(a))
        end)
    end)

    it("never schedules for a type other than ours, even with every other condition good", function()
        for _, t in ipairs(OTHER_TYPES) do
            assert.is_false(Wakeup.shouldSchedule({
                supported = true,
                selected = MenuPatch.isSelected(t),
                interval = 60,
                battery = 80,
                threshold = 20,
                charging = false,
            }), t)
        end
    end)

    it("schedules for our type with every other condition good", function()
        assert.is_true(Wakeup.shouldSchedule({
            supported = true,
            selected = MenuPatch.isSelected(MenuPatch.TYPE),
            interval = 60,
            battery = 80,
            threshold = 20,
            charging = false,
        }))
    end)
end)
