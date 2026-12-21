-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Core.lua — реестр модулей, прототипы, жизненный цикл enable/disable.
-- Аналог BigWigs Core.lua + часть BossPrototype (создание прототипов).
--------------------------------------------------------------------------------

-- Реестры ---------------------------------------------------------------------
MBM_bossModules    = {}
MBM_plugins        = {}
MBM_enabledModules = {}
MBM_modulesByZone  = {}
MBM_modulesByMob   = {}

-- Прототипы: метатаблицы, наследуемые модулями/плагинами ----------------------
bossPrototype   = {}
bossPrototype.__index = bossPrototype
pluginPrototype = {}
pluginPrototype.__index = pluginPrototype

-- Публичный фасад -------------------------------------------------------------
-- Phase 1-2 (docs/MIGRATION-libace.md): ModernBossMod — это AceAddon; модули
-- боссов — AceAddon-модули с bossPrototype как default-прототипом (ставится в
-- BossPrototype.lua, который грузится следом). Lifecycle (OnInitialize/OnEnable)
-- гейтится EVENT_AVATAR_CREATED внутри библиотеки; reload-кейс кроет дренаж по
-- первому EVENT_SECOND_TIMER.
ModernBossMod = LibStub("AceAddon-3.0"):NewAddon("ModernBossMod",
	"AceConsole-3.0", "AceEvent-3.0", "AceTimer-3.0")

--- Создать модуль боса.
-- @param name      уникальное имя модуля (string)
-- @param zoneId    zoneId зоны/инстанса (string) ИЛИ таблица zoneId'ов (мульти-сегментный
--                  рейд — модуль активен в любой из перечисленных зон) ИЛИ nil (мировой/везде)
-- @param journalId опциональный id (для будущей привязки к инстанс-ивенту)
function ModernBossMod:NewBoss(name, zoneId, journalId)
	if MBM_bossModules[name] then
		log("NewBoss: duplicate module", name)
		return nil
	end
	-- AceAddon-модуль: наследует bossPrototype (SetDefaultModulePrototype) и
	-- стартует выключенным (SetDefaultModuleState(false)) — включает Loader по зоне.
	local mod = self:NewModule(name)
	mod.moduleName = name
	mod.journalId  = journalId
	mod.enableMobs = {}   -- set: sysName -> true
	mod.options    = nil  -- заполнит GetOptions()
	mod.enabled    = false
	mod.engaged    = false
	mod.stage      = 0

	-- зоны активации: список ключей (для world — {false}). mod.zoneId = ОСНОВНАЯ (для
	-- группировки в меню): первая из списка.
	local zkeys = {}
	if type(zoneId) == "table" then
		for i = 1, #zoneId do zkeys[#zkeys + 1] = zoneId[i] end
		mod.zoneId = zoneId[1]
	else
		zkeys[1] = zoneId or false
		mod.zoneId = zoneId
	end
	mod.zones = zkeys

	MBM_bossModules[name] = mod

	-- индекс по КАЖДОЙ зоне активации; world-модули — под ключом false
	for i = 1, #zkeys do
		local zkey = zkeys[i] or false
		-- a zone key, or false for world modules: never nil after the `or`
		---@cast zkey any
		local z = MBM_modulesByZone[zkey]
		if not z then z = {}; MBM_modulesByZone[zkey] = z end
		z[#z + 1] = mod
	end

	return mod
end

function ModernBossMod:GetBoss(name)
	return MBM_bossModules[name]
end

--- Создать плагин вывода (Bars/Messages/Sound).
function ModernBossMod:NewPlugin(name)
	if MBM_plugins[name] then return MBM_plugins[name] end
	local p = setmetatable({}, pluginPrototype)
	p.pluginName = name
	MBM_plugins[name] = p
	return p
end

function ModernBossMod:GetPlugin(name)
	return MBM_plugins[name]
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

local function indexOf(list, item)
	for i = 1, #list do if list[i] == item then return i end end
	return nil
end

-- Phase 2: lifecycle — это AceAddon module:Enable()/Disable(); тела старых
-- enableModule/disableModule переехали в bossPrototype:OnEnable/OnDisable
-- (BossPrototype.lua) и зовутся библиотекой. mod.enabled остаётся зеркалом
-- для горячих циклов роутера. enableModule/disableModule сохранены как
-- тонкие обёртки — их зовут Loader и /mbm demo.
function enableModule(mod)
	if not mod or mod.enabled then return end
	mod:Enable()
end

function disableModule(mod)
	if not mod or not mod.enabled then return end
	mod:Disable()
end

--- Выключить все модули (смена зоны).
function disableAllModules()
	for i = #MBM_enabledModules, 1, -1 do
		disableModule(MBM_enabledModules[i])
	end
end

-- индекс-хелпер нужен прототипу (BossPrototype.lua) для обратных индексов
function MBM_indexOf(list, item)
	return indexOf(list, item)
end
