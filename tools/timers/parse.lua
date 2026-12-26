-- SPDX-License-Identifier: GPL-3.0-or-later
-- Разбор записи боя (/mbm rec on) из mods.txt: кандидаты в mod.timers.
--
--   luajit tools/timers/parse.lua mods.txt [ещё.txt ...]
--   luajit tools/timers/parse.lua --scan старый_скан.txt ...
--
-- По каждому модулю и сложности, по каждой способности: когда она пришла первый раз
-- (от начала стадии) и через сколько повторялась в её пределах. «Оценка» — то же правило, что в
-- аддоне (Scripts/Timers.lua): наименьшее значение, подтверждённое вторым рядом.
-- Интервал каста считается между кастами одного моба, баффа — по ключу (волна меток
-- на нескольких игроках за 2 с — одно применение). Бафф рядом с кастом того же
-- ключа считается его эхом в пределах одной стадии.
--
-- --scan: старые логи /mbm scan. В них каждое имя записано раз за сессию, а время —
-- секунда слива очереди: получается только грубое «первое появление после ENGAGE».

local MERGE_MS = 2000

local function estimate(list)
	if #list < 2 then return nil end
	local s = {}
	for i = 1, #list do s[i] = list[i] end
	table.sort(s)
	for i = 1, #s - 1 do
		local tol = math.max(1, s[i] * 0.15)
		if s[i + 1] - s[i] <= tol then return s[i] end
	end
	return nil
end

local function median(list)
	if #list == 0 then return nil end
	local s = {}
	for i = 1, #list do s[i] = list[i] end
	table.sort(s)
	local n = #s
	if n % 2 == 1 then return s[(n + 1) / 2] end
	return (s[n / 2] + s[n / 2 + 1]) / 2
end

local function fmtNum(value)
	if not value then return "-" end
	local formatted = string.format("%.3f", value)
	return (formatted:gsub("0+$", ""):gsub("%.$", ".0"))
end

local function fmtList(list)
	if #list == 0 then return "-" end
	local parts = {}
	for i = 1, #list do parts[i] = fmtNum(list[i]) end
	return table.concat(parts, " ")
end

-- Полезная часть строки лога: после префикса движка `[ЧЧ:ММ:СС][UserAddon/ModernBossMod…]Info: `.
-- Возвращает текст и секунды суток из префикса (для --scan).
local function payload(line)
	line = line:gsub("\r$", "")
	local h, m, s, rest = line:match("^%[(%d+):(%d+):(%d+)%]%[[^%]]*ModernBossMod[^%]]*%]%a+: (.*)$")
	if rest then return rest, h * 3600 + m * 60 + s end
	if line:find("^REC ") or line:find("^TIMERS ") then return line, nil end   -- уже срезано фильтром
	return nil
end

local function sortedKeys(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys)
	return keys
end

------------------------------------------------------------------ запись боя (REC)

local stats = {}   -- module / difficulty -> fight counts and ability rows
local fights = {}
local legacyMod

local function rowId(event)
	return table.concat({ event.key, event.source, event.who or "", event.key == "-" and event.name or "" }, "\1")
end

local function newPhase(stage, at, order)
	return { stage = stage, at = at, order = order, last = {}, first = {}, casts = {} }
end

local function phaseOf(fight, event)
	for i = #fight.phases, 1, -1 do
		local phase = fight.phases[i]
		if event.at > phase.at or (event.at == phase.at and event.order > phase.order) then return phase end
	end
end

local function isCastEcho(event, phase)
	if event.source == "cast" then return false end
	local casts = phase.casts[event.key]
	if not casts then return false end
	local index = casts.next or 1
	while casts[index] and event.at - casts[index] >= MERGE_MS do index = index + 1 end
	casts.next = index
	return casts[index] and casts[index] - event.at < MERGE_MS
end

local function summarize(fight, group)
	table.sort(fight.events, function(a, b)
		if a.at == b.at then return a.order < b.order end
		return a.at < b.at
	end)
	if fight.bossAt then fight.phases[1].at, fight.phases[1].order = fight.bossAt, fight.bossOrder end
	-- Index casts before looking for echoes: a buff can be logged before the matching cast.
	for _, event in ipairs(fight.events) do
		local phase = phaseOf(fight, event)
		event.phase = phase
		if phase and event.source == "cast" and event.key ~= "-" then
			local casts = phase.casts[event.key]
			if not casts then casts = {}; phase.casts[event.key] = casts end
			casts[#casts + 1] = event.at
		end
	end
	local seenRows = {}
	for _, event in ipairs(fight.events) do
		local phase = event.phase
		if phase and phase.stage > 0 and not isCastEcho(event, phase) then
			local id = rowId(event)
			local last = phase.last[id]
			if not last then last = {}; phase.last[id] = last end
			local previous = last[event.track]
			local merge = event.rid == "740132083" and 4000 or MERGE_MS
			if not previous or event.at - previous >= merge then
				last[event.track] = event.at
				local row = group.rows[id]
				if not row then
					row = { key = event.key, source = event.source, who = event.who, name = event.name,
						uses = 0, fights = 0, phases = {} }
					group.rows[id] = row
				end
				row.uses = row.uses + 1
				if not seenRows[id] then row.fights = row.fights + 1; seenRows[id] = true end
				local stage = phase.stage
				local dst = row.phases[stage]
				if not dst then dst = { firsts = {}, ints = {} }; row.phases[stage] = dst end
				if previous then
					dst.ints[#dst.ints + 1] = (event.at - previous) / 1000
				elseif not fight.partial and not phase.first[id] and (stage ~= 1 or (fight.bossAt and not fight.latePull)) then
					phase.first[id] = true
					dst.firsts[#dst.firsts + 1] = (event.at - phase.at) / 1000
				end
			end
		end
	end
end

local function closeFight(mod, how, diff)
	local fight = fights[mod]
	if not fight then return end
	diff = diff or fight.diff or "?"
	if diff == "?" and fight.citadel then diff = "HARD" end
	local gid = mod .. " / " .. diff
	local group = stats[gid]
	if not group then group = { fights = 0, wins = 0, rows = {} }; stats[gid] = group end
	group.fights = group.fights + 1
	if how == "WIN" then group.wins = group.wins + 1 end
	summarize(fight, group)
	fights[mod] = nil
	if legacyMod == mod then legacyMod = nil end
end

local function recLine(text, order)
	local t, tag, rest = text:match("^REC (%-?[%d%.]+) (%u+) ?(.*)$")
	t = tonumber(t)
	if not t then return end
	t = math.floor(t * 1000 + 0.5)
	local mod = rest:match(' mod="([^"]*)"$') or rest:match('^mod="([^"]*)"')
		or (tag == "X" and rest:match('^%u+ mod="([^"]*)"')) or legacyMod
	if tag == "E" then
		mod = mod or "?"
		closeFight(mod, "CUT")
		local bossAt = rest:find("boss=1", 1, true) and t or nil
		fights[mod] = { diff = rest:match("diff=(%S+)"), bossAt = bossAt, bossOrder = order, events = {},
			partial = rest:find("partial=1", 1, true),
			legacy = not rest:find("diffSource=", 1, true) and not rest:find("stage=", 1, true),
			citadel = rest:match('zone="Raid_11_0_Citadel_Segment_0[2-5]"') or rest:find('zone="Цитадель Нихаза"', 1, true),
			phases = { newPhase(tonumber(rest:match("stage=(%d+)")) or 1, t, order) } }
		legacyMod = mod
		return
	end
	local fight = mod and fights[mod]
	if not fight then return end
	if tag == "BOSS" then
		fight.partial = fight.partial or rest:find("partial=1", 1, true)
		if not fight.bossAt then fight.bossAt, fight.bossOrder = t, order end
		fight.diff = rest:match("diff=(%S+)") or fight.diff
	elseif tag == "H" and fight.legacy and mod == "Иранох" and fight.bossAt and fight.latePull == nil then
		-- Старый REC не отмечал позднее обнаружение. Учитываем только
		-- первый замер в начале боя. Тайминги от смены фаз остаются точными.
		local hp = tonumber(rest:match("^(%d+)"))
		if hp then fight.latePull = t - fight.bossAt <= 250 and hp <= 98 end
	elseif tag == "S" then
		local stage = tonumber(rest:match("^(%d+)"))
		if stage then fight.phases[#fight.phases + 1] = newPhase(stage, t, order) end
	elseif tag == "X" then
		closeFight(mod, rest:match("^(%u+)"), rest:match("diff=(%S+)"))
	elseif tag == "C" or tag == "B" then
		local event
		if tag == "C" then
			local key, id, who, name = rest:match('^key=(%S+) id=(%S+) dur=%S+ who="([^"]*)" name="([^"]*)"')
			if key then
				event = { key = key, source = "cast", who = who, name = name, track = id }
			end
		else
			local key, on, name = rest:match('^key=(%S+) id=%S+ on=(%S+) dur=%S+ name="([^"]*)"')
			if key and key ~= "-" then event = { key = key, source = "buff:" .. on, name = name, track = key } end
		end
		if event then
			event.at, event.order, event.rid = t, order, rest:match("rid=(%d+)")
			fight.events[#fight.events + 1] = event
		end
	end
end

local function reportRec()
	for _, gid in ipairs(sortedKeys(stats)) do
		local group = stats[gid]
		print(string.format("\n== %s — боёв: %d, побед: %d", gid, group.fights, group.wins))
		local rows = {}
		for _, row in pairs(group.rows) do rows[#rows + 1] = row end
		table.sort(rows, function(a, b)
			if (a.key == "-") ~= (b.key == "-") then return b.key == "-" end
			if a.key ~= b.key then return a.key < b.key end
			if a.source ~= b.source then return a.source < b.source end
			if a.who ~= b.who then return (a.who or "") < (b.who or "") end
			return a.name < b.name
		end)
		for _, row in ipairs(rows) do
			print(string.format('  %s  [%s]  "%s"%s — применений %d в %d боях', row.key, row.source, row.name,
				row.who and (" · " .. row.who) or "", row.uses, row.fights))
			for _, stage in ipairs(sortedKeys(row.phases)) do
				local data = row.phases[stage]
				print(string.format("      стадия %d, первое: оценка %s | %s", stage,
					fmtNum(estimate(data.firsts)), fmtList(data.firsts)))
				if #data.ints > 0 then
					table.sort(data.ints)
					print(string.format("      стадия %d, повторы: оценка %s, медиана %s, мин %s, макс %s | %s", stage,
						fmtNum(estimate(data.ints)), fmtNum(median(data.ints)), fmtNum(data.ints[1]),
						fmtNum(data.ints[#data.ints]), fmtList(data.ints)))
				end
			end
		end
	end
end

------------------------------------------------------------------ старый скан (--scan)

local scanStats = {}   -- босс -> имя способности -> { смещения }
local KAST, BAFF = "КАСТ", "БАФФ"

local function scanFile(path)
	local boss, t0 = nil, nil
	for line in io.lines(path) do
		local text, sec = payload(line)
		if text and sec then
			local who = text:match("^(.-) ENGAGE %d+")
			if who then
				boss, t0 = who, sec
			elseif text:find(" WIN$") or text:find(" WIPE$") then
				boss = nil
			elseif boss then
				local kind, name = text:match('^(%S+) .- :: name="([^"]*)"')
				if kind == KAST or kind == BAFF then
					local dt = sec - t0
					if dt < 0 then dt = dt + 86400 end
					local byName = scanStats[boss]
					if not byName then byName = {}; scanStats[boss] = byName end
					local id = (kind == KAST and "1cast " or "2buff ") .. name   -- касты первыми
					byName[id] = byName[id] or {}
					table.insert(byName[id], dt)
				end
			end
		end
	end
end

local function reportScan()
	for _, boss in ipairs(sortedKeys(scanStats)) do
		print("\n== " .. boss .. " — первое появление после ENGAGE, с (±2 с)")
		for _, id in ipairs(sortedKeys(scanStats[boss])) do
			local list = scanStats[boss][id]
			table.sort(list)
			print(string.format("  %-44s оценка %s | %s", id:sub(2), fmtNum(estimate(list)), fmtList(list)))
		end
	end
end

------------------------------------------------------------------ вход

local files, scanMode = {}, false
for i = 1, #arg do
	if arg[i] == "--scan" then scanMode = true else files[#files + 1] = arg[i] end
end
if #files == 0 then
	io.stderr:write("usage: luajit tools/timers/parse.lua [--scan] mods.txt [...]\n")
	os.exit(2)
end

for _, path in ipairs(files) do
	if scanMode then
		scanFile(path)
	else
		local order = 0
		for line in io.lines(path) do
			order = order + 1
			local text = payload(line)
			if text then recLine(text, order) end
		end
		for mod in pairs(fights) do closeFight(mod, "CUT") end   -- лог оборван посреди боя
	end
end
if scanMode then reportScan() else reportRec() end
