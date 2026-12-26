-- SPDX-License-Identifier: GPL-3.0-or-later
-- One snapshot per request. Never select targets or walk through other players'
-- equipment without an active inspection.
local R = {}
MBM_opt.raid = R

function R.api()
	if raid.IsExist() then return raid end
	if group.IsExist() then return group end
end

function R.admin(api)
	if not api then return false end
	if api.IsLeader() then return true end
	if api == raid then
		local me = avatar.GetUniqueId()
		for _, id in pairs(raid.GetLeaderHelpers() or {}) do
			if id == me then return true end
		end
	end
	return false
end

function R.roster(api)
	if api == raid then return raid.GetMembers() end
	if api == group then return { group.GetMembers() } end
	return { { { id = avatar.GetId(), name = object.GetName(avatar.GetId()) } } }
end

-- Extra exact names accept seasonal items without treating every stat buff as food.
local function addNames(map, list, category)
	for name in list:gmatch("[^,]+") do
		name = name:match("^%s*(.-)%s*$")
		if name ~= "" then map[name] = category end
	end
end

local function rules()
	local map = {}
	addNames(map, L.RAID_FOODS, "food")
	addNames(map, L.RAID_FLASKS, "flask")
	for prefix in L.RAID_SHOP_PREFIXES:gmatch("[^,]+") do
		for stat in L.RAID_SHOP_STATS:gmatch("[^,]+") do map[prefix .. " " .. stat] = "shop" end
	end
	local cfg = settings.raid
	addNames(map, cfg.food, "food")
	addNames(map, cfg.flask, "flask")
	addNames(map, cfg.shop, "shop")
	local artifacts = {}
	addNames(artifacts, cfg.artifacts, true)
	return map, artifacts
end

local function clean(name)
	return (FromWS(name):gsub("<[^>]+>", ""):match("^%s*(.-)%s*$"))
end

-- Short procs can have the same generic stat names as provisions.
function R.foodDuration(buff)
	return not buff.durationMs or buff.durationMs >= 600000
end

function R.buffName(buff)
	if buff.name and buff.isPositive ~= false then return clean(buff.name) end
end

local function aspects(name)
	return name == L.ASPECT_DEFENSE or name == L.ASPECT_HEALING
		or name == L.ASPECT_ASSAULT or name == L.ASPECT_SUPPORT
end

local function effects(id, map, artifacts)
	if not object.HasBuffManager(id) then return L.RAID_UNKNOWN, nil end
	local buffs = object.GetBuffsInfo(id, true, false)
	if not buffs then return L.RAID_UNKNOWN, nil end
	local counts, seen, aspect, active = { food = 0, flask = 0, shop = 0 }, {}, nil, {}
	for _, b in pairs(buffs) do
		local name = R.buffName(b)
		if name then
			if aspects(name) then aspect = name end
			local kind = map[name]
			if kind and not seen[name] and (kind ~= "food" or R.foodDuration(b)) then
				counts[kind] = counts[kind] + 1
				seen[name] = true
			end
			if artifacts[name] then active[#active + 1] = name end
		end
	end
	table.sort(active)
	return string.format(L.RAID_EFFECTS, counts.food, counts.flask, counts.shop,
		aspect or L.RAID_NO_ASPECT), table.concat(active, ", ")
end

-- Only a player's own effective value is exposed. For others sum raw gear
-- and enchants, using the index in GetInnateStats when an item omits sysName.
local function lifesteal(stats, index)
	if not stats then return end
	for k, stat in pairs(stats) do
		if stat.sysName == "ENUM_InnateStats_Lifesteal" or stat.sysName == "Lifesteal" then return stat, k end
	end
	if index then return stats[index], index end
end

local function equipment(id)
	local own = id == avatar.GetId()
	local ids = unit.HasEquipment(id) and unit.GetEquipmentItemIds(id, ITEM_CONT_EQUIPMENT)
	if not ids or not next(ids) then
		if not own then return end
		ids = {}
	end
	local names = {}
	for i, slot in ipairs({ DRESS_SLOT_ARTIFACT1, DRESS_SLOT_ARTIFACT2, DRESS_SLOT_ARTIFACT3 }) do
		local item = ids[slot]
		local info = item and itemLib.GetItemInfo(item)
		names[i] = info and info.name and clean(info.name) or (item and "?" or "-")
	end
	local stat, index = lifesteal(avatar.GetInnateStats())
	local value = stat and stat.effective
	if not own then
		local sum, known = 0, false
		local complete = true
		for _, item in pairs(ids) do
			local bonus = itemLib.GetBonus(item)
			if not bonus then complete = false end
			local part = bonus and lifesteal(bonus.innateStats, index)
			if part and (part.base or part.enchants or part.effective) then
				known = true
				if part.base or part.enchants then sum = sum + (part.base or 0) + (part.enchants or 0)
				else sum = sum + part.effective end
			end
		end
		value = complete and known and sum or nil
	end
	return { names = names, own = own, value = value, time = common.GetAbsTimeMs() }
end

local gear, pending = {}, nil
local function inspected()
	if not avatar.IsInspectAllowed() or not avatar.IsTargetInspected() then return end
	local info = avatar.GetInspectInfo()
	local target = avatar.GetTarget()
	if target and info and info.playerId == target and object.IsExist(target) then return target end
end

function R.member(api, id)
	if not id or not api then return end
	for g, members in ipairs(R.roster(api)) do
		for _, m in ipairs(members) do
			if m.id == id and m.uniqueId then return m, g end
		end
	end
end

function R.capture()
	local api = R.api()
	if not settings.enabled or not R.admin(api) then return end
	local id = inspected()
	if not id then return end
	local m = R.member(api, id)
	if not m then return end
	local data = equipment(id)
	if data then data.uid = m.uniqueId end
	gear[id] = data
	return data
end

function R.inspect()
	local api, id = R.api(), avatar.GetTarget()
	if not id or not settings.enabled or not R.admin(api) or not R.member(api, id)
		or id == avatar.GetId() or not object.IsExist(id) or not avatar.IsInspectAllowed() then
		chatSay(L.RAID_INSPECT_HINT)
		return
	end
	if avatar.IsTargetInspected() then
		if inspected() then R.audit(true) else chatSay(L.RAID_INSPECT_HINT) end
	else
		pending = { id = id, time = common.GetAbsTimeMs() }
		avatar.StartInspect(id)
	end
end

function R.inspectionStarted()
	local request = pending
	pending = nil
	if request and request.id == inspected() and common.GetAbsTimeMs() - request.time < 5000 then
		R.audit(true)
	else
		R.capture()
	end
end

function R.resetGear()
	gear, pending = {}, nil
end

local function gearText(data, allowed, active)
	if not data then
		return L.RAID_GEAR_UNKNOWN .. (active and active ~= "" and " | " .. L.RAID_ACTIVE .. active or "")
	end
	local names = {}
	for i, name in ipairs(data.names) do
		local base = name:gsub(" [IVX]+$", "")
		local label = name
		if name ~= "-" and name ~= "?" and next(allowed) then
			label = (allowed[name] or allowed[base]) and "+" .. name or "?" .. name
		end
		names[i] = label
	end
	local n = data.value
	local label = data.own and L.RAID_LIFE or L.RAID_GEAR_LIFE
	local value = n and string.format("%.0f", n) or "?"
	if n and (n <= 0 or n < settings.raid.minimum) then value = value .. "!" end
	return table.concat(names, " / ") .. " | " .. label .. value
end

function R.audit(targetOnly, silent)
	local api = R.api()
	if not settings.enabled or (api and not R.admin(api)) then chatSay(L.RAID_DENIED); return end
	local map, artifacts = rules()
	local now = common.GetAbsTimeMs()
	local target = api and inspected()
	if target then R.capture() end
	for id, data in pairs(gear) do
		if now - data.time > 60000 or now < data.time then gear[id] = nil end
	end
	local lines = {}
	for g, members in ipairs(R.roster(api)) do
		for _, m in ipairs(members) do
			local id = m.id
			if not targetOnly or (id and id == target) then
				local prefix = g .. ". " .. FromWS(m.name) .. " | "
				local line = L.RAID_UNKNOWN
				local far = (api == raid and m.state == RAID_MEMBER_STATE_FAR)
					or (api == group and m.state == GROUP_MEMBER_STATE_FAR)
				if id and not far and object.IsExist(id) and object.IsPlayer(id) then
					local summary, active = effects(id, map, artifacts)
					local data = gear[id]
					if id == avatar.GetId() then data = equipment(id)
					elseif data and (data.uid ~= m.uniqueId or not avatar.IsInspectAllowed()) then
						gear[id], data = nil, nil
					end
					line = summary .. " | " .. gearText(data, artifacts, active)
				end
				lines[#lines + 1] = prefix .. line
			end
		end
	end
	if not silent then
		for _, line in ipairs(lines) do chatSay(line) end
	end
	return lines
end
