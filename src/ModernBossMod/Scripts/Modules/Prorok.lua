-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Modules/Prorok.lua — Пророк (Обсерватория, недельный «оборот»). Скелет из /mbm scan.
-- WORLD-модуль (зона Обсерватории не резолвится), заводится по имени «Пророк».
-- В скане только баффы боса (кастов нет); часть СТАКАЕТСЯ. Данные на СЛОЖНОМ режиме.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_PROROK, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 4
mod:RegisterEnableMob(L.BOSS_PROROK)

mod.spellNames = Locales.rus.SN_PROROK   -- имена в rus.lua (cp1251-перекодировка CI)

mod.optionHeaders = {
	illusion = L.HDR_BOSS_STACKS,
	cleave   = L.HDR_OTHER,
	shapes   = L.HDR_PHASES_HP,
}

function mod:GetOptions()
	return {
		"illusion",
		{ "rage", "EMPHASIZE" },   -- накопление гнева — следим за энрейджем
		"concentr",
		"cleave",
		{ "shapes", "EMPHASIZE" },  -- смена формы/позиционирование на 70/45/15%
	}
end

function mod:OnBossEnable()
	self:RegisterStack("illusion", "OnStack")   -- стак-баффы боса (ловятся CHANGED-PE на боссе)
	self:RegisterStack("rage",     "OnStack")
	self:RegisterStack("concentr", "OnStack")
	self:RegisterBuff("cleave",    "OnBossSignal")
	-- «Картинки» — позиционная фаза на 70/45/15% HP (точные % из гайда).
	self:RegisterHealth(70, "OnShapes")
	self:RegisterHealth(45, "OnShapes")
	self:RegisterHealth(15, "OnShapes")
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

-- Стак-бафф боса: анонс «<имя> xN» (StackMessage). Носитель — сам бос.
function mod:OnStack(args)
	self:StackMessage(args.key, args.objectId, args.stackCount)
end

-- HP-фаза «Картинки» (70/45/15%) — позиционирование. pct — порог срабатывания.
function mod:OnShapes(pct)
	self:Message("shapes", "yellow", self:SpellText("shapes") .. " " .. tostring(pct) .. "%")
end

function mod:OnBossSignal(args)
	if args.removed then return end
	self:Message(args.key, "orange")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture) end
end

function mod:OnWin()  end
function mod:OnWipe() end
