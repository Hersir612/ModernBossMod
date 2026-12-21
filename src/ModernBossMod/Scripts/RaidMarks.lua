-- SPDX-License-Identifier: GPL-3.0-or-later
-- MBM overlays, separate from stock client markers. Only ever detach our own widgets.
local R = MBM_opt.raid
local colors = { "ffd34e", "ff6060", "57e98b", "5ecbff", "dc92ff", "ff943e", "5df3ef", "ffffff" }
local marks = {}

local function remove(n)
	local mark = marks[n]
	if not mark then return end
	marks[n] = nil
	local scene, w = mark.scene, mark.widget
	if w:IsValid() then
		w:Show(false)
		if scene:IsValid() and scene:IsAddedAsWidget3D(w) then
			if mark.id and object.IsExist(mark.id) then object.DetachWidget3D(mark.id, w) end
			scene:RemoveWidget3D(w)
		end
		w:DestroyWidget()
	end
end

function R.clear()
	for n in pairs(marks) do remove(n) end
end

function R.despawn(ids)
	if not next(marks) then return end
	for _, id in ipairs(ids or {}) do
		for n, mark in pairs(marks) do
			if mark.id == id then remove(n) end
		end
	end
end

local function place(n, id, pos)
	if not colors[n] or not pos or (id and not object.IsExist(id)) then return false end
	local main = common.GetAddonMainForm("Main")
	local scene = main and main:GetChildUnchecked("MainScreenControl3D", false)
	---@cast scene Control3DSafe?
	local template = mainForm:GetChildUnchecked("RaidMark", false)
	if not scene or not template then return false end
	local w = mainForm:CreateChildByDesc(template:GetWidgetDesc())
	if not w then return false end
	w:SetFormat(mbmTextFormat("Allods Fantasy", 32, "THICKOUTLINE", "CENTER", colors[n]))
	w:SetVal("text", ToWS("[" .. n .. "]"))
	scene:AddWidget3D(w, {sizeX = 1.8, sizeY = 0}, pos, false, true, 120,
		WIDGET_3D_BIND_POINT_HIGH, 0.7, 1.2)
	if not scene:IsAddedAsWidget3D(w) then w:DestroyWidget(); return false end
	remove(n)
	if id then
		for other, mark in pairs(marks) do
			if mark.id == id then remove(other) end
		end
		object.AttachWidget3D(id, scene, w, 1.2)
	else
		scene:SetWidget3DVisibleUnattached(w, true)
	end
	marks[n] = { scene = scene, widget = w, id = id }
	w:Show(true)
	return true
end

function R.mark(n, ground)
	if n == 0 then R.clear(); return end
	if not settings.enabled or not colors[n] then chatSay(L.RAID_MARK_HINT); return end
	local id
	if not ground then
		id = avatar.GetTarget()
		if not id then chatSay(L.RAID_MARK_HINT); return end
	end
	if not place(n, id, avatar.GetPos()) then chatSay(L.RAID_MARK_FAILED) end
end

-- Opt-in. The leader types a short message in chat. Never send text, execute
-- commands, or accept coordinates/IDs taken from the body of a chat message.
function R.receive(_event, p)
	if not settings.enabled or not settings.raid.receiveMarks or not p or not p.senderUniqueId
		or not p.msg or p.isEcho then return end
	local kind, digit = FromWS(p.msg):match("^MBM ([+]?)([0-8])$")
	if not digit then return end
	local api = R.api()
	if not api or p.senderUniqueId ~= api.GetLeader() then return end
	local leader = R.member(api, p.senderId)
	if not leader or leader.uniqueId ~= p.senderUniqueId or not object.IsExist(p.senderId) then return end
	local n = tonumber(digit)
	if n == 0 then R.clear(); return end
	local id
	if kind ~= "+" then
		id = unit.GetPrimaryTarget(p.senderId)
		if not id then return end
	end
	place(n, id, object.GetPos(p.senderId))
end

-- Native markers are regular spells or consumables in the client. Discovery
-- is explicit, never a scan on every settings rebuild, frame or bag event.
local native

local function markName(name)
	if not name then return "" end
	return (FromWS(name):gsub("<[^>]+>", ""):match("^%s*(.-)%s*$"))
end

local function inventory()
	if containerLib.IsOpen(ITEM_CONT_INVENTORY) then return containerLib.GetItems(ITEM_CONT_INVENTORY) or {} end
	return {}
end

function R.findNative()
	local known, found = {}, {}
	for name in L.RAID_NATIVE_TARGETS:gmatch("[^,]+") do known[name] = "target" end
	for name in L.RAID_NATIVE_AREAS:gmatch("[^,]+") do known[name] = "area" end
	known[L.RAID_REMOVER] = "remove"
	for _, spell in ipairs(avatar.GetSpellBook() or {}) do
		local info = spellLib.GetDescription(spell)
		local name = markName(info and info.name)
		if known[name] then found[name] = { name = name, kind = known[name], spell = spell } end
	end
	for slot, id in pairs(inventory()) do
		if itemLib.IsItem(id) then
			local name = markName(itemLib.GetName(id))
			local old = found[name]
			if known[name] and (not old or (old.slot and slot < old.slot)) then
				found[name] = { name = name, kind = known[name], slot = slot, item = id }
			end
		end
	end
	native = {}
	for _, entry in pairs(found) do native[#native + 1] = entry end
	table.sort(native, function(a, b) return a.name < b.name end)
	return native
end

function R.forgetNative()
	native = nil
end

-- Only wired to a mouse button, never invoked from chat, timers or events.
local function activate(entry)
	local battle = matchMaking.GetCurrentBattleInfo()
	if not settings.enabled or (battle and battle.isPvE == false) then return false end
	local area = entry.kind == "area"
	local target = avatar.GetTarget()
	if entry.kind == "target" and (not target or not object.IsExist(target)) then return false end
	if entry.spell then
		local spell = entry.spell
		if not avatar.HasSpell(spell) then return false end
		local desc = spellLib.GetDescription(spell)
		if markName(desc and desc.name) ~= entry.name or not spellLib.CanRunAvatar(spell) then return false end
		if area then avatar.RunAESpell(spell, avatar.GetPos()) else avatar.RunSpell(spell) end
	else
		local id = entry.item
		if inventory()[entry.slot] ~= id or not itemLib.IsItem(id) or markName(itemLib.GetName(id)) ~= entry.name then
			return false
		end
		if area then
			local pos = avatar.GetPos()
			if not itemLib.IsPointed(id) or not avatar.CheckCanUseItemOnPoint(id, pos, true) then return false end
			avatar.UseItemOnPoint(id, pos)
		else
			if not avatar.CheckCanUseItem(id, true) then return false end
			avatar.UseItem(id)
		end
	end
	return true
end

function R.nativeOptions(ACH, args)
	args.nativeHeader = ACH:Header(L.RAID_NATIVE, 7)
	args.discover = ACH:Execute(L.RAID_FIND, nil, 8, function()
		R.findNative()
		MBM_opt.reopen()
	end)
	if not native then return end
	if #native == 0 then args.empty = ACH:Description(L.RAID_EMPTY, 9); return end
	for i, entry in ipairs(native) do
		local label = (entry.item and L.RAID_ITEM or L.RAID_SPELL) .. entry.name
		if entry.kind == "area" then label = label .. L.RAID_FEET end
		args["native" .. i] = ACH:Execute(label, nil, 9 + i / 100, function()
			if not activate(entry) then chatSay(L.RAID_NATIVE_FAILED) end
		end, nil, entry.item ~= nil or entry.kind == "remove", "full")
	end
end
