-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Module boundaries: pure modules stay free of KOReader requires and ship in the release.
local PURE = { "mfp_game", "mfp_i18n", "mfp_format", "mfp_pages", "mfp_wakeup", "mfp_frame",
    "mfp_menu_patch", "mfp_settings", "mfp_cycle", "mfp_scheduler", "mfp_status" }

local NEW_SPECS = {
    "spec/mfp_game_check_spec.lua",
    "spec/mfp_game_sequence_spec.lua",
    "spec/mfp_game_time_spec.lua",
    "spec/mfp_game_light_spec.lua",
    "spec/mfp_pages_spec.lua",
    "spec/mfp_wakeup_spec.lua",
    "spec/mfp_frame_spec.lua",
    "spec/mfp_menu_patch_type_spec.lua",
    "spec/mfp_menu_patch_inject_spec.lua",
    "spec/mfp_menu_patch_idempotent_spec.lua",
    "spec/mfp_menu_patch_unexpected_spec.lua",
    "spec/mfp_menu_patch_calltype_spec.lua",
    "spec/mfp_wakeup_gate_spec.lua",
    "spec/removed_identifiers_spec.lua",
    "spec/mfp_settings_spec.lua",
    "spec/mfp_settings_interval_spec.lua",
    "spec/mfp_settings_storage_spec.lua",
    "spec/mfp_settings_option_spec.lua",
    "spec/mfp_settings_battery_spec.lua",
    "spec/mfp_cycle_spec.lua",
    "spec/mfp_cycle_order_spec.lua",
    "spec/mfp_cycle_suspend_spec.lua",
    "spec/mfp_scheduler_spec.lua",
    "spec/mfp_scheduler_hold_spec.lua",
    "spec/mfp_scheduler_alarm_spec.lua",
    "spec/pure_modules_spec.lua",
    "spec/helpers/catalog.lua",
    "spec/helpers/frame_painter.lua",
    "spec/mfp_status_register_spec.lua",
    "spec/mfp_status_invalid_spec.lua",
    "spec/mfp_status_spec.lua",
    "spec/mfp_status_isolation_spec.lua",
    "spec/mfp_status_sprite_spec.lua",
    "spec/mfp_status_scan_spec.lua",
    "spec/mfp_game_evolution_spec.lua",
    "spec/mfp_status_contract_spec.lua",
}

-- Module names that belong to KOReader or its runtime.
local FORBIDDEN = {
    "^ui/", "^ui%.", "^device", "^datastorage", "^ffi", "^logger", "^gettext",
    "^luasettings", "^libs", "^Blitbuffer", "^lfs$", "^dispatcher", "^util$",
}

local function readAll(path)
    local f = assert(io.open(path, "rb"), "cannot open " .. path)
    local text = f:read("*a")
    f:close()
    return text
end

local function lines(text)
    local out = {}
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do out[#out + 1] = line end
    return out
end

-- Returns the module names passed to require, ignoring comment lines.
local function requires(text)
    local found = {}
    for _, line in ipairs(lines(text)) do
        if not line:match("^%s*%-%-") then
            for name in line:gmatch("require%s*%(?%s*[\"']([^\"']+)[\"']") do
                found[#found + 1] = name
            end
        end
    end
    return found
end

describe("pure modules", function()
    for _, module in ipairs(PURE) do
        describe(module, function()
            local text = readAll(module .. ".lua")

            it("requires no KOReader module", function()
                for _, name in ipairs(requires(text)) do
                    for _, pattern in ipairs(FORBIDDEN) do
                        assert.is_nil(name:match(pattern),
                            module .. " requires " .. name)
                    end
                    -- Only other plugin modules are allowed.
                    assert.is_truthy(name:match("^mfp_"), module .. " requires " .. name)
                end
            end)

            it("starts with the SPDX and copyright header", function()
                local l = lines(text)
                assert.equals("-- SPDX-License-Identifier: AGPL-3.0-only", l[1])
                assert.is_truthy(l[2]:match("^%-%- Copyright %(C%) 2026 "))
            end)

            it("has a purpose comment right after the header", function()
                -- Some modules have a blank line after the header, some do not.
                local l = lines(text)
                local found = false
                for i = 3, 5 do
                    if l[i] and l[i]:match("^%-%- %S") then found = true break end
                end
                assert.is_true(found)
            end)
        end)
    end
end)

describe("release script", function()
    it("still adds every mfp_*.lua file", function()
        local script = readAll("scripts/release.ps1")
        assert.is_truthy(script:find("mfp_*.lua", 1, true))
    end)
end)

describe("new spec files", function()
    for _, path in ipairs(NEW_SPECS) do
        it(path .. " contains only ASCII", function()
            -- Specs created by parallel tasks may not exist yet.
            local f = io.open(path, "rb")
            if not f then return end
            f:close()
            local text = readAll(path)
            local at = text:find("[\128-\255]")
            assert.is_nil(at, path .. " has a non-ASCII byte at " .. tostring(at))
        end)
    end
end)
