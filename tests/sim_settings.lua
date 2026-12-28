-- Les réglages du joueur (Options > Mods) gardés malgré le jeu (42.23), qui les perd quand ses Options sont acceptées sans le
-- mod : ModOptions.ini vidé, ou lignes collées en une seule. Le code est pris tel quel dans le fichier du mod ; ses mutations
-- sont jouées à chaque fois.
-- Usage : lua tests/sim_settings.lua [mod/Contents/mods/Deadhide/42/media/lua/client/Deadhide_Gait.lua]
local path = arg[1] or "mod/Contents/mods/Deadhide/42/media/lua/client/Deadhide_Gait.lua"
local f = assert(io.open(path, "r")); local source = f:read("*a"); f:close()
local MOD, OWN = "Deadhide", "Deadhide_options.ini"
-- type, id, valeur choisie par le joueur, valeur d'origine
local WANT = { { "keybind", "shuffle", 49, 10 } }

local function line(w, v) return w[1] .. "|" .. MOD .. "|" .. w[2] .. "|" .. tostring(v) end
local function got(o) if o.type == "keybind" then return o.key end return o.value end

-- une partie : le code du mod, avec les fichiers donnés ({ nom = { lignes } }) ; rend les réglages et de quoi les changer
local function start(source, files)
    local from = assert(source:find("local OWN_FILE = ", 1, true), "OWN_FILE absent")
    local body = assert(source:sub(from):match("^(.-\nlocal function keepOptions%(options%).-\nend)\n"), "keepOptions absent")
    local last = assert(source:find("\nreadOptions(options)\n", 1, true), "readOptions(options) absent")
    local tail = assert(source:sub(last):match("^(.-Events%.OnGameStart%.Add%(%w+%)\n)"), "fin du bloc absente")
    local hooks = {}
    local function event(name) return { Add = function(fn) hooks[name] = fn end } end
    local env = { ipairs = ipairs, tonumber = tonumber, tostring = tostring, string = string,
        Events = { OnMainMenuEnter = event("menu"), OnGameStart = event("game") } }
    env.getFileReader = function(name, create)
        assert(create == false, "getFileReader(nom, false)")
        local lines = files[name]
        if not lines then return nil end
        local i = 0
        return { readLine = function() assert(i >= 0, "lu après close"); i = i + 1; return lines[i] end, close = function() i = -1 end }
    end
    env.getFileWriter = function(name, create, append)
        assert(name == OWN and create == true and append == false, "getFileWriter(copie, true, false)")
        local text = ""
        return { write = function(_, s) text = text .. s end, close = function()
            files[name] = {}
            for l in text:gmatch("(.-)\r\n") do table.insert(files[name], l) end
        end }
    end
    local options = { modOptionsID = MOD, data = {} }
    for _, w in ipairs(WANT) do
        local option = { type = w[1], id = w[2] }
        if w[1] == "keybind" then option.key = w[4] else option.value = w[4] end
        table.insert(options.data, option)
    end
    env.options = options
    assert(load(body .. "\n" .. tail, "réglages", "t", env))()
    return options, hooks
end

-- le jeu (PZAPI.ModOptions:load) : seulement les lignes saines
local function gameLoad(options, files)
    for _, l in ipairs(files["ModOptions.ini"] or {}) do
        for i, w in ipairs(WANT) do
            for _, v in ipairs({ w[3], w[4], 55 }) do
                if l == line(w, v) then if w[1] == "keybind" then options.data[i].key = v else options.data[i].value = v end end
            end
        end
    end
end
local function expect(options, k, what)
    for i, o in ipairs(options.data) do
        assert(got(o) == WANT[i][k], string.format("%s : %s = %s, attendu %s", what, o.id, tostring(got(o)), tostring(WANT[i][k])))
    end
end

local function run(source)
    local glued, sound, old = "", {}, ""
    for i, w in ipairs(WANT) do
        glued = glued .. line(w, w[3]); sound[i] = line(w, w[3]); old = old .. line(w, w[4])
    end
    -- sans copie (première partie après la mise à jour)
    expect(start(source, {}), 4, "aucun fichier")
    expect(start(source, { ["ModOptions.ini"] = {} }), 4, "fichier vide")
    expect(start(source, { ["ModOptions.ini"] = sound }), 3, "fichier sain")
    expect(start(source, { ["ModOptions.ini"] = { "slider|Autre|volume|40" .. glued .. "tickbox|Autre2|x|true" } }), 3, "collé derrière un autre mod")
    expect(start(source, { ["ModOptions.ini"] = { "keybind|" .. MOD .. "Autre|x|77", glued } }), 3, "collé")
    expect(start(source, { ["ModOptions.ini"] = { "slider|Autre|volume|40" .. glued .. old } }), 3, "la première copie est la plus neuve")
    expect(start(source, { ["ModOptions.ini"] = { "slider|Autre|volume|40" .. glued, "slider|Autre|volume|40" .. old } }), 3, "la première ligne est la plus neuve")
    -- la vie d'un joueur : il choisit ses réglages, joue sans le mod, accepte les Options, revient
    for _, damage in ipairs({ "vidé", "collé" }) do
        local files = {}
        local options, hooks = start(source, files)
        for i, w in ipairs(WANT) do
            -- comme MainOptions : la valeur d'une touche n'est encore que dans l'élément de la page quand apply est appelé
            if w[1] == "keybind" then options.data[i].element = { keyCode = w[3] } else options.data[i].value = w[3] end
        end
        options.apply(options)
        files["ModOptions.ini"] = damage == "vidé" and {} or { "slider|Autre|volume|40" .. glued }
        options = start(source, files); gameLoad(options, files)
        expect(options, 3, "accepté avec le mod, puis fichier " .. damage)
        -- réglages d'avant la mise à jour : copiés au début de la partie ou au menu, une fois lus par le jeu
        for _, hook in ipairs({ "menu", "game" }) do
            files = { ["ModOptions.ini"] = sound }
            options, hooks = start(source, files); gameLoad(options, files)
            hooks[hook]()
            files["ModOptions.ini"] = {}
            expect(start(source, files), 3, "réglages d'avant, fichier vidé (" .. hook .. ")")
        end
    end
    -- une ligne saine du jeu l'emporte sur la copie
    local copy = {}
    for i, w in ipairs(WANT) do copy[i] = line(w, w[4]) end
    local files = { [OWN] = copy, ["ModOptions.ini"] = sound }
    local options = start(source, files); gameLoad(options, files)
    expect(options, 3, "ligne saine et vieille copie")
    -- appelé une fois, après le dernier réglage
    local add = 0
    for pos in source:gmatch("()options:add%u%a+%(") do add = pos end
    assert(source:find("\nreadOptions(options)\n", 1, true) > add, "readOptions(options) après le dernier réglage")
end

run(source)
local muts = {
    { "not found[option.id] and ", "" },
    { '"ModOptions.ini", OWN_FILE', '"ModOptions.ini"' },
    { '"ModOptions.ini", OWN_FILE', "OWN_FILE" },
    { "options.apply = keepOptions\n", "" },
    { "Events.OnMainMenuEnter.Add(keepNow)", "Events.OnMainMenuEnter.Add(function() end)" },
    { "option.element and option.element.keyCode or option.key", "option.key" },
}
for _, m in ipairs(muts) do
    local pos = assert(source:find(m[1], 1, true), "mutation introuvable : " .. m[1])
    local bad = source:sub(1, pos - 1) .. m[2] .. source:sub(pos + #m[1])
    assert(not pcall(run, bad), "mutation pas attrapée : " .. m[1])
end
print("tests/sim_settings.lua : OK, " .. #muts .. " mutations sur " .. #muts)
