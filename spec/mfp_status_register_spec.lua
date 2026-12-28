-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests for Status.register: it never replaces a pluginshare table another plugin made.
local Status = require("mfp_status")
local G = require("spec.helpers.generator")

local function getter() return nil end

-- Returns a table with 0..8 generated extra fields (number, string, boolean or table values).
local function extras(rng)
    local t = {}
    for i = 1, rng(0, 8) do
        local kind = rng(4)
        local v
        if kind == 1 then v = rng(0, 1000)
        elseif kind == 2 then v = "s" .. rng(0, 1000)
        elseif kind == 3 then v = rng(2) == 1
        else v = { rng(0, 9) } end
        t["x_" .. i] = v
    end
    return t
end

local function copyShallow(t)
    local c = {}
    for k, v in pairs(t) do c[k] = v end
    return c
end

describe("Status.register", function()
    -- Feature: pet-status-share, Property 1
    -- Validates: Requirements 1.1, 1.2, 1.3, 1.4, 1.5
    it("keeps an existing table and its fields (Feature: pet-status-share, Property 1)", function()
        G.property("Feature: pet-status-share, Property 1", 100, function(rng)
            local share = extras(rng)
            local existing
            if rng(2) == 1 then
                existing = extras(rng)
                -- Old values of the two keys we own may be present and are replaced.
                if rng(2) == 1 then existing.version = 99 end
                if rng(2) == 1 then existing.getStatus = function() end end
                share.myfriendpet = existing
            elseif rng(2) == 1 then
                share.myfriendpet = rng(2) == 1 and "text" or 5 -- not a table: replaced
            end
            local before = existing and copyShallow(existing)
            local others = copyShallow(share)
            others.myfriendpet = nil

            assert.is_true((Status.register(share, getter)))
            assert.are.equal(1, share.myfriendpet.version)
            assert.are.equal(getter, share.myfriendpet.getStatus)
            if existing then
                assert.are.equal(existing, share.myfriendpet)
                for k, v in pairs(before) do
                    if k ~= "version" and k ~= "getStatus" then
                        assert.are.equal(v, existing[k])
                    end
                end
            end
            for k, v in pairs(others) do assert.are.equal(v, share[k]) end

            -- Second call: same table, same content.
            local tbl, snap = share.myfriendpet, copyShallow(share.myfriendpet)
            assert.is_true((Status.register(share, getter)))
            assert.are.equal(tbl, share.myfriendpet)
            for k, v in pairs(snap) do assert.are.equal(v, tbl[k]) end
            for k in pairs(tbl) do assert.is_not_nil(snap[k]) end
        end)
    end)

    it("creates the table when it is missing", function()
        local share = {}
        assert.is_true((Status.register(share, getter)))
        assert.are.equal(Status.VERSION, share.myfriendpet.version)
        assert.are.equal(getter, share.myfriendpet.getStatus)
    end)

    it("is idempotent when called twice", function()
        local share = {}
        Status.register(share, getter)
        local tbl = share.myfriendpet
        assert.is_true((Status.register(share, getter)))
        assert.are.equal(tbl, share.myfriendpet)
        assert.are.equal(getter, tbl.getStatus)
    end)

    it("returns false and a reason when setting raises on the share", function()
        local share = setmetatable({}, { __newindex = function() error("boom") end })
        local ok, err = Status.register(share, getter)
        assert.is_false(ok)
        assert.are.equal("string", type(err))
        assert.is_truthy(err:find("boom", 1, true))
    end)

    it("returns false and a reason when setting raises on the existing table", function()
        local mine = setmetatable({}, { __newindex = function() error("denied") end })
        local ok, err = Status.register({ myfriendpet = mine }, getter)
        assert.is_false(ok)
        assert.is_truthy(err:find("denied", 1, true))
    end)
end)
