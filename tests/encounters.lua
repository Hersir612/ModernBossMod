-- SPDX-License-Identifier: GPL-3.0-or-later
-- Reduced combat traces from timers.txt and the older Hedus scans.
return function(ok, resource, bar, setTarget, chat)
	local boss, me = 5101, 42
	local hp, mod = 100
	local health, msg, logInfo, members, exists, list = object.GetHealthInfo, mbmMessage, common.LogInfo,
		group.GetMembers, group.IsExist, avatar.GetUnitList
	local messages, logs = {}, {}
	object.GetHealthInfo = function() return { valuePercents = hp } end
	mbmMessage = function(text) messages[#messages + 1] = text end
	common.LogInfo = function(_, line) logs[#logs + 1] = line end
	group.IsExist = function() return true end
	group.GetMembers = function() return { { id = 43 }, { id = 44 } } end
	__names[43], __names[44] = "Alice", "Bob"
	__buffsByObj, __inCombat, __buffDyn = {}, {}, {}
	settings.enabled, settings.showTactics, settings.roleHints = true, true, true
	local function count(lines, needle)
		local n = 0
		for _, line in ipairs(lines) do if line:find(needle, 1, true) then n = n + 1 end end
		return n
	end
	local function combat(id, active)
		FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = id, inCombat = active })
	end
	local function pull(name)
		mod, __names[boss], hp, messages = MBM_bossModules[name], name, 100, {}
		combat(boss, true)
		ok(mod.engaged and mod.stage == 1 and MBM_info.open and not mod.partial, "full pull " .. name)
	end
	local function leave(win)
		__deadIds = { [boss] = win }
		combat(boss, false)
		__deadIds = nil
		ok(not mod.engaged and not mod.state and not MBM_info.open and not mod._tm and not mod._tgtBuf,
			"encounter state cleared")
	end
	local function cast(id, ms, name)
		FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = boss, name = name and ToWS(name),
			spellId = id and resource("SpellId", id), duration = ms, progress = 0 })
	end
	local function buff(id, owner, ms, verb, stacks)
		__buffDyn[id] = { durationMs = ms, remainingMs = ms, stackCount = stacks or 1 }
		FIRE("EVENT_OBJECT_BUFF_" .. (verb or "ADDED"), { objectId = owner, buffId = id, casterId = boss,
			resourceId = resource("BuffId", id), sysName = "runetest" })
	end
	local function cd(key) return bar(mod, key .. "\1cd") end
	local function tick(ms)
		while ms > 0 do local delta = math.min(ms, 100); PUMP(delta); ms = ms - delta end
	end
	MBM_handleSlash("rec on")
	for i = 2, 5 do
		__zone = "Raid_11_0_Citadel_Segment_0" .. i
		mbmReloadZoneModules(true)
		ok(mbmDifficulty() == "HARD", "Citadel segment " .. i)
	end
	pull(L.BOSS_HEDUS)
	cast(nil, 2000, "Яростный натиск")
	ok(count(messages, L.HEDUS_CLEANSE) == 1, "old scan without a resource ID")
	local summon = cd("summon")
	for _, pct in ipairs({ 78, 75 }) do hp = pct; tick(400) end
	ok(summon and summon.len == 29 and cd("summon") == summon, "summon forecast survives the first wave")
	for _, pct in ipairs({ 58, 55, 38, 35 }) do hp = pct; tick(400) end
	ok(mod.stage == 4 and #messages == 8, "three early warnings and three waves")
	leave()

	hp = 70
	combat(boss, true)
	ok(mod.partial and mod.stage == 2 and not cd("summon"), "late direct pull skips the opening summon")
	leave()

	-- A missing combat event, followed by two failed name reads.
	mod, hp, __names[boss] = MBM_bossModules[L.BOSS_HEDUS], 32, ""
	avatar.GetUnitList = function() return { boss } end
	__inCombat[boss] = true
	combat(me, true)
	tick(300)
	ok(not mod.engaged, "first name retry has no match")
	__names[boss] = L.BOSS_HEDUS
	tick(800)
	local seen = #messages
	ok(mod.engaged and mod.partial and mod.stage == 4 and MBM_info.open and not cd("summon"), "second retry restores final wave")
	setTarget(boss)
	combat(boss, true)
	tick(400)
	ok(#messages == seen, "no replay of thresholds or double pull")
	cast(nil, 1500, "Свирепый натиск")
	ok(count(messages, L.HEDUS_SWAP) == 1, "live cast after discovery")
	leave()
	pull(L.BOSS_HEDUS)
	hp = 78; tick(400)
	ok(#messages == 2, "repull re-arms early warnings")
	cast(nil, 2000, mod.spellNames.summon)
	ok(not cd("summon"), "summon consumes the forecast")
	leave()
	setTarget(nil)

	pull(L.BOSS_AVIOR)
	buff(740119188, boss, 0)
	ok(mod.stage == 2 and bar(mod, "fire").len == 3, "unnamed pre-fire marker")
	for _, id in ipairs({740119348, 740119129, 740119131}) do buff(id, me, 2100) end
	ok(count(messages, L.AVIOR_MOVE) == 1, "three fire resources give one personal warning")
	buff(740119213, 43, 5000); buff(740119213, 44, 5000); tick(400)
	ok(count(messages, "Alice, Bob") == 1, "a single group warning lists both targets")
	buff(740119213, 43, 5000); buff(740119213, me, 5000); tick(400)
	ok(count(messages, L.AVIOR_GROUP) == 1 and count(messages, "Alice") == 1 and bar(mod, "embrace").len == 5,
		"personal mark takes priority")
	buff(740119135, me, 0, "ADDED", 2)
	ok(mod.state.taint == 2 and count(messages, L.DISPEL) == 1, "corruption stacks and dispel")
	leave()

	pull(L.BOSS_MIRAH)
	ok(cd("charge").len == 11.9 and cd("incinerate").len == 37.6, "Mirah pull timers")
	cast(740131321, 5000)
	buff(740131322, me, 5000)
	buff(740131332, me, 5000)
	ok(not cd("charge") and count(messages, L.MIRAH_HIDE) == 1, "charge targets use the player RID")
	buff(740131259, me, 5000, "ADDED", 2)
	buff(740131259, me, 5000, "CHANGED", 3)
	buff(740131259, me, 5000, "CHANGED", 4)
	ok(count(messages, L.MIRAH_STACKS) == 1 and mod.state.claws == 4, "warn once crossing three stacks")
	hp = 65; tick(400)
	ok(cd("elecblast").len == 17.6 and not cd("incinerate"), "phase two forecasts")
	cast(740132049, 3000)
	ok(cd("elecblast").len == 14.2, "manual repeat interval")
	hp = 35; tick(400)
	ok(cd("dragontongue").len == 5.2 and not cd("elecblast"), "phase three forecast")
	cast(740132083, 4000); tick(4063)
	buff(740132171, boss, 10000)
	ok(bar(mod, "dragontongue").len == 10, "full ritual")
	tick(10076); buff(740132171, boss, 0, "REMOVED")
	cast(740132166, 3800)
	ok(bar(mod, "doom\1cast:" .. boss).len == 3.8, "actual judgment duration")
	leave()
	pull(L.BOSS_MIRAH)
	hp = 34; tick(400)
	local last = 97641
	for _, ms in ipairs({97641,97885,98109,98360,98582,98814,99057,99299,99529,99745,99972,100219,100479}) do
		tick(ms - last); cast(740132083, 4000); last = ms
	end
	ok(count(messages, L.MIRAH_LOOK) == 1, "13 START events on winning pull alert once")
	tick(104517 - last); buff(740132171, boss, 10000)
	tick(6254); buff(740132171, boss, 0, "REMOVED")
	ok(not bar(mod, "dragontongue"), "early removal stops ritual")
	for _, id in ipairs({740132071, 740132389, 740132119}) do
		buff(id, boss, 0); buff(id, boss, 0, "CHANGED", 2); buff(id, boss, 0, "REMOVED")
	end
	leave(true)
	MBM_handleSlash("rec on")
	FIRE("EVENT_SECOND_TIMER")
	ok(count(logs, "stack=2 caster=5101 sys=\"runetest\"") >= 3 and count(logs, " R key=rune") == 3,
		"anonymous rune diagnostics include changes and removals")
	ok(count(logs, "reason=name") == 1 and count(logs, "diffSource=citadel") == 7 and count(logs, "reason=health") == 1, "one recording per pull")

	-- Late discovery can learn durations in the restored phase.
	mod, __names[boss], hp = MBM_bossModules[L.BOSS_MIRAH], L.BOSS_MIRAH, 45
	__inCombat[boss] = true
	FIRE("EVENT_UNITS_CHANGED", { spawned = { boss } })
	ok(mod.stage == 2 and not cd("elecblast") and not cd("charge"), "spawn restores phase without forecasts")
	cast(740132049, 3000); tick(14300); cast(740132049, 3000)
	leave()
	local sample = MBM_db.global.timerSamples[mod.moduleName].HARD[2].elecblast
	ok(sample.ints[1] == 14.3 and #sample.firsts == 0, "partial pull learns only observed intervals")

	combat(me, false)
	__zone, __battle = "", { id = 2, name = L.INSTANCE_OBSERVATORY }
	mbmReloadZoneModules(true)
	__buffsByObj[boss] = { { name = ToWS(L.OBS_HARD_BUFF) } }
	for _, duration in ipairs({30870,39810}) do
		pull(L.BOSS_IERO)
		local judgment = cd("judgment")
		ok(judgment.len == 45 and cd("righteousfury").len == 17, "HARD first timers")
		tick(12000); buff(740039681, boss, 0); buff(740039681, boss, 0)
		ok(mod.stage == 2 and judgment == cd("judgment") and cd("righteousfury").len == 22,
			"phase two keeps judgment deadline")
		cast(740039827, 3000)
		ok(cd("righteousfury").len == 18.5, "phase two repeat")
		buff(740039717, me, 4321)
		ok(count(messages, L.IERO_HIDE) == 1 and bar(mod, "judgment").len == 4.321, "hide for remaining duration")
		hp = 10
		tick(duration == 30870 and 1281 or 881)
		ok(mod.stage == 2 and not bar(mod, "darkness"), "rounded HP cannot start the portal ahead of the signal")
		buff(740039682, boss, 0)
		local portal = bar(mod, "darkness")
		ok(not cd("judgment") and not cd("righteousfury") and portal.len == 40 and portal.countdown,
			"portal cancels both forecasts and uses voice countdown")
		for i = 0, 3 do
			buff(740039882 + i, me, 10000)
			ok(bar(mod, "darkness") == portal, "portal RID does not restart timer")
			tick(i == 3 and duration - 30000 or 10000)
		end
		ok(count(messages, string.format(L.IERO_WARN,30)) == 1 and count(messages, string.format(L.IERO_WARN,10)) == 1,
			"portal warnings fire once")
		ok(mod.state.left == (duration == 30870 and 10 or 1), "portal time in InfoBox")
		leave(duration == 30870)
	end
	__buffsByObj[boss] = {}
	pull(L.BOSS_IERO)
	ok(not cd("judgment") and not cd("righteousfury"), "no unconfirmed difficulty forecasts")
	hp = 49; tick(400); ok(mod.stage == 2, "HP fallback")
	leave()
	__inCombat[me], __inCombat[boss], hp = true, true, 7
	__buffsByObj[me] = { { buffId = resource("BuffId",740039884), remainingMs = 3210 } }
	setTarget(boss)
	ok(mod.partial and mod.stage == 3 and bar(mod,"darkness").len == 13.21, "target restores remaining portal time")
	leave()
	__buffsByObj[me], __inCombat[boss] = {}, true
	combat(me, true)
	ok(mod.stage == 3 and not bar(mod, "darkness") and count(messages,L.IERO_URGENT) == 1, "no invented deadline")
	MBM_handleSlash("rec")
	ok(count(chat, L.REC_PARTIAL) >= 1, "chat identifies partial record")
	leave()
	MBM_handleSlash("rec off")
	ok(count(logs, " partial=1") == 5 and count(logs," C key=dragontongue") == 2, "session flush and merged casts")
	ok(count(chat, string.format(L.REC_LAST, count(logs, "REC "), mod.moduleName)) == 1, "summary counts queued REC rows")
	combat(me, false)
	pull(L.BOSS_IERO)
	buff(740039743, 43, 17500)
	ok(bar(mod, "darkfury").text:find("Alice", 1, true), "dark fury identifies its carrier")
	buff(740039743, 43, 0, "REMOVED")
	ok(not bar(mod, "darkfury"), "off-target removal stops dark fury without recording")
	MBM_handleSlash("rec on")
	MBM_handleSlash("rec off")
	ok(count(logs, "partial=1 reason=record") == 1, "recording from mid-fight is marked partial")
	leave()
	object.GetHealthInfo, mbmMessage, common.LogInfo = health, msg, logInfo
	group.GetMembers, group.IsExist, avatar.GetUnitList = members, exists, list
	__buffsByObj, __inCombat, __battle = {}, {}, nil
	setTarget(nil)
	disableAllModules()
end
