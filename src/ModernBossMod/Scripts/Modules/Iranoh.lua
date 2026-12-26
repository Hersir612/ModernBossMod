-- SPDX-License-Identifier: GPL-3.0-or-later

-- Цитадель — только ВЫСОКАЯ сложность (единственный режим): данные = HARD, гейт не нужен.
local mod = ModernBossMod:NewBoss(L.BOSS_IRANOH, MBM_CITADEL_ZONES)
if not mod then return end

mod.order = 4
mod:RegisterEnableMob(L.BOSS_IRANOH)

mod.spellNames = Locales.rus.SN_IRANOH   -- имена в rus.lua (cp1251-перекодировка CI)
mod.latePullHP = 98
-- mods_2612: два полных начала боя. Цикл третьей фазы видели в одной победе.
mod.timers = {
	darkburst = { first = 7.1 },
	darkwaves = { first = 14.1 },
	elderdark = { first = 26.5 },
	darkdive = { first = { [2] = 1 } },
	banish = { first = { [2] = 11.5 } },
	shockwave = { first = { [2] = 21 } },
	darkrupture = { first = { [2] = 26.1, [3] = 11.4 }, cd = { [3] = 39.5 } },
	realcollapse = { first = { [3] = 18.7 }, cd = { [3] = 39.5 } },
	darkcollapse = { first = { [3] = 28 }, cd = { [3] = 39.5 } },
	darkspheres = { first = { [3] = 37.3 }, cd = { [3] = 39.5 } },
}
mod.castMobs = { shockwave = { [L.BOSS_IRANOH] = true, [Locales.rus.MOBS_IRANOH_PHANTOM] = true } }

function mod:GetOptions()
	return {
		{ "darkwaves",     "CASTBAR" },
		{ "darkburst",     "CASTBAR" },
		{ "elderdark",     "CASTBAR" },         -- рандом-цель, спред при чистке
		{ "darkspheres",   "CASTBAR", "EMPHASIZE" },  -- 6 целей ловят сферы щитами
		{ "shockwave",     "CASTBAR" },         -- высокий урон по ближнему
		{ "banish",        "CASTBAR" },
		{ "darkdive",      "CASTBAR", "EMPHASIZE" },  -- телепорт рейда во тьму
		{ "darkrupture",   "CASTBAR" },
		{ "realcollapse",  "CASTBAR", "EMPHASIZE" },  -- убивает в реале
		{ "darkcollapse",  "CASTBAR", "EMPHASIZE" },  -- убивает во тьме
		{ "summonphantom", "CASTBAR", "EMPHASIZE" },  -- призыв адда
		{ "indark", "EMPHASIZE" },
		{ "darkness", "EMPHASIZE", "FLASH" },
		{ "phase2", "EMPHASIZE" },
		{ "phase3", "EMPHASIZE" },
	}
end

function mod:OnBossEnable()
	self:RegisterCast("darkwaves",     "OnCast")
	self:RegisterCast("darkburst",     "OnCast")
	self:RegisterCast("elderdark",     "OnCast")
	self:RegisterCast("darkspheres",   "OnCast")
	self:RegisterCast("shockwave",     "OnCast")
	self:RegisterCast("banish",        "OnCast")
	self:RegisterCast("darkdive",      "OnCast")
	self:RegisterCast("darkrupture",   "OnCast")
	self:RegisterCast("realcollapse",  "OnCast")
	self:RegisterCast("darkcollapse",  "OnCast")
	self:RegisterCast("summonphantom", "OnCast")
	self:RegisterStack("indark",       "OnIndark")
	self:RegisterBuff("darkness",      "OnDarkness")
	self:RegisterHealth(65, "OnPhase2")
	self:RegisterHealth(35, "OnPhase3")
end

function mod:OnResume(hp)
	if hp then self:SetStage(hp <= 35 and 3 or hp <= 65 and 2 or 1) end
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnIndark(args)
	if self:Me(args.objectId) then self:StackMessage(args.key, args.objectId, args.stackCount) end
end

function mod:OnDarkness(args)
	if args.removed or not self:Me(args.objectId) then return end
	self:PersonalMessage(args.key)
	self:PlaySound(args.key, "warning", true)
end

function mod:OnPhase2()
	if self.state.hp <= 35 then return end
	self:SetStage(2)
	self:Message("phase2", "yellow", self:SpellText("phase2"))
end

function mod:OnPhase3()
	self:SetStage(3)
	self:Message("phase3", "yellow", string.format(L.MSG_IRANOH_COLLAPSE, self:SpellText("phase3")))
end

function mod:OnWin()  end
function mod:OnWipe() end
