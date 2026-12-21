-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Modules/Kosmos.lua — Космос (Обсерватория, недельный «оборот»). Скелет из /mbm scan.
--
-- ВАЖНО: зона Обсерватории НЕ резолвится (mbmCurrentZone -> "ZonesMapUnknown"), поэтому
-- модуль регистрируется как WORLD (zoneId=nil) — активен всегда, заводится по имени моба
-- «Космос». Уникальное имя боса -> ложных engage вне Обсерватории не будет.
-- Данные сняты на сложном режиме. Механики — догадки до боя.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_KOSMOS, L.INSTANCE_OBSERVATORY)   -- гейт по LFG-инстансу (карта Обсы = ZonesMapUnknown)
if not mod then return end

mod.order = 1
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
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnWin()  end
function mod:OnWipe() end
