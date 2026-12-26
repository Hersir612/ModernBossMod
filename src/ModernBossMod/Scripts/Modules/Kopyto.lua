-- SPDX-License-Identifier: GPL-3.0-or-later

local mod = ModernBossMod:NewBoss(L.BOSS_KOPYTO, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 2
mod.latePullHP = 98
mod.refreshBuffs = { poverty = true }
mod.buffMobs = {
	vortex = L.BOSS_KOPYTO, stomp = L.BOSS_KOPYTO, goldrain = L.BOSS_KOPYTO,
	wealth = L.BOSS_KOPYTO, poverty = L.BOSS_KOPYTO,
}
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
	self:RegisterStack("wealth",  "OnStack")
	self:RegisterStack("poverty", "OnStack")
	self:RegisterBuff("poverty",  "OnPoverty")
	-- Упреждение на 3% HP, как у Хедуса. Пороги из одного боя на HARD.
	for _, pct in ipairs({ 90, 80, 70, 55, 40, 25, 10 }) do
		self:RegisterHealth(pct + 3, "OnSoon")
	end
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

function mod:OnResume()
	self:SetStage(1)
end

function mod:OnSoon(pct)
	local threshold = pct - 3
	if self.state.hp <= threshold or not self:Hard() then return end
	local key = threshold >= 70 and "goldrain" or "vortex"
	self:Message(key, "yellow", string.format(L.KOPYTO_HP, self:SpellText(key), threshold))
end

function mod:OnStack(args)
	self:StackMessage(args.key, args.objectId, args.stackCount)
end

function mod:OnPoverty(args)
	self:BuffBar(args, 10)
end

function mod:OnBossSignal(args)
	local key = args.key
	if args.removed then
		if key == "goldrain" and self.state.rainId == args.buffId then
			self.state.rainId = nil
			self:StopBar(key)
		end
		return
	end
	if key == "goldrain" then self.state.rainId = args.buffId end
	-- У града два наложения подряд, длительность есть только у второго.
	if key == "goldrain" and self.state.rainMs and common.GetAbsTimeMs() - self.state.rainMs < 2000 then
		self:BuffBar(args)
		return
	end
	if key == "goldrain" then self.state.rainMs = common.GetAbsTimeMs() end
	if key == "vortex" and self:Hard() then self:CDBar("stomp", 6.1) end
	if key == "stomp" then self:StopBar(key) end
	self:Message(key, "orange")
	self:BuffBar(args)
end

-- Метка на игроке: ник носителя одним сообщением; если на МНЕ — персональный алерт.
function mod:OnPlayerMark(args)
	if args.removed then return end
	self:TargetMessage(args.key, mbmObjectName(args.objectId), self:Me(args.objectId))
end

function mod:OnWin()  end
function mod:OnWipe() end
