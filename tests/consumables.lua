-- SPDX-License-Identifier: GPL-3.0-or-later
return function(ok)
	local R = MBM_opt.raid
	local function buff(name, remaining, duration)
		return { name = ToWS(name), durationMs = duration or 3600000, remainingMs = remaining }
	end
	local groups = {
		{ "Решимость" },
		{ "Кровожадность", "Стойкость" },
		{ "Снадобье стихийного урона", "Снадобье физического урона", "Снадобье божественного урона",
			"Снадобье природного урона", "Варварское снадобье мастерства", "Варварское снадобье решимости",
			"Варварское снадобье беспощадности" },
		{ "Экстракт кровожадности", "Экстракт стойкости" },
		{ "Экстракт стихийного урона", "Экстракт физического урона", "Экстракт божественного урона",
			"Экстракт природного урона", "Экстракт мастерства", "Экстракт решимости", "Экстракт беспощадности" },
	}
	local all = {}
	for i, names in ipairs(groups) do all[i] = buff(names[1], 300000) end
	for i, names in ipairs(groups) do
		for _, name in ipairs(names) do
			all[i] = buff(name, 300000)
			ok(#R.consumableWarnings(all) == 0, name .. " counts at exactly 05:00")
		end
	end
	all[1] = buff(" <b>Решимость</b> ", 299000)
	local rows = R.consumableWarnings(all)
	ok(#rows == 1 and rows[1].color == "ffda63" and rows[1].status:find("04:59", 1, true), "remaining time instead of total duration")
	all[6] = buff("Решимость", 301000)
	ok(#R.consumableWarnings(all) == 0, "longest matching buff wins at 05:01")
	all[1], all[6] = buff("Кровожадность", 800000), buff("Решимость", 5000, 5000)
	rows = R.consumableWarnings(all)
	ok(#rows == 1 and rows[1].color == "ff7068" and rows[1].label == L.CONS_ATTACK_FOOD,
		"two defensive foods and a short proc cannot replace offensive food")
	all[1] = buff("Решимость", nil)
	ok(#R.consumableWarnings(all) == 0, "unknown remaining time does not mean missing")
	all[1].isPositive = false
	ok(#R.consumableWarnings(all) == 1, "negative effect ignored")
	ok(#R.consumableWarnings({}) == 5, "no buffs means five warnings")

	local calls, inRaid = 0, true
	raid.IsExist = function() return inRaid end
	group.IsExist = function() return true end
	raid.GetLeader = function() return 200 end
	group.GetLeader = function() return 300 end
	raid.GetReadyCheckInfo = function() return {isInProgress=true, initiatorId=200} end
	group.GetReadyCheckInfo = function() return nil end
	object.HasBuffManager = function(id) return id == avatar.GetId() end
	object.GetBuffsInfo = function(id, resources, visibleOnly)
		assert(id == avatar.GetId() and resources and not visibleOnly)
		calls = calls + 1
		return nil
	end
	local function start(id) FIRE("EVENT_READY_CHECK_STARTED", {initiatorId=id}) end
	local options = buildMbmOptions().args.raid.args
	ok(settings.raid.consumablesRaid and not settings.raid.consumablesGroup, "default scope is raid only")
	local hides = 0
	R.consumablesFrame = { Show = function(_, show) if not show then hides = hides + 1 end end }
	start(201)
	R.consumablesFrame = nil
	ok(hides == 0, "helper poll cannot hide a prior leader snapshot")
	ok(calls == 0, "ignore a helper even if ready check info is stale")
	start(200)
	FIRE("EVENT_READY_CHECK_INFO_CHANGED", {})
	ok(calls == 1, "ordinary player checks self once, tolerating unavailable data")
	start(nil)
	ok(calls == 2, "fall back to active poll initiator")
	options.consumablesRaid.set({"consumablesRaid"}, false)
	start(200)
	inRaid = false
	start(300)
	ok(calls == 2, "both scopes disabled")
	options.consumablesGroup.set({"consumablesGroup"}, true)
	start(300)
	start(201)
	ok(calls == 3, "party opt-in only checks the party leader's poll")
	settings.enabled = false
	start(300)
	ok(calls == 3, "global disable suppresses the snapshot")
end
