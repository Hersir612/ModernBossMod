-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Modules/Example.lua — пример/шаблон модуля босса.
--
-- КАК ЗАПОЛНИТЬ ПОД РЕАЛЬНОГО БОССА:
--   1. Наведись на боса, выполни /mbm scan on (выведет ZONE: и TARGET:).
--   2. В чате "Дополнения": строки  КАСТ/БАФФ <моб> :: name="<Имя спелла>" sys=... dur=...
--   3. Подставь:
--        - ZONE  -> второй аргумент NewBoss,
--        - TARGET (имя боса) -> RegisterEnableMob,
--        - name="..." -> mod.spellNames[твой_ключ] = "<Имя спелла>" (МАТЧИНГ ПО ИМЕНИ:
--          sysName нестабилен!), затем RegisterCast/RegisterBuff(твой_ключ, "Хэндлер").
--   4. /mbm scan off, протестируй бой.
--
-- Это демонстрационный модуль с заглушками — по зоне он не включается никогда
-- (zone = "EXAMPLE_ZONE" не существует), включает его только `/mbm demo`. Служит
-- образцом структуры.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss("ExampleBoss", "EXAMPLE_ZONE")
if not mod then return end

mod.isTemplate = true  -- шаблон-образец: не показывать в меню /mbm (только /mbm demo)

mod:RegisterEnableMob(unpack(Locales.rus.MOBS_EXAMPLE))  -- object.GetName цели; ровно как в игре

-- Человекочитаемые имена способностей (опционально; иначе показывается sysName).
mod.spellNames = Locales.rus.SN_EXAMPLE   -- имена в rus.lua (cp1251-перекодировка CI)

-- Список отслеживаемых способностей. Запись = key (стандартный набор флагов
-- BAR+MESSAGE+ICON+SOUND) или { key, "FLAG", ... } чтобы добавить флаг (как BigWigs).
-- example_debuff использует OpenProximity -> добавляем флаг PROXIMITY.
function mod:GetOptions()
	return {
		{ "example_smash",  "COUNTDOWN", "EMPHASIZE", "TANK" },  -- отсчёт + акцент + только танку
		{ "example_debuff", "PROXIMITY", "ME_ONLY", "FLASH", "CASTBAR", "HEALER" }, -- + только хилу
		"example_enrage",
	}
end

-- Регистрация хэндлеров — вызывается при активации модуля в зоне.
function mod:OnBossEnable()
	self:RegisterCast("example_smash",  "OnSmash")    -- каст босса (MOB_ACTION_PROGRESS)
	self:RegisterBuff("example_debuff", "OnDebuff")   -- дебафф на цели (BUFF_ADDED)
end

-- Таймеры до способностей (Timers.lua): первое применение через 12 с после пулла,
-- дальше каждые 30 с. Числа снимаются записью боя (/mbm rec on) и разбором
-- tools/timers/parse.lua. Самообучение включается отдельно для указанных фаз.
mod.timers = {
	example_smash = { first = 12, cd = 30 },
}

-- Вход в бой.
function mod:OnEngage()
	-- key=nil -> сообщение НЕ гейтится per-ability тумблером (engage показываем всегда).
	self:Message(nil, "green", L.ENGAGE)
	-- InfoBox: счётчик кастов босса (демо key/value таблицы).
	self.smashCount = 0
	self:OpenInfo(self:SpellText("example_smash"))
	self:SetInfo(1, self:SpellText("example_smash"), 0)
end

-- Каст "Сокрушение".
function mod:OnSmash(args)
	-- args.texture — TextureId спелла из object.GetBuffInfo; передаём как icon.
	local icon = args and args.texture
	self:Message("example_smash", "orange", nil, icon)
	self:PlaySound("example_smash", "warning")
	self.smashCount = (self.smashCount or 0) + 1
	self:SetInfo(1, self:SpellText("example_smash"), self.smashCount)
end

-- Дебафф "Проклятие" повешен на кого-то.
function mod:OnDebuff(args)
	if args.removed then return end
	if self:Me(args.objectId) then
		self:PersonalMessage("example_debuff")        -- на мне!
		self:PlaySound("example_debuff", "alarm")
		-- Радар «разойтись» на 6 м, пока висит дебафф: краснеет, если рядом игрок.
		self:OpenProximity("example_debuff", 6, true)
		self:ScheduleTimer(function() mod:CloseProximity() end,
			math.max(1, (args.durationMs or 0) / 1000))
	end
	-- ME_ONLY: onMe=self:Me(...) -> бар покажется только если дебафф на мне
	self:CDBar("example_debuff", math.max(1, (args.durationMs or 0) / 1000),
		nil, args and args.texture, nil, self:Me(args.objectId))
end

-- Победа / вайп (опционально — базовые Win/Wipe уже отрабатывают в прототипе).
function mod:OnWin()  end
function mod:OnWipe() end
