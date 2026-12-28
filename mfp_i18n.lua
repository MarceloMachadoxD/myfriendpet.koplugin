-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Translator: reads .po files and answers tr("English text"). No KOReader requires.
--
-- Credit: the idea of a plugin-local `l10n` folder with `.po` files and a small
-- i18n module comes from the project randomimage.koplugin, by Marcelo Machado,
-- licensed AGPL-3.0-or-later (https://github.com/MarceloMachadoxD/randomimage.koplugin).
-- Only the idea is reused. The code in this file is original.

local I18n = {}

local ESCAPES = { n = "\n", t = "\t", r = "\r", ['"'] = '"', ["\\"] = "\\" }

-- Decodes the .po escapes in one pass, so "\\n" stays a backslash followed by "n".
local function unescape(s)
    return (s:gsub("\\(.)", function(c)
        return ESCAPES[c] or ("\\" .. c)
    end))
end

-- Returns the decoded text of a quoted .po string, or nil when the line is not
-- a well-formed quoted string.
local function quoted(s)
    if type(s) ~= "string" then return nil end
    local inner = s:match('^%s*"(.*)"%s*$')
    if not inner then return nil end
    -- A double quote inside the string must be escaped.
    local stripped = inner:gsub("\\.", "")
    if stripped:find('"', 1, true) then return nil end
    return unescape(inner)
end

-- Returns a table { [source] = translation } parsed from .po text.
-- Skips the header, fuzzy entries, empty translations, msgctxt and malformed lines.
function I18n.parsePo(text)
    local map = {}
    if type(text) ~= "string" then return map end

    local cur            -- entry being read: { msgid, msgstr, fuzzy }
    local field          -- "msgid" or "msgstr" while continuation strings are valid
    local pendingFuzzy = false

    local function commit()
        if cur and cur.msgid and cur.msgid ~= ""
            and cur.msgstr and cur.msgstr ~= "" and not cur.fuzzy then
            map[cur.msgid] = cur.msgstr
        end
        cur, field = nil, nil
    end

    for line in (text:gsub("\r\n", "\n") .. "\n"):gmatch("(.-)\n") do
        line = line:gsub("^%s+", ""):gsub("%s+$", "")
        if line == "" then
            commit()
        elseif line:sub(1, 1) == "#" then
            commit()
            if line:match("^#,") and line:find("fuzzy", 1, true) then
                pendingFuzzy = true
            end
        elseif line:match("^msgid%s") then
            commit()
            local value = quoted(line:match("^msgid%s+(.*)$"))
            if value then
                cur = { msgid = value, fuzzy = pendingFuzzy }
                pendingFuzzy = false
                field = "msgid"
            end
        elseif line:match("^msgstr%s") then
            local value = quoted(line:match("^msgstr%s+(.*)$"))
            if cur and cur.msgstr == nil and value then
                cur.msgstr = value
                field = "msgstr"
            else
                field = nil
            end
        elseif line:sub(1, 1) == '"' then
            local value = quoted(line)
            if cur and field and value then
                cur[field] = cur[field] .. value
            else
                field = nil
            end
        else
            -- msgctxt, plural forms, stray text: not supported, skipped.
            field = nil
        end
    end
    commit()
    return map
end

-- Returns "pt_BR" for Brazilian Portuguese spellings (pt_BR, pt-BR, any letter
-- case, optional .UTF-8 suffix). Returns nil for anything else, so a value such
-- as "../x" never reaches the file system.
function I18n.normalizeLanguage(value)
    if type(value) ~= "string" then return nil end
    local v = value:lower():gsub("%.utf%-?8$", "")
    if v == "pt_br" or v == "pt-br" then return "pt_BR" end
    return nil
end

-- Returns the format specifiers of a string in order, for example { "%s", "%d", "%%" }.
function I18n.placeholders(text)
    local list = {}
    if type(text) ~= "string" then return list end
    for spec in text:gmatch("%%[%-%+ #0]*%d*%.?%d*[%a%%]") do
        list[#list + 1] = spec
    end
    return list
end

-- Returns a translator { tr = function(source) -> string }.
-- opts.dir          plugin directory
-- opts.readFile     function(path) -> text | nil, err
-- opts.getLanguage  function() -> string | nil
-- opts.warn         function(message), optional
function I18n.new(opts)
    opts = opts or {}
    local dir = (opts.dir or "."):gsub("[/\\]+$", "")
    local cache = {}   -- language code -> { [source] = translation }

    local function warn(message)
        if type(opts.warn) == "function" then pcall(opts.warn, message) end
    end

    local function load(code)
        local path = dir .. "/l10n/" .. code .. "/koreader.po"
        local ok, text, err = pcall(opts.readFile or function() return nil, "no reader" end, path)
        if ok and type(text) == "string" then
            local parsed_ok, map = pcall(I18n.parsePo, text)
            if parsed_ok then return map end
            err = map
        elseif not ok then
            err = text
        end
        -- One warning per language: the empty table is cached below.
        warn("MyFriend.PET: could not load translation " .. path .. ": " .. tostring(err))
        return {}
    end

    local function tr(source)
        if type(source) ~= "string" then return source end
        local lang_ok, lang = pcall(opts.getLanguage or function() return nil end)
        local code = lang_ok and I18n.normalizeLanguage(lang) or nil
        if not code then return source end
        if cache[code] == nil then cache[code] = load(code) end
        local translated = cache[code][source]
        if type(translated) == "string" and translated ~= "" then return translated end
        return source
    end

    return { tr = tr }
end

-- Default instance shared by the shell modules. Until configure() runs it
-- returns every Source_String unchanged.
local default = I18n.new({})

-- Replaces the default instance. Call once from the plugin init.
function I18n.configure(opts)
    default = I18n.new(opts)
end

-- Returns the translation of source for the active language, or source itself.
-- Stable function: modules can keep a local reference taken at require time.
function I18n.tr(source)
    return default.tr(source)
end

return I18n
