-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- BossPrototype.lua — DSL, наследуемый каждым модулем боса (через bossPrototype).
-- Аналог Core/BossPrototype.lua из BigWigs, адаптированный под Allods.
--------------------------------------------------------------------------------

MBM_castHandlers  = {}
MBM_buffHandlers  = {}
MBM_stackHandlers = {}
MBM_eventHandlers = {}

-- Phase 1: планировщик — AceTimer-3.0 (кадровый драйвер у библиотеки, ОДИН
-- frame handler на аддон). Контракт сохранён: fn получает МОДУЛЬ аргументом,
-- CancelAllTimers(self) чистит только таймеры этого модуля (Ace ведёт их по
-- owner-объекту). SimpleTimer живёт на отдельном owner-е и переживает Reset.
local AceTimer = LibStub("AceTimer-3.0")
local simpleTimerOwner = {}

--------------------------------------------------------------------------------
-- Регистрация enable-мобов и опций
--------------------------------------------------------------------------------

--- Мобы, при входе в бой с которыми модуль активируется.
--- В Allods у юнита нет sysName — матчим по ОТОБРАЖАЕМОМУ имени (object.GetName).
--- Передавай Lua-строки имён ровно как в игре (с учётом локали клиента).
--- ПЕРВОЕ имя — сам босс (primaryMob): по нему считается победа и к нему привязан
--- bossId; остальные — адды, которые тоже взводят бой, но его исход не решают.
function bossPrototype:RegisterEnableMob(...)
	for i = 1, select("#", ...) do
		local name = select(i, ...)
		if type(name) == "string" then
			self.enableMobs[name] = true
			if not self.primaryMob then self.primaryMob = name end
		end
	end
end

function bossPrototype:IsEnableMob(name)
	return self.enableMobs[name] == true
end

-- Проверка одиночного бита без зависимости от bit-библиотеки (флаги = степени 2).
local function hasBit(mask, flag)
	return math.floor((mask or 0) / flag) % 2 >= 1
end
-- Идемпотентно добавить бит.
local function orBit(mask, flag)
	if math.floor(mask / flag) % 2 < 1 then return mask + flag end
	return mask
end

--- Разобрать mod:GetOptions() в self.options (упорядоченный список key) и
--- self.optionDefaults[key] = маска флагов. Запись может быть строкой key или
--- таблицей { key, "FLAG", ... } (флаги ДОБАВЛЯЮТСЯ к стандартному набору — как BigWigs).
function bossPrototype:BuildOptions()
	self.options        = {}
	self.optionDefaults = {}
	-- обратная карта «отображаемое имя -> key» для матчинга по имени (sysName нестабилен)
	self._nameToKey = {}
	if type(self.spellNames) == "table" then
		for key, disp in pairs(self.spellNames) do
			if type(disp) == "string" and disp ~= "" then self._nameToKey[disp] = key end
		end
	end
	local raw = self.GetOptions and self:GetOptions()
	if type(raw) ~= "table" then return end
	for i = 1, #raw do
		local e = raw[i]
		local mask = MBM_FLAG_STD
		local key
		if type(e) == "table" then
			key = e[1]
			for j = 2, #e do
				local f = MBM_C[e[j]]
				if f then mask = orBit(mask, f) end
			end
		else
			key = e
		end
		if key ~= nil then
			self.options[#self.options + 1] = key
			self.optionDefaults[key] = mask
		end
	end
end

--- Дефолтная маска флагов способности (из GetOptions); неизвестный ключ -> std.
function bossPrototype:DefaultFlags(key)
	local d = self.optionDefaults
	if d and d[key] then return d[key] end
	return MBM_FLAG_STD
end

--- Эффективная маска: пользовательское переопределение (число) или дефолт.
function bossPrototype:GetFlags(key)
	local mo = settings and settings.moduleOptions and settings.moduleOptions[self.moduleName]
	local v = mo and mo[key]
	if type(v) == "number" then return v end
	return self:DefaultFlags(key)
end

--- Включён ли флаг flag (MBM_C.*) у способности key.
function bossPrototype:HasFlag(key, flag)
	return hasBit(self:GetFlags(key), flag)
end

--- Записать маску флагов способности и сохранить.
function bossPrototype:SetFlags(key, mask)
	if not settings then return end
	settings.moduleOptions = settings.moduleOptions or {}
	local mo = settings.moduleOptions[self.moduleName]
	if not mo then mo = {}; settings.moduleOptions[self.moduleName] = mo end
	mo[key] = mask
	saveSettings()
end

--- Переключить один флаг.
function bossPrototype:ToggleFlag(key, flag)
	local m = self:GetFlags(key)
	if hasBit(m, flag) then m = m - flag else m = m + flag end
	self:SetFlags(key, m)
end

-- Роль игрока по активному кросс-классовому аспекту (скан баффов аватара).
-- Имена аспектов берутся из локали (L.ASPECT_*), чтобы на cp1251-клиентах
-- совпадать с именами баффов (см. [[reference_modernui_cp1251_literals]]).
local roleByAspect
local function aspectRoleMap()
	if not roleByAspect then
		roleByAspect = {}
		if L then
			if L.ASPECT_DEFENSE  and L.ASPECT_DEFENSE  ~= "" then roleByAspect[L.ASPECT_DEFENSE]  = "TANK"   end
			if L.ASPECT_HEALING  and L.ASPECT_HEALING  ~= "" then roleByAspect[L.ASPECT_HEALING]  = "HEALER" end
			if L.ASPECT_ASSAULT  and L.ASPECT_ASSAULT  ~= "" then roleByAspect[L.ASPECT_ASSAULT]  = "DAMAGE"  end
			if L.ASPECT_SUPPORT  and L.ASPECT_SUPPORT  ~= "" then roleByAspect[L.ASPECT_SUPPORT]  = "SUPPORT" end
		end
	end
	return roleByAspect
end

local roleCache, roleCacheMs = nil, 0
--- Текущая роль главного игрока: "TANK"/"HEALER"/"DAMAGE" или nil (не определено).
function mbmMyRole()
	local nowMs = common.GetAbsTimeMs()
	if roleCacheMs ~= 0 and (nowMs - roleCacheMs) < 2000 then return roleCache end
	roleCacheMs, roleCache = nowMs, nil
	local myId = avatar.IsExist() and avatar.GetId() or nil
	if not myId then return nil end
	local map = aspectRoleMap()
	local buffs = object.GetBuffs(myId, true)
	if type(buffs) == "table" then
		for i = 1, #buffs do
			local info = object.GetBuffInfo(buffs[i])
			if info and info.name then
				local nm = FromWS(info.name) or ""
				nm = nm:gsub("<[^>]+>", "")
				local r = map[nm]
				if r then roleCache = r; break end
			end
		end
	end
	return roleCache
end

local diffCache, diffCacheMs = nil, 0
function mbmResetDifficulty()
	diffCache, diffCacheMs = nil, 0
end

--- Сложность текущего рейда: "EASY"/"NORMAL"/"HARD" или nil (не определена).
function mbmDifficulty()
	if MBM_currentZone and MBM_indexOf(MBM_CITADEL_ZONES, MBM_currentZone) then
		return "HARD", "citadel"
	end
	-- В Обсерватории сложность per-boss: matchMaking даёт лишь инстанс-дефолт. Приоритет —
	-- детект по hard-баффу босса «Вызов» (см. mbmDetectObsDifficulty, ставится на engage).
	if L and MBM_currentZone == L.INSTANCE_OBSERVATORY and MBM_obsDifficulty then
		return MBM_obsDifficulty, "observatory"
	end
	local nowMs = common.GetAbsTimeMs()
	if diffCacheMs ~= 0 and (nowMs - diffCacheMs) < 5000 then return diffCache, "cache" end
	diffCacheMs, diffCache = nowMs, nil
	local battle = matchMaking.GetCurrentBattleInfo()
	local eid = battle and battle.id
	local info = eid and matchMaking.GetEventInfo(eid)
	if not info then return nil, "unknown" end
	local mode = info.difficultyMode
	if type(mode) == "number" then
		if mode == ENUM_LFGEventDifficulty_Easy then diffCache = "EASY"
		elseif mode == ENUM_LFGEventDifficulty_Normal then diffCache = "NORMAL"
		elseif mode == ENUM_LFGEventDifficulty_Hard then diffCache = "HARD" end
		if diffCache then return diffCache, "matchmaking" end
	end
	-- В старом клиенте встречается системное имя сложности.
	---@cast info +{sysDifficultyMode: string?}
	local sys = info.sysDifficultyMode
	if type(sys) == "string" then
		if     sys:find("Easy", 1, true)   then diffCache = "EASY"
		elseif sys:find("Hard", 1, true)   then diffCache = "HARD"
		elseif sys:find("Normal", 1, true) then diffCache = "NORMAL" end
	end
	return diffCache, diffCache and "matchmaking" or "unknown"
end

--- Ограничена ли способность по роли и НЕ подходит ли моя роль.
-- Роль не определена (nil) -> не блокируем (fail-open, не прячем инфу).
function bossPrototype:RoleBlocked(key)
	local restricted = self:HasFlag(key, MBM_C.TANK) or self:HasFlag(key, MBM_C.HEALER)
		or self:HasFlag(key, MBM_C.DAMAGE) or self:HasFlag(key, MBM_C.SUPPORT)
	if not restricted then return false end
	local r = mbmMyRole()
	if not r then return false end  -- роль не определена -> не блокируем
	if r == "TANK"    and self:HasFlag(key, MBM_C.TANK)    then return false end
	if r == "HEALER"  and self:HasFlag(key, MBM_C.HEALER)  then return false end
	if r == "DAMAGE"  and self:HasFlag(key, MBM_C.DAMAGE)  then return false end
	if r == "SUPPORT" and self:HasFlag(key, MBM_C.SUPPORT) then return false end
	return true
end

--- Мастер-тумблер: всё выкл, если что-то включено; иначе вернуть дефолт-набор.
function bossPrototype:ToggleMaster(key)
	if self:GetFlags(key) ~= 0 then
		self:SetFlags(key, 0)
	else
		self:SetFlags(key, self:DefaultFlags(key))
	end
end

--------------------------------------------------------------------------------
-- Регистрация хэндлеров (вызывается из OnBossEnable)
--------------------------------------------------------------------------------

--- Каст босса/адда (EVENT_MOB_ACTION_PROGRESS_START). Ключ из spellNames.
--- abilityResourceIds.spell может сопоставить постоянный ID ресурса с этим ключом.
--- args = { objectId(кастер), key, name, spellId, durationMs, progressMs, texture }
function bossPrototype:RegisterCast(key, method)
	local m = MBM_castHandlers[self]
	if not m then m = {}; MBM_castHandlers[self] = m end
	m[key] = method or key
end

--- Наложение/снятие баффа (BUFF_ADDED/REMOVED). ID можно задать в abilityResourceIds.buff.
function bossPrototype:RegisterBuff(key, method)
	local m = MBM_buffHandlers[self]
	if not m then m = {}; MBM_buffHandlers[self] = m end
	m[key] = method or key
end

--- СТАК-дебафф: method(self, args) зовётся при первом наложении (BUFF_ADDED) и при
--- КАЖДОМ изменении числа стаков (BUFF_CHANGED). args.stackCount — текущее число стаков.
--- Для роста стаков нужен PE на BUFF_CHANGED — включён на СЕБЕ в бою (свои дебаффы).
function bossPrototype:RegisterStack(key, method)
	local m = MBM_stackHandlers[self]
	if not m then m = {}; MBM_stackHandlers[self] = m end
	m[key] = method or key
end

--- Триггер по ЗДОРОВЬЮ босса (порт BigWigs health-фаз). При падении HP босса до pct%
--- (или ниже) один раз зовётся method(self, pct). Поллится в OnFrame (MBM_PollHealth)
--- по object.GetHealthInfo(bossId).valuePercents — процент доступен даже для врагов.
function bossPrototype:RegisterHealth(pct, method)
	self._healthTriggers = self._healthTriggers or {}
	self._healthTriggers[#self._healthTriggers + 1] = { pct = pct, method = method, fired = false }
end

--- Включить приём баффов (ADDED/REMOVED) на конкретном юните — напр. адде, чтобы ловить
--- снятие/возврат его щита или дебаффы. PE снимается в Reset. Без дублей (счётчик PE 0-5).
function bossPrototype:WatchUnit(id)
	if not id then return end
	self._watched = self._watched or {}
	if self._watched[id] then return end
	self._watched[id] = true
	-- AceEvent v2 claims, владельцем служит модуль: фильтр разделяется со встречным
	-- набором/боссом/сканом и гаснет только когда ВСЕ владельцы отпустят.
	ModernBossMod:RegisterPersonalEvent("EVENT_OBJECT_BUFF_ADDED",   id, MBM_OnBuffAdded,   self)
	ModernBossMod:RegisterPersonalEvent("EVENT_OBJECT_BUFF_REMOVED", id, MBM_OnBuffRemoved, self)
end

--- Прямое движковое событие (например EVENT_UNIT_DIED-аналоги). method(self, params).
function bossPrototype:RegisterEvent(eventName, method)
	local m = MBM_eventHandlers[self]
	if not m then m = {}; MBM_eventHandlers[self] = m end
	m[eventName] = method or eventName
	-- роутер сам подписан на движковые события глобально; здесь только маршрут
end

function bossPrototype:UnregisterEvent(eventName)
	local m = MBM_eventHandlers[self]
	if m then m[eventName] = nil end
end

--------------------------------------------------------------------------------
-- Lifecycle (вызывается роутером)
--------------------------------------------------------------------------------

function bossPrototype:IsEnabled()  return self.enabled end
function bossPrototype:IsEngaged()  return self.engaged end
function bossPrototype:GetStage()   return self.stage end
function bossPrototype:SetStage(n)
	if n == self.stage then return end
	self.stage = n
	if self.engaged and self.tactics then mbmRenderTactics(self) end
	if self.engaged and (self._tm or MBM_recMode) then
		local nowMs = common.GetAbsTimeMs()
		if MBM_recMode then mbmRecStage(self, n, nowMs) end
		mbmTimersStage(self, nowMs)
	end
end

--- Сложность рейда (порт self:Normal()/Heroic()/Mythic() из BigWigs): для гейта механик
--- и разных таймингов по сложности. "EASY"/"NORMAL"/"HARD" или nil (не определена).
function bossPrototype:Difficulty() return mbmDifficulty()           end
function bossPrototype:Easy()       return mbmDifficulty() == "EASY"   end
function bossPrototype:Normal()     return mbmDifficulty() == "NORMAL" end
function bossPrototype:Hard()       return mbmDifficulty() == "HARD"   end

--- Вход в бой. Зовётся EventRouter-ом при первом combat-status engage-моба.
--- objectId — кто взвёл бой; isBoss = false, если это адд (первым в бой вошёл он):
--- тогда bossId остаётся пустым, пока в бой не войдёт сам босс (SetBoss).
function bossPrototype:Engage(objectId, isBoss, resumed)
	if self.engaged then return end
	self.engaged = true
	self.partial = resumed or nil
	self.stage   = resumed and 0 or 1
	self.state = {}
	if MBM_info.preview then mbmCloseInfo() end
	self.bossId  = (isBoss ~= false) and objectId or nil
	MBM_inEncounter = true
	mbmWakeFrame()          -- сторож босса и опрос кастов идут на тике
	mbmClearCast(objectId)  -- свежий пулл: не глушить первый каст
	if MBM_scanMode then
		log(self.moduleName, "ENGAGE", tostring(objectId), "diff=" .. tostring(mbmDifficulty() or "?"))
	end
	if resumed then
		if self.bossId then mbmRestorePhase(self) end
	elseif self.OnEngage then
		self:OnEngage(objectId)
	end
	if self.tactics then mbmRenderTactics(self) end
	-- таймеры до способностей: числа модуля (mod.timers) и выученное (Timers.lua)
	if MBM_recMode or self.timers then
		local nowMs = common.GetAbsTimeMs()
		if MBM_recMode then mbmRecEngage(self, objectId, isBoss ~= false, nowMs) end
		mbmTimersEngage(self, isBoss ~= false, nowMs)
	end
end

--- Босс вошёл в бой уже после своих аддов.
function bossPrototype:SetBoss(objectId, resumed)
	if self.engaged and not self.bossId then
		self.bossId = objectId
		self.partial = self.partial or resumed
		mbmClearCast(objectId)
		if self.partial then
			mbmRestorePhase(self)
			if self.tactics then mbmRenderTactics(self) end
		end
		if MBM_recMode or self._tm then
			local nowMs = common.GetAbsTimeMs()
			if MBM_recMode then mbmRecBoss(self, objectId, nowMs) end
			mbmTimersBoss(self, nowMs)
		end
	end
end

--- Победа.
function bossPrototype:Win()
	if not self.engaged then return end
	log(self.moduleName, "WIN")
	if self.OnWin then self:OnWin() end
	self:Reset(false)
	-- BigWigs Plugins/Victory.lua: сообщение о победе и звук — по настройкам
	if settings.victory.message then mbmAnnounce(L.WIN, "green") end
	mbmPlaySound(settings.victory.soundName)
end

--- Вайп / выход из боя без убийства.
function bossPrototype:Wipe()
	if not self.engaged then return end
	log(self.moduleName, "WIPE")
	if self.OnWipe then self:OnWipe() end
	self:Reset(true)
	mbmAnnounce(L.WIPE, "white")
	mbmPlaySound(settings.wipe.wipeSound)   -- BigWigs Plugins/Wipe.lua
end

--- Сброс боевого состояния (общий для Win/Wipe).
function bossPrototype:Reset(isWipe, result)
	local wasEngaged = self.engaged
	mbmTimersEnd(self)   -- замеры боя -> выученное (до сброса: сложность ещё известна)
	self.engaged = false
	self.state, self.partial = nil, nil
	self.stage   = 0
	self.bossId  = nil
	self:CancelAllTimers()
	self._tgtBuf = nil   -- сбросить буфер TargetMessage (таймеры уже отменены выше)
	self._bossDead, self._hpPollMs = nil, nil
	if self._healthTriggers then  -- перевзвести HP-триггеры для следующего пулла
		for i = 1, #self._healthTriggers do self._healthTriggers[i].fired = false end
	end
	if self._watched then  -- отпустить claims отслеживаемых аддов (WatchUnit)
		for id in pairs(self._watched) do
			ModernBossMod:UnregisterPersonalEvent("EVENT_OBJECT_BUFF_ADDED",   id, self)
			ModernBossMod:UnregisterPersonalEvent("EVENT_OBJECT_BUFF_REMOVED", id, self)
		end
		self._watched = nil
	end
	mbmStopAllBars(self)
	mbmCloseProximity(self) -- закрыть только если владелец — этот модуль
	mbmCloseInfo(self)
	if MBM_recMode and wasEngaged then
		mbmRecEnd(self, result or (isWipe and "WIPE" or "WIN"), common.GetAbsTimeMs())
	end
	mbmEncounterEnded(self)
end

--------------------------------------------------------------------------------
-- Таймеры (планировщик, дренится в OnFrame)
--------------------------------------------------------------------------------

--- Отложенный вызов. fn(self) через delaySec секунд. Возвращает Ace-handle.
function bossPrototype:ScheduleTimer(fn, delaySec)
	return AceTimer.ScheduleTimer(self, fn, delaySec or 0, self)
end

function bossPrototype:CancelTimer(id)
	AceTimer.CancelTimer(self, id)
end

function bossPrototype:CancelAllTimers()
	AceTimer.CancelAllTimers(self)
end

--- Повторяющийся вызов каждые intervalSec секунд (порт BigWigs ScheduleRepeatingTimer).
--- Снимается через CancelTimer(id) / CancelAllTimers (на Reset).
function bossPrototype:ScheduleRepeatingTimer(fn, intervalSec)
	return AceTimer.ScheduleRepeatingTimer(self, fn, intervalSec or 0, self)
end

--- Одноразовый таймер, НЕ привязанный к модулю — переживает Reset/Wipe (BigWigs SimpleTimer).
function bossPrototype:SimpleTimer(fn, delaySec)
	return AceTimer.ScheduleTimer(simpleTimerOwner, fn, delaySec or 0)
end

--------------------------------------------------------------------------------
-- Форвардеры в слой вывода (плагины не знают о модулях — модули зовут плагины)
--------------------------------------------------------------------------------

--- Сообщение в центр экрана. color: "red"/"orange"/"yellow"/"green"/...
-- Гейт по per-ability опции: если способность key выключена в окне настроек — молчим.
function bossPrototype:Message(key, color, text, icon, onMe)
	if key and not self:HasFlag(key, MBM_C.MESSAGE) then return end
	if key and self:RoleBlocked(key) then return end
	if key and self:HasFlag(key, MBM_C.ME_ONLY) and onMe == false then return end
	-- иконку показываем только если у способности включён флаг ICON (key=nil -> системное)
	if key and not self:HasFlag(key, MBM_C.ICON) then icon = nil end
	local emph = key and self:HasFlag(key, MBM_C.EMPHASIZE) or false
	mbmMessage(text or self:SpellText(key), mbmAbilityColor(self, key, "message") or color, icon, emph)
	if key and mbmFlash and self:HasFlag(key, MBM_C.FLASH) then mbmFlash() end
end

--- Персональное сообщение (когда механика на тебе).
function bossPrototype:PersonalMessage(key, text)
	if key and not self:HasFlag(key, MBM_C.MESSAGE) then return end
	if key and self:RoleBlocked(key) then return end
	local emph = key and self:HasFlag(key, MBM_C.EMPHASIZE) or false
	mbmMessage(text or self:SpellText(key), mbmAbilityColor(self, key, "message") or "blue", nil, emph)
	if key and mbmFlash and self:HasFlag(key, MBM_C.FLASH) then mbmFlash() end
end

--- Сообщение о ЦЕЛЯХ способности с авто-сбором (порт BigWigs TargetMessage).
--- Цели одной key копятся ~0.3с и выдаются ОДНИМ сообщением «<спелл>: имя1, имя2»
--- (или «<спелл>: N», если целей много). Если среди целей Я (onMe=true) — сразу
--- персональный алерт (+вспышка/звук по флагам). Звать на КАЖДУЮ цель по отдельности.
function bossPrototype:TargetMessage(key, targetName, onMe, color, personal, label)
	if key and not self:HasFlag(key, MBM_C.MESSAGE) then return end
	if key and self:RoleBlocked(key) then return end
	self._tgtBuf = self._tgtBuf or {}
	local b = self._tgtBuf[key]
	if not b then
		b = { names = {}, color = color, onMe = false, label = label }
		self._tgtBuf[key] = b
		b.timer = self:ScheduleTimer(function(m) m:FlushTargetMessage(key) end, 0.3)
	end
	if onMe and not b.onMe then
		b.onMe = true
		self:PersonalMessage(key, personal)
		self:PlaySound(key, "warning", true)
	end
	if targetName and MBM_indexOf(b.names, targetName) then return end
	if targetName then b.names[#b.names + 1] = targetName end
end

--- Слить накопленные цели key в одно сообщение (зовётся таймером из TargetMessage).
function bossPrototype:FlushTargetMessage(key)
	local b = self._tgtBuf and self._tgtBuf[key]
	if not b then return end
	self._tgtBuf[key] = nil
	-- механика на мне: личное сообщение уже на экране, а слот сообщения один — общий
	-- список целей затёр бы его через 0.3 с
	if b.onMe then return end
	local n = #b.names
	local label = b.label or self:SpellText(key)
	local text
	if n == 0 then
		text = label
	elseif n > 4 then
		text = label .. ": " .. n     -- слишком много целей — только счётчик
	else
		text = label .. ": " .. table.concat(b.names, ", ")
	end
	self:Message(key, b.color or "red", text, nil, false)   -- onMe = false: флаг ME_ONLY глушит чужие цели
end

--- Сообщение о СТАКАХ дебаффа (порт BigWigs StackMessage). objectId — носитель,
--- count — число стаков (args.stackCount). На МНЕ — синим + персональный звук/вспышка.
function bossPrototype:StackMessage(key, objectId, count, color)
	if key and not self:HasFlag(key, MBM_C.MESSAGE) then return end
	if key and self:RoleBlocked(key) then return end
	local onMe = objectId and self:Me(objectId) or false
	if key and self:HasFlag(key, MBM_C.ME_ONLY) and not onMe then return end
	local who = objectId and mbmObjectName(objectId) or nil
	local txt = self:SpellText(key) .. " x" .. (count or 1) .. (who and (" - " .. who) or "")
	local emph = key and self:HasFlag(key, MBM_C.EMPHASIZE) or false
	mbmMessage(txt, mbmAbilityColor(self, key, "message") or color or (onMe and "blue" or "yellow"), nil, emph)
	if onMe then
		if key and mbmFlash and self:HasFlag(key, MBM_C.FLASH) then mbmFlash() end
		self:PlaySound(key, "warning", true)
	end
end

--- Живой бар КАСТА (порт BigWigs CastBar) — стиль «castbar», на остаток времени
--- произнесения. progressMs (из mob-action) бэк-датирует бар для точности.
function bossPrototype:CastBar(key, length, text, icon, progressMs, casterId)
	if key and not self:HasFlag(key, MBM_C.BAR) then return end
	if key and self:RoleBlocked(key) then return end
	if key and not self:HasFlag(key, MBM_C.ICON) then icon = nil end
	local remain = length or 0
	if progressMs and progressMs > 0 then remain = remain - progressMs / 1000 end
	if remain < 0.1 then remain = 0.1 end
	-- отсчёт ведёт таймер до применения, если он есть: дважды одну способность не считаем
	local cd = key and self:HasFlag(key, MBM_C.COUNTDOWN) and not mbmTimersCounted(self, key) or false
	local id = casterId and key and key .. "\1cast:" .. tostring(casterId) or key
	local bar = mbmStartBar(self, key, remain, text or self:SpellText(key), icon, true, "castbar", cd, id)
	if bar then bar.casterId = casterId end
end

--- Бар «берсерк»/энрейдж (порт BigWigs Berserk) + предупреждения за 60/30/10с.
function bossPrototype:Berserk(seconds, key, text)
	key = key or "berserk"
	local label = text or L.BERSERK
	self:Message(key, "red", label .. ": " .. seconds .. "s")
	self:CDBar(key, seconds, label, nil, "red")
	local warns = { 60, 30, 10 }
	for w = 1, #warns do
		local t = warns[w]
		if seconds > t then
			self:ScheduleTimer(function(m) m:Message(key, "red", label .. " " .. t .. "s") end, seconds - t)
		end
	end
end

--- Таймер-бар фиксированной длительности. color: имя ("red"/...) или Color-таблица.
function bossPrototype:Bar(key, length, text, icon, color, onMe)
	if key and not self:HasFlag(key, MBM_C.BAR) then return end
	if key and self:RoleBlocked(key) then return end
	if key and self:HasFlag(key, MBM_C.ME_ONLY) and onMe == false then return end
	if key and not self:HasFlag(key, MBM_C.ICON) then icon = nil end
	if key and not color and self:HasFlag(key, MBM_C.CASTBAR) then color = "castbar" end
	local cd = key and self:HasFlag(key, MBM_C.COUNTDOWN) or false
	mbmStartBar(self, key, length, text or self:SpellText(key), icon, false, color, cd)
end

--- Бар кулдауна (то же, помечается как CD — визуально отличается цветом fill).
function bossPrototype:CDBar(key, length, text, icon, color, onMe)
	if key and not self:HasFlag(key, MBM_C.BAR) then return end
	if key and self:RoleBlocked(key) then return end
	if key and self:HasFlag(key, MBM_C.ME_ONLY) and onMe == false then return end
	if key and not self:HasFlag(key, MBM_C.ICON) then icon = nil end
	if key and not color and self:HasFlag(key, MBM_C.CASTBAR) then color = "castbar" end
	local cd = key and self:HasFlag(key, MBM_C.COUNTDOWN) or false
	mbmStartBar(self, key, length, text or self:SpellText(key), icon, true, color, cd)
end

function bossPrototype:StopBar(key)
	mbmStopBar(self, key)
end

function bossPrototype:PlaySound(key, sound, onMe)
	if key and not self:HasFlag(key, MBM_C.SOUND) then return end
	if key and self:RoleBlocked(key) then return end
	if key and self:HasFlag(key, MBM_C.ME_ONLY) and onMe == false then return end
	mbmPlaySound(sound, self, key)
end

--------------------------------------------------------------------------------
-- Форвардеры в плагины Proximity / InfoBox
--------------------------------------------------------------------------------

--- Открыть радар близости. range — радиус (м); reverse=true — режим «разойтись».
-- Гейт по опции key (как у баров/сообщений).
function bossPrototype:OpenProximity(key, range, reverse)
	if key and not self:HasFlag(key, MBM_C.PROXIMITY) then return end
	if key and self:RoleBlocked(key) then return end
	mbmOpenProximity(self, key, range, reverse)
end

function bossPrototype:CloseProximity()
	mbmCloseProximity(self)
end

--- Открыть инфо-бокс с заголовком (text — готовая строка).
function bossPrototype:OpenInfo(title)
	mbmOpenInfo(self, title)
end

--- Задать строку i инфо-бокса: "left" + (": right"). color — CSS-класс или nil.
function bossPrototype:SetInfo(i, left, right, color)
	mbmSetInfoLine(i, left, right, color)
end

function bossPrototype:CloseInfo()
	mbmCloseInfo(self)
end

--------------------------------------------------------------------------------
-- Утилиты модуля
--------------------------------------------------------------------------------

--- Текст способности по ключу. По умолчанию key как есть; модуль может переопределить
--- через self.spellNames[key]. (В Allods имя баффа берётся из object.GetBuffInfo.)
function bossPrototype:SpellText(key)
	if self.labels and self.labels[key] then return self.labels[key] end
	if self.spellNames and self.spellNames[key] then
		return self.spellNames[key]
	end
	return tostring(key)
end

--- Отображаемое имя объекта (в Allods у юнита нет sysName, только display-имя).
function bossPrototype:MobName(objectId)
	return mbmObjectName(objectId)
end

--- Это я? (objectId == мой аватар)
function bossPrototype:Me(objectId)
	local myId = avatar.IsExist() and avatar.GetId() or nil
	return myId ~= nil and objectId == myId
end

--------------------------------------------------------------------------------
-- Phase 2: AceAddon-lifecycle модуля. Тела старых Core.enableModule/
-- disableModule; библиотека зовёт их на module:Enable()/Disable() (Loader
-- флипает по зоне). mod.enabled — зеркало для горячих циклов роутера.
--------------------------------------------------------------------------------

function bossPrototype:OnEnable()
	if self.enabled then return end
	self.enabled = true
	MBM_enabledModules[#MBM_enabledModules + 1] = self

	-- обратный индекс enable-мобов
	for sysName in pairs(self.enableMobs) do
		local list = MBM_modulesByMob[sysName]
		if not list then list = {}; MBM_modulesByMob[sysName] = list end
		if not MBM_indexOf(list, self) then list[#list + 1] = self end
	end

	-- per-ability опции -> маски флагов (окно настроек + гейтинг)
	self:BuildOptions()
	mbmRebuildNameIndex()

	-- Звуки создаются с первым включённым модулем, а не на входе в игру: ресурс
	-- грузится на CreateSound, и первый алерт не должен ждать подгрузки. Повтор — кэш.
	mbmPreloadSounds()

	if self.OnBossEnable then self:OnBossEnable() end
	log("enabled module", self.moduleName)
end

function bossPrototype:OnDisable()
	if not self.enabled then return end
	-- выключение посреди боя (вайп + смена зоны) — это тоже конец боя: полосы, плагины,
	-- заявки и буфер TargetMessage снимает Reset, иначе они переживают модуль
	if self.engaged then self:Reset(true, self.OnMobEnd and "CUT" or nil) end
	self.enabled = false
	self.stage   = 0
	-- OnBossEnable регистрирует HP-триггеры заново — старые не копим
	self._healthTriggers = nil

	local i = MBM_indexOf(MBM_enabledModules, self)
	if i then table.remove(MBM_enabledModules, i) end
	mbmRebuildNameIndex()

	for sysName in pairs(self.enableMobs) do
		local list = MBM_modulesByMob[sysName]
		if list then
			local j = MBM_indexOf(list, self)
			if j then table.remove(list, j) end
			if #list == 0 then MBM_modulesByMob[sysName] = nil end
		end
	end

	-- сброс роутера для модуля
	if MBM_castHandlers then MBM_castHandlers[self] = nil end
	if MBM_buffHandlers then MBM_buffHandlers[self] = nil end
	if MBM_stackHandlers then MBM_stackHandlers[self] = nil end
	if MBM_eventHandlers then MBM_eventHandlers[self] = nil end

	if self.OnBossDisable then self:OnBossDisable() end
	self:CancelAllTimers()
	log("disabled module", self.moduleName)
end

-- Все будущие NewModule наследуют DSL и стартуют выключенными (Loader решает).
ModernBossMod:SetDefaultModulePrototype(bossPrototype)
ModernBossMod:SetDefaultModuleState(false)

-- Live buff bars have a separate ID from the cast and the next forecast.
function bossPrototype:BuffBar(args, limit, label)
	if args.removed then self:StopBar(args.key); return end
	local ms = args.remainingMs
	if not ms or ms <= 0 then ms = args.durationMs or 0 end
	if limit then ms = ms > 0 and math.min(ms, limit * 1000) or limit * 1000 end
	if ms > 0 then self:CDBar(args.key, ms / 1000, label, args.texture) end
end

function bossPrototype:Marked(args, action, limit, label)
	local me = self:Me(args.objectId)
	if not args.removed then
		local personal = action and (self:SpellText(args.key) .. " — " .. action)
		self:TargetMessage(args.key, self:MobName(args.objectId), me, "red", personal, label)
	end
	if not limit then return end
	-- A personal bar wins over any simultaneous marks on the raid.
	local key = args.key
	local active = self.state[key]
	if args.removed then
		if active == args.objectId then
			self.state[key] = nil
			self:StopBar(key)
		end
	elseif me or not self:Me(active) then
		if not me and self:HasFlag(key, MBM_C.ME_ONLY) then return end
		self.state[key] = args.objectId
		local who = not me and self:MobName(args.objectId)
		self:BuffBar(args, limit, who and (self:SpellText(key) .. ": " .. who) or nil)
	end
end
