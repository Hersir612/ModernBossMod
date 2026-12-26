-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Modules/Bartosh.lua — Бартош (Дворец Садрок, рейд Raid_16_0, босс 3/4).
--
-- Уточнено по логу боя (билд со скан-кастами). Длительности — ЖИВЫЕ из события.
-- КАСТЫ Бартоша (mob-action, не баффы!): Призрачный взрыв 4с, Голодные удары 2.5с,
-- Призыв слуг 2.5с, Выпивание Искры 3с, Яростные духи 3с. Призыв слуг -> адды
-- «Костяной драконид» (Большой залп 10с) и «Костяной ящер» (Малый залп 3с).
-- Адды фаз: «Культист-молотобоец» (Толчок 2.5с), «Культистка-убийца» (Прорыв 2.5с).
-- ФАЗЫ — баффы на боссе: «Первая фаза» / «Вторая фаза» (не по HP!).
-- На игроке: «Разжижение искры» (20с, дебафф боса) + маркеры целей «Яростных духов»
-- «Цель первой атаки»/«Испитая Искра». Игроцкие доты на боссе (Осуждение/Анафема/
-- Нокдаун/…) — НЕ механика, не трекаем.
-- NB (cp1251): кириллица инлайн в UTF-8.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_BARTOSH, "Raid_16_0")
if not mod then return end

mod.latePullHP = 98
mod.order = 3  -- порядок в энкаунтере (3/4): Бричка -> Вдова -> Бартош -> Григорий

mod:RegisterEnableMob(L.BOSS_BARTOSH)

mod.spellNames = Locales.rus.SN_BARTOSH   -- имена в rus.lua (cp1251-перекодировка CI)
mod.castMobs = Locales.rus.MOBS_CASTERS_BARTOSH
mod.buffMobs = { shield = Locales.rus.MOBS_CASTERS_BARTOSH.bigvolley }
mod.buffCasters = { firsttarget = Locales.rus.MOBS_BARTOSH_SPIRIT, drainedspark = Locales.rus.MOBS_BARTOSH_SPIRIT }

-- Секции меню (optionHeaders): ключ = первая способность секции -> заголовок-вкладка.
mod.optionHeaders = {
	blast       = L.HDR_BOSS_CASTS,
	tolchok     = L.HDR_ADD_CASTS,
	phase1      = L.HDR_PHASES,
	sparkmelt   = L.HDR_ON_PLAYERS,
}

function mod:GetOptions()
	return {
		-- касты босса
		{ "blast",      "CASTBAR" },
		{ "hungry",     "CASTBAR" },
		{ "summon",     "CASTBAR", "EMPHASIZE" },  -- призыв аддов — важно
		{ "sparkdrink", "CASTBAR" },
		{ "furious",    "CASTBAR" },
		-- касты аддов
		"tolchok",
		"proryv",
		"bigvolley",
		"smallvolley",
		{ "shield", "EMPHASIZE" },   -- таймер возврата щита драконида
		{ "hound",  "EMPHASIZE" },   -- таймер до спавна Гончей-светожорки (mod.timers)
		-- фазы
		{ "phase1", "EMPHASIZE" },
		{ "phase2", "EMPHASIZE" },
		"silenced",
		-- на игроках
		{ "sparkmelt", "FLASH" },
		{ "firsttarget",  "FLASH" },
		{ "drainedspark", "FLASH" },
	}
end

function mod:OnBossEnable()
	-- касты Бартоша (mob-action)
	self:RegisterCast("blast",      "OnCast")
	self:RegisterCast("hungry",     "OnCast")
	self:RegisterCast("summon",     "OnSummon")
	self:RegisterCast("sparkdrink", "OnCast")
	self:RegisterCast("furious",    "OnCast")
	-- касты аддов
	self:RegisterCast("tolchok",     "OnTolchok")
	self:RegisterCast("proryv",      "OnProryv")
	self:RegisterCast("bigvolley",   "OnDrakeCast")   -- каст драконида + watch его щита
	self:RegisterCast("smallvolley", "OnCast")
	self:RegisterBuff("shield",      "OnShield")      -- «Щит» драконида (снятие/возврат)
	-- фазы — баффы на боссе
	self:RegisterBuff("phase1",   "OnPhase1")
	self:RegisterBuff("phase2",   "OnPhase2")
	self:RegisterBuff("rec_defeated1", "OnIntermission")
	self:RegisterBuff("silenced", "OnSilenced")
	-- на игроках
	self:RegisterStack("sparkmelt",   "OnSparkMelt")   -- СТАК-дебафф (растёт от «Голодных ударов»)
	self:RegisterBuff("firsttarget",  "OnFuriousTarget")
	self:RegisterBuff("drainedspark", "OnFuriousTarget")
end

function mod:OnResume(_, buffs)
	if buffs.phase2 then self:SetStage(2)
	elseif buffs.phase1 and not buffs.rec_defeated1 then self:SetStage(1) end
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

-- Таймеры до способностей (Timers.lua). Гончая-светожорка: summon-каст (2.5с) стартует
-- ~27с после пулла и повторяется; период ещё не снят — пока полоса только до первой.
mod.timers = {
	hound      = { first = 27 },
	hungry     = { first = 13 },
	blast      = { learn = { [1] = true, [2] = true } },
	sparkdrink = { learn = { [2] = true }, learnFirst = true },
}
mod.recordDamage = true

-- Каст босса/адда: сообщение + живой кастбар на остаток произнесения.
function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnSummon(args)
	if args.objectId == self.bossId then mbmTimersStop(self, "hound") end
	self:OnCast(args)
end

-- Каст «Костяного драконида» (Большой залп): обычный алерт + начинаем следить за его
-- щитом (WatchUnit включает BUFF PE на дракониде, чтобы ловить снятие/возврат «Щита»).
function mod:OnDrakeCast(args)
	self:WatchUnit(args.objectId)
	self:OnCast(args)
end

-- «Щит» на дракониде. Снятие (развеяли) -> уязвим + AoE; нужен таймер до ВОЗВРАТА щита.
-- На removed: фиксируем время, бар ожидания (адаптивная оценка). На возврате: считаем,
-- сколько щит был снят, обновляем оценку для след. цикла. Также watch'им драконида.
function mod:OnShield(args)
	local id = args.objectId
	self:WatchUnit(id)
	self._shieldDownMs = self._shieldDownMs or {}
	local nowMs = common.GetAbsTimeMs()
	if args.removed then
		self._shieldDownMs[id] = nowMs
		self:Message("shield", "red", string.format(L.MSG_SHIELD_DOWN, self:SpellText("shield")))
		self:CDBar("shield", self._shieldEst or 20, self:SpellText("shield"))  -- ожидание возврата
	else
		local downMs = self._shieldDownMs[id]
		if downMs then
			local secs = (nowMs - downMs) / 1000
			self._shieldEst = math.max(2, secs)   -- адаптивно: реальный интервал -> бар след. цикла
			self._shieldDownMs[id] = nil
			self:StopBar("shield")
			self:Message("shield", "green", string.format(L.MSG_SHIELD_BACK, self:SpellText("shield"), secs))
		end
	end
end

-- «Разжижение искры» — СТАК-дебафф боса на игроке (растёт от «Голодных ударов», до ~12).
-- Зовётся через RegisterStack: первое наложение + каждый рост стака (на МНЕ). Бар на
-- 20с с числом стаков + персональный алерт (StackMessage). Алерт только когда на МНЕ.
function mod:OnSparkMelt(args)
	if not self:Me(args.objectId) then return end
	self:StackMessage("sparkmelt", args.objectId, args.stackCount)
	local secs = math.max(1, (args.durationMs or 0) / 1000)
	self:CDBar("sparkmelt", secs, self:SpellText("sparkmelt") .. " x" .. (args.stackCount or 1),
		args.texture, nil, true)
end

-- «Цель первой атаки» / «Испитая Искра» — маркеры целей «Яростных духов». Цели копятся
-- в одно сообщение (TargetMessage); если цель — Я: сразу персональный алерт.
function mod:OnFuriousTarget(args)
	if args.removed then return end
	self:TargetMessage(args.key, mbmObjectName(args.objectId), self:Me(args.objectId))
end

-- «Толчок» — каст адда (2.5с) по цели-игроку. args.objectId = КАСТЕР (адд); цели в
-- событии нет -> берём цель адда через unit.GetTarget (только если адд — цель аватара).
function mod:OnTolchok(args)
	-- unit.GetTarget отвечает только про аватара и его цель — про чужого адда не зовём
	local tgt = nil
	if avatar.GetTarget() == args.objectId then tgt = unit.GetTarget(args.objectId) end
	local who = (tgt and mbmObjectName(tgt)) or self:SpellText("tolchok")
	self:Message("tolchok", "red", who)
	self:CastBar("tolchok", (args.durationMs or 0) / 1000, self:SpellText("tolchok"), args.texture, args.progressMs, args.objectId)
	if tgt and self:Me(tgt) then
		self:PlaySound("tolchok", "alarm")
		if mbmFlash then mbmFlash() end
	end
end

-- «Прорыв» — каст адда «Культистка-убийца» (2.5с).
function mod:OnProryv(args)
	if MBM_recMode then self:WatchUnit(args.objectId) end
	self:Message("proryv", "orange")
	self:CastBar("proryv", (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnPhase1(args)
	if args.removed or args.objectId ~= self.bossId or self:GetStage() ~= 1 then return end
	self:Message("phase1", "green", self:SpellText("phase1"))
end

function mod:OnIntermission(args)
	if args.removed or args.objectId ~= self.bossId or self:GetStage() ~= 1 then return end
	self:SetStage(0)
end

-- Фаза 2 — бафф «Вторая фаза» на боссе (подтверждено логом, не по HP).
function mod:OnPhase2(args)
	if args.removed or args.objectId ~= self.bossId then return end
	self:SetStage(2)
	self:Message("phase2", "yellow")
end

function mod:OnSilenced(args)
	if args.removed then return end
	self:Message("silenced", "yellow")   -- окно: бос не может кастовать
end

function mod:OnWin()  self._shieldDownMs = nil end
function mod:OnWipe() self._shieldDownMs = nil end
