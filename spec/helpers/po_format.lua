-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Test-only .po formatter: the inverse of I18n.parsePo for plain msgid/msgstr entries.
local PoFormat = {}

local ESCAPE = { ["\\"] = "\\\\", ['"'] = '\\"', ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r" }

-- Returns s as a quoted .po string.
function PoFormat.quote(s)
    return '"' .. s:gsub('[\\"\n\t\r]', ESCAPE) .. '"'
end

-- Returns .po text for a map { [source] = translation }, with a header entry first.
-- Keys are written in sorted order so the output is deterministic.
function PoFormat.format(map)
    local keys = {}
    for k in pairs(map) do keys[#keys + 1] = k end
    table.sort(keys)
    local out = { 'msgid ""', 'msgstr "Content-Type: text/plain; charset=UTF-8\\n"', "" }
    for _, k in ipairs(keys) do
        out[#out + 1] = "msgid " .. PoFormat.quote(k)
        out[#out + 1] = "msgstr " .. PoFormat.quote(map[k])
        out[#out + 1] = ""
    end
    return table.concat(out, "\n")
end

return PoFormat
