-- SPDX-License-Identifier: GPL-3.0-or-later
-- Personal ready-check snapshot. The roster audit uses broader categories.
local R = MBM_opt.raid
local categories, byName, byResource
local function initRules()
	categories = {
		{ label = L.CONS_ATTACK_FOOD, names = L.CONS_ATTACK_FOODS, food = true },
		{ label = L.CONS_DEFENSE_FOOD, names = L.CONS_DEFENSE_FOODS, food = true },
		{ label = L.CONS_FLASK, names = L.CONS_FLASKS },
		-- Client 635. Only extract BuffResources, not the essences and tinctures in the same groups.
		{ label = L.CONS_DEFENSE_EXTRACT, names = L.CONS_DEFENSE_EXTRACTS, resources = {
			133577817, 133577901, 133577961, 133577995, 740014514, 740014520,
			740014526, 740014532, 740014562, 740014568, 740014574, 740014580,
		} },
		{ label = L.CONS_ATTACK_EXTRACT, names = L.CONS_ATTACK_EXTRACTS, resources = {
			133577743, 133577779, 133577782, 133577906, 133577941, 133577949,
			133578007, 133578022, 133578023, 133578036, 739935223, 739935225,
			739935239, 740014538, 740014544, 740014550, 740014556,
		} },
	}
	byName, byResource = {}, {}
	for i, category in ipairs(categories) do
		for name in category.names:gmatch("[^,]+") do byName[name] = i end
		if category.resources then
			for _, id in ipairs(category.resources) do byResource[id] = i end
		end
	end
end

function R.consumableWarnings(buffs)
	if not byName then initRules() end
	local best, unknown, warnings = {}, {}, {}
	for _, buff in pairs(buffs) do
		local i = buff.isPositive ~= false and (byResource[mbmAbilityResourceId(buff.buffId)] or byName[R.buffName(buff)])
		if i and (not categories[i].food or R.foodDuration(buff)) then
			if buff.remainingMs == nil then
				unknown[i] = true
			else
				best[i] = math.max(best[i] or 0, buff.remainingMs)
			end
		end
	end
	for i, category in ipairs(categories) do
		local ms = best[i] or 0
		if not unknown[i] and ms < 300000 then
			local seconds = math.floor(ms / 1000)
			local status = ms == 0 and L.CONS_MISSING or string.format(L.CONS_LEFT, math.floor(seconds / 60), seconds % 60)
			warnings[#warnings + 1] = {
				label = category.label, status = status, color = ms == 0 and "ff7068" or "ffda63",
			}
		end
	end
	return warnings
end

local rows, timer, activeOption = {}, nil, nil

function R.hideConsumables()
	if timer then ModernBossMod:CancelTimer(timer) end
	timer, activeOption = nil, nil
	if R.consumablesFrame then R.consumablesFrame:Show(false) end
end

function R.applyConsumables()
	if activeOption and not settings.raid[activeOption] then R.hideConsumables() end
end

local function initRows(frame)
	frame:SetBackgroundColor({ r = 0.05, g = 0.05, b = 0.05, a = 0.75 })
	frame:GetChildChecked("InfoBoxTitle", false):SetVal("text", ToWS(L.CONS_TITLE))
	local desc = frame:GetChildChecked("InfoBoxRow", false):GetWidgetDesc()
	local function cell(name, y, left, right)
		local w = frame:CreateChildByDesc(desc)
		w:SetName(name)
		local p = w:GetPlacementPlain()
		p.posY, p.highPosY = y, y
		p.posX, p.highPosX = left, right
		w:SetPlacementPlain(p)
		return w
	end
	for i = 1, #categories do
		local y = 30 + (i - 1) * 22
		rows[i] = {
			label = cell("ConsumableRow" .. i, y, 8, 160),
			status = cell("ConsumableStatus" .. i, y, 208, 8),
		}
	end
end

local function showWarnings(warnings, option)
	local frame = R.consumablesFrame
	if not frame or #warnings == 0 then return end
	if #rows == 0 then initRows(frame) end
	for i, row in ipairs(rows) do
		local warning = warnings[i]
		if warning then
			row.label:SetFormat(mbmTextFormat("Allods Fantasy", 14, "NONE", "LEFT", warning.color))
			row.label:SetVal("text", ToWS(warning.label))
			row.status:SetFormat(mbmTextFormat("Allods Fantasy", 14, "NONE", "RIGHT", warning.color))
			row.status:SetVal("text", ToWS(warning.status))
		end
		row.label:Show(warning ~= nil)
		row.status:Show(warning ~= nil)
	end
	activeOption = option
	local p = frame:GetPlacementPlain()
	p.sizeY = 36 + #warnings * 22
	frame:SetPlacementPlain(p)
	frame:Show(true)
	timer = ModernBossMod:ScheduleTimer(R.hideConsumables, 10)
end

function R.checkConsumables(api, initiator)
	local option = api == raid and "consumablesRaid" or "consumablesGroup"
	if not settings.raid[option] or not initiator or initiator ~= api.GetLeader() then return end
	R.hideConsumables()
	if not avatar.IsExist() then return end
	local id = avatar.GetId()
	if not object.HasBuffManager(id) then return end
	local buffs = object.GetBuffsInfo(id, true, false)
	if not buffs then return end
	showWarnings(R.consumableWarnings(buffs), option)
end
