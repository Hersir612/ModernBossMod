-- SPDX-License-Identifier: GPL-3.0-or-later

local mod = ModernBossMod:NewBoss(L.BOSS_KOSMOS, L.INSTANCE_OBSERVATORY)   -- гейт по LFG-инстансу (карта Обсы = ZonesMapUnknown)
if not mod then return end

mod.order = 1
mod.trackRemoval = true
mod.buffMobs = { fortress = L.BOSS_KOSMOS, aura = L.BOSS_KOSMOS }
mod:RegisterEnableMob(L.BOSS_KOSMOS)

mod.spellNames = Locales.rus.SN_KOSMOS   -- имена в rus.lua (cp1251-перекодировка CI)
mod.castMobs = Locales.rus.MOBS_CASTERS_KOSMOS

mod.optionHeaders = {
	doomamos  = L.HDR_CONSTELLATION_DOOM,
	doomkosmos = L.HDR_CONSTELLATION_ANSWER,
	lifeline  = L.HDR_OTHER,
}

function mod:GetOptions()
	return {
		{ "doomamos",   "CASTBAR" },
		{ "doomdionis", "CASTBAR" },
		{ "doomiona",   "CASTBAR" },
		{ "doomkassa",  "CASTBAR" },
		{ "doomkora",   "CASTBAR" },
		{ "doomfebos",  "CASTBAR" },
		{ "doomkosmos", "CASTBAR", "EMPHASIZE" },  -- 10с
		{ "lifeline",   "CASTBAR" },
		{ "lifedeath",  "CASTBAR" },
		{ "fortress", "EMPHASIZE" },
		"aura",
	}
end

function mod:OnBossEnable()
	self:RegisterCast("doomamos",   "OnCast")
	self:RegisterCast("doomdionis", "OnCast")
	self:RegisterCast("doomiona",   "OnCast")
	self:RegisterCast("doomkassa",  "OnCast")
	self:RegisterCast("doomkora",   "OnCast")
	self:RegisterCast("doomfebos",  "OnCast")
	self:RegisterCast("doomkosmos", "OnCast")
	self:RegisterCast("lifeline",   "OnCast")
	self:RegisterCast("lifedeath",  "OnCast")
	self:RegisterBuff("lifedeath",  "OnHealingBlock")
	self:RegisterBuff("fortress",   "OnFortress")
	self:RegisterStack("aura",      "OnAura")
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnHealingBlock(args)
	if not self:Me(args.objectId) then return end
	if not args.removed then
		self:PersonalMessage(args.key, self:SpellText(args.key) .. " — " .. L.KOSMOS_NO_HEAL)
		self:PlaySound(args.key, "warning", true)
	end
	self:BuffBar(args, 15, L.KOSMOS_NO_HEAL)
end

function mod:OnFortress(args)
	if not args.removed then
		self:Message(args.key, "orange", self:SpellText(args.key) .. " — " .. L.KOSMOS_GATHER)
	end
end

function mod:OnAura(args)
	self:StackMessage(args.key, args.objectId, args.stackCount)
end
