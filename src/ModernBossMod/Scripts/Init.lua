-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Init.lua — точка входа. Биндит виджеты, регистрирует роутер/слэш/тик, стартует
-- (из ModernBossMod:OnInitialize, когда появился аватар). Грузится ПОСЛЕДНИМ в
-- <ScriptFileRefs>.
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- Кадровый цикл — на AceTimer (Phase 1): движок допускает ОДИН frame handler на
-- аддон, и теперь это драйвер библиотеки (он же гонит таймеры модулей). Дренаж
-- самодельного планировщика умер вместе с MBM_timers.
--------------------------------------------------------------------------------

-- Тик живёт, только пока ему есть что делать: полоса, сообщение, вспышка, радар, бой
-- или скан. В остальное время колбэк снят, и драйвер AceTimer отдаёт движку сам
-- обработчик кадра — в городе аддон не стоит ничего. Раньше это был повторяющийся
-- таймер на 10 мс: колесо AceTimer читало часы каждый кадр всю сессию.
local frameTicker = {}
LibStub("AceTimer-3.0"):Embed(frameTicker)
local frameOn = false

local function frameBusy()
	return #MBM_activeBars > 0 or MBM_inEncounter or MBM_scanMode
		or MBM_proximity.open or mbmMessagesBusy() or mbmCountdownBusy()
end

-- elapsedMs / timeMs — аргументы движка (колбэк кадра идёт напрямую, мимо колеса).
-- timeMs и GetAbsTimeMs используют один игровой таймер.
function OnFrame(_elapsedMs, timeMs)
	local b = mbmPerfB
	if b then b.frames = b.frames + 1 end
	if not (settings and settings.enabled) then
		frameOn = false
		frameTicker:UnregisterFrameCallback(OnFrame)
		return
	end

	-- троттлим тяжёлый рендер по tickMs; бары/сообщения достаточно ~10 Гц
	if timeMs - MBM_lastTickMs < (settings.tickMs or 100) and timeMs >= MBM_lastTickMs then return end
	MBM_lastTickMs = timeMs
	if b then b.ticks = b.ticks + 1 end

	local nowMs = timeMs
	MBM_PollCasts(nowMs)        -- сторож босса + опрос кастов вне радиуса событий
	mbmRenderBars(nowMs)
	mbmRenderMessages(nowMs)
	mbmRenderFlash(nowMs)
	mbmRenderCountdown(nowMs)
	mbmRenderProximity(nowMs)

	if not frameBusy() then
		frameOn = false
		frameTicker:UnregisterFrameCallback(OnFrame)
	end
end

--- Разбудить тик. Зовёт всякий, кто завёл для него работу (полоса, сообщение,
--- вспышка, радар, вход в бой, скан). Повторный вызов ничего не стоит.
function mbmWakeFrame()
	if frameOn then return end
	frameOn = true
	frameTicker:RegisterFrameCallback(OnFrame)
end

--------------------------------------------------------------------------------
-- Слэш-команды: /mbm ...
--------------------------------------------------------------------------------

local scanPEIds = {}
local function syncScanClaims(target)
	local wanted = {}
	if MBM_scanMode then
		local myId = avatar.IsExist() and avatar.GetId() or nil
		if myId then wanted[myId] = true end
		if target then wanted[target] = true end
	end
	for id in pairs(scanPEIds) do
		if not wanted[id] then ModernBossMod:UnregisterPersonalEvent("EVENT_OBJECT_BUFF_ADDED", id, "scan") end
	end
	for id in pairs(wanted) do
		if not scanPEIds[id] then ModernBossMod:RegisterPersonalEvent("EVENT_OBJECT_BUFF_ADDED", id, MBM_OnBuffAdded, "scan") end
	end
	scanPEIds = wanted
end

-- /mbm rec on|off — запись боя со временем событий в mods.txt (Recorder.lua): по ней
-- ставятся таймеры. /mbm timers [reset] — выученные интервалы способностей: дамп в
-- mods.txt или сброс (Timers.lua). true — команда наша.
local function slashTimers(arg, a2)
	if arg == "rec" then
		if a2 == "on" or a2 == "off" then
			mbmRecSet(a2 == "on")
			mbmSyncRecordBuffs()
		end
		mbmRecStatus()
	elseif arg == "timers" then
		if a2 == "reset" then
			mbmTimersReset()
			chatSay(L.TIMERS_RESET)
		else
			local n = mbmTimersDump()
			chatSay(n == 0 and L.TIMERS_EMPTY or string.format(L.TIMERS_DUMPED, n))
		end
	else
		return false
	end
	return true
end

-- Phase 1: /mbm идёт через AceConsole (RegisterChatCommand в Init()); тело
-- прежнее, парсинг — GetArgs. Регистр аргументов не важен.
function MBM_handleSlash(argsStr)
	local a1, a2 = ModernBossMod:GetArgs(argsStr or "", 2)
	local arg = string.lower(a1 or "")
	-- AceConsole returns its numeric end position immediately after the final word.
	a2 = type(a2) == "string" and string.lower(a2) or nil

	if arg == "scan" then
		local on = a2
		MBM_scanMode = (on == "on")
		if MBM_scanMode then
			mbmWakeFrame()   -- скан опрашивает цель на тике
			if mbmResetScan then mbmResetScan() end
			log("ZONE: " .. tostring(mbmCurrentZone() or "?"))  -- -> NewBoss(name, ЭТО)
			if mbmLogInstanceInfo then mbmLogInstanceInfo() end  -- имя/resourceId LFG-инстанса (гейт Обсы)
			-- per-boss сложность Обсы по цели-боссу («Вызов») или перк-баффу — чтобы строка
			-- DIFFICULTY показывала РЕАЛЬНУЮ сложность, а не instance-дефолт matchMaking.
			-- В бою сложность уже определена на пулле по боссу — произвольной целью не затираем.
			local tgt = mbmRefreshTarget()
			if not MBM_inEncounter then mbmDetectObsDifficulty(tgt) end
			log("DIFFICULTY: " .. tostring(mbmDifficulty() or "?"))  -- EASY/NORMAL/HARD
			if tgt then log("TARGET: " .. (mbmObjectName(tgt) or "?")) end  -- -> RegisterEnableMob
			syncScanClaims(tgt)
		else
			syncScanClaims()
		end
		chatSay(MBM_scanMode and L.SCAN_ON or L.SCAN_OFF)
	elseif arg == "test" then
		mbmMessagesTest(false)
		mbmBarsTest()
	elseif arg == "demo" then
		-- форс-включить/выключить все модули (Example) — чтобы их способности с
		-- тумблерами флагов появились в /mbm даже вне их зоны (для проверки меню)
		MBM_demoMode = not MBM_demoMode
		if MBM_demoMode then
			for _, mod in pairs(MBM_bossModules) do enableModule(mod) end
		else
			mbmReloadZoneModules(true)  -- вернуть модули зоны, а не оставить пусто до смены зоны
		end
		chatSay("demo " .. (MBM_demoMode and "on" or "off"))
	elseif arg == "bars" then
		mbmStopAllBars(nil)
		chatSay("bars cleared")
	elseif arg == "buffs" then
		-- дамп ВСЕХ баффов (вкл. невидимые/скрытые) себя + цели с тултипами — искать
		-- надёжный сигнал (напр. скрытый бафф сложности Обсерватории, не завязанный на перк).
		if mbmDumpBuffs then
			local myId = avatar.IsExist() and avatar.GetId() or nil
			if myId then mbmDumpBuffs(myId, "SELF") end
			local tgt = avatar.GetTarget()
			if tgt then mbmDumpBuffs(tgt, "TARGET") end
		end
		chatSay(L.BUFFS_DUMPED)
	elseif arg == "reset" then
		for _, mod in pairs(MBM_bossModules) do
			if mod.engaged then mod:Wipe() end   -- Reset внутри отпускает и заявки роутера
		end
		mbmStopAllBars(nil)
		mbmCloseProximity(nil)
		mbmCloseInfo(nil)
		chatSay("reset")
	elseif arg == "perf" then
		-- счётчики горячих путей: on / off, dump [сек] -> mods.txt (см. Perf.lua)
		if a2 == "on" or a2 == "off" then
			mbmPerfSet(a2 == "on")
			chatSay("perf " .. a2)
		elseif a2 == "dump" then
			local take, sum = mbmPerfDump()
			chatSay(string.format("perf: %d s -> mods.txt; ticks=%d buffEv=%d castEv=%d poll=%d",
				take, sum.ticks, sum.buffEv, sum.castEv, sum.poll))
		else
			chatSay("perf " .. (mbmPerfIsOn() and "on" or "off") .. ". /mbm perf on|off|dump")
		end
	elseif MBM_opt.raid.slash(arg, a2) then
		return
	elseif slashTimers(arg, a2) then
		return
	elseif arg == "diag" then
		local on = mbmToggleScrollDiag and mbmToggleScrollDiag()
		chatSay("scroll diag " .. (on == nil and "n/a" or (on and "on" or "off")))
	elseif arg == "" then
		mbmOpenAceConfig()
	else
		chatSay(L.CMD_UNKNOWN)
	end
end

--------------------------------------------------------------------------------
-- Биндинг виджетов
--------------------------------------------------------------------------------

local function bindWidgets()
	if mainForm == nil then return false end
	wtMainForm = mainForm

	wtBarsAnchor = mainForm:GetChildChecked("BarsAnchor", false)
	if wtBarsAnchor then
		wtBarTemplate = wtBarsAnchor:GetChildChecked("BarTemplate", false)
	end

	wtMessageFrame = mainForm:GetChildChecked("MessageFrame", false)   -- шаблон строки
	wtCountdownText = mainForm:GetChildChecked("CountdownText", false)
	wtAnchorTemplate = mainForm:GetChildChecked("AnchorHandle", false)

	wtFlashFrame = mainForm:GetChildChecked("FlashFrame", false)

	-- плагин Proximity
	wtProximityFrame = mainForm:GetChildChecked("ProximityFrame", false)
	if wtProximityFrame then
		wtProximityText = wtProximityFrame:GetChildChecked("ProximityText", false)
	end

	MBM_opt.raid.consumablesFrame = mainForm:GetChildChecked("ConsumablesFrame", false)

	-- плагин InfoBox
	wtInfoBoxFrame = mainForm:GetChildChecked("InfoBoxFrame", false)
	if wtInfoBoxFrame then
		wtInfoBoxTitle = wtInfoBoxFrame:GetChildChecked("InfoBoxTitle", false)
		wtInfoBoxRow   = wtInfoBoxFrame:GetChildChecked("InfoBoxRow", false)
	end

	return true
end

--------------------------------------------------------------------------------
-- Bootstrap
--------------------------------------------------------------------------------

-- Phase 1-2: аватарная стадия — AceAddon-lifecycle (дренаж на AVATAR_CREATED
-- или первом SECOND_TIMER при mid-session reload): OnInitialize (Init, ниже), затем
-- OnEnable. AVATAR_CREATED может
-- перестрелить при повторном входе в мир — собственная подписка перезапускает
-- зональную активацию, как делал старый прямой обработчик.
function ModernBossMod:OnEnable()
	if mbmSetupAceConfig then mbmSetupAceConfig() end -- options + AceGUI-хост
	MBM_OnZoneChanged()
	self:RegisterEvent("EVENT_AVATAR_CREATED", function()
		MBM_opt.raid.reset()
		mbmResetDifficulty()
		MBM_OnZoneChanged()
	end)
end

-- Применить настройки к живому аддону. Зовётся после любой правки из меню и при
-- смене / копировании / сбросе профиля (Settings.lua). Тяжёлое — только на смене
-- «Аддон включён»: модули зоны снимаются и возвращаются, вывод гасится (тик при
-- выключенном аддоне не идёт, сам он сообщение уже не спрячет).
local appliedEnabled = nil
function mbmApplySettings()
	mbmApplyAceTheme()
	local on = (settings and settings.enabled) and true or false
	if on ~= appliedEnabled then
		appliedEnabled = on
		if on then
			mbmReloadZoneModules(true)
		else
			mbmCancelDiscovery()
			disableAllModules()
			MBM_opt.raid.reset()
			mbmStopAllBars(nil)
			mbmHideMessage()
			mbmCountdownHide()
			mbmCloseProximity(nil)
			mbmCloseInfo(nil)
		end
	end
	MBM_opt.raid.applyConsumables()
	mbmAnchorsApply()
	mbmRefreshTactics()
	if settings and not settings.bars.learnedTimers then mbmTimersHideLearned() end
	mbmBarsApply()
	mbmMessagesApply()
	mbmCountdownApply()
end

function Init()
	settings = loadSettings()
	appliedEnabled = (settings and settings.enabled) and true or false

	if not bindWidgets() then
		common.LogInfo("ModernBossMod", "[init] mainForm=nil, abort")
		return
	end

	-- якоря и стиль вывода из настроек
	mbmAnchorsInit()
	mbmApplySettings()

	-- роутер боевых событий (резидентный — слушает всегда; через AceEvent)
	MBM_registerRouter()
	MBM_opt.raid.register()

	-- зона -> модули
	ModernBossMod:RegisterEvent("EVENT_AVATAR_ZONE_CHANGED", function() MBM_opt.raid.reset(); MBM_OnZoneChanged() end)
	ModernBossMod:RegisterEvent("EVENT_AVATAR_CLIENT_ZONE_CHANGED", MBM_OnZoneChanged)
	ModernBossMod:RegisterEvent("EVENT_AVATAR_TARGET_CHANGED", function()
		if MBM_inEncounter or MBM_scanMode or next(MBM_modulesByMob) then
			local target = mbmRefreshTarget()
			if target then mbmResumeEncounter("target", { target }) end
			if MBM_scanMode then syncScanClaims(target) end
		end
	end)
	-- Инстансы без своей карты (Обсерватория) резолвятся ТОЛЬКО по инфо о сражении, а она
	-- часто подгружается ПОЗЖЕ zone-changed — тогда на смене зоны модули инстанса ещё не
	-- включились бы. Это событие приходит, когда инфо о сражении появилось/сменилось —
	-- пересчитываем зональную активацию (см. mbmCurrentInstance в Loader.lua).
	ModernBossMod:RegisterEvent("EVENT_MATCH_MAKING_CURRENT_BATTLE_CHANGED", function()
		mbmResetDifficulty()
		MBM_OnZoneChanged()
	end)

	-- слэш-команды (AceConsole; общий движковый обработчик — библиотечный)
	ModernBossMod:RegisterChatCommand("mbm", MBM_handleSlash)

	-- кадровый цикл — по требованию (mbmWakeFrame): единственный frame handler —
	-- библиотечный, и без работы он не зарегистрирован вовсе

	log("[init] ready")  -- гейт scan (см. log в Utils); чат-приветствие ниже — всегда
	chatSay(L.LOADED)
end

-- Init идёт из OnInitialize, а не с загрузки скрипта: AceAddon зовёт его, когда аватар
-- уже есть. AceDB берёт ключ персонажа из имени аватара; до его появления ключом был
-- "Default", после перезагрузки аддона посреди сессии — имя, и выбранный профиль
-- записывался под одним ключом, а искался под другим. До аватара аддону делать нечего:
-- роутер, слэш и тик регистрирует сам Init.
function ModernBossMod:OnInitialize()
	Init()
end
