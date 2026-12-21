-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Modules/Iranoh.lua — Иранох (Цитадель Нихаза, босс 4/4, финал крыла). Скелет из
-- /mbm scan. Богатый набор кастов тьмы; механики уточнить по бою. Все сегменты Цитадели.
--------------------------------------------------------------------------------

local CITADEL = {
	"Raid_11_0_Citadel_Segment_02", "Raid_11_0_Citadel_Segment_03",
	"Raid_11_0_Citadel_Segment_04", "Raid_11_0_Citadel_Segment_05",
}

-- Цитадель — только ВЫСОКАЯ сложность (единственный режим): данные = HARD, гейт не нужен.
local mod = ModernBossMod:NewBoss(L.BOSS_IRANOH, CITADEL)
if not mod then return end

mod.order = 4
mod:RegisterEnableMob(L.BOSS_IRANOH)

mod.spellNames = Locales.rus.SN_IRANOH   -- имена в rus.lua (cp1251-перекодировка CI)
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
		{ "indark", "EMPHASIZE" },              -- стаки «Во тьме» (к 100 = унос)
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
	self:RegisterStack("indark",       "OnIndark")  -- стаки «Во тьме» (на себе)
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

-- «Во тьме» — стак-дебафф (к 100 = унос в измерение тьмы). Анонс стаков, на МНЕ — персонально.
function mod:OnIndark(args)
	self:StackMessage("indark", args.objectId, args.stackCount)
end

function mod:OnPhase2()
	self:SetStage(2)
	self:Message("phase2", "yellow", self:SpellText("phase2"))
end

function mod:OnPhase3()
	self:SetStage(3)
	self:Message("phase3", "yellow", string.format(L.MSG_IRANOH_COLLAPSE, self:SpellText("phase3")))
end

function mod:OnWin()  end
function mod:OnWipe() end
