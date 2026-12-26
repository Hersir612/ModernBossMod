-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Loader.lua — lazy-активация модулей по зоне (аналог Loader.lua BigWigs).
-- Резидентная часть (роутер) слушает всегда; включаются только модули зоны.
--------------------------------------------------------------------------------

-- У сегментов общий набор модулей. При недоступной карте тот же рейд
-- определяется по имени инстанса. Первый сегмент остаётся ключом меню.
MBM_CITADEL_ZONES = {
	"Raid_11_0_Citadel_Segment_02", "Raid_11_0_Citadel_Segment_03",
	"Raid_11_0_Citadel_Segment_04", "Raid_11_0_Citadel_Segment_05",
	L.INSTANCE_CITADEL,
}

-- Идентификатор текущего LFG-инстанса по matchMaking. Нужен для инстансов БЕЗ своей
-- карты: у Обсерватории cartographer отдаёт map.sysName="ZonesMapUnknown", поэтому по
-- карте её не отличить от любого другого «безкарточного» места, и модули приходилось
-- вешать на world (грузились ВЕЗДЕ). matchMaking.GetCurrentBattleInfo().name стабильно
-- на всё время нахождения в инстанс-ивенте. Матчим по ИМЕНИ (как боссов) — resourceId
-- надёжнее (locale-независим), но его надо добывать сканом; см. mbmLogInstanceInfo.
-- Возвращает Lua-строку имени инстанса (обрезанные пробелы) или nil (не в инстансе).
function mbmCurrentInstance()
	local b = matchMaking.GetCurrentBattleInfo()
	if type(b) ~= "table" or not b.name then return nil end
	local nm = FromWS(b.name)
	if type(nm) ~= "string" then return nil end
	nm = nm:gsub("^%s+", ""):gsub("%s+$", "")
	if nm == "" then return nil end
	return nm
end

-- Диагностика для гейта инстанса (/mbm scan): сырое имя сражения + eventId + resourceId.
-- resourceId — locale-независимый ключ инстанса; если имя окажется нестабильным (суффикс
-- сложности и т.п.), матч можно перевести на него. Зовётся из scan-on (событие, не фрейм).
function mbmLogInstanceInfo()
	local b = matchMaking.GetCurrentBattleInfo()
	if type(b) ~= "table" then log("INSTANCE: <not in an instance event>"); return end
	local nm  = b.name and FromWS(b.name) or "?"
	local res = b.id and matchMaking.GetEventInfo(b.id)
	log(string.format('INSTANCE: name="%s" eventId=%s resourceId=%s',
		tostring(nm), tostring(b.id), tostring(res and res.resourceId)))
end

-- Ключ зоны для гейта модулей. Приоритет: стабильный sysName КАРТЫ зоны (в отличие от
-- sysName баффов он стабилен). "ZonesMapUnknown"/пусто = карта не резолвится -> фолбэк
-- на идентификатор LFG-инстанса (Обсерватория и пр.), затем служебное/локализованное имя.
function mbmCurrentZone()
	local info = cartographer.GetCurrentZoneInfo()
	local map  = type(info) == "table" and info.zonesMapId
		and cartographer.GetZonesMapInfo(info.zonesMapId)
	if type(map) == "table" and not map.isUnknown then
		local sn = map.sysName
		if type(sn) == "string" and sn ~= "" and sn ~= "ZonesMapUnknown" then return sn end
	end
	-- карта не резолвится -> инстанс-ивент (иначе модуль пришлось бы вешать на world)
	local inst = mbmCurrentInstance()
	if inst then return inst end
	-- Второй результат отмечает слабые подсказки на время загрузки карты.
	local sys = type(info) == "table" and info.sysZoneName
	if type(sys) == "string" and sys ~= "" and sys ~= "ZonesMapUnknown" then return sys, true end
	if type(map) == "table" and map.name then
		local s = FromWS(map.name)
		if type(s) == "string" and s ~= "" and s ~= "ZonesMapUnknown" then return s, true end
	end
	return nil, true
end

--- Пересчитать включённые модули под текущую зону. force — пересчитать, даже если
--- зона та же (аддон только что включили, /mbm demo выключили).
local function reloadZone(force, pending)
	local zone, weak = mbmCurrentZone()
	if not force then
		if zone == MBM_currentZone then return end
		if MBM_currentZone and MBM_indexOf(MBM_CITADEL_ZONES, MBM_currentZone) then
			if pending and weak and not MBM_modulesByZone[zone] then return end
			if zone and MBM_indexOf(MBM_CITADEL_ZONES, zone) then
				-- Не прерывать бой, запись и подписки при смене сегмента.
				MBM_currentZone = zone
				if not MBM_inEncounter then mbmResumeEncounter() end
				return
			end
		end
	end
	MBM_currentZone = zone
	mbmResetDifficulty()
	mbmCancelDiscovery()

	disableAllModules()

	if not (settings and settings.enabled) then return end

	-- модули конкретной зоны
	local mods = zone and MBM_modulesByZone[zone]
	if mods then
		for i = 1, #mods do enableModule(mods[i]) end
	end
	-- мировые модули (zoneId == nil) включены везде
	local world = MBM_modulesByZone[false]
	if world then
		for i = 1, #world do enableModule(world[i]) end
	end
	mbmResumeEncounter()

	log("zone ->", tostring(zone), "enabled:", #MBM_enabledModules)
end

local recheck
function mbmReloadZoneModules(force)
	if recheck then ModernBossMod:CancelTimer(recheck); recheck = nil end
	reloadZone(force, false)
end

-- Серверное событие может опередить обновление клиентской карты. После
-- серии событий ещё раз читаем карту, даже если первое чтение дало старую зону.
function MBM_OnZoneChanged()
	if MBM_demoMode or not settings.enabled then return end
	if recheck then ModernBossMod:CancelTimer(recheck) end
	reloadZone(false, true)
	recheck = ModernBossMod:ScheduleTimer(function()
		recheck = nil
		if not MBM_demoMode and settings.enabled and avatar.IsExist() then
			reloadZone(false, false)
		end
	end, 1)
end
