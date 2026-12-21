-- SPDX-License-Identifier: GPL-3.0-or-later
-- Executed last by harness.lua against the loaded addon and real Ace dispatch.
return function(ok)
	local R = MBM_opt.raid
	settings.enabled = true
	local active, leader, helper, checks, reply = true, true, false, 0, nil
	local me = { id = 42, uniqueId = 100, name = "Lead" }
	local other = { id = 43, uniqueId = 200, name = "Heal" }
	local offline = { uniqueId = 300, name = "Away" }
	local members = { {me, other}, {offline} }
	local info
	Global("READY_CHECK_READY_STATE_UNKNOWN", 0)
	Global("READY_CHECK_READY_STATE_READY", 1)
	Global("READY_CHECK_READY_STATE_NOT_READY", 2)
	Global("RAID_MEMBER_RIGHT_LEADER_HELPER", 1)
	Global("RAID_MEMBER_RIGHT_LOOT_MASTER", 2)
	Global("ITEM_CONT_EQUIPMENT", 1)
	Global("RAID_MEMBER_STATE_FAR", 2)
	Global("GROUP_MEMBER_STATE_FAR", 3)
	Global("DRESS_SLOT_ARTIFACT1", 10)
	Global("DRESS_SLOT_ARTIFACT2", 11)
	Global("DRESS_SLOT_ARTIFACT3", 12)
	raid.IsExist = function() return active end
	raid.IsLeader = function(id) return leader and (not id or id == me.uniqueId) end
	raid.GetLeader = function() return leader and 100 or 200 end
	raid.GetLeaderHelpers = function() return helper and {100} or {} end
	raid.GetMembers = function() assert(active); return members end
	raid.GetReadyCheckInfo = function() return info end
	raid.StartReadyCheck = function() checks = checks + 1 end
	raid.ReportReadyCheck = function(value) reply = value end
	avatar.GetUniqueId = function() return 100 end
	MBM_handleSlash("ready")
	ok(checks == 1, "raid leader starts a server poll")
	info = { isInProgress = true, members = {
		[0] = {uniqueId = 200, state = 2}, [1] = {uniqueId = 100, state = 0},
	} }
	FIRE("EVENT_READY_CHECK_STARTED", {})
	ok(CHAT_TAIL():find("/mbm ready yes", 1, true), "manual response offered")
	MBM_handleSlash("ready")
	MBM_handleSlash("ready no")
	ok(reply == false and checks == 1, "no duplicate poll, explicit negative answer")
	info.members[1].state = 1
	MBM_handleSlash("ready yes")
	ok(reply == false, "already answered")
	info.isInProgress = false
	FIRE("EVENT_READY_CHECK_ENDED", {})
	ok(CHAT_TAIL():find("Heal", 1, true) and CHAT_TAIL():find("Away", 1, true)
		and not CHAT_TAIL():find("Lead", 1, true), "zero-based results include declined and absent members")
	leader = false
	MBM_handleSlash("ready")
	ok(checks == 1 and not R.audit(), "ordinary member cannot start or audit")
	helper = true
	MBM_handleSlash("ready")
	ok(checks == 2, "assistant can start")
	active = false
	group.IsExist = function() return true end
	group.IsLeader = function() return true end
	group.GetReadyCheckInfo = function() return nil end
	group.StartReadyCheck = function() checks = checks + 1 end
	MBM_handleSlash("ready")
	ok(checks == 3, "party fallback uses group API")
	active, leader = true, true

	local inspected, allowed, requested, target = nil, false, nil, 43
	avatar.GetTarget = function() return target end
	avatar.IsInspectAllowed = function() return allowed end
	avatar.IsTargetInspected = function() assert(allowed); return inspected ~= nil end
	avatar.GetInspectInfo = function() return {playerId = inspected} end
	avatar.StartInspect = function(id) requested = id end
	avatar.GetInnateStats = function() return { [0] = {sysName = "ENUM_InnateStats_Lifesteal", effective = 510} } end
	object.IsPlayer = function(id) assert(id); return true end
	object.HasBuffManager = function(id) return id == 43 end
	object.GetBuffsInfo = function(id)
		assert(id == 43)
		return {
			{name = "Решимость", durationMs = 3600000}, {name = "Кровожадность", durationMs = 3600000},
			{name = "Решимость"}, {name = "Стойкость", durationMs = 5000},
			{name = "Королевское снадобье решимости"}, {name = "Экстракт стойкости"},
			{name = "Extra"}, {name = L.ASPECT_HEALING}, {name = "Shield"},
		}
	end
	unit.HasEquipment = function(id) assert(id == 42 or (allowed and inspected == id)); return true end
	unit.GetEquipmentItemIds = function() return { [0] = 8, [10] = 9, [12] = 10 } end
	itemLib.GetItemInfo = function(id) return { name = id == 9 and "Shield III" or "Other" } end
	itemLib.GetBonus = function(id)
		return {innateStats = { [0] = { base = id == 8 and 20 or 0, enchants = 1, effective = 0 } }}
	end
	settings.raid.shop, settings.raid.artifacts, settings.raid.minimum = "Extra", "Shield", 100
	local rows = R.audit()
	ok(#rows == 3 and rows[3]:find(L.RAID_UNKNOWN, 1, true), "offline stays unknown")
	ok(rows[1]:find("510", 1, true) and rows[2]:find(L.RAID_GEAR_UNKNOWN, 1, true), "effective vs unavailable")
	ok(rows[2]:find(string.format(L.RAID_EFFECTS, 2, 1, 2, L.ASPECT_HEALING), 1, true),
		"distinct food, flask, custom shop and aspect, ignoring a short proc")
	ok(rows[2]:find(L.RAID_ACTIVE .. "Shield", 1, true), "known effect reported separately")
	MBM_handleSlash("inspect")
	ok(not requested, "inspect restriction honoured")
	allowed = true
	MBM_handleSlash("inspect")
	ok(requested == 43, "explicit inspection of a party member")
	inspected = 43
	FIRE("EVENT_INSPECT_STARTED", {})
	ok(CHAT_TAIL():find("+Shield III / - / ?Other", 1, true) and CHAT_TAIL():find("23!", 1, true),
		"artifact allowlist, empty slot and low gear contribution")
	inspected = nil
	ok(R.audit()[2]:find("23!", 1, true), "recent inspection cached")
	PUMP(61000)
	ok(R.audit()[2]:find(L.RAID_GEAR_UNKNOWN, 1, true), "expired inspection removed")

	local moved, granted
	raid.IsAutomatic = function() return false end
	raid.CanKick = function() return true end
	raid.GetMemberRights = function() return {} end
	raid.GetMaxGroupCount = function() return 4 end
	raid.MoveMemberToGroup = function(uid, g) moved = {uid, g} end
	raid.AddRight = function(uid, right) granted = {uid, right} end
	local page = buildMbmOptions().args.raid.args
	FIRE("EVENT_READY_CHECK_INFO_CHANGED", {})
	ok(page.status.name():find("1", 1, true), "live ready count")
	other.state = RAID_MEMBER_STATE_FAR
	ok(R.audit()[2]:find(L.RAID_UNKNOWN, 1, true), "far players are not treated as missing consumables")
	other.state = nil
	page.group2.func()
	ok(moved and moved[1] == 200 and moved[2] == 1, "group number converted to zero-based")
	target = 42
	page.helper.func()
	ok(not granted, "stale target cannot change rights")
	target = 43
	page.helper.func()
	ok(granted and granted[1] == 200 and granted[2] == 1 and page.kick.confirm and page.lead.confirm,
		"current target rights and confirmations")
	page.run.func()
	ok(buildMbmOptions().args.raid.args.row2_1, "roster displayed in options")

	local attached, destroyed, added = nil, 0, 0
	local groundVisible = false
	local scene = {
		IsValid = function() return true end,
		AddWidget3D = function(_, w) added = added + 1; w.inScene = true end,
		RemoveWidget3D = function(_, w) w.inScene = false end,
		IsAddedAsWidget3D = function(_, w) return w.inScene end,
		SetWidget3DVisibleUnattached = function(_, w, visible) assert(w.inScene); groundVisible = visible end,
	}
	common.GetAddonMainForm = function() return {GetChildUnchecked = function() return scene end} end
	mainForm.GetChildUnchecked = function() return {GetWidgetDesc = function() return {} end} end
	mainForm.CreateChildByDesc = function()
		local function noop() end
		return {SetFormat = noop, SetVal = noop, Show = noop, IsValid = function() return true end,
			DestroyWidget = function(w) assert(not w.inScene); destroyed = destroyed + 1 end}
	end
	avatar.GetPos = function() return {posX = 1, posY = 2, posZ = 3} end
	object.GetPos = avatar.GetPos
	object.AttachWidget3D = function(id) attached = id end
	object.DetachWidget3D = function() attached = nil end
	unit.GetPrimaryTarget = function() return 88 end
	MBM_handleSlash("mark 1")
	ok(attached == 43, "local target mark")
	FIRE("EVENT_UNITS_CHANGED", {despawned = {43}})
	ok(not attached and destroyed == 1, "despawn clears a mark outside combat")
	MBM_handleSlash("ground 2")
	ok(groundVisible, "ground markers are visible without an attached unit")
	local msg = {senderUniqueId = 200, senderId = 43, msg = "MBM 3"}
	leader = false
	FIRE("EVENT_CHAT_MESSAGE", msg)
	ok(added == 2, "remote markers default off")
	settings.raid.receiveMarks = true
	msg.senderUniqueId = 100
	FIRE("EVENT_CHAT_MESSAGE", msg)
	ok(added == 2, "non-leader rejected")
	msg.senderUniqueId = 200
	FIRE("EVENT_CHAT_MESSAGE", msg)
	ok(attached == 88, "leader target, not receiver target")
	FIRE("EVENT_RAID_DISAPPEARED", {})
	ok(destroyed == 3 and not attached, "all scene widgets removed on leave")
	-- Native actions are separate from the local and chat paths.
	local items, casts, used = { [0] = 9, [8] = 10 }, 0, nil
	Global("ITEM_CONT_INVENTORY", 2)
	Global("containerLib", { IsOpen = function() return true end, GetItems = function() return items end })
	avatar.GetSpellBook = function() return {600, 601} end
	avatar.HasSpell = function(id) return id == 601 end
	spellLib.CanRunAvatar = function() return true end
	spellLib.GetDescription = function(id) return {name = id == 600 and "Other" or "Метка «Защита»"} end
	itemLib.IsItem = function() return true end
	itemLib.GetName = function(id) return id == 9 and 'Метка "Шар"' or "Метка на область «Крест»" end
	itemLib.IsPointed = function(id) return id == 10 end
	avatar.CheckCanUseItem = function() return true end
	avatar.CheckCanUseItemOnPoint = function(_, pos) return pos.posX == 1 end
	avatar.UseItemOnPoint = function(id) used = id end
	avatar.UseItem = function(id) used = id end
	avatar.RunSpell = function(id) assert(id == 601); casts = casts + 1 end
	target = 43
	local found = R.findNative()
	local actions = buildMbmOptions().args.raid.args
	ok(#found == 3 and casts == 0 and not used, "native marker discovery is read-only and handles sparse bags")
	for i, entry in ipairs(found) do
		local button = actions["native" .. i]
		if entry.item then
			ok(button.confirm, "consumable always asks before use")
			used = nil
			button.func()
			ok(used == entry.item, "correct native target or ground item")
			items[entry.slot] = nil
			used = nil
			button.func()
			ok(not used, "never consume a stale slot")
		else
			__battle = { isPvE = false }
			button.func()
			ok(casts == 0, "PvP guard prevents spell")
			__battle = nil
			button.func()
			ok(casts == 1, "native spell called by its own button")
		end
	end
end
