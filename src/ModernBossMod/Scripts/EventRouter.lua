-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- EventRouter.lua — единый диспетчер движковых событий в модули боссов.
-- Аналог bossUtilityFrame combat-log диспетчера BigWigs, на событиях Allods:
--   EVENT_OBJECT_COMBAT_STATUS_CHANGED  -> engage / win / wipe
--   EVENT_MOB_ACTION_PROGRESS_START     -> касты (RegisterCast); модель ModernUI, см. ниже
--   EVENT_OBJECT_BUFF_ADDED/REMOVED     -> баффы/дебаффы (RegisterBuff)
--
-- КАСТЫ (как в ModernUI Init.lua OnMobActionStart): настоящий каст с кастбаром идёт НЕ
-- через BUFF_PROGRESS (ненадёжно — не у всех способностей есть buff-progress), а через
-- EVENT_MOB_ACTION_PROGRESS_START — ГЛОБАЛЬНОЕ событие (PE НЕ нужен) для всех мобов в
-- радиусе. params: id (кастер), name (WString — имя действия/спелла), duration, progress,
-- spellId. unit.GetMobActionProgress сюда НЕ годится (C-ошибка «not a Mob» на игроках).
--
-- Модуль сопоставляет способность с постоянным ID ресурса или именем из события.
-- У снятого баффа читаем только поля события: экземпляр уже может быть уничтожен.
--
-- Для КАСТА objectId = params.id = КАСТЕР (напр. адд), цели в событии нет — её берут
-- отдельно (unit.GetTarget, и только если кастер — текущая цель аватара).
--------------------------------------------------------------------------------

MBM_trackedMobs = {} -- objectId -> displayName

-- Имя из WString-поля события (снимает rich-text теги + обрезает пробелы). Имена только
-- из тегов (после срезки пусто/пробел) -> nil: матчить нечего, и не засоряем скан/хэндлеры.
local function evName(ws)
	if not ws then return nil end
	local s = FromWS(ws)
	if type(s) ~= "string" then return nil end
	-- теги и крайние пробелы есть у единиц имён — паттерны гоняем только по ним
	if s:find("<", 1, true) then s = s:gsub("<[^>]+>", "") end
	local c1, c2 = s:byte(1), s:byte(-1)
	if c1 == 32 or c1 == 9 or c2 == 32 or c2 == 9 or c2 == 10 or c2 == 13 or c1 == 10 or c1 == 13 then
		s = s:gsub("^%s+", ""):gsub("%s+$", "")
	end
	if s == "" then return nil end
	return s
end

-- Индекс «имя способности -> кто её ждёт»: { {mod, key}, ... } в порядке включения
-- модулей. Событие с посторонним именем (а их в рейде подавляющее большинство)
-- отсеивается одним обращением к таблице вместо трёх обходов всех модулей зоны
-- (в Обсерватории их пятнадцать). Пересобирается при включении / выключении модуля.
local nameIndex = {}
local resourceIndex = { spell = {}, buff = {} }
local declaredKeys = {}

local function addMatch(index, value, mod, key)
	local list = index[value]
	if not list then list = {}; index[value] = list end
	list[#list + 1] = { mod = mod, key = key }
end

function mbmRebuildNameIndex()
	nameIndex = {}
	resourceIndex = { spell = {}, buff = {} }
	declaredKeys = {}
	for i = 1, #MBM_enabledModules do
		local mod = MBM_enabledModules[i]
		for name, key in pairs(mod._nameToKey) do addMatch(nameIndex, name, mod, key) end
		if mod.abilityResourceIds then
			local byKind = { spell = {}, buff = {} }
			declaredKeys[mod] = byKind
			for kind, index in pairs(resourceIndex) do
				for id, key in pairs(mod.abilityResourceIds[kind] or {}) do
					byKind[kind][key] = true
					addMatch(index, id, mod, key)
				end
			end
		end
	end
end

local function declaredAbility(mod, kind, id)
	local ids = mod.abilityResourceIds and mod.abilityResourceIds[kind]
	return ids and ids[id]
end

local function namedAbility(mod, kind, name, id)
	local key = mod._nameToKey[name]
	local byKind = id and declaredKeys[mod]
	local keys = byKind and byKind[kind]
	if keys and keys[key] then return nil end
	return key
end

function mbmAbilityKey(mod, kind, name, id)
	return declaredAbility(mod, kind, id) or namedAbility(mod, kind, name, id)
end

local function matchingAbilities(kind, name, resource)
	local named = nameIndex[name]
	local index = resourceIndex[kind]
	local id = next(index) and mbmAbilityResourceId(resource)
	if not id then return named end
	local exact = index[id]
	if not named then return exact, id end
	local matches = {}
	if exact then
		for i = 1, #exact do matches[i] = exact[i] end
	end
	for i = 1, #named do
		local entry = named[i]
		if not declaredAbility(entry.mod, kind, id) and namedAbility(entry.mod, kind, name, id) then
			matches[#matches + 1] = entry
		end
	end
	if #matches > 0 then return matches, id end
	return nil, id
end

-- Имя баффа из события. Доступно и на ADD, и на REMOVE.
local function evBuffName(params) return evName(params and params.buffName) end

-- Отображаемое имя объекта как Lua-строка ------------------------------------
-- object.GetName на ИСЧЕЗНУВШЕМ объекте даёт C-ошибку «interactive object not
-- found» (pcall её НЕ глушит — спам в лог при скане флуда баффов на despawn-аддах).
-- Гейтим неткидающим object.IsExist (как CoolBuffs).
function mbmObjectName(objectId)
	if not objectId then return nil end
	if not object.IsExist(objectId) then return nil end
	local ws = object.GetName(objectId)
	if not ws then return nil end
	return FromWS(ws)
end

function mbmEncounterOwnsMob(mod, id)
	if not (mod.engaged and id) then return false end
	return id == mod.bossId or mod.enableMobs[MBM_trackedMobs[id]] or (mod._watched and mod._watched[id])
end

local function liveBuffInfo(buffId, resource)
	if resource then return object.GetBuffInfo(resource) or false end
	if buffId and object.IsValidBuff(buffId) then return object.GetBuffInfo(buffId) or false end
	return false
end

local function buffDynamic(sample, buffId)
	if sample.dynamic == nil then
		sample.dynamic = buffId and object.GetBuffDynamicInfo(buffId) or false
	end
	return sample.dynamic
end

local function buildBuffArgs(params, key, bname, isRemove, sample)
	local dyn, tex
	if not isRemove then
		dyn = buffDynamic(sample, params.buffId)
		tex = sample.info and sample.info.texture or nil
	end
	return {
		objectId    = params.objectId,
		buffId      = params.buffId,
		key         = key,
		name        = bname,
		sysName     = params.sysName,
		resourceId  = sample.resourceId,
		durationMs  = dyn and dyn.durationMs or 0,
		remainingMs = dyn and dyn.remainingMs or 0,
		stackCount  = dyn and dyn.stackCount or 1,
		texture     = tex,
		removed     = isRemove,
	}
end

-- Encounter, scan, WatchUnit and recording hold independent AceEvent claims.
local rosterIds, recordedBuffIds = {}, {}
local rosterDirty, rosterHasUnresolved = false, false
local recordStacks = {}
local peChangedId
local goneSince = {}
local nextCombatCheckMs = 0

function mbmSyncRecordBuffs()
	local recording = mbmRecActive()
	local removals = recording
	if not removals then
		for _, mod in ipairs(MBM_enabledModules) do
			if mod.engaged and mod.trackRemoval then removals = true; break end
		end
	end
	if not removals and not next(recordedBuffIds) and not next(recordStacks) then return end
	local wanted = {}
	if removals then
		for id in pairs(rosterIds) do wanted[id] = true end
	end
	if recording then
		for id in pairs(MBM_trackedMobs) do wanted[id] = true end
	end
	for id in pairs(recordedBuffIds) do
		if not wanted[id] then
			ModernBossMod:UnregisterPersonalEvent("EVENT_OBJECT_BUFF_REMOVED", id, "record")
		end
	end
	for id in pairs(wanted) do
		if not recordedBuffIds[id] then
			ModernBossMod:RegisterPersonalEvent("EVENT_OBJECT_BUFF_REMOVED", id, MBM_OnBuffRemoved, "record")
		end
	end
	recordedBuffIds = wanted
	-- While recording, include other raid members and watched encounter units.
	local stacks = {}
	if recording then
		for _, mod in ipairs(MBM_enabledModules) do
			if mod.engaged and mod.recordStacks then
				for id in pairs(rosterIds) do stacks[id] = true end
				for id in pairs(mod._watched or {}) do stacks[id] = true end
			end
		end
	end
	for id in pairs(recordStacks) do
		if not stacks[id] then ModernBossMod:UnregisterPersonalEvent("EVENT_OBJECT_BUFF_CHANGED", id, "record") end
	end
	for id in pairs(stacks) do
		if not recordStacks[id] then
			ModernBossMod:RegisterPersonalEvent("EVENT_OBJECT_BUFF_CHANGED", id, MBM_OnBuffChanged, "record")
		end
	end
	recordStacks = stacks
end

local function setEncounterRoster(wanted, myId)
	for id in pairs(rosterIds) do
		if not wanted[id] then
			ModernBossMod:UnregisterPersonalEvent("EVENT_OBJECT_BUFF_ADDED", id, "encounter")
		end
	end
	for id in pairs(wanted) do
		if not rosterIds[id] then
			ModernBossMod:RegisterPersonalEvent("EVENT_OBJECT_BUFF_ADDED", id, MBM_OnBuffAdded, "encounter")
		end
	end
	rosterIds = wanted
	for _, mod in ipairs(MBM_enabledModules) do
		if mod.engaged and mod.OnRosterChanged then mod:OnRosterChanged(wanted) end
	end
	if peChangedId ~= myId then
		if peChangedId then
			ModernBossMod:UnregisterPersonalEvent("EVENT_OBJECT_BUFF_CHANGED", peChangedId, "encounter")
		end
		if myId then
			ModernBossMod:RegisterPersonalEvent("EVENT_OBJECT_BUFF_CHANGED", myId, MBM_OnBuffChanged, "encounter")
		end
		peChangedId = myId
	end
	mbmSyncRecordBuffs()
end

local function refreshEncounterRoster()
	rosterDirty = false
	rosterHasUnresolved = false
	local wanted = {}
	local myId = avatar.IsExist() and avatar.GetId() or nil
	if myId then wanted[myId] = true end
	for _, member in ipairs(mbmIterMembers(true)) do
		if member.id then wanted[member.id] = true
		else rosterHasUnresolved = true end
	end
	setEncounterRoster(wanted, myId)
end

local function onRosterChanged()
	MBM_opt.raid.invalidateReport()
	if MBM_inEncounter then rosterDirty = true end
end

local lastStack = {}   -- module -> objectId -> ability -> last stack count

local pendingExit = {}
local function cancelExit(id)
	if pendingExit[id] then
		ModernBossMod:CancelTimer(pendingExit[id])
		pendingExit[id] = nil
	end
end

local function releaseTrackedMob(id)
	cancelExit(id)
	MBM_trackedMobs[id] = nil
	goneSince[id] = nil
	mbmClearCast(id)
	ModernBossMod:UnregisterPersonalEvent("EVENT_OBJECT_BUFF_ADDED", id, "boss")
	ModernBossMod:UnregisterPersonalEvent("EVENT_OBJECT_BUFF_REMOVED", id, "boss")
	ModernBossMod:UnregisterPersonalEvent("EVENT_OBJECT_BUFF_CHANGED", id, "boss")
end

function mbmEncounterEnded(ended)
	if ended then lastStack[ended] = nil end
	local engaged = false
	for i = 1, #MBM_enabledModules do
		if MBM_enabledModules[i].engaged then engaged = true; break end
	end
	MBM_inEncounter = engaged
	for id, name in pairs(MBM_trackedMobs) do
		local kept = false
		local mods = MBM_modulesByMob[name] or {}
		for i = 1, #mods do
			if mods[i].engaged then kept = true; break end
		end
		if not kept then releaseTrackedMob(id) end
	end
	if engaged then
		mbmSyncRecordBuffs()
	else
		rosterDirty, rosterHasUnresolved = false, false
		nextCombatCheckMs = 0
		setEncounterRoster({})
		if not MBM_scanMode then mbmResetCasts() end
	end
end

local function buffTooltip(resource)
	local tip = resource and object.GetBuffTooltipInfo(resource)
	return mbmPlainAbilityDescription(tip and tip.description)
end

-- Диагностика: дамп ВСЕХ баффов объекта с именем и тултипом. object.GetBuffsInfo по
-- умолчанию НЕ игнорирует невидимые баффы (3-й арг ignoreInvisible=false), так что скрытые
-- баффы тоже попадут — этим ищем надёжный сигнал сложности Обсерватории (per-boss easy/
-- normal/hard), не завязанный на перк искры (перк-бафф «Вершитель истории» есть не у всех).
-- Зовётся из /mbm buffs (событие, не фрейм-хэндлер — log разрешён).
function mbmDumpBuffs(objectId, label)
	if not objectId then return end
	local nm  = mbmObjectName(objectId) or "?"
	local all = object.GetBuffsInfo(objectId)
	if type(all) ~= "table" then log("BUFF-DUMP " .. tostring(label) .. " " .. nm .. " :: <none>"); return end
	local n = 0
	for _, info in pairs(all) do
		local bname = info and info.name and evName(info.name)
		if bname then
			n = n + 1
			local tip = buffTooltip(info.buffId)
			log(string.format('BUFF-DUMP %s %s :: name="%s"%s', tostring(label), nm, bname,
				tip and (' tip="' .. tip .. '"') or ''))
		end
	end
	if n == 0 then log("BUFF-DUMP " .. tostring(label) .. " " .. nm .. " :: <empty>") end
end

-- Personal event claims are shared across addons. Check that the carrier belongs to this fight.
local function mobMatches(id, expected)
	local name = MBM_trackedMobs[id] or mbmObjectName(id)
	if type(expected) == "table" then return name and expected[name] end
	return expected == name
end

local function buffOwnerOk(mod, objectId, key, casterId)
	local mob = mod.buffMobs and mod.buffMobs[key]
	if mob then return mobMatches(objectId, mob) end
	if casterId and not mbmEncounterOwnsMob(mod, casterId) then
		local expected = mod.buffCasters and mod.buffCasters[key]
		if not (expected and mobMatches(casterId, expected)) then return false end
	end
	return rosterIds[objectId] or mbmEncounterOwnsMob(mod, objectId)
end

local function isWatchedCarrier(objectId)
	for i = 1, #MBM_enabledModules do
		local mod = MBM_enabledModules[i]
		if mod.engaged and mod._watched and mod._watched[objectId] then return true end
	end
	return false
end

local function captureBuff(list, objectId, buffId, resource, casterId, info)
	local sourceChecked = casterId ~= nil or info ~= nil
	for i = 1, #list do
		local mod, key = list[i].mod, list[i].key
		local relevant = casterId and mbmEncounterOwnsMob(mod, casterId)
			or not casterId and mod.engaged and buffOwnerOk(mod, objectId, key)
		if relevant and not mbmAbilityObserved(mod, key, "buff", resource) then
			if not resource and info == nil then
				info = liveBuffInfo(buffId)
				resource = info and info.buffId or nil
				casterId = casterId or (info and info.casterId) or nil
				sourceChecked = true
			elseif not sourceChecked then
				sourceChecked = true
				if buffId and object.IsValidBuff(buffId) then
					local instance = object.GetBuffInfo(buffId, false)
					casterId = instance and instance.casterId
				end
			end
			if (resource or info) and mbmEncounterOwnsMob(mod, casterId or objectId) then
				mbmCacheAbility(mod, key, "buff", resource, info and info.texture, buffId)
			end
		end
	end
	return info, resource, casterId
end

-- Скан-проход (BuffEncyclopedia CheckAllUnits): пройтись по живым баффам объекта и
-- наполнить кэш заранее, не дожидаясь BUFF_ADDED по каждой способности. Один вызов
-- object.GetBuffsInfo -> hash<buffId, info>. Зовётся на engage для босса и аватара.
function mbmScanBuffs(objectId)
	if not objectId then return end
	local all = object.GetBuffsInfo(objectId)
	if type(all) ~= "table" then return end
	for buffId, info in pairs(all) do
		local bname = info and info.name and evName(info.name)
		local list = info and matchingAbilities("buff", bname, info.buffId)
		if list then captureBuff(list, objectId, buffId, info.buffId, info.casterId, info) end
	end
end

-- Скан-диагностика: каждое уникальное ИМЯ логируется один раз за сессию -> в лог.
-- Дедуп раздельный по ТИПУ (КАСТ/БАФФ): один и тот же спелл часто приходит и баффом
-- (мгновенным, dur=0), и кастом — общий ключ по имени глушил бы КАСТ после БАФФа.
local scanSeen = {}
local scanHpSeen = {}  -- objectId -> последний залогированный HP% (запись по изменению)
-- Скан-логирование часто происходит из ПОЛЛИНГА в OnFrame (frame handler), где
-- common.Log* ЗАПРЕЩЁН («Log* from frame handler is prohibited»). Поэтому строки
-- копим в очередь, а сливаем в лог из EVENT_SECOND_TIMER (это событие, не фрейм-хэндлер).
local scanQueue = {}
function mbmResetScan()
	scanSeen = {}; scanHpSeen = {}; scanQueue = {}
end
-- Слить накопленные скан-строки в mods.txt. Зовётся из EVENT_SECOND_TIMER (не фрейм-хэндлер).
function MBM_FlushScan()
	if #scanQueue > 0 then
		for i = 1, #scanQueue do log(scanQueue[i]) end
		scanQueue = {}
	end
	mbmFlushLog()   -- слить и общую log()-очередь (log копит: Log* из фрейма запрещён)
	mbmRecFlush()   -- и запись боя (/mbm rec)
	mbmFlushAbilityInfo()
	mbmPerfSecond() -- /mbm perf: закрыть секундную корзину
end

-- durMs передаётся явно (касты: params.duration); иначе берём из buffId (баффы).
local function scanLog(kind, objectId, sysName, bname, buffId, durMs, resource, sample)
	if not MBM_scanMode or not bname then return end
	local resourceId = mbmAbilityResourceId(resource)
	local seenKey = tostring(kind) .. "\1" .. tostring(resourceId or bname)
	if scanSeen[seenKey] then return end
	scanSeen[seenKey] = true
	local mob = mbmObjectName(objectId) or "?"
	if not durMs and sample then
		local dyn = buffDynamic(sample, buffId)
		durMs = dyn and dyn.durationMs or nil
	end
	local dur = durMs and fmtRemainingMs(durMs) or "?"
	if buffId and not resource then
		if sample.info == nil then sample.info = liveBuffInfo(buffId) end
		resource = sample.info and sample.info.buffId
		resourceId = mbmAbilityResourceId(resource)
	end
	local producerText = ""
	if buffId and object.IsValidBuff(buffId) then
		local producer = object.GetBuffProducer(buffId)
		if producer then
			local producerKind, producerResource = mbmSourceResource(producer)
			producerText = string.format(" caster=%s producerKind=%s producerRid=%s", tostring(producer.casterId or "-"),
				producerKind, tostring(mbmAbilityResourceId(producerResource) or "-"))
		end
	end
	local tip = buffId and buffTooltip(resource)
	scanQueue[#scanQueue + 1] = string.format('%s %s :: name="%s" sys=%s dur=%s rid=%s%s%s',
		kind, mob, bname, tostring(sysName), dur, tostring(resourceId or "-"), producerText,
		tip and (' tip="' .. tip .. '"') or '')
end

-- Лог HP босса в скане (по изменению %). objectId должен быть мобом (на игроке HP-инфо
-- ограничено, но valuePercents обычно есть; зовём только для боссов/целей-мобов).
local function scanHpLog(objectId, pct)
	if not pct or scanHpSeen[objectId] == pct then return end
	scanHpSeen[objectId] = pct
	scanQueue[#scanQueue + 1] = string.format('HP %s :: %d%%', mbmObjectName(objectId) or "?", pct)
end

-- Лог РОСТА СТАКОВ в скане (BUFF_CHANGED). Дедуп по имя+стак — каждый уровень один раз.
-- BUFF_CHANGED-PE включён только на себе -> логируем стаки своих дебаффов («Раскол брони»).
local function scanLogStack(objectId, buffId, bname, sample)
	if not MBM_scanMode or not bname then return end
	local dyn = buffDynamic(sample, buffId)
	local stk = dyn and dyn.stackCount or 1
	local seenKey = L.SCAN_STACK .. "\1" .. bname .. "\1" .. tostring(stk)
	if scanSeen[seenKey] then return end
	scanSeen[seenKey] = true
	scanQueue[#scanQueue + 1] = string.format('%s %s :: name="%s" stack=%d',
		L.SCAN_STACK, mbmObjectName(objectId) or "?", bname, stk)
end

--------------------------------------------------------------------------------
-- Per-boss сложность Обсерватории. matchMaking отдаёт лишь ИНСТАНС-дефолт (в Обсе всегда
-- NORMAL), а сложность выбирается на КАЖДОГО босса. Надёжный сигнал (из /mbm buffs): hard-
-- бафф «Вызов» на самом БОССЕ (tip «Сложность приключения значительно увеличена…»); в
-- обычном режиме у босса баффов нет. Normal/easy уточняем перк-баффом искры на аватаре
-- (tip «в обычных/лёгких боях Обсерватории»), но он есть НЕ у всех — потому primary = босс.
--------------------------------------------------------------------------------

local function objHasBuffNamed(objectId, wantName)
	if not (objectId and wantName) then return false end
	local all = object.GetBuffsInfo(objectId)
	if type(all) ~= "table" then return false end
	for _, info in pairs(all) do
		local bn = info and info.name and evName(info.name)
		if bn == wantName then return true end
	end
	return false
end

-- Сложность по тултипу перк-баффа искры на аватаре (только у кого взят перк). Гейт по
-- L.OBS_TIP_ZONE, чтобы не ловить чужие баффы со словом «сложных» (напр. «Защитники Сарнаута»).
local function avatarObsPerkDifficulty()
	local myId = avatar.IsExist() and avatar.GetId() or nil
	if not myId then return nil end
	local all = object.GetBuffsInfo(myId)
	if type(all) ~= "table" then return nil end
	local zone = L.OBS_TIP_ZONE
	for buffId, info in pairs(all) do
		if info and info.name and evName(info.name) then
			local tip = buffTooltip(buffId)
			if tip and tip:find(zone, 1, true) then
				if     L.OBS_TIP_HARD   and tip:find(L.OBS_TIP_HARD, 1, true)   then return "HARD"
				elseif L.OBS_TIP_NORMAL and tip:find(L.OBS_TIP_NORMAL, 1, true) then return "NORMAL"
				elseif L.OBS_TIP_EASY   and tip:find(L.OBS_TIP_EASY, 1, true)   then return "EASY" end
			end
		end
	end
	return nil
end

-- Определить сложность боя Обсерватории на engage и закэшировать в MBM_obsDifficulty
-- (nil, если не Обся или не определено -> mbmDifficulty упадёт на matchMaking-дефолт).
function mbmDetectObsDifficulty(bossId)
	if not (L and MBM_currentZone == L.INSTANCE_OBSERVATORY) then return end
	if objHasBuffNamed(bossId, L.OBS_HARD_BUFF) then MBM_obsDifficulty = "HARD"; return end
	MBM_obsDifficulty = avatarObsPerkDifficulty()  -- nil без перка -> фолбэк на matchMaking
end

--------------------------------------------------------------------------------
-- Combat status: engage / win / wipe
--------------------------------------------------------------------------------

local function moduleHasMobInCombat(mod)
	for _, name in pairs(MBM_trackedMobs) do
		if mod.enableMobs[name] then return true end
	end
	return false
end

local function endMobCombat(id, dead, confirmed)
	local name = MBM_trackedMobs[id]
	if not name then return end
	local mods = MBM_modulesByMob[name] or {}
	-- For multi-part fights, death can arrive one frame after combat-off.
	if not dead and not confirmed then
		if pendingExit[id] then return end
		for _, mod in ipairs(mods) do
			if mod.engaged and mod.WaitForDeath and mod:WaitForDeath(id) and object.IsExist(id) then
				pendingExit[id] = ModernBossMod:ScheduleTimer(function()
					pendingExit[id] = nil
					if not object.IsExist(id) then
						goneSince[id] = goneSince[id] or common.GetAbsTimeMs()
					elseif object.IsDead(id) then
						endMobCombat(id, true)
					elseif not object.IsInCombat(id) then
						endMobCombat(id, false, true)
					end
				end, 0.25)
				return
			end
		end
	end
	releaseTrackedMob(id)
	for i = 1, #mods do
		local mod = mods[i]
		-- A multi-part encounter owns its outcome, including periods without a mob.
		if mod.engaged and mod.OnMobEnd then
			mod:OnMobEnd(id, name, dead, not moduleHasMobInCombat(mod))
		elseif mod.engaged then
			if mod.bossId == id then
				if dead then mod._bossDead = true end
				if not mod._bossDead then mod:Wipe() end
			end
			if mod.engaged and not moduleHasMobInCombat(mod) then
				if mod._bossDead then mod:Win() else mod:Wipe() end
			end
		end
	end
	mbmSyncRecordBuffs()
end

-- Snapshot only on recovery. Never replay application handlers for old buffs.
local function currentBuffs(mod, id)
	local result = {}
	for _, info in pairs(object.GetBuffsInfo(id) or {}) do
		local rid = mbmAbilityResourceId(info.buffId)
		local key = mbmAbilityKey(mod, "buff", evName(info.name), rid)
		if key then result[key] = info end
	end
	return result
end

function mbmRestorePhase(mod)
	local health = object.GetHealthInfo(mod.bossId)
	local pct = health and health.valuePercents
	mod.state.hp = pct
	mod.state.waitingHealth = not pct and mod._healthTriggers ~= nil
	mod.state.restoring = true
	for _, trigger in ipairs(mod._healthTriggers or {}) do
		trigger.fired = pct and pct <= trigger.pct or false
	end
	if mod.OnResume then
		mod:OnResume(pct, currentBuffs(mod, mod.bossId), currentBuffs(mod, avatar.GetId()))
	end
	mod.state.restoring = nil
end

local retries = {}
function mbmCancelDiscovery()
	for _, timers in pairs(retries) do
		for _, handle in ipairs(timers) do ModernBossMod:CancelTimer(handle) end
	end
	retries = {}
end

local function beginMobCombat(id, resumed, retry)
	if next(MBM_modulesByMob) == nil or MBM_trackedMobs[id] then return end
	local pb = mbmPerfB
	if pb then pb.combatEv = pb.combatEv + 1 end
	local name = mbmObjectName(id)
	if (not name or name == "") and object.IsExist(id) and object.IsMob(id) then
		if not retry and not retries[id] then
			local timers = {}
			retries[id] = timers
			for i, delay in ipairs({ 0.25, 1 }) do
				timers[i] = ModernBossMod:ScheduleTimer(function()
					if retries[id] ~= timers then return end
					if i == 2 then retries[id] = nil end
					if object.IsExist(id) and object.IsMob(id) and object.IsInCombat(id) and not object.IsDead(id) then
						beginMobCombat(id, "name", true)
					end
				end, delay)
			end
		end
		return
	end
	retries[id] = nil
	local mods = MBM_modulesByMob[name]
	if not mods or #mods == 0 or not object.IsMob(id) then return end

	for _, mod in ipairs(mods) do
		if mod.replaceMissingBoss and mod.engaged and name == mod.primaryMob and mod.bossId
			and mod.bossId ~= id and not object.IsExist(mod.bossId) then
			mod:Reset(true, "CUT")
			resumed = "replacement"
		end
	end
	local hadEncounter = MBM_inEncounter
	MBM_trackedMobs[id] = name
	ModernBossMod:RegisterPersonalEvent("EVENT_OBJECT_BUFF_ADDED", id, MBM_OnBuffAdded, "boss")
	ModernBossMod:RegisterPersonalEvent("EVENT_OBJECT_BUFF_REMOVED", id, MBM_OnBuffRemoved, "boss")
	ModernBossMod:RegisterPersonalEvent("EVENT_OBJECT_BUFF_CHANGED", id, MBM_OnBuffChanged, "boss")
	local isBoss, fresh = false, false
	for i = 1, #mods do
		local mod = mods[i]
		if name == mod.primaryMob then isBoss = true end
		if not mod.engaged then fresh = true end
	end
	if isBoss then mbmDetectObsDifficulty(id)
	elseif fresh then mbmDetectObsDifficulty(nil) end

	for i = 1, #mods do
		local mod = mods[i]
		local primary = name == mod.primaryMob
		if not mod.engaged then
			-- A direct combat event can also arrive well into the fight.
			local reason = resumed
			if primary and not reason and mod.latePullHP then
				local hp = object.GetHealthInfo(id)
				if not hp or not hp.valuePercents or hp.valuePercents <= mod.latePullHP then reason = "health" end
			end
			mod:Engage(id, primary, reason)
		elseif primary and not mod.OnMobStart then
			mod:SetBoss(id, resumed)
		end
		if mod.OnMobStart then mod:OnMobStart(id, name, resumed) end
	end
	if hadEncounter then
		mbmSyncRecordBuffs()
	else
		nextCombatCheckMs = common.GetAbsTimeMs() + 1000
		mbmRefreshTarget()
		refreshEncounterRoster()
		mbmScanBuffs(avatar.IsExist() and avatar.GetId() or nil)
	end
	mbmScanBuffs(id)
end

function MBM_OnCombatStatus(_event, params)
	local id = params and params.objectId
	if not id or not next(MBM_modulesByMob) then return end
	if avatar.IsExist() and id == avatar.GetId() then
		if params.inCombat then mbmResumeEncounter("combat") end
		return
	end
	if not params.inCombat then retries[id] = nil end
	if params.inCombat then
		cancelExit(id)
		beginMobCombat(id)
	elseif MBM_trackedMobs[id] then
		-- Combat-off can race despawn. Keep the existing grace period for
		-- a late death confirmation, without querying a missing object.
		if object.IsExist(id) then
			endMobCombat(id, object.IsDead(id))
		else
			goneSince[id] = goneSince[id] or common.GetAbsTimeMs()
		end
	end
end

function mbmResumeEncounter(reason, ids)
	if next(MBM_modulesByMob) == nil or not avatar.IsExist() then return end
	if reason ~= "combat" and not object.IsInCombat(avatar.GetId()) then return end
	for _, id in ipairs(ids or avatar.GetUnitList() or {}) do
		if object.IsExist(id) and object.IsMob(id) and object.IsInCombat(id) and not object.IsDead(id) then
			beginMobCombat(id, reason or "zone")
		end
	end
end

local function onUnitDeadChanged(_event, params)
	local id = params and params.unitId
	local name = id and MBM_trackedMobs[id]
	if not name or not object.IsExist(id) then return end
	local dead = object.IsDead(id)
	local mods = MBM_modulesByMob[name] or {}
	for i = 1, #mods do
		-- Preserve a confirmed death even when the object despawns in this frame.
		if dead and mods[i].engaged and mods[i].OnMobEnd then
			endMobCombat(id, true)
			return
		end
		if mods[i].bossId == id then mods[i]._bossDead = dead end
	end
end

local function reconcileCombat(now)
	if not MBM_inEncounter or now < nextCombatCheckMs then return end
	nextCombatCheckMs = now + 1000
	for id in pairs(MBM_trackedMobs) do
		if object.IsExist(id) then
			goneSince[id] = nil
			local dead = object.IsDead(id)
			if dead or not object.IsInCombat(id) then endMobCombat(id, dead) end
		else
			local since = goneSince[id] or now
			goneSince[id] = since
			if now - since >= MBM_BOSS_GONE_MS then endMobCombat(id, false) end
		end
		if not MBM_inEncounter then break end
	end
	return true
end

--------------------------------------------------------------------------------
-- START is primary. Poll a visible boss or the current mob target when the
-- nominal action ends or no START arrived. Only one observation per action.
local lastAction = {}
local lastEventMs = {}
local targetId, targetIsMob, targetSynced
local CAST_START_TOLERANCE_MS = 150

function mbmResetCasts()
	for id in pairs(lastAction) do mbmStopCastBars(id) end
	lastAction, lastEventMs = {}, {}
end

function mbmClearCast(id)
	if not id then return end
	if lastAction[id] then mbmStopCastBars(id) end
	lastAction[id], lastEventMs[id] = nil, nil
end

function mbmRefreshTarget()
	targetId = avatar.GetTarget()
	targetIsMob = targetId and object.IsExist(targetId) and object.IsMob(targetId)
	targetSynced = true
	return targetId
end

local function targetMob()
	if not targetSynced then mbmRefreshTarget() end
	return targetIsMob and targetId or nil
end

local function onUnitsChanged(_event, params)
	if params then
		MBM_opt.raid.despawn(params.despawned)
		if params.spawned and next(params.spawned) then
			mbmResumeEncounter("spawn", params.spawned)
			for _, mod in ipairs(MBM_enabledModules) do
				if mod.engaged and mod.OnUnitsSpawned then
					mod:OnUnitsSpawned(params.spawned)
					if MBM_recMode and mod.recordStacks then mbmSyncRecordBuffs() end
				end
			end
		end
	end
	if not params or not (MBM_inEncounter or MBM_scanMode) then return end
	local now
	for _, id in ipairs(params.despawned or {}) do
		mbmClearCast(id)
		if id == targetId then targetIsMob = false end
		if rosterIds[id] then rosterDirty = true end
		if MBM_trackedMobs[id] and not goneSince[id] then
			now = now or common.GetAbsTimeMs()
			goneSince[id] = now
		end
	end
	for _, id in ipairs(params.spawned or {}) do
		goneSince[id] = nil
		if id == targetId and object.IsExist(id) then targetIsMob = object.IsMob(id) end
		if rosterHasUnresolved or rosterIds[id] then rosterDirty = true end
	end
end

local function casterOk(mod, key, id)
	local caster = mod.castMobs and mod.castMobs[key]
	if caster then return mobMatches(id, caster) end
	return mbmEncounterOwnsMob(mod, id)
end

local function buildCastArgs(objectId, key, bname, spellId, duration, progress)
	local tex = spellId and spellLib.GetIcon(spellId) or nil
	return {
		objectId   = objectId,    -- = КАСТЕР (не цель!)
		key        = key,         -- стабильный ключ модуля
		name       = bname,       -- имя действия
		spellId    = spellId,
		durationMs = duration or 0,
		progressMs = progress or 0,
		texture    = tex,         -- TextureId спелла -> icon для Bar/Message
	}
end

-- Зафиксировать действие кастера.
local function recCast(objectId, name, duration, atMs, spellId, resourceId)
	for i = 1, #MBM_enabledModules do
		local mod = MBM_enabledModules[i]
		if mod.engaged then
			local key = mbmAbilityKey(mod, "spell", name, resourceId)
			if (key and casterOk(mod, key, objectId)) or (not key and mbmEncounterOwnsMob(mod, objectId)) then
				mbmRecCast(mod, key, objectId, name or "", duration, atMs, spellId)
			end
		end
	end
end

local function hadCastMatch(list, mod, key)
	if not list then return false end
	for i = 1, #list do
		if list[i].mod == mod and list[i].key == key then return true end
	end
	return false
end

local function duplicateChannel(list, objectId, startMs, duration)
	-- Some channels emit new STARTs with zero progress throughout one cast.
	for i = 1, #list do
		local mod, key = list[i].mod, list[i].key
		if mod.engaged and mod.mergeCast == key and mod.bossId == objectId then
			local untilMs = mod.state.mergeUntil
			if untilMs and startMs < untilMs then return true end
			mod.state.mergeUntil = startMs + (duration or 0)
		end
	end
end

-- И событие, и опрос могут увидеть каст с задержкой. Его старт — now минус progress.
local function noteCast(objectId, wsName, duration, progress, spellId, now)
	if not objectId then return end
	local bname = evName(wsName)
	if not (bname or spellId) then mbmClearCast(objectId); return end
	local agoMs = math.max(0, progress or 0)
	local startMs = now - agoMs
	local previous = lastAction[objectId]
	local sameCast
	if previous and math.abs(previous.startMs - startMs) <= CAST_START_TOLERANCE_MS then
		if previous.spellId and spellId then
			sameCast = previous.spellId == spellId
		else
			sameCast = previous.name == bname or not (previous.name and bname)
		end
		if sameCast then
			local gainedId = spellId and not previous.spellId
			local gainedName = bname and not previous.name
			if not (gainedId or gainedName) then return end
			bname = bname or previous.name
			spellId = spellId or previous.spellId
		end
	end
	-- A poll can provide a SpellId absent from the START payload.
	local list, resourceId = matchingAbilities("spell", bname, spellId)
	if not sameCast and list and duplicateChannel(list, objectId, startMs, duration) then return end
	if previous and not sameCast then mbmStopCastBars(objectId) end
	if list or MBM_trackedMobs[objectId] or objectId == targetId or MBM_scanMode then
		lastAction[objectId] = { name = bname, spellId = spellId, matches = list, startMs = startMs }
	else
		lastAction[objectId] = nil
	end
	if MBM_scanMode then scanLog(L.SCAN_CAST, objectId, nil, bname, nil, duration, spellId) end
	if not sameCast and mbmRecActive() then
		recCast(objectId, bname, duration, startMs, spellId, resourceId)
	end
	if not list then return end
	local pb = mbmPerfB
	if pb then pb.castHit = pb.castHit + 1 end
	for i = 1, #list do
		local mod, key = list[i].mod, list[i].key
		-- только в бою: `not mod.bossId` здесь был истинен у любого невзведённого модуля,
		-- и имя каста случайного моба в радиусе давало алерт и полосу
		if mod.engaged and casterOk(mod, key, objectId) then
			local args = nil
			local alreadyDispatched = sameCast and hadCastMatch(previous.matches, mod, key)
			if not alreadyDispatched then
				local m = MBM_castHandlers[mod]
				local method = m and m[key]
				local fn = method and mod[method]
				if fn then
					args = buildCastArgs(objectId, key, bname or mod:SpellText(key), spellId, duration, progress)
					fn(mod, args)
				end
			end
			-- A cast handler can claim an add through WatchUnit on its first cast.
			if spellId then
				mbmCacheAbility(mod, key, "spell", spellId, args and args.texture)
			end
			-- применение способности: таймер до следующего (и без обработчика у модуля)
			if not alreadyDispatched and mod.timers and mod.timers[key] then
				mbmTimersNote(mod, key, objectId, "cast", now, agoMs, args and args.texture)
			end
		end
	end
end

function MBM_OnMobActionStart(_event, params)
	if not (MBM_inEncounter or MBM_scanMode) or not params or not params.id then return end
	local pb = mbmPerfB
	if pb then pb.castEv = pb.castEv + 1 end
	local now = common.GetAbsTimeMs()
	if MBM_trackedMobs[params.id] or params.id == targetId then
		lastEventMs[params.id] = now + math.max(0, (params.duration or 0) - (params.progress or 0))
	end
	noteCast(params.id, params.name, params.duration, params.progress, params.spellId, now)
end

function MBM_OnMobActionFinish(_event, params)
	if params then mbmClearCast(params.id) end
end

local function pollMobCast(id, now)
	local fresh = lastEventMs[id]
	if fresh and now < fresh then return end
	local pb = mbmPerfB
	if pb then pb.poll = pb.poll + 1 end
	local info = unit.GetMobActionProgress(id)
	if info then
		noteCast(id, info.name, info.duration, info.progress, info.spellId, now)
	else
		mbmClearCast(id)
	end
end

local HEALTH_POLL_MS = 250
local function pollMobHealth(mod, now)
	local trig = mod._healthTriggers
	if not (trig or MBM_scanMode or MBM_recMode) then return end
	if now - (mod._hpPollMs or 0) < HEALTH_POLL_MS then return end
	mod._hpPollMs = now
	local health = object.GetHealthInfo(mod.bossId)
	local pct = health and health.valuePercents
	if not pct then return end
	if mod.state.waitingHealth then
		mbmRestorePhase(mod)
		if mod.tactics then mbmRenderTactics(mod) end
	elseif mod.state.hp ~= pct then
		mod.state.hp = pct
		if mod.OnHealthValue then mod:OnHealthValue(pct) end
	end
	for i = 1, trig and #trig or 0 do
		local t = trig[i]
		if not t.fired and pct <= t.pct then
			t.fired = true
			local fn = t.method and mod[t.method]
			if fn then fn(mod, t.pct) end
		end
	end
	if MBM_recMode then mbmRecHp(mod, now, pct) end
	if MBM_scanMode then scanHpLog(mod.bossId, pct) end
end

function MBM_PollCasts(nowMs)
	if not (MBM_inEncounter or MBM_scanMode) then return end
	local now = nowMs or common.GetAbsTimeMs()
	local checked = reconcileCombat(now)
	if rosterDirty then refreshEncounterRoster() end
	local tgt = targetMob()
	local targetPolled = false
	for i = 1, #MBM_enabledModules do
		local mod = MBM_enabledModules[i]
		local id = mod.engaged and mod.bossId
		-- Reuse the existence check already made for this mob in the same tick.
		if id and MBM_trackedMobs[id] and ((checked and not goneSince[id]) or object.IsExist(id)) then
			pollMobCast(id, now)
			pollMobHealth(mod, now)
			if id == tgt then targetPolled = true end
		end
	end
	if tgt and not targetPolled and object.IsExist(tgt) then
		pollMobCast(tgt, now)
		if MBM_scanMode then
			local health = object.GetHealthInfo(tgt)
			scanHpLog(tgt, health and health.valuePercents)
		end
	end
end

--------------------------------------------------------------------------------
-- Баффы / дебаффы (BUFF_ADDED / REMOVED) — имя из события (работает и на remove).
--------------------------------------------------------------------------------

local function dispatchBuff(params, isRemove, bname, list, sample, changed)
	local objectId = params.objectId
	for i = 1, #list do
		local mod, key = list[i].mod, list[i].key
		if mod.engaged and (not changed or (mod.refreshBuffs and mod.refreshBuffs[key]))
			and buffOwnerOk(mod, objectId, key, sample.casterId) then
			local handlers = MBM_buffHandlers[mod]
			local method = handlers and handlers[key]
			local fn = method and mod[method]
			local timer = not changed and not isRemove and mod.timers and mod.timers[key]
			if fn or (timer and timer.source == "buff") then
				if not isRemove and sample.info == nil then sample.info = liveBuffInfo(params.buffId, params.resourceId) end
				local args = buildBuffArgs(params, key, bname or mod:SpellText(key), isRemove, sample)
				if fn then fn(mod, args) end
				if timer and timer.source == "buff" then
					mbmTimersNote(mod, key, objectId, "buff", common.GetAbsTimeMs(), 0, args.texture)
				end
			end
		end
	end
end

local function recBuff(params, isRemove, bname, resource, resourceId, sample, changed)
	local objectId = params.objectId
	local nowMs, durMs
	for i = 1, #MBM_enabledModules do
		local mod = MBM_enabledModules[i]
		local key = mbmAbilityKey(mod, "buff", bname, resourceId)
		-- An exact encounter effect may be applied by a player or an unseen object.
		-- Keep the source for diagnosis without relaxing the warning filter.
		local diagnostic = mod.recordStacks and key and mod.recordDetails[key]
			and declaredAbility(mod, "buff", resourceId) and (rosterIds[objectId] or mbmEncounterOwnsMob(mod, objectId))
		if mod.engaged and (diagnostic or buffOwnerOk(mod, objectId, key, sample.casterId)) then
			local on
			if mod.bossId == objectId or mod.enableMobs[MBM_trackedMobs[objectId]] then on = "mob"
			elseif rosterIds[objectId] then on = objectId == peChangedId and "me" or "pl"
			else on = "w" end
			if not nowMs then
				nowMs = common.GetAbsTimeMs()
				local dyn = not isRemove and buffDynamic(sample, params.buffId)
				durMs = dyn and dyn.durationMs or 0
				if not isRemove and not resource then
					if sample.info == nil then sample.info = liveBuffInfo(params.buffId) end
					resource = sample.info and sample.info.buffId
				end
			end
			local extra
			if mod.recordDetails and mod.recordDetails[key] then
				local dyn = sample.dynamic
				extra = string.format(' stack=%s caster=%s sys="%s"', tostring(dyn and dyn.stackCount or "-"),
					tostring(sample.casterId or "-"), params.sysName or "")
			end
			if changed then
				if extra then mbmRecRawChange(mod, key, objectId, nowMs, resourceId, extra) end
			else
				mbmRecBuff(mod, key, objectId, bname or "", on, isRemove, durMs, nowMs, resource, extra)
			end
		end
	end
end

local function dispatchStack(params, isRemove, isAdd, bname, list, sample)
	local objectId = params.objectId
	for i = 1, #list do
		local mod, key = list[i].mod, list[i].key
		local handlers = MBM_stackHandlers[mod]
		local method = handlers and handlers[key]
		if method and mod.engaged and buffOwnerOk(mod, objectId, key, sample.casterId) then
			local byObject = lastStack[mod]
			local seen = byObject and byObject[objectId]
			if isRemove then
				if seen then seen[key] = nil end
			else
				local dyn = buffDynamic(sample, params.buffId)
				local count = dyn and dyn.stackCount or 1
				if isAdd or not seen or seen[key] ~= count then
					if not byObject then byObject = {}; lastStack[mod] = byObject end
					if not seen then seen = {}; byObject[objectId] = seen end
					seen[key] = count
					if MBM_recMode then mbmRecStack(mod, key, objectId, count, common.GetAbsTimeMs()) end
					local fn = mod[method]
					if fn then
						if sample.info == nil then sample.info = liveBuffInfo(params.buffId, params.resourceId) end
						fn(mod, buildBuffArgs(params, key, bname or mod:SpellText(key), false, sample))
					end
				end
			end
		end
	end
end

local function onBuffEvent(params, isRemove, isAdd, withBuffHandlers)
	local id = params and params.objectId
	if not id then return end
	if not MBM_scanMode and not (MBM_inEncounter and (rosterIds[id] or MBM_trackedMobs[id] or isWatchedCarrier(id))) then return end
	local pb = mbmPerfB
	if pb then pb.buffEv = pb.buffEv + 1 end
	local bname = evBuffName(params)
	local resource = params.resourceId
	if not (bname or resource) then return end
	local list, resourceId = matchingAbilities("buff", bname, resource)
	local recording = withBuffHandlers and MBM_recMode and mbmRecActive()
	if not (list or MBM_scanMode or recording) then return end
	local sample = { casterId = params.casterId, resourceId = resourceId }
	if isAdd and list then
		sample.info, resource, sample.casterId = captureBuff(list, params.objectId, params.buffId, resource, params.casterId)
	end
	if MBM_scanMode and bname then
		if isAdd then
			scanLog(L.SCAN_BUFF, params.objectId, params.sysName, bname, params.buffId, nil, resource, sample)
		elseif not withBuffHandlers then
			scanLogStack(params.objectId, params.buffId, bname, sample)
		end
	end
	if recording then
		recBuff(params, isRemove, bname, resource, resourceId, sample)
	elseif not withBuffHandlers and list and MBM_recMode then
		for i = 1, #list do
			local details = list[i].mod.recordDetails
			if details and details[list[i].key] then
				recBuff(params, false, bname, resource, resourceId, sample, true)
				break
			end
		end
	end
	if not list then return end
	if pb then pb.buffHit = pb.buffHit + 1 end
	dispatchBuff(params, isRemove, bname, list, sample, not withBuffHandlers)
	dispatchStack(params, isRemove, isAdd, bname, list, sample)
end

function MBM_OnBuffAdded(_event, params)   onBuffEvent(params, false, true,  true)  end
function MBM_OnBuffRemoved(_event, params) onBuffEvent(params, true,  false, true)  end
function MBM_OnBuffChanged(_event, params) onBuffEvent(params, false, false, false) end

--------------------------------------------------------------------------------
-- Прямые движковые события -> модули, у кого зарегистрирован RegisterEvent
--------------------------------------------------------------------------------

function MBM_dispatchEngineEvent(eventName, params)
	for i = 1, #MBM_enabledModules do
		local mod = MBM_enabledModules[i]
		local m = MBM_eventHandlers[mod]
		local method = m and m[eventName]
		if method then
			local fn = mod[method]
			if fn then fn(mod, params) end
		end
	end
end

--------------------------------------------------------------------------------
-- Регистрация роутера в движке (зовётся из Init.lua)
--------------------------------------------------------------------------------

function MBM_registerRouter()
	-- Phase 1: подписки через AceEvent (CallbackHandler-сигнатура (event,
	-- params); те же функции служат method-ами для PE-claims — overwrite-
	-- идемпотентность CallbackHandler «одна подписка на (owner, event)»
	-- гарантирует отсутствие мультифайра).
	ModernBossMod:RegisterEvent("EVENT_OBJECT_COMBAT_STATUS_CHANGED", MBM_OnCombatStatus)
	ModernBossMod:RegisterEvent("EVENT_UNIT_DEAD_CHANGED", onUnitDeadChanged)
	ModernBossMod:RegisterEvent("EVENT_UNITS_CHANGED", onUnitsChanged)
	for _, event in ipairs({
		"EVENT_GROUP_CHANGED", "EVENT_GROUP_MEMBER_ADDED", "EVENT_GROUP_MEMBER_REMOVED", "EVENT_GROUP_MEMBER_CHANGED",
		"EVENT_RAID_CHANGED", "EVENT_RAID_MEMBER_ADDED", "EVENT_RAID_MEMBER_REMOVED", "EVENT_RAID_MEMBER_CHANGED",
	}) do
		ModernBossMod:RegisterEvent(event, onRosterChanged)
	end
	ModernBossMod:RegisterEvent("EVENT_MOB_ACTION_PROGRESS_START",  MBM_OnMobActionStart)   -- касты (источник 1)
	ModernBossMod:RegisterEvent("EVENT_MOB_ACTION_PROGRESS_FINISH", MBM_OnMobActionFinish)  -- сброс дедупа каста
	ModernBossMod:RegisterEvent("EVENT_OBJECT_BUFF_ADDED",   MBM_OnBuffAdded)
	ModernBossMod:RegisterEvent("EVENT_OBJECT_BUFF_REMOVED", MBM_OnBuffRemoved)
	ModernBossMod:RegisterEvent("EVENT_OBJECT_BUFF_CHANGED", MBM_OnBuffChanged)  -- рост стаков (RegisterStack)
	ModernBossMod:RegisterEvent("EVENT_SECOND_TIMER", MBM_FlushScan)  -- слив скан-очереди (не из фрейм-хэндлера!)
	ModernBossMod:RegisterEvent("EVENT_ADDON_LOAD_STATE_CHANGED", function(event, params)
		mbmFlushAbilityOnAddonState(event, params)
		if params and (params.state == ADDON_STATE_UNLOADING or params.state == ADDON_STATE_RELOADING)
			and params.name == common.GetAddonSysName() then
			mbmRecFinalize()
			mbmSyncRecordBuffs()
		end
	end)
	-- касты (источник 2) — поллинг unit.GetMobActionProgress в тике, см. MBM_PollCasts
end
