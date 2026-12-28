-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Builds a small test Catalog without KOReader, the same shape mfp_monsters builds.
local Catalog = {}

-- Returns { by_id, ids, starters, families, errors } from a list of
-- { id, name, evolves_to, evolves_bad, evolves_with, evolves_days }.
-- Starters are the ids nobody evolves into, as in mfp_monsters, unless
-- opts.starters is given (a list of ids, may be empty). Families follow the
-- evolves_to / evolves_bad links from each starter, first form to last.
function Catalog.build(list, opts)
    local catalog = { by_id = {}, ids = {}, errors = {} }
    for _, def in ipairs(list) do
        local m = {}
        for k, v in pairs(def) do m[k] = v end
        m.name = m.name or m.id
        catalog.by_id[m.id] = m
        table.insert(catalog.ids, m.id)
    end
    table.sort(catalog.ids)

    if opts and opts.starters then
        catalog.starters = opts.starters
    else
        local evolved = {}
        for _, m in pairs(catalog.by_id) do
            if m.evolves_to then evolved[m.evolves_to] = true end
            if m.evolves_bad then evolved[m.evolves_bad] = true end
        end
        catalog.starters = {}
        for _, id in ipairs(catalog.ids) do
            if not evolved[id] then table.insert(catalog.starters, id) end
        end
        if #catalog.starters == 0 then catalog.starters = catalog.ids end
    end

    local seen = {}
    catalog.families = {}
    for _, starter in ipairs(catalog.starters) do
        local family, queue = {}, { starter }
        while #queue > 0 do
            local m = catalog.by_id[table.remove(queue, 1)]
            if m and not seen[m.id] then
                seen[m.id] = true
                table.insert(family, m.id)
                if m.evolves_to then table.insert(queue, m.evolves_to) end
                if m.evolves_bad then table.insert(queue, m.evolves_bad) end
            end
        end
        if #family > 0 then table.insert(catalog.families, family) end
    end
    return catalog
end

return Catalog
