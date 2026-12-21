-- SPDX-License-Identifier: GPL-3.0-or-later

local CITADEL = {
	"Raid_11_0_Citadel_Segment_02", "Raid_11_0_Citadel_Segment_03",
	"Raid_11_0_Citadel_Segment_04", "Raid_11_0_Citadel_Segment_05",
}

-- Цитадель — только ВЫСОКАЯ сложность (единственный режим): данные = HARD, гейт не нужен.
local mod = ModernBossMod:NewBoss(L.BOSS_MIRAH, CITADEL)
if not mod then return end

mod.order = 3
mod:RegisterEnableMob(L.BOSS_MIRAH)

mod.spellNames = Locales.rus.SN_MIRAH
mod.title = L.MIRAH_TITLE
mod.labels = {
	dragontongue = L.MIRAH_SPELL_DRAGONTONGUE,
	incinerate = L.MIRAH_SPELL_INCINERATE,
	elecblast = L.MIRAH_SPELL_ELECBLAST,
	phase2 = L.MIRAH_SPELL_PHASE2,
	phase3 = L.MIRAH_SPELL_PHASE3,
	attraction = L.MIRAH_SPELL_ATTRACTION,
	charge = L.MIRAH_SPELL_CHARGE,
	doom = L.MIRAH_SPELL_DOOM,
	claws = L.MIRAH_SPELL_CLAWS,
	scorch = L.MIRAH_SPELL_SCORCH,
	electric = L.MIRAH_SPELL_ELECTRIC,
	decay = L.MIRAH_SPELL_DECAY,
}

mod.trackRemoval = true
mod.mergeCast = "dragontongue"
mod.abilityResourceIds = {
	spell = { [740131321] = "charge", [740131360] = "incinerate", [740132049] = "elecblast",
		[740132083] = "dragontongue", [740132166] = "doom" },
	buff = { [740131332] = "charge", [740132171] = "dragontongue", [740131259] = "claws",
		[740131264] = "scorch", [740132053] = "electric", [740131712] = "decay",
		[740132071] = "rune1", [740132389] = "rune2", [740132119] = "rune3" },
}
-- Diagnostic keys only. No known correspondence to visual patterns.
mod.recordDetails = { rune1 = true, rune2 = true, rune3 = true }
mod.timers = {
	charge = { first = 11.9 }, incinerate = { first = 37.6 },
	elecblast = { first = { [2] = 17.6 }, cd = { [2] = 14.2, [3] = 14.2 }, learn = { [2] = true, [3] = true } },
	dragontongue = { first = { [3] = 5.2 } },
}
mod.tactics = {
	{ L.MIRAH_CHARGE, L.MIRAH_ORBS, danger = L.MIRAH_BEHIND, TANK = L.MIRAH_FACE,
		HEALER = L.MIRAH_CLAWS, SUPPORT = L.MIRAH_PROTECT, DAMAGE = L.MIRAH_PICK },
	{ L.MIRAH_SAFE, L.MIRAH_CLEAN, danger = L.MIRAH_BREATH, TANK = L.MIRAH_GUIDE,
		HEALER = L.MIRAH_CLEAN, SUPPORT = L.MIRAH_BOOST, DAMAGE = L.MIRAH_KEEP },
	{ L.MIRAH_PATTERN, L.MIRAH_MATCH, danger = L.MIRAH_RISK, TANK = L.MIRAH_STILL,
		HEALER = L.MIRAH_HEAL, SUPPORT = L.MIRAH_FAST, DAMAGE = L.MIRAH_RUN },
}

function mod:GetOptions()
	return {
		{ "dragontongue", "CASTBAR", "EMPHASIZE" }, { "incinerate", "CASTBAR" }, { "elecblast", "CASTBAR" },
		{ "phase2", "EMPHASIZE" }, { "phase3", "EMPHASIZE" }, { "attraction", "EMPHASIZE" },
		{ "charge", "CASTBAR" }, { "doom", "CASTBAR", "EMPHASIZE", "FLASH" },
		"claws", "scorch", "electric", "decay",
	}
end

function mod:OnBossEnable()
	for _, key in ipairs({ "dragontongue", "incinerate", "elecblast", "charge", "doom" }) do
		self:RegisterCast(key, "OnCast")
	end
	for _, key in ipairs({ "attraction", "charge", "dragontongue", "claws", "scorch", "electric", "decay" }) do
		self:RegisterBuff(key, "OnSignal")
	end
	self:RegisterStack("claws", "OnClaws")
	self:RegisterHealth(65, "OnPhase")
	self:RegisterHealth(35, "OnPhase")
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

function mod:OnResume(hp, boss, me)
	self.state.claws = me.claws and me.claws.stackCount
	local ritual = boss.dragontongue
	local runes = ritual or boss.rune1 or boss.rune2 or boss.rune3
	local stage = runes and 3 or hp and (hp <= 35 and 3 or hp <= 65 and 2 or 1) or 0
	if stage > self.stage then self:SetStage(stage) end
	if ritual and (ritual.remainingMs or 0) > 0 then
		self:CDBar("dragontongue", math.min(10, ritual.remainingMs / 1000), L.MIRAH_RITUAL)
	end
end

function mod:TacticValues(add)
	if self.state.claws then add(self:SpellText("claws"), "danger", self.state.claws) end
end

function mod:OnPhase(pct)
	local stage = pct == 65 and 2 or 3
	if stage <= self.stage or (stage == 2 and self.state.hp <= 35) then return end
	self:SetStage(stage)
	local key = "phase" .. stage
	self:Message(key, "yellow", string.format(stage == 2 and L.MSG_MIRAH_FLOOR or L.MSG_MIRAH_RUNES, self:SpellText(key)))
end

function mod:OnCast(args)
	local key = args.key
	local action = key == "dragontongue" and L.MIRAH_LOOK or key == "doom" and L.MIRAH_DOOM
	self:Message(key, action and "red" or "orange", action and (self:SpellText(key) .. " — " .. action) or nil)
	if key == "doom" then self:PlaySound(key, "alarm") end
	self:CastBar(key, args.durationMs / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnClaws(args)
	if not self:Me(args.objectId) then return end
	local count = args.stackCount
	if count >= 3 and (self.state.claws or 0) < 3 then
		self:PersonalMessage(args.key, self:SpellText(args.key) .. " — " .. L.MIRAH_STACKS)
		self:PlaySound(args.key, "warning", true)
	end
	self.state.claws = count
	mbmRenderTactics(self)
end

function mod:OnSignal(args)
	local key = args.key
	if key == "attraction" then
		if not args.removed then self:Message(key, "orange") end
	elseif key == "dragontongue" then
		if args.objectId == self.bossId then self:BuffBar(args, 10, L.MIRAH_RITUAL) end
	elseif key == "charge" then
		if args.objectId ~= self.bossId then self:Marked(args, L.MIRAH_HIDE) end
	elseif key == "electric" then
		self:Marked(args, L.DISPEL, nil, L.DISPEL .. " — " .. self:SpellText(key))
	elseif self:Me(args.objectId) then
		if key == "claws" then
			if args.removed then self.state.claws = nil; mbmRenderTactics(self) end
		else
			if not args.removed then self:PersonalMessage(key) end
			self:BuffBar(args)
		end
	end
end
