-- SPDX-License-Identifier: GPL-3.0-or-later
-- Sadrok 4. Resource IDs from the client database. Verify delivery with scan + rec.
local mod = ModernBossMod:NewBoss(L.BOSS_GRIGORIY, "Raid_16_0")
if not mod then return end

local mobs = Locales.rus.MOBS_GRIGORIY
local elder = { [L.BOSS_GRIGORIY] = true, [mobs.phantom] = true }
mod.order = 4
mod:RegisterEnableMob(L.BOSS_GRIGORIY, mobs.relic)
mod.title = L.GRIG_TITLE
mod.spellNames = Locales.rus.SN_GRIGORIY
mod.labels = {
	cross = L.GRIG_CROSS, prophecy = L.GRIG_PROPHECY, beam = L.GRIG_BEAM, extract = L.GRIG_SOUL,
	repent = L.GRIG_REPENT, sin = L.GRIG_SIN, tears = L.GRIG_TEARS, dance = L.GRIG_DANCE,
	mechanisms = L.GRIG_BREAK, lastSoul = L.GRIG_SOUL, relicBeam = L.GRIG_BEAM,
	wrath = L.GRIG_WRATH, doom = L.GRIG_DOOM, despair = L.GRIG_DESPAIR, soon = L.GRIG_SOON,
	pain = L.GRIG_PAIN, flame = L.GRIG_FLAME, rune = L.GRIG_KEY, spark = L.GRIG_SPARK, barrier = L.GRIG_BARRIER,
	mourned = L.GRIG_MOURNED, echo = L.GRIG_ECHO, tearsEffect = L.GRIG_TEARS,
	obsession = L.GRIG_OBSESSION, repel = L.GRIG_REPEL, fervor = L.GRIG_FERVOR,
}
mod.abilityResourceIds = {
	spell = {
		[740248280] = "cross", [740248314] = "prophecy", [740248324] = "beam", [740247803] = "extract",
		[740251932] = "repent", [740251925] = "sin", [740252047] = "tears", [740252021] = "dance",
		[740252954] = "mechanisms", [740253019] = "lastSoul", [740253032] = "relicBeam",
	},
	buff = {
		[740248008] = "wrath", [740248317] = "doom", [740259099] = "despair", [740261037] = "soon",
		[740247816] = "pain", [740247817] = "pain", [740258963] = "flame", [740252857] = "rune",
		[740247605] = "spark", [740258965] = "spark", [740252923] = "barrier",
		[740251952] = "mourned", [740252062] = "echo", [740252490] = "tearsEffect",
		[740252043] = "obsession", [740248028] = "repel", [740261179] = "fervor",
	},
}
mod.castMobs = {
	cross = elder, prophecy = elder, beam = elder, extract = elder, repent = elder,
	sin = mobs.sinner, tears = mobs.weeper, dance = elder, mechanisms = elder,
	lastSoul = L.BOSS_GRIGORIY, relicBeam = mobs.relic,
}
mod.buffMobs = { echo = mobs.weeper, obsession = mobs.weeper }
mod.trackRemoval = true
local actions = {
	cross = L.GRIG_DODGE, prophecy = L.GRIG_READY, beam = L.GRIG_BLOCK, extract = L.GRIG_CAGES,
	repent = L.GRIG_REPENT_HINT, sin = L.GRIG_SIN_HINT, tears = L.GRIG_TEARS_HINT, dance = L.GRIG_SPREAD,
	mechanisms = L.GRIG_PROTECT, lastSoul = L.GRIG_KEYS, relicBeam = L.GRIG_COVER,
}
mod.recordDamage = "encounter"
mod.recordStacks = true
mod.recordDetails = {}
for _, key in pairs(mod.abilityResourceIds.buff) do mod.recordDetails[key] = true end

mod.optionHeaders = {
	cross = L.HDR_BOSS_CASTS, lastSoul = L.GRIG_END_CASTS, sin = L.HDR_ADD_CASTS, wrath = L.HDR_ON_PLAYERS,
}
function mod:GetOptions()
	return {
		{ "cross", "CASTBAR" }, { "prophecy", "CASTBAR" }, { "beam", "CASTBAR" },
		{ "extract", "CASTBAR" }, { "repent", "CASTBAR" }, { "dance", "CASTBAR" },
		{ "mechanisms", "CASTBAR" }, { "lastSoul", "CASTBAR" }, { "relicBeam", "CASTBAR" },
		{ "sin", "CASTBAR" }, { "tears", "CASTBAR" },
		"echo", "obsession", "repel", "despair", "fervor",
		"wrath", "mourned", "doom", "soon", "pain", "flame", "rune", "spark",
	}
end

function mod:OnBossEnable()
	for key in pairs(actions) do self:RegisterCast(key, "OnCast") end
	for key in pairs(self.recordDetails) do self:RegisterBuff(key, "OnEffect") end
end

local FINAL, FIRST_DANCE, SECOND_DANCE = 4, 5, 6
local function dance(title)
	return { title = title, L.GRIG_PULL, L.GRIG_GHOSTS, TANK = L.GRIG_TANKD,
		HEALER = L.GRIG_HEALD, SUPPORT = L.GRIG_SUPD, DAMAGE = L.GRIG_DPSD }
end
mod.hardTactics = true
mod.tactics = {
	[0] = { title = L.GRIG_UNKNOWN },
	[1] = { L.GRIG_HANDS, L.GRIG_PAIR, L.GRIG_CHAINS, L.GRIG_SKIP, TANK = L.GRIG_TANK1,
		HEALER = L.GRIG_HEAL1, SUPPORT = L.GRIG_SUP1, DAMAGE = L.GRIG_DPS1 },
	[FIRST_DANCE] = dance(L.GRIG_DANCE1),
	[2] = { L.GRIG_GROUPS, L.GRIG_REPENT_HINT, L.GRIG_REFLECT, L.GRIG_HEALSOUL, TANK = L.GRIG_TANK2,
		HEALER = L.GRIG_HEAL2, SUPPORT = L.GRIG_SUP2, DAMAGE = L.GRIG_DPS2 },
	[SECOND_DANCE] = dance(L.GRIG_DANCE2),
	[3] = { L.GRIG_BURN, L.GRIG_UNLOCK, L.GRIG_OPEN, L.GRIG_BARRIER_HINT, TANK = L.GRIG_TANK3,
		HEALER = L.GRIG_HEAL3, SUPPORT = L.GRIG_SUP3, DAMAGE = L.GRIG_DPS3 },
	[FINAL] = { title = L.GRIG_FINAL, L.GRIG_DESTROY, L.GRIG_INTERCEPT, TANK = L.GRIG_TANK4,
		HEALER = L.GRIG_HEAL4, SUPPORT = L.GRIG_SUP4, DAMAGE = L.GRIG_DPS4 },
}

local soulLabels = { L.GRIG_NIKOLAI, L.GRIG_ANASTASIA, L.GRIG_ALEXANDRA }
function mod:TacticValues(add)
	if self.state.echoes and next(self.state.echoes) and self:Hard() then add(L.GRIG_STOP, "danger") end
	for i, label in ipairs(soulLabels) do
		local id = self.state.souls and self.state.souls[i]
		local info = id and object.IsExist(id) and object.GetHealthInfo(id)
		add(label, "heading", info and info.valuePercents and info.valuePercents .. "%" or "?")
	end
end

-- Recover marks already active on entry, including allies who joined mid-fight.
-- Do not replay personal notifications. A missing snapshot cannot prove safety.
local function readMarks(self, id)
	if not id or not object.IsExist(id) then return false end
	local buffs = object.GetBuffsInfo(id)
	if not buffs then return false end
	for instance, info in pairs(buffs) do
		if self.abilityResourceIds.buff[mbmAbilityResourceId(info.buffId)] == "mourned" then
			self.state.marks[instance] = id
		end
	end
	return true
end

local function checkMarks(self)
	local me = avatar.IsExist() and avatar.GetId()
	local complete = readMarks(self, me)
	for _, member in ipairs(mbmIterMembers(true)) do
		if member.id ~= me and not readMarks(self, member.id) then complete = false end
	end
	if not complete then return false end
	for id in pairs(self.state.unnamed) do
		if object.IsExist(id) and not object.IsDead(id) then return false end
		self.state.unnamed[id] = nil
	end
	return not next(self.state.marks)
end

-- Stop tracking a departed player as soon as their subscription is released.
function mod:OnRosterChanged(current)
	for instance, id in pairs(self.state.marks) do
		if not current[id] then self.state.marks[instance] = nil end
	end
end

-- A second Weeper's ADDED event may still be queued. Ignore the exact
-- instance being removed, even if its owner still reports it in the snapshot.
local function checkEchoes(self, owner, removed)
	for id in pairs(self.state.weepers) do
		if object.IsExist(id) and not object.IsDead(id) then
			local buffs = object.GetBuffsInfo(id)
			if not buffs then return false end
			for instance, info in pairs(buffs) do
				if (id ~= owner or instance ~= removed)
					and self.abilityResourceIds.buff[mbmAbilityResourceId(info.buffId)] == "echo" then
					self.state.echoes[instance] = id
				end
			end
		else
			self.state.weepers[id] = nil
		end
	end
	return not next(self.state.echoes)
end

-- Track instances, not resource IDs. Only the matching removal on a live
-- Weeper can end the warning. A cleanse or a despawn never gives the all-clear.
local function echoChanged(self, id, instance, removed)
	local echoes = self.state.echoes
	if not instance then return end
	local live = object.IsExist(id) and not object.IsDead(id)
	if removed then
		if echoes[instance] ~= id then return end
		echoes[instance] = nil
		if next(echoes) then return end
		if live and self:Hard() and checkEchoes(self, id, instance) and checkMarks(self) then
			self:Message("echo", "green", L.GRIG_RESUME)
		end
	else
		if not live then return end
		local first = not next(echoes)
		echoes[instance] = id
		if not first then return end
		local text = L.GRIG_ECHO
		if self:Hard() then text = string.format(L.GRIG_ALERT, text, L.GRIG_STOP) end
		self:Message("echo", "red", text)
	end
	mbmRenderTactics(self)
end

-- Captives need not enter combat. Discover them on entry and on subsequent spawns.
function mod:OnUnitsSpawned(ids, retry)
	local pending = {}
	for _, id in ipairs(ids) do
		if object.IsExist(id) and object.IsMob(id) then
			local name = self:MobName(id)
			self.state.unnamed[id] = nil
			if not name or name == "" then
				self.state.unnamed[id] = true
				pending[#pending + 1] = id
			elseif name == mobs.phantom or name == mobs.sinner or name == mobs.weeper then
				self:WatchUnit(id)
				if name == mobs.weeper then
					self.state.weepers[id] = true
					for instance, info in pairs(object.GetBuffsInfo(id) or {}) do
						if self.abilityResourceIds.buff[mbmAbilityResourceId(info.buffId)] == "echo" then
							echoChanged(self, id, instance, false)
						end
					end
				end
			end
			for i, soul in ipairs(mobs.souls) do
				if name == soul then
					self.state.souls[i] = id
					self:WatchUnit(id)
				end
			end
		end
	end
	if #pending > 0 and retry ~= 2 then
		self:ScheduleTimer(function(m)
			m:OnUnitsSpawned(pending, (retry or 0) + 1)
			if MBM_recMode then mbmSyncRecordBuffs() end
		end, retry and 0.75 or 0.25)
	end
end

local function refresh(self)
	local state = self.state
	if state.emptySince and common.GetAbsTimeMs() - state.emptySince >= MBM_BOSS_GONE_MS
		and not (avatar.IsExist() and object.IsInCombat(avatar.GetId())) then
		self:Reset(true, "CUT")
		return
	end
	for instance, id in pairs(state.echoes) do
		if not object.IsExist(id) or object.IsDead(id) then state.echoes[instance] = nil end
	end
	if settings.showTactics then mbmRenderTactics(self) end
end

function mod:OnEngage()
	if not self.bossId then self:SetStage(0) end
end

function mod:OnMobStart(id, name)
	local state = self.state
	if not state.souls then
		state.souls, state.echoes, state.marks = {}, {}, {}
		state.unnamed, state.weepers = {}, {}
		if self:Hard() then checkMarks(self) end
		self:OnUnitsSpawned(avatar.GetUnitList() or {})
		self:ScheduleRepeatingTimer(refresh, 1)
	end
	state.emptySince = nil
	if name == self.primaryMob then
		if self.bossId ~= id then
			-- A new incarnation can arrive before the watchdog retires the old ID.
			self.bossId, self._bossDead = nil, nil
			self:SetBoss(id)
			local stage = self.stage
			if stage == FIRST_DANCE or state.previous == 1 then self:SetStage(2)
			elseif stage == SECOND_DANCE or state.previous == 2 then self:SetStage(3)
			else self:SetStage(0) end
			state.previous, state.finalId, state.pendingRelic = nil, nil, nil
		end
	elseif state.previous == 3 and not self.bossId then
		state.finalId = id
		self:SetStage(FINAL)
	end
	mbmRecMob(self, id, name, "enter")
	mbmRenderTactics(self)
end

function mod:WaitForDeath(id)
	return id == self.state.finalId or id == self.bossId
end

function mod:OnMobEnd(id, name, dead, empty)
	local state = self.state
	local live = not dead and object.IsExist(id)
	mbmRecMob(self, id, name, dead and "death" or live and "leave" or "lost")
	if id == state.pendingRelic then state.pendingRelic = nil end
	if id == state.finalId then
		if dead then self:Win(); return end
		state.finalId = nil
		if live then self:Wipe(); return end
	elseif id == self.bossId then
		local dancing = self.stage == FIRST_DANCE or self.stage == SECOND_DANCE
		if live and not dancing then self:Wipe(); return end
		self.bossId, self._bossDead = nil, nil
		if not dancing then
			state.previous = dead and self.stage or nil
			local relic = state.pendingRelic
			state.pendingRelic = nil
			if state.previous == 3 and relic and MBM_trackedMobs[relic] == mobs.relic
				and object.IsExist(relic) and object.IsInCombat(relic) and not object.IsDead(relic) then
				state.finalId = relic
				self:SetStage(FINAL)
			else
				self:SetStage(0)
			end
		end
	end
	if empty then state.emptySince = common.GetAbsTimeMs() end
end

local function observeCast(self, key, id)
	local state, stage = self.state, self.stage
	if key == "relicBeam" then
		if MBM_trackedMobs[id] ~= mobs.relic then return false end
		if stage == 3 and self.bossId and object.IsExist(self.bossId) and not object.IsInCombat(self.bossId) then
			state.pendingRelic = id
			return true
		end
		if self.bossId or (stage ~= 0 and stage ~= FINAL) then return false end
		if state.previous == 1 or state.previous == 2 or (state.finalId and state.finalId ~= id) then return false end
		state.finalId = id
		self:SetStage(FINAL)
		return true
	end
	if stage == FINAL then return false end
	if self.bossId and id ~= self.bossId and self:MobName(id) == self.primaryMob then return false end
	if key == "dance" then
		local from = state.previous or stage
		if from == 1 then self:SetStage(FIRST_DANCE)
		elseif from == 2 then self:SetStage(SECOND_DANCE) end
		return true
	end
	if stage == FIRST_DANCE or stage == SECOND_DANCE then return false end
	if not self.bossId then return false end
	if key == "mechanisms" then
		self:SetStage(3)
	elseif key == "repent" or key == "sin" or key == "tears" then
		if stage == 3 then return false end
		self:SetStage(2)
	elseif key == "lastSoul" then
		if stage ~= 3 and stage ~= 0 then return false end
		self:SetStage(3)
	elseif key == "extract" or key == "beam" then
		-- The router requires an exact resource ID for these ambiguous names.
		if stage ~= 0 and stage ~= 1 and stage ~= 2 then return false end
	end
	return true
end

function mod:OnCast(args)
	local key, id = args.key, args.objectId
	if not observeCast(self, key, id) then return end
	-- Merge only mirrored warnings. The recorder retains both original casts.
	if self.castMobs[key] == elder then
		local state = self.state
		state.casts = state.casts or {}
		local start = common.GetAbsTimeMs() - math.max(0, args.progressMs)
		local last = state.casts[key]
		if last and last.id ~= id and math.abs(last.start - start) <= 150 then return end
		state.casts[key] = { id = id, start = start }
	end
	local text = self:SpellText(key)
	if self:Hard() then text = string.format(L.GRIG_ALERT, text, actions[key]) end
	self:Message(key, "orange", text, args.texture)
	if args.durationMs > math.max(0, args.progressMs) then
		self:CastBar(key, args.durationMs / 1000, nil, args.texture, args.progressMs, id)
	end
end

local personal = {
	mourned = L.GRIG_CLEANSE, pain = L.GRIG_SWITCH, wrath = L.GRIG_DEFEND,
	spark = L.GRIG_HEALSOUL, rune = L.GRIG_USE_KEY, flame = L.GRIG_PULL,
}

function mod:OnEffect(args)
	local key, id = args.key, args.objectId
	if key == "barrier" or key == "tearsEffect" then return end
	if key == "echo" then return echoChanged(self, id, args.buffId, args.removed) end
	if key == "mourned" and args.buffId then
		if args.removed then self.state.marks[args.buffId] = nil
		else self.state.marks[args.buffId] = id end
	end
	if args.removed then return end
	local text = self:SpellText(key)
	if key == "despair" or key == "repel" then
		if not self:Hard() then return end
		for i, label in ipairs(soulLabels) do
			if self.state.souls[i] == id then
				local hint = key == "despair" and L.GRIG_SAVE_SOUL or L.GRIG_DISPEL_SOUL
				self:Message(key, "red", string.format(hint, label, text))
				return
			end
		end
	elseif key == "obsession" or key == "fervor" then
		if key == "fervor" and id ~= self.bossId then return end
		local hint = key == "obsession" and L.GRIG_TANK2 or L.GRIG_HARDER
		self:Message(key, "orange", self:Hard() and string.format(L.GRIG_ALERT, text, hint) or text)
	elseif self:Me(id) then
		if self:Hard() and personal[key] then text = string.format(L.GRIG_ALERT, text, personal[key]) end
		self:PersonalMessage(key, text)
	end
end
