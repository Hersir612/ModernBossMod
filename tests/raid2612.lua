-- SPDX-License-Identifier: GPL-3.0-or-later
-- Reduced traces from mods_2612.txt, plus recovery and wrong-owner cases.
return function(ok, bars, live)
	local boss, me, ally, phantom = 7101, 42, 43, 7102
	local zoneInfo, mapInfo, battleInfo = cartographer.GetCurrentZoneInfo, cartographer.GetZonesMapInfo, matchMaking.GetEventInfo
	local health, message, log, list = object.GetHealthInfo, mbmMessage, common.LogInfo, avatar.GetUnitList
	local exists, members = group.IsExist, group.GetMembers
	local map, hp, mod, messages, logs = "Town", 100, nil, {}, {}
	__inCombat, __buffDyn, __buffsByObj, __deadIds = {}, {}, {}, {}
	__names[ally], __names[phantom] = "Alice", "Фантом Ираноха"
	cartographer.GetCurrentZoneInfo = function() return { zonesMapId = 1 } end
	cartographer.GetZonesMapInfo = function() return { sysName = map } end
	matchMaking.GetEventInfo = function() return { difficultyMode = ENUM_LFGEventDifficulty_Normal } end
	avatar.GetUnitList = function() return { boss } end
	group.IsExist = function() return true end
	group.GetMembers = function() return { { id = ally } } end
	object.GetHealthInfo = function() return { valuePercents = hp } end
	mbmMessage = function(text) messages[#messages + 1] = text end
	common.LogInfo = function(_, line) logs[#logs + 1] = line end
	local function count(lines, text)
		local n = 0
		for _, line in ipairs(lines) do if line:find(text, 1, true) then n = n + 1 end end
		return n
	end
	local function bar(key) return live[mod] and live[mod][key] end
	local function cd(key) return bar(key .. "\1cd") end
	local function combat(active)
		FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = boss, inCombat = active })
	end
	local function pull(name, pct, normal)
		__names[boss], hp, mod, messages = name, pct or 100, MBM_bossModules[name], {}
		__buffsByObj[boss] = normal and {} or { { name = ToWS(L.OBS_HARD_BUFF) } }
		combat(true)
		ok(mod.engaged, name .. " engaged")
	end
	local function buff(name, owner, verb, n, ms)
		__buffDyn[123] = { stackCount = n or 1, durationMs = ms or 0, remainingMs = ms or 0 }
		FIRE("EVENT_OBJECT_BUFF_" .. (verb or "ADDED"), { objectId = owner, casterId = boss,
			buffName = ToWS(name), buffId = 123 })
	end
	local function cast(name, source)
		FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = source or boss, name = ToWS(name), duration = 2000 })
	end

	mbmReloadZoneModules(true)
	FIRE("EVENT_AVATAR_ZONE_CHANGED") -- stale city map, no further event
	map = "Raid_11_0_Citadel_Segment_02"
	PUMP(1100)
	ok(#MBM_enabledModules == 4 and mbmDifficulty() == "HARD", "delayed Citadel entry")
	pull(L.BOSS_MIRAH)
	local charge = cd("charge")
	map = "ZonesMapUnknown"
	FIRE("EVENT_AVATAR_CLIENT_ZONE_CHANGED")
	ok(#MBM_enabledModules == 4 and charge == cd("charge"), "unresolved transition preserves pull")
	__battle = { name = ToWS("  Цитадель Нихаза ") }
	FIRE("EVENT_MATCH_MAKING_CURRENT_BATTLE_CHANGED")
	PUMP(1100)
	ok(MBM_currentZone == L.INSTANCE_CITADEL and mbmDifficulty() == "HARD" and #MBM_enabledModules == 4,
		"localized Citadel fallback")
	map = "Raid_11_0_Citadel_Segment_04"
	FIRE("EVENT_AVATAR_CLIENT_ZONE_CHANGED")
	ok(MBM_currentZone == map and cd("charge") == charge and mod.engaged, "client event keeps live Mirah timers")
	combat(false)
	__inCombat[me], __inCombat[boss], hp = true, true, 45
	map = "Raid_11_0_Citadel_Segment_03"
	FIRE("EVENT_AVATAR_CLIENT_ZONE_CHANGED")
	ok(mod.partial and mod.stage == 2, "resume a missed pull across Citadel segments")
	__inCombat[me] = nil
	combat(false)
	map, __battle = "Town", nil
	FIRE("EVENT_AVATAR_ZONE_CHANGED")
	ok(#MBM_enabledModules == 0, "real zone exit")
	map, __battle = "ZonesMapUnknown", { name = ToWS(L.INSTANCE_CITADEL) }
	__inCombat[me], __inCombat[boss], hp = true, true, 44
	FIRE("EVENT_AVATAR_CLIENT_ZONE_CHANGED")
	ok(#MBM_enabledModules == 4 and mod.partial and mod.stage == 2, "instance alone restores ongoing Mirah")
	__inCombat[me] = nil
	combat(false)

	pull(L.BOSS_IRANOH)
	ok(cd("darkburst").len == 7.1 and cd("darkwaves").len == 14.1 and cd("elderdark").len == 26.5, "phase one")
	buff("Переход во тьму", ally)
	buff("Во тьме...", ally)
	buff("Всепоглощающая тьма", me)
	ok(#messages == 1, "other carriers and unrelated damage ignored")
	buff("Переход во тьму", me, "ADDED", 80, 25000)
	for _, n in ipairs({88, 88, 96}) do buff("Переход во тьму", me, "CHANGED", n, 25000) end
	buff("Во тьме...", me)
	ok(count(messages, "Переход во тьму x") == 3 and count(messages, "x96") == 1 and count(messages, "Во тьме...") == 1,
		"personal stacks, dedup and separate darkness entry")
	combat(false)
	pull(L.BOSS_IRANOH, 98)
	ok(mod.partial and not cd("darkburst") and not cd("elderdark"), "late pull skips opening")
	hp = 65; PUMP(400)
	ok(mod.stage == 2 and cd("darkdive").len == 1 and cd("banish").len == 11.5 and cd("darkrupture").len == 26.1,
		"observed phase two after late pull")
	cast("Ударная волна", phantom)
	ok(cd("shockwave").len == 21, "phantom cannot consume boss forecast")
	hp = 35; PUMP(400)
	ok(not cd("shockwave") and not cd("banish") and cd("darkrupture").len == 11.4 and cd("realcollapse").len == 18.7
		and cd("darkcollapse").len == 28 and cd("darkspheres").len == 37.3, "phase three replaces phase two")
	cast("Разрыв тьмы")
	ok(cd("darkrupture").len == 39.5, "phase three repeat from observed cast")
	combat(false)
	hp = nil
	combat(true)
	ok(mod.partial and not cd("darkburst"), "unknown HP cannot establish a full pull")
	hp = 32; PUMP(500)
	ok(mod.stage == 3 and not next(mod._tm.bars), "delayed HP restores without opening timers")
	combat(false)
	pull(L.BOSS_IRANOH, 32)
	ok(mod.stage == 3 and not next(mod._tm.bars), "no first timers on recovery inside phase three")
	combat(false)

	__battle = { id = 2, name = ToWS(L.INSTANCE_OBSERVATORY) }
	FIRE("EVENT_MATCH_MAKING_CURRENT_BATTLE_CHANGED")
	for _, time in ipairs({60100, 60100, 60100, 60000, 60100, 60100, 60100}) do
		local before = #bars
		pull(L.BOSS_PROROK)
		local first = cd("illusion")
		hp = 70; PUMP(30000)
		ok(cd("illusion") == first and first.len == 60 and count(messages, "70%") == 1, "HP does not move illusion")
		PUMP(time - 30000)
		buff("Хрупкая иллюзия", boss, "ADDED", 4)
		buff("Хрупкая иллюзия", boss, "CHANGED", 3)
		buff("Прозрение", ally)
		buff("В плену иллюзий", me)
		buff("Прозрение", me)
		hp = 15; PUMP(400)
		ok(#bars == before + 1 and not cd("illusion") and count(messages, "Хрупкая иллюзия x4") == 1
			and count(messages, "Прозрение") == 1 and count(messages, "В плену иллюзий") == 1, "one HARD forecast and personal hints")
		combat(false)
	end
	pull(L.BOSS_PROROK, 98)
	ok(not cd("illusion"), "no late illusion")
	combat(false)
	pull(L.BOSS_PROROK, 100, true)
	ok(not cd("illusion"), "no NORMAL illusion")
	combat(false)

	pull(L.BOSS_KOPYTO)
	buff("Боязнь нищеты", me)
	ok(not bar("poverty") and #messages == 1, "player is not a poverty carrier")
	buff("Боязнь нищеты", boss, "ADDED", 1, 10000)
	local expiry = bar("poverty").expiryMs
	PUMP(3000)
	buff("Боязнь нищеты", boss, "CHANGED", 6, 10000)
	ok(bar("poverty").expiryMs == expiry + 3000, "stack refresh extends poverty")
	PUMP(2000)
	buff("Боязнь нищеты", boss, "CHANGED", 6, 10000)
	ok(bar("poverty").expiryMs == expiry + 5000, "duration refresh without stack change")
	buff("Боязнь нищеты", boss, "REMOVED")
	ok(not bar("poverty"), "poverty removed")
	buff("Власть богатства", boss, "ADDED", 1)
	buff("Власть богатства", boss, "CHANGED", 8)
	ok(count(messages, "Боязнь нищеты x6") == 1 and count(messages, "Власть богатства x8") == 1, "boss stacks")
	hp = 93; PUMP(500)
	buff("Золотой град", boss)
	buff("Золотой град", boss, "REMOVED")
	PUMP(400); buff("Золотой град", boss, "ADDED", 1, 3500)
	ok(count(messages, "90%") == 1 and count(messages, "Золотой град") == 2 and bar("goldrain").len == 3.5,
		"one rain warning, one announcement and live duration")
	buff("Золотой град", boss, "REMOVED")
	ok(not bar("goldrain"), "rain removed before expiry")
	for i, threshold in ipairs({55, 40, 25, 10}) do
		hp = threshold + 3; PUMP(i * 5000)
		ok(count(messages, threshold .. "%") == 1 and not bar("stomp"), "HP warning independent of DPS")
		hp = threshold
		buff("Бушующий вихрь", boss, "ADDED", 1, 3000)
		ok(bar("stomp").len == 6.1, "stomp anchored to vortex")
		PUMP(6100); buff("Топот", boss)
		ok(not bar("stomp"), "stomp consumes forecast")
	end
	combat(false)
	pull(L.BOSS_KOPYTO, 100, true)
	buff("Бушующий вихрь", boss)
	ok(not bar("stomp"), "no NORMAL stomp prediction")
	combat(false)

	pull(L.BOSS_KOSMOS)
	buff("Пространственная крепость", boss)
	buff("В ауре", boss, "CHANGED", 3)
	buff("Меж жизнью и смертью", ally)
	ok(count(messages, L.KOSMOS_GATHER) == 1 and count(messages, "В ауре x3") == 1 and not bar("lifedeath"), "fortress and aura")
	buff("Меж жизнью и смертью", me, "ADDED", 1, 15000)
	ok(bar("lifedeath").len == 15 and not cd("lifedeath") and count(messages, L.KOSMOS_NO_HEAL) == 1, "personal block only")
	buff("Меж жизнью и смертью", me, "REMOVED")
	ok(not bar("lifedeath"), "early removal stops healing block")
	combat(false)

	for _, spell in ipairs({ { L.BOSS_DIDUSER, "Алчущий взор", "greedygaze", 6500 },
		{ L.BOSS_KAYRADZH, "Полет", "flight", 40000 } }) do
		pull(spell[1])
		buff(spell[2], me, "ADDED", 1, spell[4])
		ok(not bar(spell[3]) and #messages == 1, "ignore player " .. spell[2])
		buff(spell[2], boss, "ADDED", 1, spell[4])
		ok(bar(spell[3]).len == spell[4] / 1000, "live boss duration " .. spell[2])
		combat(false)
	end

	pull(L.BOSS_SKITALEC)
	ok(not cd("collapse"), "no HARD collapse")
	combat(false)
	PUMP(400)
	MBM_handleSlash("rec on")
	pull(L.BOSS_SKITALEC, 100, true)
	ok(cd("collapse").len == 10, "NORMAL collapse first")
	PUMP(10100)
	for _, interval in ipairs({29900, 30000, 18000}) do
		buff("Коллапс", ally)
		local nextWave = cd("collapse")
		PUMP(1700); buff("Коллапс", me)
		ok(nextWave.len == 30 and cd("collapse") == nextWave, "one forecast per wave")
		PUMP(interval - 1700)
	end
	hp = 1; PUMP(1100)
	__despawned = { [boss] = true }
	FIRE("EVENT_UNITS_CHANGED", { despawned = {boss} })
	PUMP(4000)
	ok(mod.engaged, "grace before resolving disappearance")
	PUMP(1100)
	ok(not mod.engaged and not bar("collapse") and not PE_ON("EVENT_OBJECT_BUFF_ADDED", boss), "despawn cleanup")
	__despawned = nil
	pull(L.BOSS_SKITALEC, 100, true)
	__despawned = { [boss] = true }
	FIRE("EVENT_UNITS_CHANGED", { despawned = {boss} })
	combat(false)
	PUMP(1100)
	ok(mod.engaged, "combat-off while missing still allows a late death")
	__despawned, __deadIds[boss] = nil, true
	FIRE("EVENT_UNIT_DEAD_CHANGED", { unitId = boss })
	ok(not mod.engaged, "late confirmed death")
	__deadIds[boss] = nil
	pull(L.BOSS_SKITALEC, 100, true)
	combat(false)
	__deadIds[boss] = true
	FIRE("EVENT_UNIT_DEAD_CHANGED", { unitId = boss })
	ok(not mod.engaged, "visible death after combat-off confirms victory")
	__deadIds[boss] = nil
	pull(L.BOSS_SKITALEC, 100, true)
	combat(false)
	PUMP(400)
	MBM_handleSlash("rec off")
	ok(count(logs, " X CUT") == 1 and count(logs, " X WIN") == 2 and count(logs, " X WIPE") == 1, "three distinct outcomes")

	pull(L.BOSS_SKITALEC, 100, true)
	__despawned = { [boss] = true }
	FIRE("EVENT_UNITS_CHANGED", { despawned = {boss} })
	PUMP(4000)
	__names[7105] = L.BOSS_SKITALEC
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 7105, inCombat = true })
	PUMP(1200)
	ok(mod.bossId == 7105 and mod.partial and not cd("collapse") and PE_ON("EVENT_OBJECT_BUFF_ADDED", 7105),
		"missing boss replaced by a live instance cannot end the new fight")
	__despawned = nil
	disableAllModules()
	cartographer.GetCurrentZoneInfo, cartographer.GetZonesMapInfo, matchMaking.GetEventInfo = zoneInfo, mapInfo, battleInfo
	object.GetHealthInfo, mbmMessage, common.LogInfo, avatar.GetUnitList = health, message, log, list
	group.IsExist, group.GetMembers = exists, members
	__battle, __inCombat, __buffsByObj, __deadIds = nil, {}, {}, nil
end
