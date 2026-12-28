-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Game rules. No UI: numbers only. Tune the balance here.
local Game = {}

-- Marks a Source_String for translation. The shell modules call tr() on the
-- result, so this module stays free of KOReader.
local N_ = function(s) return s end

-- Points lost per hour while awake. 4/h = a full bar empties in about 1 day.
Game.DECAY = { fullness = 4, happiness = 3, energy = 3, hygiene = 2 }
-- Change per hour while sleeping.
Game.SLEEP_RATE = { fullness = -2, happiness = 0, energy = 20, hygiene = -1 }
Game.PAGES_PER_TREAT = 5
-- Care Mode only:
Game.GOOD_CARE_MIN = 50          -- minimum average (%) for the good evolution
Game.HOURS_UNTIL_DEPARTURE = 96  -- consecutive hours with an empty belly (4 days)

local function clamp(v) return math.max(0, math.min(100, v)) end
local function average(s) return (s.fullness + s.happiness + s.energy + s.hygiene) / 4 end

-- Resets the Care Mode tracking (form start, average, neglect). Returns nothing.
function Game.resetCare(s, now)
    s.form_since, s.care_sum, s.care_hours = now, 0, 0
    s.neglect_hours, s.departed = 0, false
end

-- Returns a new state table for the monster, with the game's starting values.
function Game.new(monster, now)
    local s = {
        monster = monster, base = monster,
        fullness = 70, happiness = 70, energy = 80, hygiene = 90,
        treats = 3, pages = 0, progress = 0, form_pages = 0, album = { [monster] = true },
        sleeping = false, updated_at = now, born_at = now,
    }
    Game.resetCare(s, now)
    return s
end

-- Returns a new state for the picked starter, or nil when id is not in starters.
-- Reads no previous state and never uses the random source.
function Game.start(starters, id, now)
    if type(starters) ~= "table" then return nil end
    for _, starter in ipairs(starters) do
        if starter == id then return Game.new(id, now) end
    end
    return nil
end

-- Returns true when saved is a table whose monster is a non-empty string.
function Game.hasSave(saved)
    return type(saved) == "table" and type(saved.monster) == "string" and saved.monster ~= ""
end

-- Switches to another creature and keeps the album, treats and total pages.
-- Returns nothing: it changes s in place.
function Game.switch(s, monster, now)
    local n = Game.new(monster, now)
    n.treats, n.pages, n.progress = s.treats, s.pages, s.progress
    n.album = s.album or {}
    n.album[monster] = true
    for k in pairs(s) do s[k] = nil end -- same table: the screen keeps pointing at it
    for k, v in pairs(n) do s[k] = v end
end

-- Fills in fields missing from states saved by earlier versions.
-- Returns nothing: it changes s in place.
function Game.complete(s, families)
    s.form_pages = s.form_pages or s.pages
    s.album = s.album or {}
    s.album[s.monster] = true
    for _, family in ipairs(families) do
        for _, id in ipairs(family) do
            if id == s.monster then s.base = family[1]; s.album[family[1]] = true end
        end
    end
end

-- Returns the id of a monster not yet discovered; with a complete album, one from another family.
-- rand(n) returns an integer in 1..n (default math.random); tests inject a fixed source.
-- Returns nil, without calling rand, when starters is empty.
function Game.draw(s, starters, rand)
    if #starters == 0 then return nil end
    rand = rand or math.random
    local new, others = {}, {}
    for _, id in ipairs(starters) do
        if not s.album[id] then table.insert(new, id) end
        if id ~= s.base then table.insert(others, id) end
    end
    local list = #new > 0 and new or #others > 0 and others or starters
    return list[rand(#list)]
end

local function apply(s, rates, hours, sign)
    for k, v in pairs(rates) do s[k] = clamp(s[k] + sign * v * hours) end
end

-- Works out what happened since the last visit, hour by hour.
-- Returns nothing: it changes s in place.
function Game.update(s, now)
    s.care_sum, s.care_hours, s.neglect_hours =
        s.care_sum or 0, s.care_hours or 0, s.neglect_hours or 0
    local hours = math.min(math.max(0, now - s.updated_at) / 3600, 24 * 30)
    s.updated_at = now
    while hours > 0 do
        local step = math.min(1, hours)
        hours = hours - step
        if s.sleeping then
            apply(s, Game.SLEEP_RATE, step, 1)
            if s.energy >= 100 then s.sleeping = false end
        else
            apply(s, Game.DECAY, step, -1)
        end
        s.care_sum = s.care_sum + average(s) * step
        s.care_hours = s.care_hours + step
        s.neglect_hours = s.fullness <= 0 and s.neglect_hours + step or 0
    end
end

-- Returns the average (0..100) of the four needs over the current form.
-- With less than 1 hour of history, returns the current average.
function Game.care(s)
    if (s.care_hours or 0) < 1 then return average(s) end
    return s.care_sum / s.care_hours
end

-- Returns true when the page earned a treat.
function Game.readPage(s)
    s.pages = s.pages + 1
    s.form_pages = (s.form_pages or 0) + 1
    s.happiness = clamp(s.happiness + 0.5)
    s.progress = s.progress + 1
    if s.progress >= Game.PAGES_PER_TREAT then
        s.progress = 0
        s.treats = s.treats + 1
        return true
    end
    return false
end

-- Every action returns: message (a Source_String), pose to show (or nil), changed.
-- changed is true when the state changed and false when the action was refused.
-- Returns message, pose and changed. Refuses if sleeping, if full or (reading mode) without treats.
function Game.feed(s, care_mode)
    if s.sleeping then return N_("Shh... sleeping."), nil, false end
    if s.fullness >= 95 then return N_("Already full."), nil, false end
    if not care_mode then
        if s.treats < 1 then return N_("No treats. Read a few pages!"), nil, false end
        s.treats = s.treats - 1
    end
    s.fullness = clamp(s.fullness + 25)
    s.neglect_hours = 0
    return N_("Yum yum!"), "eating", true
end

-- Returns message, pose and changed. Refuses if sleeping or if energy is below 15.
function Game.play(s)
    if s.sleeping then return N_("Shh... sleeping."), nil, false end
    if s.energy < 15 then return N_("Too tired to play."), nil, false end
    s.happiness = clamp(s.happiness + 20)
    s.energy = clamp(s.energy - 12)
    s.fullness = clamp(s.fullness - 5)
    return N_("What fun!"), "happy", true
end

-- Returns message, pose and changed. Refuses if hygiene is already 95 or more.
function Game.clean(s)
    if s.sleeping then return N_("Shh... sleeping."), nil, false end
    if s.hygiene >= 95 then return N_("Already sparkling."), nil, false end
    s.hygiene = 100
    return N_("Bath done!"), "happy", true
end

-- Returns message, pose (nil) and changed. Toggles sleep and wake, and always changes the state (true).
function Game.sleep(s)
    s.sleeping = not s.sleeping
    return s.sleeping and N_("Good night...") or N_("Good morning!"), nil, true
end

-- Returns the current pose and a mood phrase (a Source_String).
function Game.mood(s)
    if s.sleeping then return "sleeping", N_("Zzz...") end
    if s.fullness < 30 then return "sad", N_("I'm hungry...") end
    if s.hygiene < 40 then return "sad", N_("I need a bath.") end
    if s.energy < 25 then return "sad", N_("So sleepy...") end
    if s.happiness < 30 then return "sad", N_("Play with me?") end
    if average(s) >= 75 then return "happy", N_("I'm so happy!") end
    return "normal", N_("All good here.")
end

-- Returns the Source_String of a notice and the list of monster ids to put in
-- its %s placeholders, in order. The shell translates, swaps ids for names and formats.
function Game.describeNotice(notice)
    if notice.kind == "evolved" then
        return N_("%s evolved into %s!"), { notice.from, notice.to }
    elseif notice.kind == "captured" then
        return N_("%s was saved in the album, and a new monster appeared: %s!"),
            { notice.from, notice.to }
    end
    return N_("%s left and left a note."), { notice.from }
end

-- Returns due (true when the form time or pages have been reached), progress (0 to 1) and
-- remaining (pages in reading mode, seconds in Care Mode, never below 0). Reads only.
function Game.formDue(s, def, care_mode, now)
    local have, need
    if care_mode then
        have, need = now - (s.form_since or s.born_at), def.evolves_days * 86400
    else
        have, need = s.form_pages, def.evolves_with
    end
    local progress = 1
    if need > 0 then progress = math.max(0, math.min(1, have / need)) end
    return have >= need, progress, math.max(0, need - have)
end

-- Applies departure, evolution and capture. What happened is stored in s.notice
-- as { kind, from, to } (data, so the text follows the language at display time).
-- Reading mode counts pages in the current form. Care Mode counts days in the form and care.
-- evolves_with / evolves_days of a final form = how long until it attracts a new monster.
-- rand is optional (default math.random); main.lua seeds it once.
-- Returns true if there was an evolution or capture; otherwise returns nil.
function Game.check(s, catalog, care_mode, now, rand)
    if care_mode and not s.departed and (s.neglect_hours or 0) >= Game.HOURS_UNTIL_DEPARTURE then
        s.departed = true
        s.notice = { kind = "departed", from = s.monster }
    end
    local current = catalog.by_id[s.monster]
    if not current or (care_mode and s.departed) then return end
    if not Game.formDue(s, current, care_mode, now) then return end

    local good = not care_mode or Game.care(s) >= Game.GOOD_CARE_MIN
    local target = current.evolves_to
    if not good then target = current.evolves_bad end
    local nxt = target and catalog.by_id[target]
    if nxt then
        s.monster = nxt.id
        s.album[nxt.id] = true
        s.form_since, s.care_sum, s.care_hours, s.form_pages = now, 0, 0, 0
        s.notice = { kind = "evolved", from = current.id, to = nxt.id }
        return true
    end

    if current.evolves_to or not good then return end -- not the end of the line yet
    local picked = Game.draw(s, catalog.starters, rand)
    local new = picked and catalog.by_id[picked]
    if not new then return end -- no starters, or a starter missing from the Catalog
    Game.switch(s, new.id, now)
    s.notice = { kind = "captured", from = current.id, to = new.id }
    return true
end

-- Returns { ready, progress, kind, unit, remaining } forecasting what Game.check would do now,
-- or nil when the monster is not in catalog.by_id or it departed in Care Mode. Read only: it
-- never calls rand and never sets notice. progress is an integer 0..100, kind is "evolve" (has a
-- next form) or "new_monster" (end of the family), unit is "pages" or "days", and remaining is
-- whole pages or days rounded up, never below 0. ready is false when the pet would depart
-- instead, and in the capture case unless every starter exists in catalog.by_id (the draw is
-- not run, so the forecast is conservative).
function Game.evolution(s, catalog, care_mode, now)
    local current = catalog.by_id[s.monster]
    if not current or (care_mode and s.departed) then return nil end
    local due, progress, left = Game.formDue(s, current, care_mode, now)
    local out = {
        ready = false,
        progress = math.floor(progress * 100),
        kind = current.evolves_to and "evolve" or "new_monster",
        unit = care_mode and "days" or "pages",
        remaining = math.ceil(left / (care_mode and 86400 or 1)),
    }
    if due then out.progress = 100 end
    if not due then return out end
    if care_mode and (s.neglect_hours or 0) >= Game.HOURS_UNTIL_DEPARTURE then return out end

    local good = not care_mode or Game.care(s) >= Game.GOOD_CARE_MIN
    local target = current.evolves_to
    if not good then target = current.evolves_bad end
    if target and catalog.by_id[target] then
        out.ready = true
    elseif not current.evolves_to and good then
        local starters = catalog.starters
        local all = starters ~= nil and #starters > 0
        for _, id in ipairs(starters or {}) do
            if not catalog.by_id[id] then all = false end
        end
        out.ready = all
    end
    return out
end

-- Returns a list of English messages, one per id in evolves_to or evolves_bad that
-- is missing from catalog.by_id, as "<monster>: <field> '<id>' not found".
-- Sorted by monster id, then field (evolves_bad before evolves_to). Empty when all links resolve.
function Game.brokenLinks(catalog)
    local out = {}
    for id, def in pairs(catalog.by_id) do
        for _, field in ipairs({ "evolves_bad", "evolves_to" }) do
            local target = def[field]
            if target and not catalog.by_id[target] then
                table.insert(out, { id = id, field = field,
                    msg = string.format("%s: %s '%s' not found", id, field, target) })
            end
        end
    end
    table.sort(out, function(a, b)
        if a.id ~= b.id then return a.id < b.id end
        return a.field < b.field
    end)
    local msgs = {}
    for i, e in ipairs(out) do msgs[i] = e.msg end
    return msgs
end

return Game
