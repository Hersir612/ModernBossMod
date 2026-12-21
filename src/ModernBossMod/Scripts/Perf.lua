-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Perf.lua — /mbm perf: счётчики горячих путей по секундам (кольцо на минуту).
-- Выключено — стоит одну проверку на nil в каждой точке счёта:
--     local b = mbmPerfB  if b then b.buffEv = b.buffEv + 1 end
-- Включено — ни вызова в движок, ни выделения памяти в точке счёта. Смысл чисел —
-- сколько раз аддон ходил в движок: это и есть цена (см. tests/perf.lua, там же
-- бюджеты по сценариям).
--------------------------------------------------------------------------------

local RING = 60
-- порядок = порядок столбцов дампа
local FIELDS = {
	"frames",    -- кадров пришло в OnFrame (0 = тик спит)
	"ticks",     -- тиков рендера / опроса
	"castEv",    -- событий старта каста мобов
	"castHit",   -- из них разослано модулям
	"buffEv",    -- событий баффов (ADDED / REMOVED / CHANGED)
	"buffHit",   -- из них с именем способности какого-то модуля
	"combatEv",  -- смен боевого статуса, дошедших до запроса имени
	"poll",      -- опросов unit.GetMobActionProgress
	"barText",   -- записей текста времени полос
	"relayout",  -- полос, реально переставленных раскладкой
	"dist",      -- замеров object.GetDistance (радар)
	"dirty",     -- пометок «настройки изменены» (сама запись — раз в секунду)
}

local ring, head, filled = {}, 0, 0

local function newBucket()
	local b = {}
	for i = 1, #FIELDS do b[FIELDS[i]] = 0 end
	return b
end

function mbmPerfIsOn() return mbmPerfB ~= nil end

function mbmPerfSet(on)
	if on then
		if not mbmPerfB then
			ring, head, filled = {}, 0, 0
			mbmPerfB = newBucket()
		end
	else
		mbmPerfB = nil
	end
end

--- Закрыть секунду. Зовётся из EVENT_SECOND_TIMER (роутер), не из кадра.
function mbmPerfSecond()
	local b = mbmPerfB
	if not b then return end
	head = head % RING + 1
	ring[head] = b
	if filled < RING then filled = filled + 1 end
	mbmPerfB = newBucket()
end

--- Сумма за последние n секунд (по умолчанию — всё кольцо). Возвращает таблицу сумм и
--- число учтённых секунд.
function mbmPerfSum(n)
	local take = math.min(n or RING, filled)
	local sum = newBucket()
	for i = 0, take - 1 do
		local b = ring[(head - 1 - i) % RING + 1]
		if b then
			for f = 1, #FIELDS do
				local name = FIELDS[f]
				sum[name] = sum[name] + b[name]
			end
		end
	end
	return sum, take
end

--- Дамп в mods.txt: строка на секунду + итог. Зовётся из слэш-команды (событие:
--- common.Log* здесь разрешён). Возвращает число выведенных секунд.
function mbmPerfDump(n)
	local sum, take = mbmPerfSum(n)
	common.LogInfo("ModernBossMod", "[perf] " .. table.concat(FIELDS, " "))
	for i = take - 1, 0, -1 do
		local b = ring[(head - 1 - i) % RING + 1]
		if b then
			local row = {}
			for f = 1, #FIELDS do row[f] = tostring(b[FIELDS[f]]) end
			common.LogInfo("ModernBossMod", "[perf] " .. table.concat(row, " "))
		end
	end
	local row = {}
	for f = 1, #FIELDS do row[f] = FIELDS[f] .. "=" .. tostring(sum[FIELDS[f]]) end
	common.LogInfo("ModernBossMod", ("[perf] total %ds: %s"):format(take, table.concat(row, " ")))
	return take, sum
end
