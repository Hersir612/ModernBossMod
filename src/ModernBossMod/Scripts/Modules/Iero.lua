-- SPDX-License-Identifier: GPL-3.0-or-later

local mod = ModernBossMod:NewBoss(L.BOSS_IERO, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 13
mod:RegisterEnableMob(unpack(Locales.rus.MOBS_IERO))   -- Иеро + 5 паразитов
mod.spellNames = Locales.rus.SN_IERO
mod.title = L.IERO_TITLE
mod.labels = {
	righteousfury = L.IERO_SPELL_RIGHTEOUSFURY,
	judgment = L.IERO_SPELL_JUDGMENT,
	phase2 = L.IERO_SPELL_PHASE2,
	vigilance = L.IERO_SPELL_VIGILANCE,
	phase3 = L.IERO_SPELL_PHASE3,
	darkfury = L.IERO_SPELL_DARKFURY,
	descent = L.IERO_SPELL_DESCENT,
	reflections = L.IERO_SPELL_REFLECTIONS,
	memories = L.IERO_SPELL_MEMORIES,
	dispersed = L.IERO_SPELL_DISPERSED,
	exile = L.IERO_SPELL_EXILE,
	darkness = L.IERO_SPELL_DARKNESS,
}

mod.optionHeaders = { righteousfury = L.HDR_CASTS, phase2 = L.HDR_PHASES }
mod.trackRemoval = true
mod.abilityResourceIds = {
	spell = { [740039827] = "righteousfury", [740039716] = "judgment" },
	buff = {
		[740039681] = "phase2", [740039682] = "phase3", [740039717] = "judgment",
		[740039828] = "righteousfury", [740039743] = "darkfury",
		[740039699] = "descentSoon", [740039702] = "descent",
		[740039864] = "reflections", [740039855] = "memories", [740039856] = "dispersed", [740039877] = "exile",
		[740039882] = "darkness", [740039883] = "darkness", [740039884] = "darkness", [740039885] = "darkness",
	},
}
mod.timers = {
	righteousfury = { difficulty = "HARD", first = { 17, 22 }, cd = { 18.5, 18.5 }, learn = { true, true } },
	judgment = { difficulty = "HARD", first = 45, cd = { 45, 45 }, keep = { [2] = true }, learn = { true, true } },
}
mod.tactics = {
	{ L.IERO_ORBS, L.IERO_RED, danger = L.IERO_COVER, TANK = L.IERO_TANK,
		HEALER = L.IERO_HEAL, SUPPORT = L.IERO_DEF, DAMAGE = L.IERO_DPS },
	{ L.IERO_GHOST, L.IERO_PARASITES, danger = L.IERO_COVER, TANK = L.IERO_HOLD,
		HEALER = L.IERO_HEAL, SUPPORT = L.IERO_HELP, DAMAGE = L.IERO_FOCUS },
	{ L.IERO_BURN, L.IERO_BUFF, danger = L.IERO_WIPE, TANK = L.IERO_ATTACK,
		HEALER = L.IERO_SAVE, SUPPORT = L.IERO_OFFENSE, DAMAGE = L.IERO_FINISH },
}

function mod:GetOptions()
	return {
		{ "righteousfury", "CASTBAR" }, { "judgment", "CASTBAR", "EMPHASIZE" },
		{ "phase2", "MESSAGE", "EMPHASIZE" }, "vigilance", { "phase3", "EMPHASIZE" },
		{ "darkness", "COUNTDOWN", "EMPHASIZE" }, "darkfury", "descent",
		"reflections", "memories", "dispersed", "exile",
	}
end

function mod:OnBossEnable()
	self:RegisterCast("righteousfury", "OnCast")
	self:RegisterCast("judgment", "OnCast")
	for _, key in ipairs({ "phase2", "phase3", "vigilance", "judgment", "darkfury", "descentSoon",
		"descent", "reflections", "memories", "dispersed", "exile", "darkness" }) do
		self:RegisterBuff(key, "OnSignal")
	end
	self:RegisterHealth(50, "OnThreshold")
	self:RegisterHealth(10, "OnThreshold")
end

function mod:OnEngage() self:Message(nil, "green", L.ENGAGE) end

function mod:TacticValues(add)
	if self.stage ~= 3 then return end
	local left = self.state.left
	add(L.IERO_TIME, "danger", left and string.format("%02d:%02d", math.floor(left / 60), left % 60) or "?")
	if self.state.hp then add(L.IERO_HP, "heading", self.state.hp .. "%") end
end

function mod:OnHealthValue()
	if self.stage == 3 then mbmRenderTactics(self) end
end

local function portalRemaining(rid, ms)
	if rid and rid >= 740039882 and rid <= 740039885 and ms and ms > 0 and ms <= 10000 then
		return (740039885 - rid) * 10 + ms / 1000
	end
end

function mod:StartPortal(seconds)
	if self.state.deadline then return end
	if not seconds then
		self.state.urgent = true
		self:Message("darkness", "red", L.IERO_URGENT)
		return
	end
	local state = self.state
	state.deadline = common.GetAbsTimeMs() + seconds * 1000
	state.left = math.ceil(seconds)
	self:CDBar("darkness", seconds, L.IERO_TIME, nil, "red")
	mbmRenderTactics(self)
	-- Use an absolute deadline so a delayed frame never extends the countdown.
	state.clock = self:ScheduleRepeatingTimer(function(m)
		local left = math.max(0, math.ceil((state.deadline - common.GetAbsTimeMs()) / 1000))
		if left == state.left then return end
		local warn = state.left > 10 and left <= 10 and 10 or state.left > 30 and left <= 30 and 30
		if warn and left > 0 then m:Message("darkness", "red", string.format(L.IERO_WARN, warn)) end
		state.left = left
		mbmRenderTactics(m)
		if left == 0 then m:CancelTimer(state.clock) end
	end, 0.1)
end

function mod:OnResume(hp, boss, me)
	local marker = me.darkness or boss.darkness
	if marker or boss.phase3 or (hp and hp <= 10) then
		self:SetStage(3)
		if marker or not self.state.urgent then
			self:StartPortal(marker and portalRemaining(mbmAbilityResourceId(marker.buffId), marker.remainingMs))
		end
	elseif self.stage < 2 and (boss.phase2 or (hp and hp <= 50)) then
		self:SetStage(2)
	elseif hp and self.stage == 0 then self:SetStage(1) end
end

-- Integer HP reached 10% up to 1.281 s before the phase buff in timers.txt.
-- Give the authoritative signal time to arrive before using rounded HP.
function mod:OnThreshold(pct)
	local stage = pct == 50 and 2 or 3
	if self.stage >= stage then return end
	if self.state.hp < pct then
		self:OnPhase(pct)
	else
		self:ScheduleTimer(function(m)
			if m.state.hp <= pct then m:OnPhase(pct) end
		end, 1.5)
	end
end

function mod:OnPhase(pct)
	local stage = pct == 50 and 2 or 3
	if stage <= self.stage or (stage == 2 and (self.state.hp or 100) <= 10) then return end
	self:SetStage(stage)
	self:Message("phase" .. stage, "red")
	if stage == 3 then self:StartPortal(40) end
end

function mod:OnCast(args)
	local key = args.key
	local text = self:SpellText(key)
	if key == "righteousfury" then text = text .. " — " .. L.IERO_RAID end
	self:Message(key, "orange", text)
	self:CastBar(key, args.durationMs / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnSignal(args)
	local key = args.key
	if key == "judgment" then self:Marked(args, L.IERO_HIDE, 5); return end
	if key == "darkfury" then self:Marked(args, nil, 20); return end
	if args.removed then return end
	if key == "phase2" or key == "phase3" then
		if args.objectId == self.bossId then self:OnPhase(key == "phase2" and 50 or 10) end
	elseif key == "darkness" then
		if self.state.deadline then return end
		local seconds = portalRemaining(args.resourceId, args.remainingMs)
		if seconds then
			self:SetStage(3)
			self:StartPortal(seconds)
		end
	elseif key == "descentSoon" then
		self:Message("descent", "yellow", L.IERO_DESCENT)
		self:CDBar("descent", 3)
	elseif key == "vigilance" then
		self:Message(key, "orange")
		self:BuffBar(args)
	elseif args.objectId == self.bossId then
		self:Message(key, "yellow")
	else
		self:Marked(args)
	end
end
