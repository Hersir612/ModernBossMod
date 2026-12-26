-- SPDX-License-Identifier: GPL-3.0-or-later
local O, R = MBM_opt, MBM_opt.raid
local report, reportTime

local function stateFor(info, uid)
	if not uid then return end
	-- UniqueId is userdata. Compare by value, even across two separate API calls.
	for _, row in pairs(info.members or {}) do
		if row.uniqueId == uid then return row.state end
	end
end

function R.summary(api, info, compact)
	if not info then return L.RAID_IDLE end
	local yes, no, waiting = 0, {}, {}
	for _, members in ipairs(R.roster(api)) do
		for _, m in ipairs(members) do
			if m.uniqueId or api == raid then
				local state = stateFor(info, m.uniqueId)
				if state == READY_CHECK_READY_STATE_READY then yes = yes + 1
				elseif state == READY_CHECK_READY_STATE_NOT_READY then no[#no + 1] = FromWS(m.name)
				else waiting[#waiting + 1] = FromWS(m.name) end
			end
		end
	end
	local status = string.format(L.RAID_RESULT, yes, yes + #no + #waiting)
	if compact then return status end
	if #no > 0 then status = status .. L.RAID_NO .. table.concat(no, ", ") end
	if #waiting > 0 then status = status .. L.RAID_WAIT .. table.concat(waiting, ", ") end
	return status
end

function R.ready(action)
	local api = R.api()
	if not api or not settings.enabled then chatSay(L.RAID_DENIED); return end
	local info = api.GetReadyCheckInfo()
	local active = info and info.isInProgress
	if action == "status" then chatSay(R.summary(api, info))
	elseif action == "yes" or action == "no" then
		if not active or stateFor(info, avatar.GetUniqueId()) ~= READY_CHECK_READY_STATE_UNKNOWN then
			chatSay(L.RAID_NO_PENDING)
			return
		end
		api.ReportReadyCheck(action == "yes")
	elseif action == "start" and R.admin(api) and not active then api.StartReadyCheck()
	elseif active then chatSay(R.summary(api, info))
	else chatSay(L.RAID_DENIED) end
end

local function readyLabel()
	local api = R.api()
	local info = api and api.GetReadyCheckInfo()
	if not info then return L.RAID_STATUS end
	return R.summary(api, info, true) .. "  >"
end

local function readyEvent(event, params)
	if not settings.enabled then return end
	local dialog = LibStub("AceConfigDialog-Allods", true)
	if dialog and dialog.OpenFrames.ModernBossMod then dialog:RefreshButtons("ModernBossMod") end
	if event == "EVENT_READY_CHECK_INFO_CHANGED" then return end
	local api = R.api()
	if not api then return end
	local info = api.GetReadyCheckInfo()
	if event == "EVENT_READY_CHECK_STARTED" then
		R.checkConsumables(api, (params and params.initiatorId) or (info and info.isInProgress and info.initiatorId))
		if info and stateFor(info, avatar.GetUniqueId()) == READY_CHECK_READY_STATE_UNKNOWN then
			chatSay(L.RAID_PROMPT)
		end
	elseif event == "EVENT_READY_CHECK_ENDED" and R.admin(api) then
		chatSay(R.summary(api, info))
	end
end

function R.reset()
	report = nil
	R.hideConsumables()
	R.resetGear()
	R.forgetNative()
	R.clear()
end

function R.invalidateReport()
	report = nil
end

function R.register()
	ModernBossMod:RegisterEvent("EVENT_READY_CHECK_STARTED", readyEvent)
	ModernBossMod:RegisterEvent("EVENT_READY_CHECK_ENDED", readyEvent)
	ModernBossMod:RegisterEvent("EVENT_READY_CHECK_INFO_CHANGED", readyEvent)
	ModernBossMod:RegisterEvent("EVENT_RAID_DISAPPEARED", R.reset)
	ModernBossMod:RegisterEvent("EVENT_GROUP_DISAPPEARED", R.reset)
	ModernBossMod:RegisterEvent("EVENT_INSPECT_STARTED", R.inspectionStarted)
	ModernBossMod:RegisterEvent("EVENT_UNIT_EQUIPMENT_CHANGED", function(_, p)
		if p and p.unitId == avatar.GetTarget() and p.slotType == ITEM_CONT_EQUIPMENT then R.capture() end
	end)
	ModernBossMod:RegisterEvent("EVENT_CHAT_MESSAGE", R.receive)
end

function R.slash(cmd, arg)
	if cmd == "raid" then
		local dialog = LibStub("AceConfigDialog-Allods", true)
		if dialog then dialog:SelectGroup("ModernBossMod", "raid") end
		if not mbmOpenAceConfig() then chatSay(L.RAID_DENIED) end
	elseif cmd == "audit" then R.audit()
	elseif cmd == "inspect" then R.inspect()
	elseif cmd == "ready" then R.ready(arg or "start")
	elseif cmd == "mark" or cmd == "ground" then R.mark(tonumber(arg), cmd == "ground")
	else return false end
	return true
end

-- Resolve the target again on every click, including a change of leader while
-- the page was open. Never change roles for a different selection.
local function manage(uid, action, grant)
	if not settings.enabled or not raid.IsExist() or not R.admin(raid) or raid.IsAutomatic() then
		chatSay(L.RAID_DENIED)
		return
	end
	local m, current = R.member(raid, avatar.GetTarget())
	if not m or m.uniqueId ~= uid then chatSay(L.RAID_REFRESH); return end
	local groups = raid.GetMembers()
	if type(action) == "number" then
		if action == current or not groups[action] or #groups[action] >= 6 then chatSay(L.RAID_REFRESH); return end
		raid.MoveMemberToGroup(uid, action - 1)
	elseif action == "isolate" then
		if #groups >= (raid.GetMaxGroupCount() or 0) or #groups[current] < 2 then chatSay(L.RAID_REFRESH); return end
		raid.IsolateMember(uid)
	elseif action == "kick" then
		if raid.CanKick() and uid ~= avatar.GetUniqueId() and not raid.IsLeader(uid) then raid.Kick(uid) end
	elseif raid.IsLeader() and uid ~= avatar.GetUniqueId() then
		if action == "lead" then raid.ChangeLeader(uid); return end
		local right = action == "helper" and RAID_MEMBER_RIGHT_LEADER_HELPER or RAID_MEMBER_RIGHT_LOOT_MASTER
		local rights = raid.GetMemberRights(uid)
		if grant and not rights[right] then raid.AddRight(uid, right)
		elseif not grant and rights[right] then raid.RemoveRight(uid, right) end
	end
end

local function controls(ACH, a)
	if not raid.IsExist() or not R.admin(raid) or raid.IsAutomatic() then return end
	local m, current = R.member(raid, avatar.GetTarget())
	a.manage = ACH:Header(L.RAID_MANAGE, 40)
	if not m then
		local id = avatar.GetTarget()
		if id and object.IsExist(id) and object.IsPlayer(id) and raid.CanInvite(id) then
			a.invite = ACH:Execute(L.RAID_INVITE .. FromWS(object.GetName(id)), nil, 41, function()
				if settings.enabled and raid.IsExist() and R.admin(raid) and avatar.GetTarget() == id
					and object.IsExist(id) and raid.CanInvite(id) then raid.Invite(id) end
			end, nil, true)
		else a.select = ACH:Description(L.RAID_SELECT, 41) end
		return
	end
	local uid = m.uniqueId
	a.selected = ACH:Description(string.format(L.RAID_SELECTED, FromWS(m.name), current), 41)
	for i, members in ipairs(raid.GetMembers()) do
		if i ~= current and #members < 6 then
			a["group" .. i] = ACH:Execute(L.RAID_MOVE .. i, nil, 42 + i, function() manage(uid, i) end)
		end
	end
	local groups = raid.GetMembers()
	if #groups < (raid.GetMaxGroupCount() or 0) and #groups[current] > 1 then
		a.isolate = ACH:Execute(L.RAID_ISOLATE, nil, 50, function() manage(uid, "isolate") end)
	end
	if raid.IsLeader() and uid ~= avatar.GetUniqueId() then
		a.lead = ACH:Execute(L.RAID_LEAD .. FromWS(m.name), nil, 53, function() manage(uid, "lead") end, nil, true)
		local rights = raid.GetMemberRights(uid)
		local addHelper = not rights[RAID_MEMBER_RIGHT_LEADER_HELPER]
		local addMaster = not rights[RAID_MEMBER_RIGHT_LOOT_MASTER]
		a.helper = ACH:Execute((addHelper and "+ " or "- ") .. L.RAID_HELPER, nil, 51, function() manage(uid, "helper", addHelper) end, nil, true)
		a.master = ACH:Execute((addMaster and "+ " or "- ") .. L.RAID_MASTER, nil, 52, function() manage(uid, "master", addMaster) end, nil, true)
	end
	if uid ~= avatar.GetUniqueId() and raid.CanKick() and not raid.IsLeader(uid) then
		a.kick = ACH:Execute(L.RAID_KICK .. FromWS(m.name), nil, 54, function() manage(uid, "kick") end, nil, true)
	end
end

local function runAudit()
	report = R.audit(false, true)
	reportTime = common.GetAbsTimeMs()
	O.reopen()
end

-- AceGUI labels are single lines. Keep long results accessible in the private
-- chat and divide the snapshot at field boundaries for the settings window.
local function addLines(ACH, args, key, text, order)
	local line, n = "", 0
	local function emit()
		n = n + 1
		args[key .. n] = ACH:Description(line, order + n / 1000)
		line = ""
	end
	for word in text:gmatch("%S+") do
		if line ~= "" and #line + #word > 76 then emit() end
		line = line == "" and word or line .. " " .. word
	end
	if line ~= "" then emit() end
end

local markNumber = 1
O.pages.raid = function(ACH)
	local page = ACH:Group(L.RAID_TITLE, nil, 8)
	local a = page.args
	a.start = ACH:Execute(L.RAID_START, nil, 1, function() R.ready("start") end)
	a.yes = ACH:Execute(L.RAID_YES, nil, 2, function() R.ready("yes") end)
	a.no = ACH:Execute(L.RAID_NOT_READY, nil, 3, function() R.ready("no") end)
	a.status = ACH:Execute(readyLabel, L.RAID_STATUS, 4, function() R.ready("status") end)
	a.refresh = ACH:Execute(L.RAID_RELOAD, nil, 5, O.reopen)
	local api = R.api()
	R.nativeOptions(ACH, a)
	a.audit = ACH:Header(L.RAID_AUDIT, 10)
	addLines(ACH, a, "hint", L.RAID_AUDIT_HINT, 11)
	a.run = ACH:Execute(L.RAID_RUN, nil, 12, runAudit)
	a.inspect = ACH:Execute(L.RAID_INSPECT, nil, 13, function() R.inspect() end)
	local get, set = O.dbGetSet("raid")
	if report and common.GetAbsTimeMs() - reportTime <= 60000 and settings.enabled and (not api or R.admin(api)) then
		for i, line in ipairs(report) do addLines(ACH, a, "row" .. i .. "_", line, 13 + i / 30) end
	end
	a.artifacts = ACH:Input(L.RAID_ARTS, L.RAID_LIST, 14, false, "full", get, set)
	a.minimum = ACH:Range(L.RAID_MIN, nil, 15, { min = 0, max = 5000, step = 10 }, "full", get, set)
	a.food = ACH:Input(L.RAID_FOOD, L.RAID_LIST, 16, false, "full", get, set)
	a.flask = ACH:Input(L.RAID_FLASK, L.RAID_LIST, 17, false, "full", get, set)
	a.shop = ACH:Input(L.RAID_SHOP, L.RAID_LIST, 18, false, "full", get, set)
	a.marks = ACH:Header(L.RAID_MARKS, 20)
	addLines(ACH, a, "markHelp", L.RAID_MARK_HINT, 21)
	a.number = ACH:Range(L.RAID_NUMBER, nil, 22, { min = 1, max = 8, step = 1 }, "full",
		function() return markNumber end, function(_, n) markNumber = n end)
	a.mark = ACH:Execute(L.RAID_TARGET, nil, 23, function() R.mark(markNumber, false) end)
	a.ground = ACH:Execute(L.RAID_GROUND, nil, 24, function() R.mark(markNumber, true) end)
	a.clear = ACH:Execute(L.RAID_CLEAR, nil, 25, R.clear)
	a.receiveMarks = ACH:Toggle(L.RAID_RECEIVE, nil, 26, nil, nil, "full", get, set)
	a.consumables = ACH:Header(L.CONS_TITLE, 27)
	a.consumablesRaid = ACH:Toggle(L.CONS_RAID, L.CONS_HINT, 28, nil, nil, "full", get, set)
	a.consumablesGroup = ACH:Toggle(L.CONS_GROUP, L.CONS_HINT, 29, nil, nil, "full", get, set)
	a.anchors = O.anchorsButton(ACH, 30)
	controls(ACH, a)
	for _, key in ipairs({ "start", "yes", "no", "mark", "ground", "clear" }) do a[key].width = 0.32 end
	for _, key in ipairs({ "status", "refresh", "run", "inspect" }) do a[key].width = 0.48 end
	return page
end
