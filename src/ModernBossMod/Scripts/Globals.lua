-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Globals.lua — ВСЕ cross-module переменные. Грузится РАНЬШЕ потребителей.
-- В Allods implicit global *переменные* запрещены рантаймом (функции — ок).
--------------------------------------------------------------------------------

-- Версия аддона (CI release-стадия подставляет номер из тега) ----------
local VERSION = "0.10.0"
Global( "ADDON_VERSION", VERSION )

-- Версия настроек (для миграций) ---------------------------------------------
Global("MBM_SETTINGS_VERSION", 6)

-- Per-ability флаги (битмаска) — адаптация content-flags BigWigs под каналы MBM.
-- INFOBOX из BigWigs опущен: OpenInfo не привязан к key способности.
Global("MBM_C", {
	BAR       = 1,
	MESSAGE   = 2,
	ICON      = 4,
	SOUND     = 8,
	PROXIMITY = 16,
	COUNTDOWN = 32,   -- голосовой отсчёт последних 5с бара (банк countdown1..5)
	EMPHASIZE = 64,   -- выделенное сообщение
	ME_ONLY   = 128,  -- только если механика на мне (caller передаёт onMe)
	FLASH     = 256,  -- полноэкранная вспышка
	CASTBAR   = 512,  -- особый «каст»-вид бара (цвет)
	TANK      = 1024, -- роль «танк» (аспект Защиты)
	HEALER    = 2048, -- роль «хил» (аспект Исцеления)
	DAMAGE    = 4096, -- роль «дамаг» (аспект Нападения)
	SUPPORT   = 8192, -- роль «саппорт» (аспект Поддержки)
})
-- Порядок флагов в меню.
Global("MBM_FLAG_ORDER", { "BAR", "MESSAGE", "ICON", "SOUND", "PROXIMITY",
	"COUNTDOWN", "EMPHASIZE", "ME_ONLY", "FLASH", "CASTBAR",
	"TANK", "HEALER", "DAMAGE", "SUPPORT" })
-- Стандартный дефолт на способность (как BigWigs standardFlag = BAR+MESSAGE,
-- расширен ICON+SOUND, т.к. модули MBM обычно их используют). PROXIMITY — opt-in
-- через mod:GetOptions() записью { key, "PROXIMITY" }.
Global("MBM_FLAG_STD", 1 + 2 + 4 + 8)

-- Активная локаль (резолвится в Locales.lua) ---------------------------------
Global("L", nil)
Global("Locales", nil)

-- Настройки (заполняется Settings.lua) ----------------------------------------
Global("settings", nil)

-- Ядро / реестр модулей -------------------------------------------------------
-- ModernBossMod — публичный фасад (NewBoss/NewPlugin/GetPlugin), как BigWigs глобал.
Global("ModernBossMod", nil)
Global("bossPrototype", nil)   -- метатаблица модулей боссов
Global("pluginPrototype", nil) -- метатаблица плагинов вывода

-- Реестры (Core.lua) ----------------------------------------------------------
Global("MBM_bossModules", nil)    -- name -> module
Global("MBM_plugins", nil)        -- name -> plugin
Global("MBM_enabledModules", nil) -- индексный список включённых модулей
Global("MBM_modulesByZone", nil)  -- zoneId -> { module, ... }
Global("MBM_modulesByMob", nil)   -- mobSysName -> { module, ... }

-- Event-роутер (EventRouter.lua) ----------------------------------------------
-- castHandlers[module][key] = "MethodName"  (EVENT_MOB_ACTION_PROGRESS_START)
-- buffHandlers[module][key] = "MethodName"  (BUFF_ADDED/REMOVED)
Global("MBM_castHandlers", nil)
Global("MBM_buffHandlers", nil)
Global("MBM_stackHandlers", nil)  -- module -> { key -> "Method" } (стак-дебаффы, BUFF_ADDED/CHANGED)
Global("MBM_eventHandlers", nil)  -- module -> { EVENT_NAME -> "Method" } (прямые движковые события)
Global("MBM_trackedMobs", nil)    -- objectId -> mobSysName (engage-мобы под наблюдением)

-- Диагностика ----------------------------------------------------------------
Global("MBM_scanMode", false) -- /mbm scan: логировать sysName ближних врагов
Global("MBM_demoMode", false) -- /mbm demo: форс-включить модули для проверки меню
Global("MBM_recMode", false)  -- /mbm rec: запись боя со временем событий (Recorder.lua)

-- Слой вывода: ссылки на виджеты (биндятся в Init.lua) ------------------------
Global("wtMainForm", nil)
Global("wtBarsAnchor", nil)
Global("wtBarTemplate", nil)
Global("wtMessageFrame", nil)
Global("wtCountdownText", nil)
Global("wtAnchorTemplate", nil)   -- шаблон ручки якоря (Anchors.lua)
Global("wtFlashFrame", nil)

-- Плагины Proximity / InfoBox: виджеты + состояние ----------------------------
Global("wtProximityFrame", nil)
Global("wtProximityText", nil)
Global("wtInfoBoxFrame", nil)
Global("wtInfoBoxTitle", nil)
Global("wtInfoBoxRow", nil)        -- шаблон строки (клонируется)
Global("MBM_proximity", nil)       -- { open, module, key, range, reverse }
Global("MBM_info", nil)            -- { open, module }

-- Активные бары (Bars.lua): список рекордов { widget, fill, text, time, expiry, key, length }
Global("MBM_activeBars", nil)

-- AceDB-стор за `settings` (Phase 3): MBM_db.profile == settings -------------
Global("MBM_db", nil)

-- Окно настроек (Options/*.lua): страницы и общие помощники -------------------
Global("MBM_opt", nil)

-- Phase 4: AceConfig-диалог готов (options зарегистрированы + AceGUI-хост) ----
Global("MBM_aceConfigReady", false)

-- Текущее состояние боя -------------------------------------------------------
Global("MBM_inEncounter", false)
Global("MBM_currentZone", nil)
Global("MBM_CITADEL_ZONES", nil)
-- Per-boss сложность Обсерватории (matchMaking отдаёт лишь инстанс-дефолт). Ставится на
-- engage по hard-баффу «Вызов» на боссе (+ перк-бафф аватара для normal/easy). См.
-- mbmDetectObsDifficulty (EventRouter) и override в mbmDifficulty (BossPrototype).
Global("MBM_obsDifficulty", nil)
-- Задержка перед снятием исчезнувшего моба боя. Переживает фазу или подгрузку.
Global("MBM_BOSS_GONE_MS", 5000)

-- Общий тик (мс) для рендера баров / опроса ----------------------------------
Global("MBM_lastTickMs", 0)

-- /mbm perf: текущая секундная корзина счётчиков (Perf.lua); nil = выключено -----
Global("mbmPerfB", nil)
