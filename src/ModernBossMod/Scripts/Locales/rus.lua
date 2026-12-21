-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Locales/rus.lua — русские строки
--------------------------------------------------------------------------------

Locales.rus = {
	RAID_LEAD = "Передать лидерство — ",
	RAID_KICK = "Исключить — ",
	RAID_INVITE = "Пригласить — ",
	RAID_NATIVE = "Игровые метки",
	RAID_FIND = "Найти метки в книге и сумке",
	RAID_EMPTY = "Доступных меток не найдено.",
	RAID_ITEM = "Использовать предмет — ",
	RAID_SPELL = "Умение — ",
	RAID_FEET = " (под собой)",
	RAID_NATIVE_FAILED = "Метка недоступна. Проверьте цель, режим игры и наличие метки.",
	RAID_REMOVER = "Метковыводитель",
	RAID_NATIVE_TARGETS = "Метка \"Стрелка\",Метка \"Шар\",Метка \"Отсчёт\",Метка \"Крест\",Метка \"Корона\",Метка \"Молот\",Метка \"Шлем\",Метка \"Полумесяц\",Метка \"Щит\",Метка \"Череп\",Метка «Стрелка»,Метка «Крест»,Метка «Магия»,Метка «Защита»,Метка «Угроза»,Метка «Время»",
	RAID_NATIVE_AREAS = "Метка на область «Стрелка»,Метка на область «Шар»,Метка на область «Отсчёт»,Метка на область «Крест»,Метка на область «Корона»,Метка на область «Молот»,Метка на область «Шлем»,Метка на область «Полумесяц»,Метка на область «Щит»,Метка на область «Череп»",
	RAID_TITLE = "Отряд",
	RAID_START = "Начать опрос",
	RAID_YES = "Готов",
	RAID_NOT_READY = "Не готов",
	RAID_STATUS = "Итог опроса",
	RAID_RELOAD = "Обновить цель",
	RAID_IDLE = "Нет данных об опросе.",
	RAID_RESULT = "Готовы %d из %d",
	RAID_NO = ". Не готовы — ",
	RAID_WAIT = ". Без ответа — ",
	RAID_PROMPT = "Опрос готовности. /mbm ready yes или /mbm ready no",
	RAID_NO_PENDING = "Нет опроса, ожидающего вашего ответа.",
	RAID_DENIED = "Проверьте, включён ли MBM, состав группы и права лидера или помощника.",
	RAID_AUDIT = "Подготовка к бою",
	RAID_AUDIT_HINT = "Снимок виден только вам. Для обновления повторите проверку. Выберите участника для осмотра. Данные осмотра хранятся до минуты. Знак ? означает, что данные или соответствие списку PvE не подтверждены.",
	RAID_RUN = "Проверить состав",
	RAID_INSPECT = "Осмотреть цель",
	RAID_INSPECT_HINT = "Выберите доступного для осмотра участника своего отряда или группы.",
	RAID_EFFECTS = "Еда %d/2, фласка %d/1, шопы %d/2, %s",
	RAID_NO_ASPECT = "аспект не найден",
	RAID_UNKNOWN = "нет данных",
	RAID_GEAR_UNKNOWN = "артефакты и статы ?",
	RAID_ACTIVE = "эффекты PvE — ",
	RAID_LIFE = "кровожадность ",
	RAID_GEAR_LIFE = "кровожадность на вещах ",
	RAID_ARTS = "Подходящие PvE-артефакты через запятую",
	RAID_MIN = "Минимум кровожадности",
	RAID_FOOD = "Дополнительная еда",
	RAID_FLASK = "Дополнительные снадобья",
	RAID_SHOP = "Дополнительные шопы",
	RAID_LIST = "Точные названия через запятую. У артефактов можно опустить ранг.",
	RAID_FOODS = "Мастерство,Беспощадность,Решимость,Стойкость,Осторожность,Кровожадность,Живучесть,Воля,Незыблемость,Сосредоточенность,Удача,Господство,Стремительность",
	RAID_FLASKS = "Королевское снадобье мастерства,Королевское снадобье беспощадности,Королевское снадобье решимости,Снадобье физического урона,Снадобье стихийного урона,Снадобье божественного урона,Снадобье природного урона,Снадобье мастерства,Снадобье решимости,Снадобье беспощадности",
	RAID_SHOP_PREFIXES = "Экстракт,Эссенция,Мощная эссенция",
	RAID_SHOP_STATS = "стремительности,удачи,господства,беспощадности,мастерства,упорства,решимости,физического урона,стихийного урона,божественного урона,природного урона,стойкости,воли,кровожадности,живучести,незыблимости,осторожности,сосредоточенности,физической защиты,стихийной защиты,божественной защиты,природной защиты",
	RAID_MARKS = "Метки MBM",
	RAID_MARK_HINT = "Метки 1–8 видны локально. Для передачи через MBM лидер пишет в чат MBM 1 для основной цели, MBM +1 для своей позиции или MBM 0 для сброса.",
	RAID_MARK_FAILED = "Не удалось поставить метку. Проверьте цель и доступность 3D-сцены.",
	RAID_NUMBER = "Номер метки",
	RAID_TARGET = "Над целью",
	RAID_GROUND = "На моём месте",
	RAID_CLEAR = "Снять метки",
	RAID_RECEIVE = "Принимать метки MBM от лидера через чат",
	RAID_MANAGE = "Управление отрядом",
	RAID_SELECT = "Выберите участника и нажмите «Обновить цель».",
	RAID_SELECTED = "%s, группа %d",
	RAID_MOVE = "В группу ",
	RAID_ISOLATE = "В новую группу",
	RAID_HELPER = "Помощник",
	RAID_MASTER = "Распределитель",
	RAID_REFRESH = "Состав или цель изменились. Обновите цель и проверьте свободные места.",
	-- общее
	LOADED          = "загружен. /mbm — настройки.",
	-- имена боссов (= игровые имена для NewBoss/RegisterEnableMob). В rus.lua
	-- перекодируются CI в cp1251 для релиза — иначе на cp1251-клиентах детект не
	-- матчит object.GetName. Значения русские во ВСЕХ локалях (мобы в игре русские).
	BOSS_BARTOSH    = "Бартош",
	BOSS_BRITCHKA   = "Одержимая бричка",
	BOSS_VDOVA      = "Пурпурная Вдова",
	BOSS_HEDUS      = "Хедус",
	BOSS_AVIOR      = "Авиор",
	BOSS_MIRAH      = "Мирах",
	BOSS_IRANOH     = "Иранох",
	BOSS_KOSMOS     = "Космос",
	BOSS_KOPYTO     = "Копыто",
	BOSS_SKITALEC   = "Скиталец",
	BOSS_PROROK     = "Пророк",
	BOSS_KANAAN     = "Канаан",
	BOSS_EVRIAL     = "Эвриаль",
	BOSS_HYKHDUN    = "Хыхдун Третий",
	BOSS_BOGATYR    = "Механический богатырь",
	BOSS_DIDUSER    = "Арманд ди Дусер",
	BOSS_DRAGON     = "Великий Дракон",
	BOSS_ATZAKO     = "Ат-Зако",
	BOSS_KAYRADZH   = "Кайрадж",
	BOSS_IERO       = "Иеро",
	-- бой
	ENGAGE          = "Бой начался",
	WIN             = "Победа!",
	WIPE            = "Вайп",
	BERSERK         = "Берсерк",
	-- цвета (для справки в UI)
	-- диагностика
	SCAN_ON         = "Скан включён — баффы/касты/HP босса + тултипы пишутся в лог mods.txt.",
	SCAN_OFF        = "Скан sysName выключен.",
	SCAN_CAST       = "КАСТ",
	SCAN_BUFF       = "БАФФ",
	SCAN_STACK      = "СТЕК",
	BUFFS_DUMPED    = "Баффы (себя + цели, вкл. скрытые) выгружены в лог mods.txt.",
	REC_ON          = "Запись боя включена — события со временем пишутся в лог mods.txt.",
	REC_ARMED       = "Запись начнётся со следующего боя. События попадут в mods.txt.",
	REC_OFF         = "Запись боя выключена.",
	TIMERS_DUMPED   = "Выученные таймеры выгружены в лог mods.txt: %d.",
	TIMERS_RESET    = "Выученные таймеры забыты.",
	-- Proximity (радар близости)
	PROX_STACK      = "Собраться",
	PROX_SPREAD     = "Разойтись!",
	PROX_CLEAR      = "чисто",
	PROX_NONE       = "никого рядом",
	-- слэш
	CMD_UNKNOWN     = "Неизвестная команда. /mbm — настройки; /mbm raid, ready, audit, inspect, mark, ground, test, bars, reset, demo, scan on|off, rec on|off, timers [reset], buffs, perf on|off|dump, diag",
	-- тест
	TEST_BAR        = "Тестовый бар",
	TEST_MESSAGE    = "Тестовое сообщение",
	-- ConfigForm
	CFG_FLAG_BAR       = "Бар",
	CFG_FLAG_MESSAGE   = "Сообщение",
	CFG_FLAG_ICON      = "Иконка",
	CFG_FLAG_SOUND     = "Звук",
	CFG_FLAG_PROXIMITY = "Радар",
	CFG_FLAG_COUNTDOWN = "Отсчёт",
	CFG_FLAG_EMPHASIZE = "Акцент",
	CFG_FLAG_ME_ONLY   = "Только на мне",
	CFG_FLAG_FLASH     = "Вспышка",
	CFG_FLAG_CASTBAR   = "Каст-бар",
	CFG_FLAG_TANK      = "Только танк",
	CFG_FLAG_HEALER    = "Только хил",
	CFG_FLAG_DAMAGE    = "Только дамаг",
	CFG_FLAG_SUPPORT   = "Только саппорт",
	-- имена кросс-классовых аспект-баффов (для определения роли по аспекту)
	ASPECT_DEFENSE  = "Аспект Защиты",
	ASPECT_HEALING  = "Аспект Исцеления",
	ASPECT_ASSAULT  = "Аспект Нападения",
	ASPECT_SUPPORT  = "Аспект Поддержки",
	ZONE_Raid_16_0  = "Дворец Садрок",
	ZONE_Raid_11_0_Citadel_Segment_02 = "Цитадель Нихаза",
	ZONE_Raid_11_0_Citadel_Segment_03 = "Цитадель Нихаза",
	ZONE_Raid_11_0_Citadel_Segment_04 = "Цитадель Нихаза",
	ZONE_Raid_11_0_Citadel_Segment_05 = "Цитадель Нихаза",
	-- Имя LFG-инстанса Обсерватории (= matchMaking.GetCurrentBattleInfo().name) — ключ
	-- гейта её модулей вместо nil/world. Русское во ВСЕХ локалях (инстанс в игре русский);
	-- сверить точную строку в игре через /mbm scan (строка INSTANCE: name="...").
	INSTANCE_OBSERVATORY = "Обсерватория",
	-- Per-boss сложность Обсы. Надёжный сигнал: hard-бафф на самом БОССЕ.
	OBS_HARD_BUFF   = "Вызов",          -- бафф challenge-режима на боссе (tip «Сложность приключения значительно увеличена…»)
	-- Уточнение normal/easy — по тултипу перк-баффа искры на аватаре («в … боях Обсерватории»).
	OBS_TIP_ZONE    = "Обсерватори",     -- гейт: тултип относится к Обсерватории
	OBS_TIP_HARD    = "сложных",
	OBS_TIP_NORMAL  = "обычных",
	OBS_TIP_EASY    = "гких",            -- «лёгких»/«легких»: общий фрагмент (easy-вариант не сверен)
	-- окно настроек (Options/*.lua); слова — как в переводе BigWigs
	OPT_GENERAL        = "Общие",
	OPT_ADDON_ENABLED  = "Аддон включён",
	OPT_PROXIMITY      = "Радар близости",
	OPT_TICK_MS        = "Шаг обновления, мс",
	OPT_THEME          = "Тема окна настроек",
	OPT_THEME_ELVUI    = "ElvUI",
	OPT_THEME_TETRA    = "Тетра",
	OPT_THEME_CLASSIC  = "Классика (Ace3)",
	OPT_TESTS          = "Проверка",
	OPT_TEST_FLASH     = "Проба вспышки",
	OPT_TEST_PROXIMITY = "Проба радара",
	OPT_TEST_INFOBOX   = "Проба инфо-бокса",
	OPT_TEST_BAR       = "Пробная полоса",
	OPT_TEST_MESSAGE   = "Пробное сообщение",
	OPT_TEST_EMPH      = "Проба выделенного",
	OPT_TEST_COUNTDOWN = "Проба отсчёта",
	OPT_ANCHORS_SHOW   = "Показать якоря",
	OPT_ANCHORS_HIDE   = "Спрятать якоря",
	OPT_ANCHORS_DESC   = "Показать якоря полос, сообщений и прочего вывода; их можно перетаскивать мышью.",
	OPT_BARS           = "Полосы",
	OPT_EMPH_BARS      = "Выделенные полосы",
	OPT_MESSAGES       = "Сообщения",
	OPT_EMPH_MESSAGES  = "Выделенные сообщения",
	OPT_EMPH_MESSAGES_DESC = "Способность с флагом «Выделение» показывает сообщение крупно, на своём якоре.",
	OPT_COLORS         = "Цвета",
	OPT_SOUNDS         = "Звуки",
	OPT_BOSSES         = "Боссы",
	OPT_ZONE_WORLD     = "Везде",
	OPT_BACK           = "<< Назад",
	OPT_POSITION       = "Точное положение",
	OPT_POS_X          = "Позиция X",
	OPT_POS_Y          = "Позиция Y",
	OPT_WIDTH          = "Ширина",
	OPT_HEIGHT         = "Высота",
	OPT_RESET          = "Сброс",
	OPT_RESET_ALL      = "Сбросить всё",
	OPT_LEARNED_TIMERS      = "Выученные таймеры",
	OPT_LEARNED_TIMERS_DESC = "Показывать приблизительные полосы до применения способностей по замерам в бою. Такие полосы помечены знаком ~.",
	OPT_LEARNED_RESET       = "Забыть выученное",
	OPT_LEARNED_RESET_DESC  = "Стереть намеренные интервалы всех боссов.",
	OPT_ENABLE         = "Включить",
	OPT_FONT           = "Шрифт",
	OPT_FONT_SIZE      = "Размер шрифта",
	OPT_OUTLINE        = "Контур",
	OPT_NONE           = "Нет",
	OPT_THIN           = "Тонкий",
	OPT_THICK          = "Толстый",
	OPT_LEFT           = "Слева",
	OPT_CENTER         = "По центру",
	OPT_RIGHT          = "Справа",
	OPT_SPACING        = "Промежуток",
	OPT_FILL           = "Заполнение",
	OPT_FILL_DESC      = "Заполнять полосы, а не опустошать их.",
	OPT_TEXTURE        = "Текстура",
	OPT_TEXT           = "Текст",
	OPT_ALIGN_TEXT     = "Выравнивание текста",
	OPT_TIME           = "Время",
	OPT_ALIGN_TIME     = "Выравнивание времени",
	OPT_ICON           = "Иконка",
	OPT_ICON_POSITION  = "Позиция иконки",
	OPT_GROW_UP        = "Рост вверх",
	OPT_BAR_LIMIT      = "Лимит отображаемых полос",
	OPT_RESTART        = "Перезапуск",
	OPT_RESTART_DESC   = "Выделенная полоса заполняется заново и убывает на оставшееся время.",
	OPT_MOVE           = "Перемещение",
	OPT_MOVE_DESC      = "Переносить выделенные полосы на свой якорь. Если выключено, выделенные полосы только меняют размер и цвет.",
	OPT_EMPH_MULT      = "Множитель размера",
	OPT_EMPH_MULT_DESC = "Когда выделенные полосы не переносятся на свой якорь, их размер — размер обычной полосы, умноженный на это значение.",
	OPT_EMPH_AT        = "Выделять за... (секунд)",
	OPT_ALIGN          = "Выравнивание",
	OPT_USE_ICONS      = "Использовать иконки",
	OPT_DISPLAY_TIME   = "Время отображения",
	OPT_FADE_TIME      = "Время затухания",
	OPT_CHAT           = "Сообщения в чат",
	OPT_CHAT_DESC      = "Дублировать каждое сообщение в чат.",
	OPT_UPPERCASE      = "БОЛЬШИМИ БУКВАМИ",
	OPT_COLOR_RED      = "Красный",
	OPT_COLOR_BLUE     = "Синий",
	OPT_COLOR_ORANGE   = "Оранжевый",
	OPT_COLOR_GREEN    = "Зелёный",
	OPT_COLOR_YELLOW   = "Жёлтый",
	OPT_COLOR_CYAN     = "Циановый",
	OPT_COLOR_PURPLE   = "Фиолетовый",
	OPT_COLOR_WHITE    = "Белый",
	OPT_COLOR_BAR      = "Обычная",
	OPT_COLOR_BAR_CAST = "Каст",
	OPT_COLOR_BAR_CASTBAR = "Полоса каста",
	OPT_COLOR_BAR_EMPH = "Выделенная",
	OPT_COLOR_BAR_BG   = "Фон",
	OPT_COLOR_BAR_TEXT = "Текст",
	OPT_SOUND = "Звук",
	OPT_SOUNDS_DESC = "Выберите звук для каждого вида оповещения. Свой звук способности задаётся в её расширенном виде.",
	OPT_SOUND_WARNING = "Предупреждение",
	OPT_SOUND_ALARM = "Тревога",
	OPT_SOUND_INFO = "Информация",
	OPT_SOUND_ONYOU = "Заклинание на вас",
	OPT_SOUND_UNDERYOU = "Нужно выйти из заклинания под вами",
	OPT_COUNTDOWN = "Отсчёт",
	OPT_COUNTDOWN_DESC = "Способность с флагом «Отсчёт» считает последние секунды вслух и крупной цифрой.",
	OPT_COUNTDOWN_AT = "Отсчёт с... (секунд)",
	OPT_COUNTDOWN_TEXT_HEADER = "Отсчёт текстом",
	OPT_COUNTDOWN_TEXT = "Текст отсчёта",
	OPT_COUNTDOWN_COLOR = "Цвет отсчёта",
	OPT_ENCOUNTER = "Бой",
	OPT_VICTORY = "Победа",
	OPT_VICTORY_DESC = "Что делать после победы над боссом.",
	OPT_VICTORY_SOUND = "Проигрывать звук победы над боссом",
	OPT_VICTORY_MESSAGE = "Показывать сообщение о победе",
	OPT_WIPE = "Вайп",
	OPT_WIPE_SOUND = "Проигрывать звук после вайпа",
	OPT_ADVANCED = "Расширенные настройки",
	OPT_ABILITY_COLORS_DESC = "Свои цвета этой способности.",
	PROFILE_TITLE = "Профили",
	PROFILE_DESC = "Профили хранят независимые наборы настроек; между ними можно переключаться.",
	PROFILE_CURRENT = "Текущий профиль: ",
	PROFILE_CHOOSE = "Существующие профили",
	PROFILE_NEW = "Новый",
	PROFILE_NEW_DESC = "Создать пустой профиль и перейти на него.",
	PROFILE_COPY = "Скопировать из",
	PROFILE_DELETE = "Удалить профиль",
	PROFILE_DELETE_CONFIRM = "Удалить выбранный профиль?",
	PROFILE_RESET = "Сбросить профиль",
	PROFILE_RESET_CONFIRM = "Сбросить текущий профиль к умолчаниям?",
	ANCHOR_BARS          = "Полосы",
	ANCHOR_BARS_EMPH     = "Выделенные полосы",
	ANCHOR_MESSAGES      = "Сообщения",
	ANCHOR_MESSAGES_EMPH = "Выделенные сообщения",
	ANCHOR_COUNTDOWN     = "Отсчёт",
	ANCHOR_PROXIMITY     = "Радар",
	ANCHOR_INFOBOX       = "Инфо-бокс",
	-- заголовки секций способностей в меню босса (optionHeaders модулей)
	HDR_BOSS_CASTS             = "Касты босса",
	HDR_ADD_CASTS              = "Касты аддов",
	HDR_ADD_CAST               = "Каст адда",
	HDR_CASTS                  = "Касты",
	HDR_FAMILY_CASTS           = "Касты семьи",
	HDR_PHASES                 = "Фазы",
	HDR_PHASE                  = "Фаза",
	HDR_PHASES_HP              = "Фазы (HP)",
	HDR_BY_HP                  = "По HP",
	HDR_ON_PLAYERS             = "На игроках",
	HDR_PLAYER_MARKS           = "Метки на игроках",
	HDR_PLAYER_THREATS         = "Угрозы на игроках",
	HDR_ADD_STATES             = "Состояния аддов",
	HDR_STATES                 = "Состояния",
	HDR_ADDS                   = "Адды",
	HDR_BOSS                   = "Босс",
	HDR_FIGHT                  = "Бой",
	HDR_MECHANICS              = "Механики",
	HDR_OTHER                  = "Прочее",
	HDR_ELEMENTS               = "Стихии",
	HDR_GOLD_POVERTY           = "Золото/нищета",
	HDR_BRITCHKA_SIGNALS       = "Сигналы брички",
	HDR_DRIVER                 = "Возница",
	HDR_ARMAND                 = "Арманд",
	HDR_HANDS                  = "Длани",
	HDR_CONSTELLATION_DOOM     = "Погибель созвездий",
	HDR_CONSTELLATION_ANSWER   = "Ответ созвездия",
	HDR_BOSS_STACKS            = "Стаки боса",
	-- сообщения модулей
	MSG_SHIELD_DOWN            = "%s: снят!",
	MSG_SHIELD_BACK            = "%s: вернулся (%.0f с)",
	MSG_HEDUS_WAVE             = "Призыв: %s (%d%%)",
	HEDUS_WAVE_75              = "6 гончих уничтожителей",
	HEDUS_WAVE_55              = "4 крылатых уничтожителя",
	HEDUS_WAVE_35              = "2 свирепых уничтожителя",
	MSG_MIRAH_FLOOR            = "%s: огненный пол",
	MSG_MIRAH_RUNES            = "%s — руны",
	MSG_IRANOH_COLLAPSE        = "%s: Коллапсы!",

	-- Encounter tips and recording status
	OPT_TACTICS                = "Показывать тактики",
	OPT_ROLE_HINTS             = "Подсказки для моей роли",
	HINT_TANK                  = "ТАНК",
	HINT_HEALER                = "ЛЕКАРЬ",
	HINT_DAMAGE                = "БОЕЦ",
	HINT_SUPPORT               = "ПОДДЕРЖКА",
	HINT_PHASE                 = "%s · Фаза %d",

	REC_BOSS                   = "Босс: %s (%s)%s",
	REC_PARTIAL                = " (неполная запись)",
	REC_PHASE                  = "Фаза: %d · Длительность: %02d:%02d",
	REC_COUNTS                 = "Событий: %d · Кастов: %d · Баффов: %d",
	REC_SESSION                = "Боёв: %d · Побед: %d · Вайпов: %d · Неполных: %d",
	REC_LAST                   = "Всего событий: %d · Последний босс: %s",
	TIMERS_EMPTY               = "/mbm timers выгружает выученные интервалы в mods.txt. Замеров пока нет. Проверьте /mbm rec.",

	HEDUS_TITLE                = "Хедус",
	HEDUS_CONE                 = "Выйди из конуса",
	HEDUS_SWAP                 = "Смена танка",
	HEDUS_CLEANSE              = "Массовая чистка",
	HEDUS_DEFEND               = "Танку использовать защиту",
	HEDUS_ORB                  = "Осторожно, сфера",
	HEDUS_SPREAD               = "Разойтись",
	HEDUS_ADDS                 = "Подготовиться к аддам",
	HEDUS_SOON                 = "Скоро %s (%d%%)",
	HEDUS_NEXT                 = "Далее",
	HEDUS_NOW                  = "Сейчас",
	HEDUS_NONE                 = "Нет",
	HEDUS_PACK                 = "Собрать гончих и бить по площади",
	HEDUS_CC                   = "Держать крылатых в контроле",
	HEDUS_FACE                 = "Разобрать и отвернуть от рейда",
	HEDUS_TANK                 = "Меняйтесь на Свирепом натиске",
	HEDUS_HEAL                 = "Чисти рейд на Яростном натиске",
	HEDUS_SUPPORT              = "Подготовь контроль аддов",
	HEDUS_DPS                  = "Сначала убей свободных аддов",

	AVIOR_TITLE                = "Авиор",
	AVIOR_PORTALS              = "Разведите порталы",
	AVIOR_CC                   = "Контролируйте призванных врагов",
	AVIOR_SHARE                = "Делите урон Тёмных объятий",
	AVIOR_CLEAN                = "Чистите скверну на танках",
	AVIOR_GROUP                = "Соберитесь вместе!",
	AVIOR_MOVE                 = "Выйди из огня!",
	AVIOR_TANK                 = "Держи аддов вдали от порталов",
	AVIOR_HEAL                 = "Следи за здоровьем танков",
	AVIOR_SUPPORT              = "Продлевай контроль аддов",
	AVIOR_DPS                  = "Не сбивай контроль",
	AVIOR_WATCH                = "Следи за стаками скверны",
	AVIOR_HEAL_GROUP           = "Подготовь лечение к Объятиям",
	AVIOR_DEF                  = "Дай защиту на Объятия",
	AVIOR_STACK                = "Иди к отмеченным игрокам",
	DISPEL                     = "Нужна чистка",

	MIRAH_TITLE                = "Мирах",
	MIRAH_CHARGE               = "Направь натиск в сегмент",
	MIRAH_ORBS                 = "Собери сферы Испепеления",
	MIRAH_BEHIND               = "Не стой за танком",
	MIRAH_FACE                 = "Отверни босса от рейда",
	MIRAH_CLAWS                = "Следи за стаками Огненных когтей",
	MIRAH_PROTECT              = "Защити цель натиска",
	MIRAH_PICK                 = "Подбери дальние сферы",
	MIRAH_SAFE                 = "Перейди в безопасный сектор",
	MIRAH_BREATH               = "Уклоняйся от дыхания",
	MIRAH_CLEAN                = "Чисти Наэлектризованность",
	MIRAH_GUIDE                = "Веди босса в безопасный сектор",
	MIRAH_BOOST                = "Ускорь переход в сектор",
	MIRAH_KEEP                 = "Держись в безопасном секторе",
	MIRAH_PATTERN              = "Запомни рисунок перед боссом",
	MIRAH_MATCH                = "Соберите такие руны в 6 точках",
	MIRAH_RISK                 = "Ошибка в ритуале погубит рейд",
	MIRAH_STILL                = "Не поворачивай босса на рунах",
	MIRAH_HEAL                 = "Поддержи собирающих руны",
	MIRAH_FAST                 = "Ускорь сборщиков рун",
	MIRAH_RUN                  = "Закрой свою точку ритуала",
	MIRAH_HIDE                 = "За сегмент!",
	MIRAH_LOOK                 = "Смотри на руну!",
	MIRAH_DOOM                 = "Опасность для рейда!",
	MIRAH_STACKS               = "Три стака!",
	MIRAH_RITUAL               = "Ритуал",

	IERO_TITLE                 = "Иеро",
	IERO_ORBS                  = "Синие сферы ведите к боссу",
	IERO_RED                   = "Красные сферы берите сами",
	IERO_HIDE                  = "Спрячься за препятствием!",
	IERO_TANK                  = "Веди босса к синим сферам",
	IERO_HEAL                  = "Подними рейд перед Яростью",
	IERO_DEF                   = "Дай защиту на Ярость",
	IERO_DPS                   = "Оставь синие сферы боссу",
	IERO_GHOST                 = "Перейдите в призрачный мир",
	IERO_PARASITES             = "Уничтожьте паразитов",
	IERO_COVER                 = "Найди укрытие перед Судом",
	IERO_HOLD                  = "Держи босса у укрытия",
	IERO_HELP                  = "Поддержи группу в другом мире",
	IERO_FOCUS                 = "Сосредоточь урон на паразитах",
	IERO_BURN                  = "Максимальный урон по боссу",
	IERO_BUFF                  = "Используйте усиления урона",
	IERO_WIPE                  = "Босс у портала — гибель рейда",
	IERO_ATTACK                = "Помоги добить босса",
	IERO_SAVE                  = "Удержи рейд в живых",
	IERO_OFFENSE               = "Усиль урон рейда",
	IERO_FINISH                = "Используй все атакующие умения",
	IERO_RAID                  = "Массовый урон!",
	IERO_DESCENT               = "Нисшествие через 3 с",
	IERO_TIME                  = "До портала",
	IERO_HP                    = "Здоровье босса",
	IERO_WARN                  = "До портала %d с!",
	IERO_URGENT                = "Срочно добейте босса!",
}

-- имена способностей боссов (spellNames). Вынесены сюда, чтобы CI перекодировал
-- их в cp1251 для релиза — иначе на cp1251-клиентах касты/баффы боссов не
-- матчатся с игровыми именами. Читаются модулями напрямую (Locales.rus.SN_<BOSS>);
-- значения — игровые русские имена, одинаковы во всех локалях.
Locales.rus.SN_BARTOSH = {
	-- КАСТЫ Бартоша:
	blast      = "Призрачный взрыв",   -- 4с
	hungry     = "Голодные удары",     -- 2.5с (затем бафф-усиление 11с)
	summon     = "Призыв слуг",        -- 2.5с -> Костяной драконид/ящер
	sparkdrink = "Выпивание Искры",    -- 3с
	furious    = "Яростные духи",      -- 3с (цели метятся ниже)
	-- Касты аддов:
	tolchok    = "Толчок",             -- «Культист-молотобоец», 2.5с, на цель-игрока
	proryv     = "Прорыв",             -- «Культистка-убийца», 2.5с
	bigvolley  = "Большой залп",       -- «Костяной драконид», 10с
	smallvolley = "Малый залп",        -- «Костяной ящер», 3с
	shield     = "Щит",                -- щит на дракониде: развеять -> уязвим + AoE, потом возврат
	hound      = "Гончая-светожорка",  -- адд: summon-каст ~27с после энгейджа, периодич. (таймер до спавна)
	-- Фазы (баффы на боссе):
	phase1     = "Первая фаза",
	phase2     = "Вторая фаза",
	silenced   = "Бартош не может использовать заклинания",  -- 7.5с — окно без кастов
	-- Признаки ротации для записи боя.
	rec_drainlock  = "Бартош не может использовать поглощение Искры",
	rec_candrain   = "Можно использовать выпивание",
	rec_canspirits = "Можно использовать духов",
	rec_rotation2  = "Ротация второй фазы",
	rec_landing    = "Бартош приземляется в Купол Света",
	rec_lightning  = "Призрачные молнии",
	rec_defeated1  = "Бартош «побежден» и идёт к центру Купола Света",
	-- На игроках:
	sparkmelt    = "Разжижение искры",   -- 20с, дебафф боса (механика рейда)
	firsttarget  = "Цель первой атаки",  -- маркер цели «Яростных духов»
	drainedspark = "Испитая Искра",      -- 45с, маркер цели «Яростных духов»
}
Locales.rus.SN_BRITCHKA = {
	-- сигналы самой брички (instant, dur=0):
	turnleft  = "Поворот налево",
	turnright = "Поворот направо",
	ctrlerror = "Ошибка в управлении",
	-- состояние возницы (на игроке):
	driver    = "Возница призраков",   -- 38с — кто сел возницей
	canturn   = "Можно поворачивать",  -- окно поворота
	-- угрозы на игроках:
	aimed     = "На прицеле",          -- 12с
	stickybomb = "Бомба-липучка",      -- 5с
	-- адды:
	ghoststomp = "Сокрушительный топот",  -- каст адда «Призрак рубаки», 3.5с
	armorsplit = "Раскол брони",          -- СТАК-дебафф рубак: +урон от носителя за стак
	crystal    = "Фокусирующий кристалл", -- объект: окно доступности дамага (таймер — тайминг до-уточнить)
}
Locales.rus.SN_VDOVA = {
	-- КАСТЫ босса (подтверждены логом):
	attract    = "Притягательность",   -- 2.5с
	backup     = "Запасной вариант",   -- 3с
	gardenwake = "Пробуждение сада",    -- 15с — длинный каст, фаза/телеграф
	veil       = "Вуаль равнодушия",   -- 2с
	budcast    = "Взрывной бутон",      -- 2с — призыв «Взрывного бутона»
	-- Каст адда «Цветущий паук»:
	snarecast  = "Силки",              -- 3с
	-- Фаза/состояние босса (бафф):
	webmistress = "Хозяйка паутины",   -- 30с — фаза паутины
	-- Паутина/пыльца на игроках (дебаффы-метки):
	tether      = "На паутинной привязи", -- 5с
	flyinweb    = "Муха в паутине",
	cocoon      = "Кокон ловчего",        -- 1м (от Паука-ловчего)
	webmelt     = "Разжижение паутины",   -- 1м
	pollen      = "Отравление пыльцой",
	heavypollen = "Тяжёлое отравление пыльцой", -- 10с
	pollencloud = "Облачко пыльцы",       -- лужа под игроком
	bloomsnare  = "Силки цветущего паука",-- 5с — дебафф от каста «Силки»
	-- Состояния аддов (бафф):
	explosive = "Взрывоопасно!",       -- «Взрывной бутон» готов рвануть
	hunt      = "Охота",               -- Паук-охотник
	onpos     = "На позиции!",         -- Цветущий паук
	-- HP-триггер (порог-ДОГАДКА): фазы Вдовы событийные, HP тут — мягкое «добивание».
	push      = "Добивание",
}
Locales.rus.SN_HEDUS = {
	furious = "Яростный натиск",
	grozny   = "Грозный натиск",        -- 1.5с
	svirepy  = "Свирепый натиск",       -- 1.5с — ТАНК-СВОП (танки чередуют, по гайду)
	unstable = "Нестабильная материя",  -- 2с
	summon   = "Призыв уничтожителей",  -- 2с -> адды-«уничтожители»
	destruct = "Разрушение",            -- 3с
	eburst   = "Энергетический всплеск",-- 3с
	waves    = "Уничтожители",          -- HP-волны призыва (по гайду alloder.pro)
}
Locales.rus.SN_AVIOR = {
	taint = "Тёмная скверна",
	fire = "Чёрный огонь",
	embrace  = "Тёмные объятия",   -- 2с
	unsteady = "Нестабильная тьма", -- 3с
}
Locales.rus.SN_MIRAH = {
	decay = "Тление",
	electric = "Наэлектризованность",
	scorch = "Опаление",
	claws = "Огненные когти",
	doom = "Драконий приговор",
	charge = "Яростный натиск",
	dragontongue = "Драконье наречие",   -- 4с — затем ритуал по баффу, до 10с
	incinerate   = "Испепеление",        -- 3.3с — сбор сфер по сторонам арены
	elecblast    = "Электрический взрыв", -- 3с
	phase2       = "Фаза 2",             -- 65% HP: огненный пол + дыхание (по гайду)
	phase3       = "Фаза 3",             -- 35% HP: руны «Драконье наречие»
	attraction   = "Притяжение",         -- self-бафф Мираха 8с (из лога ЦН); механика не подтверждена
}
Locales.rus.SN_IRANOH = {
	darkwaves     = "Волны тьмы",          -- 1с
	darkburst     = "Всплеск тьмы",        -- 2.5с
	elderdark     = "Старшая тьма",        -- 1.5с
	darkspheres   = "Тёмные сферы",        -- 2с
	shockwave     = "Ударная волна",       -- 2с
	banish        = "Изгнание",            -- 3с
	darkdive      = "Погружение во тьму",  -- 4с
	darkrupture   = "Разрыв тьмы",         -- 4с
	realcollapse  = "Коллапс реальности",  -- 6с — ФАЗА 3: убивает всех в РЕАЛЕ (по гайду)
	darkcollapse  = "Коллапс тьмы",        -- 6с — ФАЗА 3: убивает всех во ТЬМЕ
	summonphantom = "Призыв фантома",      -- 2с -> Фантом Ираноха (Ударная волна)
	-- стак-дебафф от «Волн тьмы» (8/волна, 100 = унос в измерение тьмы):
	indark        = "Во тьме",
	-- эхо после «Разрыва тьмы» (1с, из лога ЦН); документируем, без алерта (спам):
	darkecho      = "Эхо разрыва тьмы",
	-- HP-фазы (точные % из гайда): 65% и 35%
	phase2        = "Фаза 2",
	phase3        = "Фаза 3",
}
Locales.rus.SN_KOSMOS = {
	-- касты «Погибель <созвездие>» (по 3с):
	doomamos    = "Погибель Амоса",
	doomdionis  = "Погибель Дионисия",
	doomiona    = "Погибель Ионы",
	doomkassa   = "Погибель Кассандры",
	doomkora    = "Погибель Коры",
	doomfebos   = "Погибель Фебоса",
	-- ответный каст созвездия (Кассандра), 10с:
	doomkosmos  = "Погибель Космоса",
	-- прочее:
	lifeline    = "Линия жизни",          -- 1.5с
	lifedeath   = "Меж жизнью и смертью",  -- 2.5с
}
Locales.rus.SN_KOPYTO = {
	charge   = "Разбег",          -- 10с: рывок к жертве, подкид + AoE при приземлении (на игроке)
	vortex   = "Бушующий вихрь",  -- 3с
	stomp    = "Топот",
	goldrain = "Золотой град",
	wealth   = "Власть богатства",
	poverty  = "Боязнь нищеты",   -- 10с (дебафф на игроке?)
}
Locales.rus.SN_SKITALEC = {
	thunder   = "Раскаты грома",   -- бафф боса
	collapse  = "Коллапс",         -- 5.2с: участок моста под игроком рухнет (дебафф-метка)
	pull      = "Притяжение",      -- СТАК-дебафф на игроках
	gust      = "Порыв",           -- 2с: адд «Тёмный вихрь» несётся к цели
}
Locales.rus.SN_PROROK = {
	illusion = "Хрупкая иллюзия",   -- стак-бафф боса (1..3)
	rage     = "Накопление гнева",  -- стак: накопление гнева (энрейдж-билдап?)
	concentr = "Концентрация",      -- 30с, стак
	cleave   = "Рассечение",        -- 10с
	shapes   = "Картинки",          -- HP-фазы 70/45/15% (позиционирование, по гайду alloder.pro)
}

-- enable-мобы (босс + адды) для новых модулей Обсерватории: RegisterEnableMob по
-- ним; имена матчатся с object.GetName -> в rus.lua для cp1251. MOBS_<X>[1] = босс.
Locales.rus.MOBS_KANAAN  = { "Канаан", "Авелина", "Вурдалак", "Охотник на вампиров" }
Locales.rus.MOBS_EVRIAL  = { "Эвриаль", "Сияющий страж", "Каменное изваяние", "Лунный отблеск" }
Locales.rus.MOBS_HYKHDUN = { "Хыхдун Третий", "Болотная гидра" }
Locales.rus.MOBS_BOGATYR = { "Механический богатырь", "Воздушное копье" }

-- spellNames новых боссов Обсерватории (из скана; механики — догадки до боя)
Locales.rus.SN_KANAAN = {
	defile        = "Осквернение",       -- каст 2.5с
	deathcall     = "Смертный зов",       -- каст 8с
	greedyshadows = "Алчные тени",        -- каст 10с (DoT Тьмой)
	sacrifice     = "Жертва",             -- 12с: «Призрачный убийца атакует эту цель»
	anathema      = "Анафема",            -- DoT Светом 10с
	virus         = "Вирус",              -- DoT болезнью 9с
	holyfire      = "Священный огонь",    -- адд Авелина, каст 10с
	exorcism      = "Экзорцизм",          -- адд Авелина, каст 2.5с
}
Locales.rus.SN_EVRIAL = {
	touch     = "Касание Забытой",        -- каст 5.1с
	call      = "Зов",                    -- чарм 3с
	surge     = "Прилив",                 -- 10с: отбрасывание волной
	darkwater = "Тёмные воды",            -- 16с: дум
	chase     = "Погоня",                 -- адд Сияющий страж: скорость всё растёт
	root      = "Обездвиживание",         -- адд Сияющий страж, 3с
	vuln      = "Уязвимость",             -- адд Сияющий страж, +входящий урон 7с
}
Locales.rus.SN_HYKHDUN = {
	stomp = "Нескончаемый топот",         -- каст 20с
	frenzy = "Неистовство",               -- телеграф: раскрошит балкон
	gems  = "Россыпь самоцветов",         -- стак: 3 уровня -> перестаёт топтать
}
Locales.rus.SN_BOGATYR = {
	elemfire   = "Бушующее пламя",        -- стихия огня (42с, далее воздух)
	elemair    = "Вольный ветер",         -- стихия воздуха (42с, далее земля)
	elemwater  = "Лютые морозы",          -- стихия воды (42с, далее огонь)
	elemearth  = "Мать-Сыра Земля",       -- стихия земли (42с, далее вода)
	castfire   = "Вспышка огня",          -- каст 7с (огонь)
	castcyclone = "Циклон",               -- каст 7с (воздух)
	castrumble = "Рокот",                 -- каст 7с (земля)
	heal       = "Горный ветер",          -- хилит богатыря
	stabilize  = "Стабилизация",          -- 8м: энрейдж-подготовка
}

-- enable-мобы (босс + адды/семья) для 2-й партии модулей Обсерватории
Locales.rus.MOBS_CASTERS_BARTOSH = {
	tolchok = "Культист-молотобоец",
	proryv = "Культистка-убийца",
	bigvolley = "Костяной драконид",
	smallvolley = "Костяной ящер",
}
Locales.rus.MOBS_CASTERS_BRITCHKA = { ghoststomp = "Призрак рубаки" }
Locales.rus.MOBS_CASTERS_SKITALEC = { gust = "Тёмный вихрь" }
Locales.rus.MOBS_CASTERS_VDOVA = { snarecast = "Цветущий паук" }
Locales.rus.MOBS_CASTERS_KOSMOS = { doomkosmos = "Кассандра" }
Locales.rus.MOBS_BARTOSH_SPIRIT = "Яростный дух"
Locales.rus.MOBS_IRANOH_PHANTOM = "Фантом Ираноха"

Locales.rus.MOBS_DIDUSER  = { "Арманд ди Дусер", "Виго ди Дусер", "Кора ди Дусер", "Пьер ди Дусер", "Тина ди Дусер", "Луи ди Дусер" }
Locales.rus.MOBS_DRAGON   = { "Великий Дракон", "Шуица дракона", "Десница дракона" }
Locales.rus.MOBS_ATZAKO   = { "Ат-Зако" }
Locales.rus.MOBS_KAYRADZH = { "Кайрадж" }

-- spellNames 2-й партии боссов Обсерватории (из скана; механики — догадки)
Locales.rus.SN_DIDUSER = {
	shadowburst = "Взрыв тени",        -- Виго, каст
	bloodrush   = "Кровавый рывок",    -- Виго, каст
	darkjoy     = "Упоение тьмой",     -- Виго, каст
	passrush    = "Страстный наскок",  -- Кора/Тина, каст/бафф
	bloodrage   = "Кровавая ярость",   -- Кора, бафф-ярость
	bloodball   = "Кровавый бал",      -- Тина, бафф
	painloss    = "Боль потери",       -- Арманд, СТАК (растёт со смертями родни?)
}
Locales.rus.SN_DRAGON = {
	firebreath = "Огненное дыхание",   -- каст
	fireball   = "Сгусток пламени",    -- каст
	sigil      = "Сигил Вечного Пламени", -- СТАК (механика стаков)
	furyhit    = "Яростный удар",      -- адд Шуица дракона, каст
	seek       = "Поиск цели",         -- адд Шуица: наведение на игрока (СТАК)
	runes      = "Охранные руны",      -- адд Шуица: руны
}
Locales.rus.SN_ATZAKO = {
	discharge   = "Скоро сделает Разряд",  -- ТЕЛЕГРАФ: вот-вот Разряд
	crystalrage = "Кристальная ярость",    -- СТАК-ярость
	thunder     = "Гром и молнии",
	fog         = "Зловещий туман",
	gust        = "Порыв ветра",
	lastbattle  = "Последняя битва",       -- энрейдж?
}
Locales.rus.SN_KAYRADZH = {
	grab       = "Демоническая хватка", -- каст
	pierce     = "Пронзающий звук",     -- каст
	acoustic   = "Акустическая волна",  -- бафф/волна
	demonrage  = "Демоническая ярость",
	disharmony = "Дисгармония",
	tantrum    = "Тантрум",             -- истерика/энрейдж
}

-- Иеро (Обсерватория, world-by-mob). Адды — 5 паразитов (Боль/эмоции).
Locales.rus.MOBS_IERO = { "Иеро", "Паразит смерти", "Паразит отчаяния", "Паразит гнева", "Паразит фанатизма", "Паразит ужаса" }
Locales.rus.SN_IERO = {
	darkness = "Всепожирающая Тьма",
	exile = "Отлучение",
	dispersed = "Рассеянная тьма",
	memories = "Благие воспоминания",
	reflections = "Отражения Тьмы",
	descent = "Нисшествие",
	darkfury = "Тёмная ярость",
	phase3 = "Третья фаза",
	righteousfury = "Праведная ярость",  -- каст
	judgment      = "Страшный суд",       -- каст
	phase2        = "Вторая фаза",         -- бафф-фаза
	vigilance     = "Бдительность",        -- бафф
}

-- Шаблон-пример (Modules/Example.lua): в игре не активируется, строки здесь — чтобы
-- вне этого файла не было кириллицы (cp1251-архив перекодирует только его).
Locales.rus.MOBS_EXAMPLE = { "Имя Боса" }
Locales.rus.SN_EXAMPLE = {
	example_smash   = "Сокрушение",
	example_debuff  = "Проклятие",
	example_enrage  = "Ярость",
}

-- Display labels share the Russian game names.
Locales.rus.HEDUS_SPELL_GROZNY = Locales.rus.SN_HEDUS.grozny
Locales.rus.HEDUS_SPELL_SVIREPY = Locales.rus.SN_HEDUS.svirepy
Locales.rus.HEDUS_SPELL_UNSTABLE = Locales.rus.SN_HEDUS.unstable
Locales.rus.HEDUS_SPELL_SUMMON = Locales.rus.SN_HEDUS.summon
Locales.rus.HEDUS_SPELL_DESTRUCT = Locales.rus.SN_HEDUS.destruct
Locales.rus.HEDUS_SPELL_EBURST = Locales.rus.SN_HEDUS.eburst
Locales.rus.HEDUS_SPELL_WAVES = Locales.rus.SN_HEDUS.waves
Locales.rus.HEDUS_SPELL_FURIOUS = Locales.rus.SN_HEDUS.furious
Locales.rus.AVIOR_SPELL_EMBRACE = Locales.rus.SN_AVIOR.embrace
Locales.rus.AVIOR_SPELL_UNSTEADY = Locales.rus.SN_AVIOR.unsteady
Locales.rus.AVIOR_SPELL_FIRE = Locales.rus.SN_AVIOR.fire
Locales.rus.AVIOR_SPELL_TAINT = Locales.rus.SN_AVIOR.taint
Locales.rus.MIRAH_SPELL_DRAGONTONGUE = Locales.rus.SN_MIRAH.dragontongue
Locales.rus.MIRAH_SPELL_INCINERATE = Locales.rus.SN_MIRAH.incinerate
Locales.rus.MIRAH_SPELL_ELECBLAST = Locales.rus.SN_MIRAH.elecblast
Locales.rus.MIRAH_SPELL_PHASE2 = Locales.rus.SN_MIRAH.phase2
Locales.rus.MIRAH_SPELL_PHASE3 = Locales.rus.SN_MIRAH.phase3
Locales.rus.MIRAH_SPELL_ATTRACTION = Locales.rus.SN_MIRAH.attraction
Locales.rus.MIRAH_SPELL_CHARGE = Locales.rus.SN_MIRAH.charge
Locales.rus.MIRAH_SPELL_DOOM = Locales.rus.SN_MIRAH.doom
Locales.rus.MIRAH_SPELL_CLAWS = Locales.rus.SN_MIRAH.claws
Locales.rus.MIRAH_SPELL_SCORCH = Locales.rus.SN_MIRAH.scorch
Locales.rus.MIRAH_SPELL_ELECTRIC = Locales.rus.SN_MIRAH.electric
Locales.rus.MIRAH_SPELL_DECAY = Locales.rus.SN_MIRAH.decay
Locales.rus.IERO_SPELL_RIGHTEOUSFURY = Locales.rus.SN_IERO.righteousfury
Locales.rus.IERO_SPELL_JUDGMENT = Locales.rus.SN_IERO.judgment
Locales.rus.IERO_SPELL_PHASE2 = Locales.rus.SN_IERO.phase2
Locales.rus.IERO_SPELL_VIGILANCE = Locales.rus.SN_IERO.vigilance
Locales.rus.IERO_SPELL_PHASE3 = Locales.rus.SN_IERO.phase3
Locales.rus.IERO_SPELL_DARKFURY = Locales.rus.SN_IERO.darkfury
Locales.rus.IERO_SPELL_DESCENT = Locales.rus.SN_IERO.descent
Locales.rus.IERO_SPELL_REFLECTIONS = Locales.rus.SN_IERO.reflections
Locales.rus.IERO_SPELL_MEMORIES = Locales.rus.SN_IERO.memories
Locales.rus.IERO_SPELL_DISPERSED = Locales.rus.SN_IERO.dispersed
Locales.rus.IERO_SPELL_EXILE = Locales.rus.SN_IERO.exile
Locales.rus.IERO_SPELL_DARKNESS = Locales.rus.SN_IERO.darkness
