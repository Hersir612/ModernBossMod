-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Settings.lua — DEFAULT_SETTINGS + load/save + миграции.
-- Хранится в userMods.SetGlobalConfigSection("ModernBossMod_Settings").
--------------------------------------------------------------------------------

-- Умолчания — как в BigWigs (Plugins/Bars.lua, Messages.lua, Colors.lua, Countdown.lua),
-- кроме того, чего в BigWigs нет. Настройки подсистем лежат во вложенных таблицах:
-- AceDB срезает из стора всё равное умолчанию, поэтому в user.cfg попадают только
-- тронутые игроком значения. Цвет — строка "rrggbb" / "rrggbbaa": одна строка файла,
-- а не таблица из четырёх полей.
local DEFAULT_SETTINGS = {
	version       = MBM_SETTINGS_VERSION,
	enabled       = true,

	-- облик окна настроек (тема AceGUI из LibAce): ElvUI / Tetra / Classic
	aceTheme      = "ElvUI",

	-- общий тик рендера (мс)
	tickMs        = 100,

	-- плагины
	showTactics   = true,
	roleHints     = true,
	proximityOn   = true,   -- радар близости (Proximity)
	raid = {
		food = "", flask = "", shop = "", artifacts = "", minimum = 0, receiveMarks = false,
		consumablesRaid = true, consumablesGroup = false,
	},

	bars = {
		width  = 180,  height = 18,          -- обычная полоса
		expWidth = 260, expHeight = 22,      -- выделенная на своём якоре (emphasizeMove)
		spacing = 1,
		visibleBarLimit = 30, visibleBarLimitEmph = 30,
		growup = false,
		fill   = false,                      -- заполнять, а не опустошать
		texture = "None",
		text = true, alignText = "LEFT",
		time = true, alignTime = "RIGHT",
		icon = true, iconPosition = "LEFT",
		fontName = "Allods Fantasy", outline = "NONE",
		fontSize = 12, fontSizeEmph = 14,
		emphasize = true,
		emphasizeTime = 11,          -- за сколько секунд до конца полоса выделяется
		emphasizeRestart = true,     -- выделенная заполняется заново на остаток
		emphasizeMove = true,        -- выделенные уходят на свой якорь
		emphasizeGrowup = false,
		emphasizeMultiplier = 1.1,   -- размер выделенной, когда она остаётся в общем списке
		learnedTimers = true,        -- показывать таймеры по выученным интервалам (Timers.lua)
	},

	messages = {
		enabled = true,
		fontName = "Allods Fantasy", outline = "THICKOUTLINE",
		fontSize = 20, align = "CENTER",
		useicons = true,
		growUpwards = false,
		displaytime = 2, fadetime = 1.2,
		chat = false,
		emphFontName = "Allods Fantasy", emphOutline = "THICKOUTLINE",
		emphFontSize = 44, emphUppercase = true,
	},

	colors = {
		-- сообщения
		red = "ff3333", blue = "3366ff", orange = "ff801a", green = "33ff33",
		yellow = "ffff1a", cyan = "33ffff", purple = "b300b3", white = "ffffff",
		-- полосы (с альфой)
		barColor = "4054adff",       -- перезарядка
		barCast = "e6731ad9",        -- каст
		barCastbar = "b340d9e6",     -- флаг CASTBAR
		barEmphasized = "ff0000ff",
		barBackground = "8080804d",
		barText = "ffffff",
	},

	sounds = {
		enabled = true,
		-- логическое имя (как зовут модули) -> звук банка MBMSounds
		media = {
			warning = "Alert", alarm = "Alarm", info = "Info",
			onyou = "Spell_on_you", underyou = "Spell_under_you",
		},
	},

	countdown = {
		time = 5,               -- с какой секунды считать
		textEnabled = true,
		fontName = "Allods Fantasy", outline = "THICKOUTLINE",
		fontSize = 48, fontColor = "ff0000",
	},

	victory = { soundName = "None", message = true },
	wipe    = { wipeSound = "None" },

	-- положение якорей: pos[id] = "x;y" от центра экрана; только сдвинутые игроком
	pos = {},

	-- per-ability опции: moduleOptions[moduleName][optionKey] = маска флагов
	moduleOptions = {},

	-- переопределения на способность (только отличия от общих):
	-- abilityColors[moduleName][key][имя цвета] = hex, abilitySounds[...][логическое имя] = звук
	abilityColors = {},
	abilitySounds = {},
	abilityCountdown = {},   -- [moduleName][key] = секунды

	-- abilityInfo[moduleName][key]: числовые ID ресурсов каста и баффа,
	-- запасные описания. Иконки восстанавливаются из ресурсов (AbilityInfo.lua).
	abilityInfo   = {},
}

-- v5 -> v6: плоские ключи разъехались по таблицам подсистем. В сторе лежит только то,
-- что игрок менял, поэтому переносим лишь присутствующее.
local V5_MOVES = {
	barWidth      = { "bars", "width" },
	barHeight     = { "bars", "height" },
	barSpacing    = { "bars", "spacing" },
	maxBars       = { "bars", "visibleBarLimit" },
	barGrowUp     = { "bars", "growup" },
	emphasize     = { "bars", "emphasize" },
	emphasizeTime = { "bars", "emphasizeTime" },
	emphasizeMult = { "bars", "emphasizeMultiplier" },
	messagesOn    = { "messages", "enabled" },
	soundOn       = { "sounds", "enabled" },
}

-- порядок миграций vN(s): мутируют s на месте и проставляют s.version = N+1.
-- v1 -> v2: добавлены proximityOn и moduleOptions (добьются deepFill, но фиксируем шаг).
local SETTINGS_MIGRATIONS = {
	[1] = function(s)
		s.moduleOptions = s.moduleOptions or {}
		if s.proximityOn == nil then s.proximityOn = true end
		s.version = 2
	end,
	-- v2 -> v3: добавлен iconsOn (иконки спеллов на барах/сообщениях).
	[2] = function(s)
		if s.iconsOn == nil then s.iconsOn = true end
		s.version = 3
	end,
	-- v3 -> v4: per-ability опции bool -> битмаска флагов (BigWigs-меню).
	-- true -> стандартный набор флагов, false -> 0 (всё выкл).
	[3] = function(s)
		if type(s.moduleOptions) == "table" then
			for _, mo in pairs(s.moduleOptions) do
				if type(mo) == "table" then
					for k, v in pairs(mo) do
						if type(v) == "boolean" then
							mo[k] = v and MBM_FLAG_STD or 0
						end
					end
				end
			end
		end
		s.version = 4
	end,
	-- v4 -> v5: из «энциклопедии» убраны sid / tex — это userdata движка (SpellId,
	-- TextureId): что из них выживает запись в секцию и чтение обратно, неизвестно, а
	-- сравнение `~=` у SpellId всегда истинно — каждое событие помечало настройки
	-- изменёнными. Остаётся только текст описания.
	[4] = function(s)
		if type(s.abilityInfo) == "table" then
			for _, boss in pairs(s.abilityInfo) do
				if type(boss) == "table" then
					for _, inf in pairs(boss) do
						if type(inf) == "table" then inf.sid = nil; inf.tex = nil end
					end
				end
			end
		end
		s.scanThrottleMs = nil
		s.version = 5
	end,
	[5] = function(s)
		local function sub(name)
			if type(s[name]) ~= "table" then s[name] = {} end
			return s[name]
		end
		for old, to in pairs(V5_MOVES) do
			if s[old] ~= nil then
				sub(to[1])[to[2]] = s[old]
				s[old] = nil
			end
		end
		if s.iconsOn ~= nil then
			sub("bars").icon = s.iconsOn
			sub("messages").useicons = s.iconsOn
			s.iconsOn = nil
		end
		if type(s.messageTimeMs) == "number" then
			sub("messages").displaytime = s.messageTimeMs / 1000
		end
		s.messageTimeMs = nil
		s.version = 6
	end,
}

-- Профиль без штампа версии, но со старым плоским ключом — это v5 (штамп мог не
-- записаться): без догадки миграция его пропустит, и перенесённые в v6 значения пропадут.
local function looksLikeV5(prof)
	if prof.iconsOn ~= nil or prof.messageTimeMs ~= nil then return true end
	for old in pairs(V5_MOVES) do
		if prof[old] ~= nil then return true end
	end
	return false
end

--------------------------------------------------------------------------------
-- Phase 3 (docs/MIGRATION-libace.md): хранение — AceDB-3.0. Имя секции прежнее
-- ("ModernBossMod_Settings"); pre-pass конвертирует легаси-плоскую секцию в
-- AceDB-форму { profileKeys, profiles } и гонит существующие миграции v1..vN —
-- та же цепочка обслуживает будущие версии. `settings` остаётся глобалом
-- (= db.profile, ребиндится в коллбеках профиля). `version` НЕ в дефолтах:
-- значение, равное дефолту, может быть срезано из стора, а пропавший штамп
-- перезапустил бы миграции (v3 — трансформация bool->маски).
--------------------------------------------------------------------------------

local ACE_DEFAULTS
local function aceDefaults()
	if not ACE_DEFAULTS then
		local p = deepCopy(DEFAULT_SETTINGS)
		p.version = nil
		ACE_DEFAULTS = { profile = p }
	end
	return ACE_DEFAULTS
end

local function runMigrations(s)
	local v = s.version or 1
	while SETTINGS_MIGRATIONS[v] do
		SETTINGS_MIGRATIONS[v](s)
		v = s.version or (v + 1)
	end
	s.version = MBM_SETTINGS_VERSION
end

function migrateLegacySettings()
	local raw = userMods.GetGlobalConfigSection("ModernBossMod_Settings")
	if type(raw) == "table" and type(raw.profiles) == "table" then
		-- уже AceDB-форма: догоняем версии по каждому профилю
		local changed = false
		for _, prof in pairs(raw.profiles) do
			if type(prof) == "table" then
				if type(prof.version) ~= "number" and looksLikeV5(prof) then prof.version = 5 end
				if type(prof.version) == "number" and prof.version < MBM_SETTINGS_VERSION then
					runMigrations(prof)
					changed = true
				end
			end
		end
		if changed then
			userMods.SetGlobalConfigSection("ModernBossMod_Settings", raw)
		end
		return
	end
	if type(raw) ~= "table" or next(raw) == nil then return end -- свежая установка
	runMigrations(raw)
	userMods.SetGlobalConfigSection("ModernBossMod_Settings", {
		profiles = { Default = raw },
		profileKeys = {},
	})
end

local profileListener = {}
local function onProfileEvent(event)
	-- CopyProfile can copy an inactive profile whose default values were stripped.
	if event == "OnProfileCopied" then MBM_db:RegisterDefaults(aceDefaults()) end
	if MBM_db then settings = MBM_db.profile end
	mbmResetAbilityCache()
	if settings and type(settings.version) ~= "number" then
		settings.version = MBM_SETTINGS_VERSION
	end
	mbmApplySettings()
end

function loadSettings()
	migrateLegacySettings()
	MBM_db = LibStub("AceDB-3.0"):New("ModernBossMod_Settings", aceDefaults(), true)
	MBM_db.RegisterCallback(profileListener, "OnProfileChanged", onProfileEvent)
	MBM_db.RegisterCallback(profileListener, "OnProfileCopied",  onProfileEvent)
	MBM_db.RegisterCallback(profileListener, "OnProfileReset",   onProfileEvent)
	settings = MBM_db.profile
	mbmResetAbilityCache()
	if type(settings.version) ~= "number" then
		settings.version = MBM_SETTINGS_VERSION
	end
	return settings
end

-- Пометить настройки изменёнными. Саму запись делает AceDB на ближайшем
-- EVENT_SECOND_TIMER: один сброс в секунду на любую пачку правок, и всегда из
-- события — SetGlobalConfigSection в обработчике кадра запрещён. DBObjectLib:Save() пишет
-- секцию сразу, поэтому его здесь нет.
function saveSettings()
	local b = mbmPerfB
	if b then b.dirty = b.dirty + 1 end
	if MBM_db then LibStub("AceDB-3.0")._scheduleFlush(MBM_db) end
end

--- Вернуть таблицу подсистемы (settings[name]) к умолчаниям — кнопки «Сбросить всё».
function mbmResetSettings(name)
	local def, cur = DEFAULT_SETTINGS[name], settings[name]
	if type(def) ~= "table" or type(cur) ~= "table" then return end
	for k in pairs(cur) do
		if def[k] == nil then cur[k] = nil end
	end
	for k, v in pairs(def) do
		cur[k] = type(v) == "table" and deepCopy(v) or v
	end
end
