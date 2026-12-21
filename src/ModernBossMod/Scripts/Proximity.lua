-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Proximity.lua — плагин «близость» (аналог BigWigs Proximity).
-- Считает дистанцию аватар↔члены группы/рейда через object.GetDistance и
-- показывает, кто в радиусе range метров. Два режима:
--   reverse=false (STACK) — собраться вместе: подсвечивает, КТО уже рядом.
--   reverse=true  (SPREAD) — разойтись: КРАСНЫЙ, если рядом есть кто-то кроме меня.
-- В Allods нет глобальных координат механик — меряем только от себя (как радар).
--------------------------------------------------------------------------------

-- Состояние единственного активного дисплея (одновременно один, как в BigWigs).
MBM_proximity = { open = false }

--- Плоский список членов группы/рейда: { {id=ObjectId, name=string}, ... }.
-- id может быть nil (игрок в другой зоне/оффлайн) — такие пропускаем при замере.
function mbmIterMembers(idsOnly)
	local out = {}
	if raid.IsExist() then
		local groups = raid.GetMembers()   -- вне рейда кинул бы, но мы за IsExist-гейтом
		if type(groups) == "table" then
			for _, grp in ipairs(groups) do
				if type(grp) == "table" then
					for _, m in ipairs(grp) do
							out[#out + 1] = { id = m.id, name = not idsOnly and FromWS(m.name) or nil }
					end
				end
			end
		end
	elseif group.IsExist() then
		local members = group.GetMembers()
		if type(members) == "table" then
			for _, m in ipairs(members) do
				out[#out + 1] = { id = m.id, name = not idsOnly and FromWS(m.name) or nil }
			end
		end
	end
	return out
end

--------------------------------------------------------------------------------
-- Открыть / закрыть (зовёт BossPrototype)
--------------------------------------------------------------------------------

--- Открыть дисплей близости. range — радиус (м); reverse — режим «разойтись».
function mbmOpenProximity(module, key, range, reverse)
	if not (settings and settings.enabled and settings.proximityOn) then return end
	MBM_proximity.open    = true
	MBM_proximity.module  = module
	MBM_proximity.key     = key
	MBM_proximity.range   = range or 5
	MBM_proximity.reverse = reverse and true or false
	if wtProximityFrame then wtProximityFrame:Show(true) end
	mbmProximityReset()
	mbmWakeFrame()   -- радар перерисовывает тик
end

--- Закрыть дисплей. Если module задан — закрывает только если он владелец.
function mbmCloseProximity(module)
	if module and MBM_proximity.module ~= module then return end
	MBM_proximity.open = false
	if wtProximityFrame then wtProximityFrame:Show(false) end
end

--------------------------------------------------------------------------------
-- Рендер (каждый тик из OnFrame)
--------------------------------------------------------------------------------

-- Фон рамки: надёжный канал цвета (SetBackgroundColor работает с числами,
-- в отличие от SetClassVal "color", который зависит от class-тега в формате).
local BG_DANGER = { r = 0.70, g = 0.10, b = 0.10, a = 0.80 } -- тревога (красный)
local BG_OK     = { r = 0.10, g = 0.45, b = 0.15, a = 0.65 } -- норма (зелёный)
local BG_IDLE   = { r = 0.05, g = 0.05, b = 0.05, a = 0.55 } -- нейтрально

-- Состав и свой id кэшируются: список рейда — это 2 вызова движка и 24 перевода имён
-- из WString, а меняется он раз в минуты. Дистанции меряем 5 раз в секунду, текст и
-- фон пишем в виджет только когда они изменились.
local ROSTER_MS, MEASURE_MS = 2000, 200
local rosterCache, rosterAtMs, myIdCache = nil, 0, nil
local measuredAtMs = 0
local shownText, shownBg = nil, nil
local near = {}   -- имена тех, кто в радиусе (кроме меня); одна таблица на все замеры

function mbmProximityReset()
	rosterCache, measuredAtMs, shownText, shownBg = nil, 0, nil, nil
end

function mbmRenderProximity(nowMs)
	if not MBM_proximity.open then return end
	if not wtProximityText then return end
	if nowMs - measuredAtMs < MEASURE_MS and nowMs >= measuredAtMs then return end
	measuredAtMs = nowMs

	if not rosterCache or nowMs - rosterAtMs >= ROSTER_MS then
		rosterCache, rosterAtMs = mbmIterMembers(), nowMs
		myIdCache = avatar.IsExist() and avatar.GetId() or nil
	end
	local myId  = myIdCache
	local range = MBM_proximity.range or 5
	for i = #near, 1, -1 do near[i] = nil end

	local pb = mbmPerfB
	local members = rosterCache
	for i = 1, #members do
		local m = members[i]
		-- IsExist-гейт: id из рейд-листа мог протухнуть (вышел из зоны видимости),
		-- а GetDistance требует валидный объект
		if m.id and m.id ~= myId and object.IsExist(m.id) then
			local d = object.GetDistance(m.id, true) -- 2D, метры; nil если не вычислить
			if pb then pb.dist = pb.dist + 1 end
			if d and d <= range then near[#near + 1] = m.name end
		end
	end

	-- заголовок: режим + радиус; тело: список ближних; bg: тревога/норма
	local head = string.format("%s %dm", MBM_proximity.reverse and L.PROX_SPREAD or L.PROX_STACK, range)
	local body, bg
	if MBM_proximity.reverse then
		-- разойтись: рядом НЕ должно быть никого -> красный, если есть
		if #near > 0 then body, bg = table.concat(near, ", "), BG_DANGER
		else              body, bg = L.PROX_CLEAR, BG_OK end
	else
		-- собраться: показываем, кто уже рядом (и сколько)
		if #near > 0 then body, bg = tostring(#near) .. ": " .. table.concat(near, ", "), BG_OK
		else              body, bg = L.PROX_NONE, BG_IDLE end
	end

	local text = head .. "\n" .. body
	if text ~= shownText then
		shownText = text
		wtProximityText:SetVal("text", ToWS(text))
	end
	if bg ~= shownBg then
		shownBg = bg
		if wtProximityFrame then wtProximityFrame:SetBackgroundColor(bg) end
	end
end
