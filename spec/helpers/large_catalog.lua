-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet
-- Generates definitions for a large synthetic catalog. Ids are generic and
-- numbered ("mon_0001"), with no art and no real names.
local Large = {}
-- Returns the id of monster i (1-based).
function Large.id(i)
    return string.format("mon_%04d", i)
end
-- Returns n definitions grouped in evolution lines of 1, 2 or 3 forms (the
-- pattern repeats). The first form of a 3-form line also has an evolves_bad
-- link to the last form, as in a branching line.
-- Each def is { id, name, evolves_to, evolves_bad, evolves_with, evolves_days }.
function Large.defs(n)
    local defs = {}
    local i = 1
    local size = 1
    while i <= n do
        size = size % 3 + 1
        local last = math.min(i + size - 1, n)
        for k = i, last do
            local def = { id = Large.id(k), name = "Mon " .. k, evolves_with = 10, evolves_days = 2 }
            if k < last then def.evolves_to = Large.id(k + 1) end
            if k == i and last - i == 2 then def.evolves_bad = Large.id(last) end
            defs[#defs + 1] = def
        end
        i = last + 1
    end
    return defs
end
return Large
