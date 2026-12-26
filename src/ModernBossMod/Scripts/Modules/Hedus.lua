-- SPDX-License-Identifier: GPL-3.0-or-later

-- Цитадель — только ВЫСОКАЯ сложность (единственный режим): данные = HARD, гейт не нужен.
local mod = ModernBossMod:NewBoss(L.BOSS_HEDUS, MBM_CITADEL_ZONES)
if not mod then return end

mod.latePullHP = 98
mod.order = 1
-- The first summon was observed at 29–32s, after the 75% transition.
mod.timers = { summon = { first = 29, keep = { [2] = true } } }
mod:RegisterEnableMob(L.BOSS_HEDUS)

mod.spellNames = Locales.rus.SN_HEDUS
mod.title = L.HEDUS_TITLE
mod.labels = {
	grozny = L.HEDUS_SPELL_GROZNY,
	svirepy = L.HEDUS_SPELL_SVIREPY,
	unstable = L.HEDUS_SPELL_UNSTABLE,
	summon = L.HEDUS_SPELL_SUMMON,
	destruct = L.HEDUS_SPELL_DESTRUCT,
	eburst = L.HEDUS_SPELL_EBURST,
	waves = L.HEDUS_SPELL_WAVES,
	furious = L.HEDUS_SPELL_FURIOUS,
}

local actions = {
	grozny = L.HEDUS_CONE, svirepy = L.HEDUS_SWAP, furious = L.HEDUS_CLEANSE,
	destruct = L.HEDUS_DEFEND, unstable = L.HEDUS_ORB, eburst = L.HEDUS_SPREAD, summon = L.HEDUS_ADDS,
}
local waves = {
	{ 75, L.HEDUS_WAVE_75, L.HEDUS_PACK },
	{ 55, L.HEDUS_WAVE_55, L.HEDUS_CC },
	{ 35, L.HEDUS_WAVE_35, L.HEDUS_FACE },
}
mod.tactics = {}
for i = 1, 4 do
	mod.tactics[i] = {
		danger = L.HEDUS_CONE, TANK = L.HEDUS_TANK, HEALER = L.HEDUS_HEAL,
		SUPPORT = L.HEDUS_SUPPORT, DAMAGE = L.HEDUS_DPS,
	}
end

function mod:TacticValues(add)
	local current, upcoming = waves[self.stage - 1], waves[self.stage]
	add(L.HEDUS_NOW, "heading", current and current[2] or L.HEDUS_NONE)
	if current then add(current[3]) end
	add(L.HEDUS_NEXT, "heading", upcoming and (upcoming[1] .. "% " .. upcoming[2]) or L.HEDUS_NONE)
	if upcoming then add(upcoming[3]) end
end

function mod:GetOptions()
	return {
		{ "grozny", "CASTBAR" }, { "svirepy", "CASTBAR", "EMPHASIZE" },
		{ "furious", "CASTBAR", "EMPHASIZE" }, { "unstable", "CASTBAR" },
		{ "summon", "CASTBAR", "EMPHASIZE" }, { "destruct", "CASTBAR" },
		{ "eburst", "CASTBAR" }, { "waves", "EMPHASIZE" },
	}
end

function mod:OnBossEnable()
	for key in pairs(actions) do self:RegisterCast(key, "OnCast") end
	for _, wave in ipairs(waves) do
		self:RegisterHealth(wave[1] + 3, "OnSoon")
		self:RegisterHealth(wave[1], "OnWaves")
	end
end

function mod:OnResume(hp)
	local stage = 1
	for i, wave in ipairs(waves) do if hp and hp <= wave[1] then stage = i + 1 end end
	self:SetStage(stage)
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

function mod:OnSoon(pct)
	local wave = waves[self.stage]
	if wave and self.state.hp > wave[1] then
		self:Message("waves", "yellow", string.format(L.HEDUS_SOON, wave[2], pct - 3))
	end
end

function mod:OnWaves(pct)
	local wave = waves[self.stage]
	if not wave then return end
	self:SetStage(self.stage + 1)
	if not waves[self.stage] or self.state.hp > waves[self.stage][1] then
		self:Message("waves", "orange", string.format(L.MSG_HEDUS_WAVE, wave[2], pct))
	end
end

function mod:OnCast(args)
	self:Message(args.key, "orange", self:SpellText(args.key) .. " — " .. actions[args.key])
	self:CastBar(args.key, args.durationMs / 1000, nil, args.texture, args.progressMs, args.objectId)
end
