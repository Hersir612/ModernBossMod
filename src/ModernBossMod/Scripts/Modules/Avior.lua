-- SPDX-License-Identifier: GPL-3.0-or-later

local CITADEL = {
	"Raid_11_0_Citadel_Segment_02", "Raid_11_0_Citadel_Segment_03",
	"Raid_11_0_Citadel_Segment_04", "Raid_11_0_Citadel_Segment_05",
}

-- Цитадель — только ВЫСОКАЯ сложность (единственный режим): данные = HARD, гейт не нужен.
local mod = ModernBossMod:NewBoss(L.BOSS_AVIOR, CITADEL)
if not mod then return end

mod.order = 2
mod:RegisterEnableMob(L.BOSS_AVIOR)

mod.spellNames = Locales.rus.SN_AVIOR
mod.title = L.AVIOR_TITLE
mod.labels = {
	embrace = L.AVIOR_SPELL_EMBRACE,
	unsteady = L.AVIOR_SPELL_UNSTEADY,
	fire = L.AVIOR_SPELL_FIRE,
	taint = L.AVIOR_SPELL_TAINT,
}

mod.trackRemoval = true
mod.abilityResourceIds = {
	spell = { [740119207] = "embrace" },
	buff = {
		[740119213] = "embrace", [740119188] = "fireSoon", [740119135] = "taint",
		[740119348] = "fire", [740119129] = "fire", [740119131] = "fire",
	},
}
mod.tactics = {
	{ L.AVIOR_PORTALS, L.AVIOR_CC, TANK = L.AVIOR_TANK, HEALER = L.AVIOR_HEAL,
		SUPPORT = L.AVIOR_SUPPORT, DAMAGE = L.AVIOR_DPS },
	{ L.AVIOR_SHARE, L.AVIOR_CLEAN, danger = L.AVIOR_MOVE, TANK = L.AVIOR_WATCH,
		HEALER = L.AVIOR_HEAL_GROUP, SUPPORT = L.AVIOR_DEF, DAMAGE = L.AVIOR_STACK },
}

function mod:GetOptions()
	return { { "embrace", "CASTBAR" }, { "unsteady", "CASTBAR" }, "fire", "taint" }
end

function mod:OnBossEnable()
	self:RegisterCast("embrace", "OnCast")
	self:RegisterCast("unsteady", "OnCast")
	for _, key in ipairs({ "embrace", "fireSoon", "fire", "taint" }) do self:RegisterBuff(key, "OnSignal") end
	self:RegisterStack("taint", "OnTaint")
end

function mod:OnEngage()
	self:Message(nil, "green", L.ENGAGE)
end

function mod:OnResume(_, boss, me)
	self.state.taint = me.taint and me.taint.stackCount
	self:SetStage((boss.fireSoon or me.fire or me.embrace or me.taint) and 2 or 1)
end

function mod:TacticValues(add)
	if self.state.taint then add(self:SpellText("taint"), "danger", self.state.taint) end
end

function mod:OnCast(args)
	self:SetStage(2)
	self:Message(args.key, "orange")
	local ms = args.durationMs
	if ms <= 0 and args.key == "embrace" then ms = 2000 end
	self:CastBar(args.key, ms / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnTaint(args)
	if not self:Me(args.objectId) then return end
	self.state.taint = args.stackCount
	self:PersonalMessage("taint", self:SpellText("taint") .. " x" .. args.stackCount .. " — " .. L.DISPEL)
	mbmRenderTactics(self)
end

function mod:OnSignal(args)
	local key = args.key
	if not args.removed then self:SetStage(2) end
	if key == "embrace" then
		self:Marked(args, L.AVIOR_GROUP, 5)
	elseif key == "taint" and args.removed and self:Me(args.objectId) then
		self.state.taint = nil
		mbmRenderTactics(self)
	elseif key == "fireSoon" and not args.removed and args.objectId == self.bossId then
		-- Observed in 4 of 5 pulls. The marker alone does not identify a target.
		self:CDBar("fire", 3, self:SpellText("fire") .. " ?")
	elseif key == "fire" and not args.removed and self:Me(args.objectId) then
		local now = common.GetAbsTimeMs()
		if now < (self.state.fireUntil or 0) then return end
		self.state.fireUntil = now + 1000
		self:PersonalMessage(key, self:SpellText(key) .. " — " .. L.AVIOR_MOVE)
	end
end
