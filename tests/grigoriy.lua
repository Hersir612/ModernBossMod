-- SPDX-License-Identifier: GPL-3.0-or-later
-- Synthetic 18.0 events with real resource types, including IDs absent in the emulator.
return function(ok, resource, bar)
	local boss, phantom, relic, other, soul, me, ally = 6101, 6102, 6103, 6104, 6105, 42, 43
	local weeper, second = 6106, 6107
	local mobs = Locales.rus.MOBS_GRIGORIY
	local list, log, msg = avatar.GetUnitList, common.LogInfo, mbmMessage
	local exists, members = group.IsExist, group.GetMembers
	local messages, logs = {}, {}
	common.LogInfo = function(_, line) logs[#logs + 1] = line end
	mbmMessage = function(text) messages[#messages + 1] = text end
	group.IsExist = function() return true end
	group.GetMembers = function() return { { id = ally } } end
	avatar.GetUnitList = function() return { boss, phantom, relic, other, soul, weeper, second } end
	__names[boss], __names[phantom], __names[relic] = L.BOSS_GRIGORIY, mobs.phantom, mobs.relic
	__names[weeper], __names[second] = mobs.weeper, mobs.weeper
	__names[other], __names[soul] = "Other", mobs.souls[1]
	__zone, __deadIds, __inCombat, __buffDyn = "Raid_16_0", {}, {}, {}
	mbmReloadZoneModules(true)
	local mod = MBM_bossModules[L.BOSS_GRIGORIY]
	local function recorded(needle)
		local n = 0
		for _, line in ipairs(logs) do if line:find(needle, 1, true) then n = n + 1 end end
		return n
	end
	local function combat(id, active)
		FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = id, inCombat = active })
	end
	local function die(id)
		__deadIds[id] = true
		FIRE("EVENT_UNIT_DEAD_CHANGED", { unitId = id })
		combat(id, false)
	end
	local function cast(id, rid, name)
		FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = id, name = name and ToWS(name),
			spellId = rid and resource("SpellId", rid), duration = 3600, progress = 1100 })
	end
	local function effect(id, owner, verb, count, source, instance)
		instance = instance or id
		__buffDyn[instance] = { stackCount = count or 1, remainingMs = 2200, durationMs = 3000 }
		FIRE("EVENT_OBJECT_BUFF_" .. (verb or "ADDED"), { objectId = owner, buffId = instance,
			resourceId = resource("BuffId", id), casterId = source or boss })
	end
	MBM_handleSlash("rec on")
	combat(boss, true)
	combat(relic, true)
	ok(mod.stage == 1 and not mod:Difficulty() and MBM_info.rows == 3, "unknown difficulty shows health only")
	cast(boss, 740248280)
	cast(phantom, 740248280)
	ok(#messages == 1 and messages[1] == L.GRIG_CROSS, "simultaneous cast, no HARD advice")
	ok(bar(mod, "cross\1cast:" .. boss).len == 2.5 and not bar(mod, "cross\1cast:" .. phantom),
		"one live bar uses the remaining cast time")
	cast(boss, nil, L.GRIG_SOUL)
	cast(other, 740247803, L.GRIG_SOUL)
	cast(relic, 740248324, L.GRIG_BEAM)
	cast(boss, 740253032, L.GRIG_BEAM)
	cast(boss, 740253019, L.GRIG_SOUL)
	cast(relic, 740253032, L.GRIG_BEAM)
	cast(boss, 740000000, L.GRIG_CROSS)
	ok(#messages == 1 and mod.stage == 1, "wrong ID, missing ID, caster and phase are rejected")
	cast(boss, 740248324, L.GRIG_BEAM)
	ok(#messages == 2 and messages[2] == L.GRIG_BEAM and not mod._tgtBuf, "no inferred beam target")
	effect(740248317, ally)
	effect(740248317, ally, "CHANGED", 3)
	effect(740248317, ally, "REMOVED")
	effect(740259099, soul)
	effect(740259099, soul, "CHANGED", 2)
	effect(740252923, me)
	effect(740252857, me, "ADDED", 1, other)
	ok(#messages == 2, "diagnostic signals and someone else's mark are silent")
	effect(740247817, me)
	effect(740258965, me)
	ok(messages[3] == L.GRIG_PAIN and messages[4] == L.GRIG_SPARK, "alternate personal effect IDs")
	cast(boss, 740252954)
	cast(boss, 740247803, L.GRIG_SOUL)
	cast(phantom, 740253019, L.GRIG_SOUL)
	ok(mod.stage == 3 and #messages == 5, "phase three rejects earlier and phantom extraction")
	die(relic)
	combat(boss, false)
	ok(mod.engaged, "third boss combat-off must await death before declaring a wipe")
	die(boss)
	ok(mod.engaged and not mod.bossId and PE_ON("EVENT_UNIT_DAMAGE_RECEIVED", me), "early relic death is inconclusive")
	disableModule(mod)
	ok(not PE_ON("EVENT_OBJECT_BUFF_CHANGED", ally) and not PE_ON("EVENT_UNIT_DAMAGE_RECEIVED", me),
		"reset releases recording claims")
	mbmRecFlush()
	ok(recorded(" B key=rune id=42 ") == 1, "unknown effect source stays diagnostic")
	ok(recorded(" C key=cross ") == 2 and recorded(" X CUT ") == 1 and recorded(" X WIN ") == 0,
		"recording retains both casts and cuts on zone exit")
	ok(recorded(" K key=doom id=43 stack=3") == 1 and recorded(" R key=doom id=43") == 1
		and recorded(" K key=despair id=6105 stack=2") == 1, "record stacks on raid and captive")
	__deadIds, __inCombat = {}, { [me] = true, [relic] = true }
	enableModule(mod)
	mbmResumeEncounter("zone")
	ok(mod.partial and mod.stage == 0, "a late relic alone is ambiguous")
	cast(relic, 740253032, L.GRIG_BEAM)
	ok(mod.stage == 4, "final beam identifies a late final phase")
	combat(relic, false)
	combat(relic, true)
	PUMP(400)
	__inCombat[relic] = false
	combat(relic, false)
	ok(mod.engaged, "final relic combat-off allows a death notification")
	die(relic)
	MBM_handleSlash("rec off")
	ok(recorded(" X WIN ") == 1 and not mod.engaged, "only the final relic death wins")
	messages = {}
	__inCombat, __deadIds = {}, {}
	combat(relic, true)
	combat(boss, true)
	cast(boss, 740248324, L.GRIG_BEAM)
	cast(boss, 740247803, L.GRIG_SOUL)
	ok(mod.stage == 0 and #messages == 2, "exact casts before the phase is known")
	disableModule(mod)
	enableModule(mod)
	messages = {}
	combat(boss, true)
	effect(740251952, me, "ADDED", 1, weeper)
	effect(740252062, weeper)
	effect(740251952, me, "REMOVED", 1, weeper)
	effect(740252062, weeper, "REMOVED")
	ok(#messages == 2 and messages[1] == L.GRIG_MOURNED and messages[2] == L.GRIG_ECHO,
		"unknown difficulty never gives cleanse or damage commands")
	disableModule(mod)

	local oldEventInfo = matchMaking.GetEventInfo
	__battle = { id = 120 }
	matchMaking.GetEventInfo = function() return { sysDifficultyMode = "ENUM_LFGEventDifficulty_Hard" } end
	mbmResetDifficulty()
	enableModule(mod)
	combat(boss, true)
	cast(boss, 740252954)
	combat(boss, false)
	combat(relic, true)
	cast(relic, 740253032, L.GRIG_BEAM)
	die(boss)
	ok(mod.stage == 4 and mod.state.finalId == relic, "final beam can arrive just before boss death")
	die(relic)
	ok(not mod.engaged, "early final beam still permits confirmed victory")
	__deadIds = {}
	messages = {}
	__buffsByObj[me], __buffsByObj[ally] = {}, {}
	__buffsByObj[weeper], __buffsByObj[second] = {}, {}
	combat(boss, true)
	local function latest(hint) return messages[#messages] and messages[#messages]:find(hint, 1, true) end
	local function echo(owner, instance, verb) effect(740252062, owner, verb, 1, owner, instance) end
	ok(mod:Hard() and PE_ON("EVENT_OBJECT_BUFF_REMOVED", ally), "track raid cleanses without recording")
	cast(weeper, 740252047)
	effect(740252490, me)
	echo(soul, 10)
	echo(weeper, 11, "REMOVED")
	effect(740251952, ally, "ADDED", 1, weeper, 20)
	ok(#messages == 1 and latest(L.GRIG_TEARS_HINT), "cast, hidden buff and foreign mark do not signal Echo")
	effect(740251952, me, "ADDED", 1, weeper, 21)
	ok(#messages == 2 and latest(L.GRIG_CLEANSE), "personal cleanse warning")
	local rows = MBM_info.rows
	echo(weeper, 11)
	echo(weeper, 11)
	echo(second, 12)
	echo(second, 11, "REMOVED")
	effect(740251952, me, "REMOVED", 1, weeper, 21)
	ok(#messages == 3 and latest(L.GRIG_STOP) and MBM_info.rows == rows + 1,
		"one persistent stop even after personal cleanse")
	echo(second, 12, "REMOVED")
	effect(740251952, ally, "REMOVED", 1, weeper, 20)
	ok(#messages == 3, "last cleanse and removal on the other Weeper cannot end Echo")
	echo(weeper, 11, "REMOVED")
	echo(weeper, 11, "REMOVED")
	ok(#messages == 4 and latest(L.GRIG_RESUME) and MBM_info.rows == rows, "resume once after last Echo")
	echo(weeper, 13)
	effect(740251952, ally, "ADDED", 1, weeper, 22)
	echo(weeper, 13, "REMOVED")
	effect(740251952, ally, "REMOVED", 1, weeper, 22)
	ok(#messages == 5 and latest(L.GRIG_STOP), "no all-clear with an outstanding mark or on its later removal")
	echo(second, 14)
	__deadIds[second] = true
	echo(second, 14, "REMOVED")
	ok(#messages == 6 and latest(L.GRIG_STOP), "death does not signal safe damage")
	effect(740259099, me)
	effect(740248028, phantom)
	effect(740261179, weeper)
	effect(740252043, soul)
	ok(#messages == 6, "reject wrong carriers")
	effect(740259099, soul)
	ok(latest(string.format(L.GRIG_SAVE_SOUL, L.GRIG_NIKOLAI, L.GRIG_DESPAIR)), "name the soul in despair")
	effect(740248028, soul)
	ok(latest(string.format(L.GRIG_DISPEL_SOUL, L.GRIG_NIKOLAI, L.GRIG_REPEL)), "name the soul to dispel")
	effect(740247816, me)
	ok(latest(L.GRIG_SWITCH), "switch souls after sharing")
	effect(740252043, weeper)
	ok(latest(L.GRIG_TANK2), "taunt the Weeper")
	effect(740261179, boss)
	ok(latest(L.GRIG_HARDER), "stronger extraction")
	echo(weeper, 15)
	disableModule(mod)
	ok(not PE_ON("EVENT_OBJECT_BUFF_REMOVED", ally), "release raid removal subscriptions")
	__buffsByObj[weeper] = { [16] = { buffId = resource("BuffId", 740252062) } }
	messages = {}
	enableModule(mod)
	combat(boss, true)
	ok(#messages == 1 and latest(L.GRIG_STOP), "detect existing Echo when joining")
	echo(weeper, 15, "REMOVED")
	echo(weeper, 16, "REMOVED")
	ok(#messages == 2 and latest(L.GRIG_RESUME), "only current fight instances count")
	disableModule(mod)
	__buffsByObj[ally] = { [17] = { buffId = resource("BuffId", 740251952) } }
	__names[weeper], __names[soul] = "", ""
	__inCombat[boss], __inCombat[me] = true, true
	messages = {}
	enableModule(mod)
	mbmResumeEncounter("combat")
	ok(mod.state.marks[17] == ally and not mod.state.souls[1], "snapshot marks before delayed names")
	__buffsByObj[ally] = {}
	effect(740251952, ally, "REMOVED", 1, weeper, 17)
	__deadIds[second] = nil
	echo(second, 30)
	echo(second, 30, "REMOVED")
	ok(#messages == 1 and latest(L.GRIG_STOP), "no resume while another carrier is unidentified")
	messages = {}
	PUMP(350)
	__names[weeper], __names[soul] = mobs.weeper, mobs.souls[1]
	PUMP(800)
	ok(mod.state.souls[1] == soul and PE_ON("EVENT_OBJECT_BUFF_ADDED", weeper) and latest(L.GRIG_STOP),
		"retry names of non-combat units and detect existing Echo")
	__buffsByObj[ally] = { [17] = { buffId = resource("BuffId", 740251952) } }
	echo(weeper, 16, "REMOVED")
	__buffsByObj[weeper] = {}
	ok(#messages == 1, "an outstanding ally mark blocks resume on a late pull")
	__buffsByObj[ally] = {}
	effect(740251952, ally, "REMOVED", 1, weeper, 17)
	echo(weeper, 18)
	__buffsByObj[ally] = { [19] = { buffId = resource("BuffId", 740251952) } }
	echo(weeper, 18, "REMOVED")
	ok(#messages == 2 and latest(L.GRIG_STOP), "recheck the roster before resuming damage")
	group.GetMembers = function() return {} end
	FIRE("EVENT_GROUP_CHANGED", {})
	PUMP(100)
	group.GetMembers = function() return { { id = ally } } end
	__buffsByObj[ally] = {}
	FIRE("EVENT_GROUP_CHANGED", {})
	PUMP(100)
	echo(weeper, 21)
	echo(weeper, 21, "REMOVED")
	ok(latest(L.GRIG_RESUME), "a departed ally cannot block future checks")
	echo(weeper, 31)
	__buffsByObj[second] = { [32] = { buffId = resource("BuffId", 740252062) } }
	echo(weeper, 31, "REMOVED")
	ok(latest(L.GRIG_STOP) and mod.state.echoes[32] == second, "second Echo present before its event")
	local before = #messages
	echo(second, 32)
	ok(#messages == before, "delayed Echo event cannot duplicate the warning")
	echo(second, 32, "REMOVED")
	ok(latest(L.GRIG_RESUME), "matching stale snapshot does not suppress the last removal")
	__buffsByObj[second] = nil
	__buffsByObj[me], __buffsByObj[ally] = nil, nil
	__buffsByObj[weeper], __battle, matchMaking.GetEventInfo = nil, nil, oldEventInfo
	mbmResetDifficulty()
	disableAllModules()
	avatar.GetUnitList, common.LogInfo, mbmMessage = list, log, msg
	group.IsExist, group.GetMembers = exists, members
	__deadIds, __inCombat = nil, {}
end
