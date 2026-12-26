-- SPDX-License-Identifier: GPL-3.0-or-later

local mod = ModernBossMod:NewBoss(L.BOSS_SKITALEC, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 3
mod.latePullHP = 98
mod.replaceMissingBoss = true
mod.timers = {
	collapse = { source = "buff", difficulty = "NORMAL", first = 10, cd = 30 },
}
mod:RegisterEnableMob(L.BOSS_SKITALEC)

mod.spellNames = Locales.rus.SN_SKITALEC   -- имена в rus.lua (cp1251-перекодировка CI)
mod.castMobs = Locales.rus.MOBS_CASTERS_SKITALEC

mod.optionHeaders = {
	thunder  = L.HDR_BOSS,
	collapse = L.HDR_ON_PLAYERS,
	gust     = L.HDR_ADDS,
}

function mod:GetOptions()
	return {
		"thunder",
		{ "collapse", "FLASH" },   -- мост под тобой -> вспышка если на мне
		"pull",
		{ "gust", "CASTBAR" },
	}
end

function mod:OnBossEnable()
	self:RegisterBuff("thunder",  "OnBossSignal")
	self:RegisterBuff("collapse", "OnPlayerMark")   -- «Коллапс» — где стоишь, мост рухнет
	self:RegisterStack("pull",    "OnPull")         -- «Притяжение» — стаки
	self:RegisterCast("gust",     "OnCast")         -- «Порыв» адда «Тёмный вихрь»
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

function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

-- «Коллапс» / прочие метки на игроке: ник носителя; если на МНЕ — персональный алерт.
function mod:OnPlayerMark(args)
	if args.removed then return end
	self:TargetMessage(args.key, mbmObjectName(args.objectId), self:Me(args.objectId))
end

-- «Притяжение» — стак-дебафф; анонс числа стаков, на МНЕ — персонально.
function mod:OnPull(args)
	self:StackMessage("pull", args.objectId, args.stackCount)
end

function mod:OnResume()
	self:SetStage(1)
end

-- Последний процент HP и исчезновение с моста не доказывают исход боя.
function mod:WaitForDeath(id)
	return id == self.bossId
end

function mod:OnMobEnd(id, _name, dead)
	if dead then self:Win()
	elseif object.IsExist(id) then self:Wipe()
	else self:Reset(true, "CUT") end
end
