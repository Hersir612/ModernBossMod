-- SPDX-License-Identifier: GPL-3.0-or-later
-- Сторож перевода.
--   1. У каждого ключа перевода есть обе локали (rus и eng). Игровые идентификаторы
--      (BOSS_*, OBS_*, INSTANCE_*, таблицы SN_* / MOBS_*) живут только в rus.lua.
--   2. Каждый L.KEY / L["KEY"] в коде есть в локалях; каждый ключ локали кем-то нужен.
--   3. Вне Locales/rus.lua в строковых литералах нет кириллицы: cp1251-архив
--      перекодирует только этот файл, остальное попало бы в игру кракозябрами,
--      а на английском клиенте — непереведённым.
-- Запуск из корня репозитория: luajit tests/locale.lua
local ROOT = "src/ModernBossMod/"
local fails = 0
local function check(ok, msg)
	if not ok then fails = fails + 1; print("FAIL: " .. msg) end
end
local function read(path)
	local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s
end

-- список скриптов аддона — из AddonDesc, без вендоренных библиотек
local files = {}
for href in read(ROOT .. "AddonDesc.(UIAddon).xdb"):gmatch('Item%s+href="(Scripts/[^"]+%.lua)"') do
	if not href:find("/Libs/", 1, true) then files[#files + 1] = href end
end
check(#files > 30, "AddonDesc lists the addon's scripts (" .. #files .. ")")

-- Лексер: отдаёт строковые литералы и код без комментариев и строк.
local function lex(src)
	local strings, code, i, n = {}, {}, 1, #src
	local line = 1
	local function longClose(pos)   -- pos на '[' ; вернёт (конец открывающей скобки, уровень) или nil
		local eq = src:match("^%[(=*)%[", pos)
		if eq then return pos + #eq + 2, eq end
	end
	while i <= n do
		local c = src:sub(i, i)
		if c == "-" and src:sub(i, i + 1) == "--" then
			local body, eq = longClose(i + 2)
			if body then
				local _, e = src:find("]" .. eq .. "]", body, true)
				local stop = e or n
				for _ in src:sub(i, stop):gmatch("\n") do line = line + 1 end
				i = stop + 1
			else
				local e = src:find("\n", i, true) or (n + 1)
				i = e
			end
		elseif c == '"' or c == "'" then
			local j = i + 1
			while j <= n do
				local d = src:sub(j, j)
				if d == "\\" then j = j + 2
				elseif d == c then break
				else j = j + 1 end
			end
			strings[#strings + 1] = { text = src:sub(i + 1, j - 1), line = line }
			code[#code + 1] = '""'
			i = j + 1
		elseif c == "[" and longClose(i) then
			local body, eq = longClose(i)
			local _, e = src:find("]" .. eq .. "]", body, true)
			local stop = e or n
			strings[#strings + 1] = { text = src:sub(body, stop - #eq - 2), line = line }
			for _ in src:sub(i, stop):gmatch("\n") do line = line + 1 end
			code[#code + 1] = '""'
			i = stop + 1
		else
			if c == "\n" then line = line + 1 end
			code[#code + 1] = c
			i = i + 1
		end
	end
	return strings, table.concat(code)
end

-- кириллица в UTF-8: ведущий байт 0xD0 / 0xD1
local function hasCyrillic(s) return s:find("[\208\209][\128-\191]") ~= nil end

Locales = {}
dofile(ROOT .. "Scripts/Locales/eng.lua")
dofile(ROOT .. "Scripts/Locales/rus.lua")
local eng, rus = Locales.eng, Locales.rus

local function gameId(k)
	return k:find("^BOSS_") or k:find("^OBS_") or k:find("^INSTANCE_") or k:find("^SN_") or k:find("^MOBS_")
end

-- 1. обе локали
for k, v in pairs(rus) do
	if gameId(k) then
		check(eng[k] == nil, "game identifier duplicated in eng.lua: " .. k)
	else
		check(type(v) == "string", "translation key is not a string in rus.lua: " .. k)
		check(type(eng[k]) == "string", "no English translation: " .. k)
	end
end
for k, v in pairs(eng) do
	check(rus[k] ~= nil, "no Russian translation: " .. k)
	check(type(v) == "string" and not hasCyrillic(v), "eng.lua value is not English: " .. k)
	-- одинаковые плейсхолдеры формата в обеих локалях
	if type(v) == "string" and type(rus[k]) == "string" then
		local function spec(s)
			local t = {}
			for f in s:gsub("%%%%", ""):gmatch("%%[%d%.]*(%a)") do t[#t + 1] = f end
			return table.concat(t)
		end
		check(spec(v) == spec(rus[k]), "format placeholders differ between locales: " .. k)
	end
end

-- 2 и 3. код
local used, prefixes = {}, {}
for _, href in ipairs(files) do
	local src = read(ROOT .. href)
	local strings, code = lex(src)
	local isRus = href:find("Locales/rus.lua", 1, true) ~= nil
	if not isRus then
		for _, s in ipairs(strings) do
			check(not hasCyrillic(s.text),
				("Cyrillic in a string literal outside rus.lua: %s:%d \"%s\""):format(href, s.line, s.text))
		end
	end
	for k in code:gmatch("%f[%w_]L%.([%a_][%w_]*)") do used[k] = href end
	-- L["KEY"] и L["PREFIX_" .. x]: строки вырезаны лексером, берём из исходника
	for k in src:gmatch('%f[%w_]L%[%s*"([%w_]+)"%s*%]') do used[k] = href end
	-- открытый хвост допускаем только у ZONE_<id зоны>; CFG_* сверяются поимённо ниже
	for p in src:gmatch('%f[%w_]L%[%s*"([%w_]+)"%s*%.%.') do
		if p == "ZONE_" then prefixes[p] = true end
	end
	for t in code:gmatch("Locales%.rus%.([%a_][%w_]*)") do used[t] = href end
end
-- подписи настроек — только явные L.KEY (их видит общий проход выше)
for name in read(ROOT .. "Scripts/Globals.lua"):match('MBM_FLAG_ORDER", (%b{})'):gmatch('"(%u[%u_]*)"') do
	used["CFG_FLAG_" .. name] = "Scripts/Globals.lua"
end

for k, href in pairs(used) do
	check(rus[k] ~= nil, ("L.%s is used in %s but is not in the locales"):format(k, href))
end
local function needed(k)
	if used[k] then return true end
	for p in pairs(prefixes) do
		if k:sub(1, #p) == p then return true end
	end
	return false
end
for k in pairs(rus) do
	check(needed(k), "locale key nobody uses: " .. k)
end

if fails > 0 then
	print(("locale: %d failure(s)"):format(fails))
	os.exit(1)
end
local n = 0
for _ in pairs(eng) do n = n + 1 end
print(("LOCALE OK: %d translated keys in both locales, %d scripts free of inline Cyrillic."):format(n, #files))
