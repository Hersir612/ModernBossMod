-- SPDX-License-Identifier: GPL-3.0-or-later
-- Бюджеты горячих путей. Грузит аддон целиком (AddonDesc-порядок) поверх заглушки
-- движка, которая СЧИТАЕТ каждый вызов API и каждый метод виджета, прогоняет
-- сценарии и сверяет счёт с бюджетом. Мера — число вызовов в движок и записей
-- конфига: Lua-работа дешевле их на порядки (переход в C++ на каждый вызов).
--
--   luajit tests/perf.lua           сверка с бюджетом (так зовёт scripts/test.sh)
--   luajit tests/perf.lua --print   только таблица измерений
--
-- Превышение бюджета — провал. Заметный запас печатается подсказкой «опусти бюджет»:
-- бюджет должен стоять вплотную к измеренному, иначе он ничего не сторожит.
local PRINT_ONLY = arg and arg[1] == "--print"
local ADDON = "src/ModernBossMod"

------------------------------------------------------------------ счётчики
local api, widget, writes = {}, {}, 0
local function bump(t, name) t[name] = (t[name] or 0) + 1 end
local function total(t)
	local n = 0
	for _, v in pairs(t) do n = n + v end
	return n
end
local function resetCounters() api, widget, writes = {}, {}, 0 end

------------------------------------------------------------------ движок
local events, frames, absMs = {}, {}, 0
local delayed, delayedNext = {}, 0
local store = {}
local names, inCombat, dead = {}, {}, {}
local zone, battle, targetId = "Town", nil, nil
local roster = {}                 -- { {id=, name=ws}, ... } плоский список рейда
local buffDyn = {}

local function ws(s) return { ws = tostring(s) } end

-- Библиотека движка: считает каждый вызов по имени; неизвестная функция — пустышка.
local function lib(libName, impl)
	local cache = {}
	return setmetatable({}, { __index = function(_, fn)
		local f = cache[fn]
		if not f then
			local body = impl[fn]
			local name = libName .. "." .. fn
			f = function(...)
				bump(api, name)
				if body then return body(...) end
			end
			cache[fn] = f
		end
		return f
	end })
end

function Global(name, value) _G[name] = value end

common = lib("common", {
	GetLocalization = function() return "rus" end,
	GetAbsTimeMs = function() return absMs end,
	GetIntIdFromResource = function(resource) return resource.intId end,
	RegisterEventHandler = function(fn, ev) events[ev] = events[ev] or {}; table.insert(events[ev], fn) end,
	RegisterFrameHandler = function(fn) frames[#frames + 1] = fn end,
	UnRegisterFrameHandler = function() frames = {} end,
	DelayedCall = function(ms, fn, ...)
		delayedNext = delayedNext + 1
		delayed[delayedNext] = { ends = absMs + ms, fn = fn, args = { ... }, argn = select("#", ...) }
		return delayedNext
	end,
	CancelDelayedCall = function(ref)
		if delayed[ref] then delayed[ref] = nil; return true end
		return false
	end,
	IsSoundEnabled = function() return false end,
})
userMods = lib("userMods", {
	GetGlobalConfigSection = function(n) return store[n] end,
	SetGlobalConfigSection = function(n, t) store[n] = t; writes = writes + 1 end,
	ToWString = function(s) return ws(s) end,
	FromWString = function(w) if type(w) == "table" then return w.ws end return tostring(w) end,
})
function apitype(v) if type(v) == "table" and v.ws ~= nil then return "WString" end return type(v) end
avatar = lib("avatar", {
	GetId = function() return 1 end,
	IsExist = function() return true end,
	GetTarget = function() return targetId end,
})
object = lib("object", {
	GetName = function(id) return ws(names[id] or ("Игрок" .. tostring(id))) end,
	IsExist = function(id) return id ~= nil end,
	IsDead = function(id) return dead[id] or false end,
	IsInCombat = function(id) return inCombat[id] or false end,
	IsMob = function(id) return names[id] ~= nil end,
	GetHealthInfo = function() return { valuePercents = 80 } end,
	GetBuffs = function() return {} end,
	GetBuffsInfo = function() return {} end,
	IsValidBuff = function() return true end,
	GetBuffInfo = function() return { name = ws("?"), texture = {}, buffId = {} } end,
	GetBuffTooltipInfo = function() return { description = ws("Описание способности") } end,
	GetBuffDynamicInfo = function(buffId) return buffDyn[buffId] or { stackCount = 1, durationMs = 8000, remainingMs = 8000 } end,
	GetDistance = function(id) return (id % 5) * 3 end,
})
unit = lib("unit", {
	GetMobActionProgress = function() return nil end,
	IsPlayer = function(id) return names[id] == nil end,
})
cartographer = lib("cartographer", {
	GetCurrentZoneInfo = function() return { sysZoneName = zone } end,
})
matchMaking = lib("matchMaking", {
	GetCurrentBattleInfo = function() return battle end,
})
raid = lib("raid", {
	IsExist = function() return #roster > 0 end,
	GetMembers = function()
		local groups = {}
		for i, m in ipairs(roster) do
			local g = math.floor((i - 1) / 6) + 1
			groups[g] = groups[g] or {}
			table.insert(groups[g], m)
		end
		return groups
	end,
})
group = lib("group", { IsExist = function() return false end })
spellLib = lib("spellLib", { GetIcon = function() return {} end })
itemLib = lib("itemLib", {})
mission = lib("mission", {})

-- Виджет: каждый метод считается по имени; дети и клоны — такие же виджеты.
local function newWidget()
	local w, kids = {}, {}
	local place = { posX = 0, posY = 0, sizeX = 220, sizeY = 20, highPosX = 0, highPosY = 0 }
	local impl = {
		GetChildChecked = function(_, name)
			local k = kids[name]
			if not k then k = newWidget(); kids[name] = k end
			return k
		end,
		-- AceGUI-хост перф-сценариям не нужен: окно настроек в них не открывается
		GetChildUnchecked = function() return nil end,
		GetWidgetDesc = function() return {} end,
		CreateChildByDesc = function() return newWidget() end,
		IsValid = function() return true end,
		IsVisible = function() return false end,
		GetPlacementPlain = function()
			local c = {}
			for k, v in pairs(place) do c[k] = v end
			return c
		end,
		SetPlacementPlain = function(_, p) place = p end,
	}
	local cache = {}
	return setmetatable(w, { __index = function(_, method)
		local f = cache[method]
		if not f then
			local body = impl[method]
			f = function(...)
				bump(widget, method)
				if body then return body(...) end
			end
			cache[method] = f
		end
		return f
	end })
end
mainForm = newWidget()

local function fire(ev, p)
	for _, fn in ipairs(events[ev] or {}) do fn(p) end
end
-- Один кадр: созревшие DelayedCall, затем обработчик кадра (elapsedMs, timeMs).
local function frame(ms)
	absMs = absMs + ms
	local due, n = {}, 0
	for ref, d in pairs(delayed) do
		if d.ends <= absMs then n = n + 1; due[n] = ref end
	end
	for i = 1, n do
		local d = delayed[due[i]]
		if d then delayed[due[i]] = nil; d.fn(unpack(d.args, 1, d.argn)) end
	end
	for i = 1, #frames do
		local fn = frames[i]
		if fn then fn(ms, absMs) end
	end
end
-- Секунда игры на 60 кадрах/с + EVENT_SECOND_TIMER; perSecond(кадр) — события сценария.
local FRAME_MS = 1000 / 60
local function seconds(n, perFrame)
	for s = 1, n do
		for f = 1, 60 do
			if perFrame then perFrame(s, f) end
			frame(FRAME_MS)
		end
		fire("EVENT_SECOND_TIMER")
	end
end

------------------------------------------------------------------ загрузка
local function readfile(path)
	local fh = assert(io.open(path, "r")); local s = fh:read("*a"); fh:close(); return s
end
for href in readfile(ADDON .. "/AddonDesc.(UIAddon).xdb"):gmatch('Item%s+href="(Scripts/[^"]+%.lua)"') do
	assert(loadfile(ADDON .. "/" .. href))()
end
fire("EVENT_SECOND_TIMER")   -- AceAddon: OnInitialize (Init) + OnEnable
assert(settings and settings.enabled, "addon did not initialise")

local function setZone(z, b)
	zone, battle = z, b
	fire("EVENT_AVATAR_ZONE_CHANGED", {})
	-- Один отложенный запрос карты относится к переходу. Сразу после
	-- него остаются прежние 10 секунд простоя с нулевым бюджетом.
	resetCounters()
	frame(1000)
	assert(api["cartographer.GetCurrentZoneInfo"] == 1 and total(api) <= 4 and total(widget) == 0 and writes == 0,
		"one bounded zone recheck")
end
local function setRoster(n)
	roster = {}
	for i = 1, n do roster[i] = { id = 100 + i, name = ws("Игрок" .. i) } end
end

------------------------------------------------------------------ сценарии
local results, order = {}, {}
local function scenario(name, body)
	resetCounters()
	body()
	results[name] = { api = total(api), widget = total(widget), writes = writes, byApi = api, byWidget = widget }
	order[#order + 1] = name
end

-- поток «чужих» событий рейдового боя: баффы на игроках и касты посторонних мобов
local FOREIGN_BUFFS = { "Благословение", "Регенерация", "Кровотечение", "Замедление", "Аура" }
local function foreignBuff(i)
	local m = roster[(i % #roster) + 1]
	fire("EVENT_OBJECT_BUFF_ADDED", { objectId = m and m.id or 1, buffId = 5000 + i,
		sysName = "Foreign" .. (i % #FOREIGN_BUFFS), buffName = ws(FOREIGN_BUFFS[(i % #FOREIGN_BUFFS) + 1]) })
end

scenario("S1 город, простой 10 с", function()
	setZone("Town", nil)
	resetCounters()
	seconds(10)
end)

scenario("S2 город, 10 с чужих боёв рядом", function()
	-- без модулей: 5 кастов мобов и 3 смены боя в секунду вокруг
	names[900] = "Волк"
	seconds(10, function(_, f)
		if f % 12 == 0 then
			fire("EVENT_MOB_ACTION_PROGRESS_START", { id = 900 + f, name = ws("Укус"), duration = 1500, progress = 0 })
			fire("EVENT_MOB_ACTION_PROGRESS_FINISH", { id = 900 + f })
		end
		if f % 20 == 0 then
			fire("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 900, inCombat = (f % 40 == 0) })
		end
	end)
end)

scenario("S3 Обсерватория, простой 10 с (13 модулей)", function()
	setRoster(24)
	setZone("ZonesMapUnknown", { name = ws(L.INSTANCE_OBSERVATORY) })
	assert(#MBM_enabledModules == 13, "Observatory modules did not enable: " .. #MBM_enabledModules)
	resetCounters()
	seconds(10)
end)

scenario("S4 бой 60 с: рейд 24, босс в цели, 20 баффов/с", function()
	local BOSS = 700
	names[BOSS] = L.BOSS_KANAAN
	inCombat[BOSS] = true
	targetId = BOSS
	fire("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = BOSS, inCombat = true })
	local kanaan = MBM_bossModules[L.BOSS_KANAAN]
	assert(kanaan and kanaan.engaged, "Kanaan did not engage")
	-- имена кастов и баффов самого босса — те, что знает модуль
	local casts, i = {}, 0
	for _, disp in pairs(kanaan.spellNames) do casts[#casts + 1] = disp end
	table.sort(casts)
	seconds(60, function(s, f)
		i = i + 1
		if f % 3 == 0 then foreignBuff(i) end                       -- 20 чужих баффов/с
		if f == 1 and s % 4 == 0 then                                -- каст босса раз в 4 с
			local index = (s / 4) % #casts + 1
			fire("EVENT_MOB_ACTION_PROGRESS_START", { id = BOSS, name = ws(casts[index]), duration = 3000, progress = 0,
				spellId = { intId = 1000 + index } })
		end
		if f == 30 and s % 4 == 0 then fire("EVENT_MOB_ACTION_PROGRESS_FINISH", { id = BOSS }) end
		if f == 10 and s % 6 == 0 then                               -- дебафф босса на игроке раз в 6 с
			local index = (s / 6) % #casts + 1
			fire("EVENT_OBJECT_BUFF_ADDED", { objectId = roster[(s % 24) + 1].id, casterId = BOSS, buffId = 8000 + s,
				sysName = "BossDebuff", buffName = ws(casts[index]), resourceId = { intId = 2000 + index } })
		end
		if f == 1 and s % 5 == 0 then                                -- постоянно несколько таймеров
			mbmStartBar(kanaan, "perf" .. (s % 6), 20, "Таймер " .. (s % 6), nil, true)
		end
	end)
	dead[BOSS] = true; inCombat[BOSS] = nil
	fire("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = BOSS, inCombat = false })
	assert(not kanaan.engaged, "Kanaan did not end")
	dead[BOSS] = nil; targetId = nil
	mbmStopAllBars(nil)
end)

scenario("S5 радар близости открыт 10 с, рейд 24", function()
	seconds(1)   -- дать сообщению о победе погаснуть
	resetCounters()
	mbmOpenProximity(nil, nil, 8, true)
	seconds(10)
	mbmCloseProximity(nil)
end)

scenario("S6 правый клик по зоне: все способности Обсерватории", function()
	local n = 0
	for _, mod in ipairs(MBM_enabledModules) do
		for _, key in ipairs(mod.options or {}) do
			mod:SetFlags(key, 0); n = n + 1
		end
	end
	assert(n > 50, "few abilities toggled: " .. n)
	seconds(2)
	for _, mod in ipairs(MBM_enabledModules) do
		for _, key in ipairs(mod.options or {}) do mod:SetFlags(key, mod:DefaultFlags(key)) end
	end
	seconds(2)
end)

------------------------------------------------------------------ бюджеты
scenario("S7 город после выхода из рейда", function()
	setZone("Town", nil)
	resetCounters()
	assert(next(MBM_modulesByMob) == nil, "the mob index still contains disabled modules")
	fire("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 700, inCombat = true })
	fire("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 900, inCombat = true })
	assert(not api["object.GetName"] and not api["common.EnablePersonalEvent"],
		"combat events in town queried names or acquired boss claims")
	seconds(10)
end)

-- { вызовы API, вызовы виджетов, записи конфига } — потолок на весь сценарий.
-- LibAce 2.2.2. Пустые очереди AceAddon больше не опрашивают аватар.
-- После 15 прогонов S4 стабильно даёт 3724 вызова при прежнем лимите 4200.
local BUDGET = {
	["S1 город, простой 10 с"]                                   = { api = 0,    widget = 0,    writes = 0 },
	["S2 город, 10 с чужих боёв рядом"]                           = { api = 0,    widget = 0,    writes = 0 },
	["S3 Обсерватория, простой 10 с (13 модулей)"]                = { api = 0,    widget = 0,    writes = 0 },
	["S4 бой 60 с: рейд 24, босс в цели, 20 баффов/с"]            = { api = 3724, widget = 1870, writes = 5 },
	["S5 радар близости открыт 10 с, рейд 24"]                    = { api = 2541, widget = 10,   writes = 0 },
	["S6 правый клик по зоне: все способности Обсерватории"]      = { api = 3,    widget = 0,    writes = 2 },
	["S7 город после выхода из рейда"]                           = { api = 0,    widget = 0,    writes = 0 },
}
-- Веха «настройки как в BigWigs» добавила сообщениям стопку и затухание: S4 по
-- виджетам 1847 -> 2017 (расстановка строк, PlayFadeEffect), S5 5 -> 10 (догорают
-- сообщения предыдущего боя).
-- Для масштаба — те же сценарии до вехи оптимизации (ветка на 1da7f92):
--   S1 1313 / 0 / 0     S2 1411 / 0 / 0      S3 1320 / 0 / 0
--   S4 17437 / 3120 / 8 S5 9041 / 203 / 0    S6 530 / 0 / 2
-- (а до отложенной записи конфига S6 давал по записи на каждую способность).
-- Тик MBM и колесо AceTimer используют timeMs. Цель читается на входе в бой
-- и при смене цели, поэтому в S4 нет потиковых вызовов avatar.GetTarget.

local function top(t, n)
	local list = {}
	for k, v in pairs(t) do list[#list + 1] = { k, v } end
	table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
	local out = {}
	for i = 1, math.min(n, #list) do out[i] = list[i][1] .. "=" .. list[i][2] end
	return table.concat(out, "  ")
end

local fails = 0
print(("%-58s %8s %8s %7s"):format("сценарий", "API", "виджеты", "записи"))
for _, name in ipairs(order) do
	local r, b = results[name], BUDGET[name]
	print(("%-58s %8d %8d %7d"):format(name, r.api, r.widget, r.writes))
	if PRINT_ONLY then
		print("    API:     " .. top(r.byApi, 6))
		print("    виджеты: " .. top(r.byWidget, 6))
	else
		for _, f in ipairs({ "api", "widget", "writes" }) do
			if r[f] > b[f] then
				fails = fails + 1
				print(("  FAIL: %s — %s %d > бюджет %d"):format(name, f, r[f], b[f]))
				print("    " .. top(f == "widget" and r.byWidget or r.byApi, 6))
			elseif b[f] > 20 and r[f] < b[f] * 0.8 then
				print(("  запас: %s %d при бюджете %d — опусти бюджет"):format(f, r[f], b[f]))
			end
		end
	end
end
if fails > 0 then
	print(("perf: %d budget(s) exceeded"):format(fails))
	os.exit(1)
end
if not PRINT_ONLY then print("PERF OK: every scenario within its budget.") end
