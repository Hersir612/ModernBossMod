-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Modules/Vdova.lua — Пурпурная Вдова (Дворец Садрок, рейд Raid_16_0, босс 2/4).
--
-- Собран из /mbm scan. КАСТЫ босса подтверждены логом (билд с поллингом mob-action):
--   Притягательность 2.5с, Запасной вариант 3с, Пробуждение сада 15с (длинный — фаза),
--   Вуаль равнодушия 2с, Взрывной бутон 2с (призыв бутона). Адд «Цветущий паук» кастует
--   «Силки» 3с -> на игроке висит дебафф «Силки цветущего паука».
-- На самой Вдове в скане много ИГРОЦКИХ дотов (Осуждение/Анафема/Святая земля и т.п.) —
-- ОТБРОШЕНЫ как не-механика. Оставлены паутина/пыльца/адды-пауки.
--
-- Длительности кастов/баров — ЖИВЫЕ из события (не хардкод). Адды: Паук-охотник,
-- Паук-ловчий, Цветущий паук, Взрывной бутон, Паучок, Узел.
-- NB (cp1251): кириллица инлайн в UTF-8 — как в Bartosh.lua.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_VDOVA, "Raid_16_0")
if not mod then return end

mod.order = 2  -- порядок в энкаунтере (2/4): Бричка -> Вдова -> Бартош -> Григорий

mod:RegisterEnableMob(L.BOSS_VDOVA)

mod.spellNames = Locales.rus.SN_VDOVA   -- имена в rus.lua (cp1251-перекодировка CI)
mod.castMobs = Locales.rus.MOBS_CASTERS_VDOVA
mod.buffCasters = { bloomsnare = Locales.rus.MOBS_CASTERS_VDOVA.snarecast }

-- Секции меню (как optionHeaders в BigWigs): ключ = первая способность секции -> заголовок.
mod.optionHeaders = {
	attract     = L.HDR_BOSS_CASTS,
	snarecast   = L.HDR_ADD_CAST,
	webmistress = L.HDR_PHASE,
	tether      = L.HDR_PLAYER_MARKS,
	explosive   = L.HDR_ADD_STATES,
	push        = L.HDR_BY_HP,
}

function mod:GetOptions()
	return {
		-- касты босса
		{ "attract",    "CASTBAR" },
		{ "backup",     "CASTBAR" },
		{ "gardenwake", "CASTBAR", "EMPHASIZE" },  -- 15с — критичная фаза
		{ "veil",       "CASTBAR" },
		{ "budcast",    "CASTBAR" },
		{ "repulse", "CASTBAR" },
		{ "widowfun", "CASTBAR" },
		{ "vengeheart", "CASTBAR" },
		{ "purplemist", "CASTBAR" },
		{ "acidsea", "CASTBAR" },
		{ "snarecast",  "CASTBAR" },
		-- фаза
		"webmistress",
		-- метки на игроках
		{ "tether", "FLASH" },
		"flyinweb",
		{ "cocoon", "FLASH" },
		"webmelt",
		"pollen",
		{ "heavypollen", "FLASH" },
		"pollencloud",
		"bloomsnare",
		-- адды
		"explosive",
		"hunt",
		"onpos",
		-- HP
		{ "push", "EMPHASIZE" },
	}
end

function mod:OnBossEnable()
	-- касты (mob-action): босс + адд «Цветущий паук»
	self:RegisterCast("attract",    "OnCast")
	self:RegisterCast("backup",     "OnCast")
	self:RegisterCast("gardenwake", "OnCast")
	self:RegisterCast("veil",       "OnCast")
	self:RegisterCast("budcast",    "OnCast")
	self:RegisterCast("repulse", "OnCast")
	self:RegisterCast("widowfun", "OnCast")
	self:RegisterCast("vengeheart", "OnCast")
	self:RegisterCast("purplemist", "OnCast")
	self:RegisterCast("acidsea", "OnCast")
	self:RegisterCast("snarecast",  "OnCast")
	-- фаза/баффы
	self:RegisterBuff("webmistress", "OnBossSignal")
	-- метки на игроках
	self:RegisterBuff("tether",      "OnPlayerMark")
	self:RegisterBuff("flyinweb",    "OnPlayerMark")
	self:RegisterBuff("cocoon",      "OnPlayerMark")
	self:RegisterBuff("webmelt",     "OnPlayerMark")
	self:RegisterBuff("pollen",      "OnPlayerMark")
	self:RegisterBuff("heavypollen", "OnPlayerMark")
	self:RegisterBuff("pollencloud", "OnPlayerMark")
	self:RegisterBuff("bloomsnare",  "OnPlayerMark")
	-- состояния аддов
	self:RegisterBuff("explosive",   "OnBossSignal")  -- бутон готов
	self:RegisterBuff("hunt",        "OnBossSignal")  -- Паук-охотник
	self:RegisterBuff("onpos",       "OnBossSignal")  -- Цветущий паук
	-- HP-триггер: «добивание» на 20% (порог-ДОГАДКА, фазы Вдовы — событийные).
	self:RegisterHealth(20, "OnPush")
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

-- Каст (mob-action: поллинг unit.GetMobActionProgress / событие). args =
-- { objectId(=кастер), durationMs, progressMs, texture }; поля args.removed НЕТ.
-- Сообщение + ЖИВОЙ кастбар на остаток произнесения (бэк-датирован progressMs).
function mod:OnCast(args)
	self:Message(args.key, "yellow")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

-- Сигнал босса/адда (бафф): сообщение (+ бар на живую длительность, если есть).
function mod:OnBossSignal(args)
	if args.removed then return end
	self:Message(args.key, "orange")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture) end
end

-- Дебафф/метка на игроке: цели копятся в одно сообщение (TargetMessage); если на
-- МНЕ — сразу персональный алерт.
function mod:OnPlayerMark(args)
	if args.removed then return end
	self:TargetMessage(args.key, mbmObjectName(args.objectId), self:Me(args.objectId))
end

-- HP-триггер «добивание» (RegisterHealth 20%). Один раз за пулл.
function mod:OnPush(_pct)
	self:Message("push", "yellow")
end

function mod:OnWin()  end
function mod:OnWipe() end
