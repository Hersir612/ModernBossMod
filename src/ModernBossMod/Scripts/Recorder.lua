-- SPDX-License-Identifier: GPL-3.0-or-later
-- /mbm rec on records encounters in mods.txt with times relative to each pull.
-- Lines are queued because the router also runs in frame handlers, where LogInfo is prohibited.

local queue = {}
local fights = {}   -- module -> recording state
local session
local function newSession()
	return { total = 0, pulls = 0, wins = 0, wipes = 0, partial = 0 }
end

function mbmRecStatus()
	chatSay(MBM_recMode and (mbmRecActive() and L.REC_ON or L.REC_ARMED) or L.REC_OFF)
	if not session then return end
	for mod, fight in pairs(fights) do
		local elapsed = math.floor((common.GetAbsTimeMs() - fight.startMs) / 1000)
		chatSay(string.format(L.REC_BOSS, mod.moduleName, fight.difficulty, fight.partial and L.REC_PARTIAL or ""))
		chatSay(string.format(L.REC_PHASE, mod.stage, math.floor(elapsed / 60), elapsed % 60))
		chatSay(string.format(L.REC_COUNTS, fight.total, fight.casts, fight.buffs))
	end
	chatSay(string.format(L.REC_SESSION, session.pulls, session.wins, session.wipes, session.partial))
	if not mbmRecActive() then chatSay(string.format(L.REC_LAST, session.total, session.last or "-")) end
end
local damageEvent = "EVENT_UNIT_DAMAGE_RECEIVED"
local damageUpdateEvent = "EVENT_UNIT_DAMAGE_RECEIVED_UPDATE"
local DAMAGE_UPDATE_MS = 5000
local damageFilter
local pendingDamage = {} -- sequenceId within the current target subscription

local function put(mod, fight, nowMs, tag, fields, kind, id)
	session.total = session.total + 1
	fight.total = fight.total + 1
	if tag == "C" then fight.casts = fight.casts + 1 end
	if tag == "B" then fight.buffs = fight.buffs + 1 end
	if kind then fields = fields .. string.format(" kind=%s rid=%s", kind, tostring(id or "-")) end
	queue[#queue + 1] = string.format('REC %.3f %s %s mod="%s"',
		(nowMs - fight.startMs) / 1000, tag, fields, mod.moduleName)
end

local function damageBelongsTo(mod, hit)
	return mbmEncounterOwnsMob(mod, hit.sourceId) or mbmEncounterOwnsMob(mod, hit.sourceMasterId)
end

local function putDamage(mod, fight, hit, stage)
	local key = mbmAbilityKey(mod, hit.kind, hit.name, hit.resourceId)
	put(mod, fight, hit.atMs, "D", string.format('stage=%d key=%s source=%s target=%s amount=%s name="%s"',
		stage, key or "-", tostring(hit.sourceId or "-"), tostring(hit.targetId), tostring(hit.amount),
		hit.name), hit.kind, hit.resourceId)
end

local function recordsDamage(mod)
	return mod.recordDamage and (mod.bossId or mod.recordDamage == "encounter")
end

local function recordDamage(params)
	if not (damageFilter and params and params.targetId == damageFilter.targetId) then return end
	local hit
	for mod, fight in pairs(fights) do
		local active = recordsDamage(mod)
		local owned = active and damageBelongsTo(mod, params)
		if active and (owned or params.sequenceId) then
			if not hit then
				local kind, resource = mbmSourceResource(params)
				local name = params.ability and FromWS(params.ability) or ""
				if name == "" and not resource then return end
				hit = {
					atMs = common.GetAbsTimeMs(), kind = kind, name = name,
					resourceId = mbmAbilityResourceId(resource), amount = params.amount,
					targetId = params.targetId, sourceId = params.sourceId, sourceMasterId = params.sourceMasterId,
				}
			end
			if owned then
				putDamage(mod, fight, hit, mod.stage)
			else
				hit.stages = hit.stages or {}
				hit.stages[mod] = mod.stage
			end
		end
	end
	if hit and hit.stages then pendingDamage[params.sequenceId] = hit end
end

local function recordDamageUpdate(params)
	if not (damageFilter and params and params.targetId == damageFilter.targetId) then return end
	local hit = pendingDamage[params.sequenceId]
	if not hit then return end
	if common.GetAbsTimeMs() - hit.atMs > DAMAGE_UPDATE_MS then
		pendingDamage[params.sequenceId] = nil
		return
	end
	hit.sourceId = params.sourceId or hit.sourceId
	hit.sourceMasterId = params.sourceMasterId or hit.sourceMasterId
	for mod, stage in pairs(hit.stages) do
		if damageBelongsTo(mod, hit) then
			putDamage(mod, fights[mod], hit, stage)
			hit.stages[mod] = nil
		end
	end
	if params.isFinalEvent or next(hit.stages) == nil then pendingDamage[params.sequenceId] = nil end
end

local function updateDamageClaim()
	local target
	for mod in pairs(fights) do
		if recordsDamage(mod) then
			target = avatar.IsExist() and avatar.GetId() or nil
			break
		end
	end
	if (damageFilter and damageFilter.targetId) == target then return end
	if damageFilter then
		common.UnRegisterEventHandler(recordDamageUpdate, damageUpdateEvent, damageFilter, false)
		common.UnRegisterEventHandler(recordDamage, damageEvent, damageFilter)
		damageFilter = nil
		pendingDamage = {}
	end
	if target then
		damageFilter = { targetId = target }
		common.RegisterEventHandler(recordDamage, damageEvent, damageFilter)
		-- Updates inherit the base event's personal filter.
		common.RegisterEventHandler(recordDamageUpdate, damageUpdateEvent, damageFilter, false)
	end
end

function mbmRecSet(on)
	if MBM_recMode == on then return end
	if not on then mbmRecFinalize(); return end
	session = newSession()
	MBM_recMode = true
	for _, mod in ipairs(MBM_enabledModules) do
		if mod.engaged then
			local id = mod.bossId
			if not id then
				for mob, name in pairs(MBM_trackedMobs) do
					if mod.enableMobs[name] then id = mob; break end
				end
			end
			mbmRecEngage(mod, id, mod.bossId ~= nil, common.GetAbsTimeMs(), "record")
		end
	end
end

function mbmRecActive()
	return MBM_recMode and next(fights) ~= nil
end

function mbmRecFlush()
	if next(pendingDamage) then
		local nowMs = common.GetAbsTimeMs()
		for sequence, hit in pairs(pendingDamage) do
			if nowMs - hit.atMs > DAMAGE_UPDATE_MS then pendingDamage[sequence] = nil end
		end
	end
	if #queue == 0 then return end
	for i = 1, #queue do common.LogInfo("ModernBossMod", queue[i]) end
	queue = {}
end

function mbmRecRaw(line)
	queue[#queue + 1] = line
end

function mbmRecEngage(mod, objectId, isBoss, nowMs, reason)
	local diff, source = mbmDifficulty()
	local fight = { startMs = nowMs, seenUnknown = {}, difficulty = diff or "?", partial = reason or mod.partial,
		total = 0, casts = 0, buffs = 0 }
	session = session or newSession()
	session.pulls = session.pulls + 1
	session.last = mod.moduleName
	if fight.partial then session.partial = session.partial + 1 end
	fights[mod] = fight
	put(mod, fight, nowMs, "E", string.format('who="%s" id=%s boss=%d diff=%s zone="%s" diffSource=%s stage=%d%s',
		mbmObjectName(objectId) or "?", tostring(objectId), isBoss and 1 or 0, fight.difficulty,
		tostring(MBM_currentZone or "?"), source or "unknown", mod.stage,
		fight.partial and (" partial=1 reason=" .. tostring(fight.partial)) or ""))
	updateDamageClaim()
end

function mbmRecBoss(mod, objectId, nowMs)
	local fight = fights[mod]
	if not fight then return end
	local diff, source = mbmDifficulty()
	fight.difficulty = diff or "?"
	local extra = ""
	if mod.partial and not fight.partial then
		fight.partial = mod.partial
		session.partial = session.partial + 1
		extra = " partial=1 reason=" .. tostring(mod.partial)
	end
	put(mod, fight, nowMs, "BOSS", string.format("id=%s diff=%s diffSource=%s%s",
		tostring(objectId), fight.difficulty, source or "unknown", extra))
	updateDamageClaim()
end

function mbmRecEnd(mod, how, nowMs)
	local fight = fights[mod]
	if not fight then return end
	if how == "WIN" then session.wins = session.wins + 1
	elseif how == "WIPE" then session.wipes = session.wipes + 1
	elseif not fight.partial then session.partial = session.partial + 1 end
	put(mod, fight, nowMs, "X", how .. " diff=" .. fight.difficulty)
	fights[mod] = nil
	updateDamageClaim()
	for sequence, hit in pairs(pendingDamage) do
		hit.stages[mod] = nil
		if next(hit.stages) == nil then pendingDamage[sequence] = nil end
	end
end

-- Called from the slash command and addon state events, where LogInfo is allowed.
function mbmRecFinalize()
	MBM_recMode = false
	if next(fights) then
		local nowMs = common.GetAbsTimeMs()
		for mod in pairs(fights) do mbmRecEnd(mod, "CUT", nowMs) end
	end
	mbmRecFlush()
end

function mbmRecMob(mod, id, name, event)
	local fight = fights[mod]
	if fight then
		put(mod, fight, common.GetAbsTimeMs(), "M", string.format('event=%s id=%s who="%s" stage=%d',
			event, tostring(id), name, mod.stage))
	end
end

function mbmRecStage(mod, stage, nowMs)
	local fight = fights[mod]
	if fight then put(mod, fight, nowMs, "S", tostring(stage)) end
end

function mbmRecCast(mod, key, objectId, name, durationMs, atMs, spellId)
	local fight = fights[mod]
	if not fight then return end
	put(mod, fight, atMs, "C", string.format('key=%s id=%s dur=%.1f who="%s" name="%s"',
		key or "-", tostring(objectId), (durationMs or 0) / 1000, mbmObjectName(objectId) or "?", name),
		"spell", mbmAbilityResourceId(spellId))
end

function mbmRecBuff(mod, key, objectId, name, on, isRemove, durationMs, nowMs, resource, extra)
	local fight = fights[mod]
	if not fight then return end
	if not key and isRemove then return end
	local id = mbmAbilityResourceId(resource)
	if not key then
		local seenKey = id or name
		if fight.seenUnknown[seenKey] then return end
		fight.seenUnknown[seenKey] = true
	end
	put(mod, fight, nowMs, isRemove and "R" or "B", string.format('key=%s id=%s on=%s dur=%.1f name="%s"',
		key or "-", tostring(objectId), on, durationMs / 1000, name) .. (extra or ""), "buff", id)
end

function mbmRecRawChange(mod, key, objectId, nowMs, resourceId, extra)
	local fight = fights[mod]
	if fight then
		put(mod, fight, nowMs, "K", string.format("key=%s id=%s", key, tostring(objectId)) .. extra, "buff", resourceId)
	end
end

function mbmRecStack(mod, key, objectId, count, nowMs)
	local fight = fights[mod]
	if fight then put(mod, fight, nowMs, "K", string.format("key=%s id=%s n=%d", key, tostring(objectId), count)) end
end

function mbmRecUse(mod, key, source, objectId, atMs)
	local fight = fights[mod]
	if fight then put(mod, fight, atMs, "A", string.format("key=%s src=%s id=%s", key, source, tostring(objectId))) end
end

function mbmRecHp(mod, nowMs, pct)
	local fight = fights[mod]
	if not fight or nowMs < (fight.nextHpMs or 0) then return end
	fight.nextHpMs = nowMs + 500
	if not pct or pct == fight.lastHp then return end
	fight.lastHp = pct
	put(mod, fight, nowMs, "H", string.format("%d id=%s", pct, tostring(mod.bossId)))
end
