-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Modules/Kopyto.lua — Копыто (Обсерватория, недельный «оборот»). Скелет из /mbm scan.
-- WORLD-модуль (зона Обсерватории не резолвится), заводится по имени «Копыто».
-- Тема золота/нищеты. Данные на сложном режиме; механики — догадки до боя.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_KOPYTO, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 2
mod:RegisterEnableMob(L.BOSS_KOPYTO)

mod.spellNames = Locales.rus.SN_KOPYTO   -- имена в rus.lua (cp1251-перекодировка CI)

mod.optionHeaders = {
	charge = L.HDR_FIGHT,
	wealth = L.HDR_GOLD_POVERTY,
}

function mod:GetOptions()
	return {
		{ "charge", "FLASH" },   -- рывок-жертва -> вспышка если на мне
		{ "vortex", "CASTBAR" },
		"stomp",
		"goldrain",
		"wealth",
		"poverty",
	}
end

function mod:OnBossEnable()
	self:RegisterBuff("charge",   "OnPlayerMark")   -- «Разбег» — дебафф-метка на жертве
	self:RegisterBuff("vortex",   "OnBossSignal")
	self:RegisterBuff("stomp",    "OnBossSignal")
	self:RegisterBuff("goldrain", "OnBossSignal")
	self:RegisterBuff("wealth",   "OnBossSignal")
	self:RegisterBuff("poverty",  "OnPlayerMark")
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

function mod:OnBossSignal(args)
	if args.removed then return end
	self:Message(args.key, "orange")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture) end
end

-- Метка на игроке: ник носителя одним сообщением; если на МНЕ — персональный алерт.
function mod:OnPlayerMark(args)
	if args.removed then return end
	self:TargetMessage(args.key, mbmObjectName(args.objectId), self:Me(args.objectId))
end

function mod:OnWin()  end
function mod:OnWipe() end
