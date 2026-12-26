-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Modules/Britchka.lua — Одержимая бричка (Дворец Садрок, рейд Raid_16_0, босс 1/4).
--
-- СКЕЛЕТ из /mbm scan (только баффы; данных по КАСТАМ ещё нет — снять свежим сканом
-- на билде с поллингом кастов). Механики ниже — ДОГАДКИ из лога, правятся по бою.
-- Носитель в логе — «Одержимая бричка» (строчная «б»); матчинг по display-имени.
--
-- Суть энкаунтера (по логу): заезд-колесница. Игрок становится возницей
-- («Возница призраков»), бричка показывает, куда поворачивать; промах = «Ошибка
-- в управлении». Плюс прицел/бомба на игроках и адд «Призрак диверсанта».
--
-- NB (cp1251): кириллица инлайн в UTF-8 — как в Bartosh.lua.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_BRITCHKA, "Raid_16_0")
if not mod then return end

mod.order = 1  -- порядок в энкаунтере (1/4): Бричка -> Вдова -> Бартош -> Григорий

mod:RegisterEnableMob(L.BOSS_BRITCHKA)

mod.spellNames = Locales.rus.SN_BRITCHKA   -- имена в rus.lua (cp1251-перекодировка CI)
mod.castMobs = Locales.rus.MOBS_CASTERS_BRITCHKA
mod.buffCasters = { armorsplit = Locales.rus.MOBS_CASTERS_BRITCHKA.ghoststomp }

-- Секции меню (optionHeaders): ключ = первая способность секции -> заголовок.
mod.optionHeaders = {
	turnleft = L.HDR_BRITCHKA_SIGNALS,
	driver   = L.HDR_DRIVER,
	aimed    = L.HDR_PLAYER_THREATS,
	ghoststomp = L.HDR_ADDS,
}

function mod:GetOptions()
	return {
		"turnleft",
		"turnright",
		"ctrlerror",
		"driver",
		"canturn",
		{ "aimed", "FLASH" },
		{ "stickybomb", "FLASH" },
		{ "ghoststomp", "CASTBAR" },
		"armorsplit",
		{ "crystal", "EMPHASIZE" },   -- окно дамага по Фокусирующему кристаллу (15с по «Ошибке в управлении»)
	}
end

function mod:OnBossEnable()
	self:RegisterBuff("turnleft",   "OnSignal")
	self:RegisterBuff("turnright",  "OnSignal")
	self:RegisterBuff("ctrlerror",  "OnSignal")
	self:RegisterBuff("driver",     "OnPlayerMark")
	self:RegisterBuff("canturn",    "OnPlayerMark")
	self:RegisterBuff("aimed",      "OnPlayerMark")
	self:RegisterBuff("stickybomb", "OnPlayerMark")
	self:RegisterCast("ghoststomp", "OnCast")    -- каст адда «Призрак рубаки»
	self:RegisterStack("armorsplit", "OnArmorSplit")  -- стак-дебафф рубак
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

-- Сигнал брички: краткое сообщение по центру (+ бар, если есть длительность).
function mod:OnSignal(args)
	if args.removed then return end
	self:Message(args.key, "orange")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture) end
	-- «Ошибка в управлении» -> Фокусирующий кристалл уязвим: окно дамага 15с
	if args.key == "ctrlerror" then
		self:CDBar("crystal", 15, self:SpellText("crystal"))
	end
end

-- Дебафф/метка на игроке: цели копятся в одно сообщение (TargetMessage); если на
-- МНЕ — сразу персональный алерт.
function mod:OnPlayerMark(args)
	if args.removed then return end
	self:TargetMessage(args.key, mbmObjectName(args.objectId), self:Me(args.objectId))
end

-- Каст адда: сообщение + живой кастбар на остаток произнесения.
function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

-- «Раскол брони» — стак-дебафф рубак. Анонс числа стаков (StackMessage); если на МНЕ —
-- персонально + звук. Рост стаков ловится через BUFF_CHANGED (PE на себе).
function mod:OnArmorSplit(args)
	self:StackMessage("armorsplit", args.objectId, args.stackCount)
end

function mod:OnWin()  end
function mod:OnWipe() end
