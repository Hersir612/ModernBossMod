-- SPDX-License-Identifier: GPL-3.0-or-later
-- Forecasts use module timings or two agreeing samples from the same phase and difficulty.
-- first is relative to the pull (number) or phase entry (table indexed by phase).
-- cd is the time between starts, as a number or a table indexed by phase.
-- learn explicitly lists phases to learn in. learnFirst also measures first uses.
-- Cast starts are the default source. Use source = "buff" for a buff-only signal.

local KEEP_INTERVALS, KEEP_FIRSTS = 8, 4
local MIN_FIRST_SEC = 3
local MERGE_MS = 2000

local function estimate(samples, current)
	local sorted = {}
	for i = 1, samples and #samples or 0 do sorted[#sorted + 1] = samples[i] end
	for i = 1, current and #current or 0 do sorted[#sorted + 1] = current[i] end
	if #sorted < 2 then return nil end
	table.sort(sorted)
	for i = 1, #sorted - 1 do
		local value = sorted[i]
		if sorted[i + 1] - value <= math.max(1, value * 0.15) then return value end
	end
end

local function pushSample(samples, seconds, keep)
	samples[#samples + 1] = math.floor(seconds * 10 + 0.5) / 10
	if #samples > keep then table.remove(samples, 1) end
end

local function difficultyBucket(mod, diff, create)
	if not MBM_db or not diff then return nil end
	local global = MBM_db.global
	local samples = global.timerSamples
	if not samples and create then samples = {}; global.timerSamples = samples end
	if not samples then return nil end
	local boss = samples[mod.moduleName]
	if not boss and create then boss = {}; samples[mod.moduleName] = boss end
	if not boss then return nil end
	if not boss[diff] and create then boss[diff] = {} end
	return boss[diff]
end

local function phaseValue(value, stage)
	if type(value) == "table" then return value[stage] end
	return value
end

local function startBar(mod, key, seconds, icon, learned)
	if seconds < 1 or not mod:HasFlag(key, MBM_C.BAR) or mod:RoleBlocked(key) then return end
	if mod:HasFlag(key, MBM_C.ICON) then icon = icon or mbmAbilityInfo(mod, key) else icon = nil end
	local text = mod:SpellText(key)
	if learned then text = "~" .. text end
	local bar = mbmStartBar(mod, key, seconds, text, icon, true, nil,
		mod:HasFlag(key, MBM_C.COUNTDOWN), key .. "\1cd")
	if bar then bar.forecastLearned = learned end
	mod._tm.bars[key] = bar
end

function mbmTimersStop(mod, key)
	local tm = mod._tm
	local bar = tm and tm.bars[key]
	if bar then
		tm.bars[key] = nil
		mbmStopBar(mod, bar.id)
	end
end

-- Keep the cast bar's normal voice countdown unless the forecast already spoke.
function mbmTimersCounted(mod, key)
	local tm = mod._tm
	local bar = tm and tm.bars[key]
	return bar and bar.lastCountSec ~= nil and common.GetAbsTimeMs() <= bar.expiryMs
end

local function canLearn(cfg, stage)
	return cfg.learn and cfg.learn[stage]
end

local function abilitySamples(bucket, stage, key)
	local phase = bucket and bucket[stage]
	return phase and phase[key]
end

local function ensureAbilitySamples(bucket, stage, key)
	local phase = bucket[stage] or {}
	local ability = phase[key] or { ints = {}, firsts = {} }
	bucket[stage] = phase
	phase[key] = ability
	return ability
end

local function allowed(cfg, tm)
	return cfg and (not cfg.difficulty or cfg.difficulty == tm.diff)
end

local function startPhase(mod, nowMs, isPull)
	local tm = mod._tm
	local stage = mod.stage
	tm.startedMs = nowMs
	tm.uses = {}
	tm.resetInPhase = nil
	for key in pairs(tm.bars) do
		local cfg = mod.timers[key]
		if not (cfg and cfg.keep and cfg.keep[stage]) then mbmTimersStop(mod, key) end
	end
	if stage < 1 or (mod.partial and (isPull or mod.state.restoring)) then return end
	for key, cfg in pairs(mod.timers) do
		if allowed(cfg, tm) and not tm.bars[key] then
			local first = cfg.first
			if not isPull and type(first) == "number" then first = nil end
			first = phaseValue(first, stage)
			local learned = false
			if not mod.partial and not first and cfg.learnFirst and canLearn(cfg, stage) and settings.bars.learnedTimers then
				local entry = abilitySamples(difficultyBucket(mod, tm.diff, false), stage, key)
				first = entry and estimate(entry.firsts)
				if first and first < MIN_FIRST_SEC then first = nil end
				learned = true
			end
			if first then startBar(mod, key, first, nil, learned) end
		end
	end
end

function mbmTimersEngage(mod, isBoss, nowMs)
	if not mod.timers then return end
	mod._tm = { bars = {}, observed = {} }
	if isBoss then mbmTimersBoss(mod, nowMs) end
end

function mbmTimersBoss(mod, nowMs)
	local tm = mod._tm
	if not tm or tm.startedMs then return end
	tm.diff = mbmDifficulty()
	startPhase(mod, nowMs, true)
end

function mbmTimersStage(mod, nowMs)
	local tm = mod._tm
	if tm and tm.startedMs then startPhase(mod, nowMs, false) end
end

local function learn(mod, key, cfg, atMs, lastMs)
	local tm, stage = mod._tm, mod.stage
	if not canLearn(cfg, stage) then return nil end
	local entry
	if lastMs or (cfg.learnFirst and not mod.partial and not tm.resetInPhase) then
		entry = ensureAbilitySamples(tm.observed, stage, key)
		if lastMs then
			pushSample(entry.ints, (atMs - lastMs) / 1000, KEEP_INTERVALS)
		else
			pushSample(entry.firsts, (atMs - tm.startedMs) / 1000, KEEP_FIRSTS)
		end
	else
		entry = abilitySamples(tm.observed, stage, key)
	end
	if not settings.bars.learnedTimers then return nil end
	local saved = abilitySamples(difficultyBucket(mod, tm.diff, false), stage, key)
	return estimate(saved and saved.ints, entry and entry.ints)
end

function mbmTimersNote(mod, key, objectId, source, nowMs, agoMs, icon)
	local tm = mod._tm
	local cfg = mod.timers and mod.timers[key]
	if not tm or not tm.startedMs or mod.stage < 1 or not allowed(cfg, tm) or source ~= (cfg.source or "cast") then return end
	if source == "cast" and objectId ~= mod.bossId then return end
	local atMs = nowMs - agoMs
	if atMs < tm.startedMs then return end
	local lastMs = tm.uses[key]
	if lastMs and (atMs <= lastMs or source == "buff" and atMs - lastMs < MERGE_MS) then return end
	tm.uses[key] = atMs
	mbmTimersStop(mod, key)
	if MBM_recMode then mbmRecUse(mod, key, source, objectId, atMs) end
	local cd = phaseValue(cfg.cd, mod.stage)
	local learned = learn(mod, key, cfg, atMs, lastMs)
	if cd or learned then startBar(mod, key, (cd or learned) - agoMs / 1000, icon, not cd) end
end

function mbmTimersEnd(mod)
	local tm = mod._tm
	mod._tm = nil
	if not tm or next(tm.observed) == nil then return end
	local bucket = difficultyBucket(mod, tm.diff, true)
	if not bucket then return end
	for stage, keys in pairs(tm.observed) do
		for key, entry in pairs(keys) do
			local saved = ensureAbilitySamples(bucket, stage, key)
			for i = 1, #entry.ints do pushSample(saved.ints, entry.ints[i], KEEP_INTERVALS) end
			for i = 1, #entry.firsts do pushSample(saved.firsts, entry.firsts[i], KEEP_FIRSTS) end
		end
	end
	saveSettings()
end

function mbmTimersHideLearned()
	for i = 1, #MBM_enabledModules do
		local mod = MBM_enabledModules[i]
		if mod._tm then
			for key, bar in pairs(mod._tm.bars) do
				if bar.forecastLearned then mbmTimersStop(mod, key) end
			end
		end
	end
end

local function fmtList(samples)
	if #samples == 0 then return "-" end
	local parts = {}
	for i = 1, #samples do parts[i] = string.format("%.1f", samples[i]) end
	return table.concat(parts, ",")
end

local function fmtEstimate(samples)
	local value = estimate(samples)
	return value and string.format("%.1f", value) or "-"
end

function mbmTimersDump()
	local samples = MBM_db and MBM_db.global.timerSamples
	if not samples then return 0 end
	local lines = {}
	for boss, diffs in pairs(samples) do
		for diff, phases in pairs(diffs) do
			for stage, keys in pairs(phases) do
				for key, entry in pairs(keys) do
					lines[#lines + 1] = string.format(
						'TIMERS mod="%s" diff=%s stage=%s key=%s first=%s firsts=%s cd=%s ints=%s',
						boss, diff, stage, key, fmtEstimate(entry.firsts), fmtList(entry.firsts),
						fmtEstimate(entry.ints), fmtList(entry.ints))
				end
			end
		end
	end
	table.sort(lines)
	for i = 1, #lines do mbmRecRaw(lines[i]) end
	return #lines
end

function mbmTimersReset()
	if not MBM_db then return end
	MBM_db.global.timerSamples = nil
	mbmTimersHideLearned()
	for i = 1, #MBM_enabledModules do
		local mod = MBM_enabledModules[i]
		local tm = mod._tm
		if tm then
			tm.uses = {}
			tm.observed = {}
			-- A reset mid-fight cannot turn the next cast into a first use from phase entry.
			tm.resetInPhase = true
		end
	end
	saveSettings()
end
