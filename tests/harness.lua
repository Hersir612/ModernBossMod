-- SPDX-License-Identifier: GPL-3.0-or-later
-- ModernBossMod headless suite (LibAce migration, phases 1-5): stubs the
-- engine, loads the vendored Ace subset + all addon scripts in AddonDesc
-- order (Init() runs!), then exercises timers, the boss router, the v2
-- personal-event claims, AceDB settings, slash, options and locales.
-- Run: scripts/test.sh

--------------------------------------------------------------- engine stubs
local _events, _frames, _absms, _chat = {}, {}, 0, {}
local _pe = { on = {}, en = {}, dis = {} }
local _delayed, _delayedNext = {}, 0   -- ref -> {ends, fn, args, argn} (common.DelayedCall)
local function pekey(e, id) return tostring(e) .. "|" .. tostring(id) end
local resources, buffInfoById, buffInfoReads, invalidBuffs = {}, {}, {}, {}

local function fakeResource(apiType, id, text, texture)
	local resource = { apiType = apiType, intId = id, text = text, texture = texture }
	if id then resources[id] = resource end
	return resource
end

function Global(name, value) _G[name] = value end

Global("ADDON_STATE_UNLOADING", 4)
Global("ADDON_STATE_RELOADING", 5)
Global("ENUM_LFGEventDifficulty_Easy", 0)
Global("ENUM_LFGEventDifficulty_Normal", 1)
Global("ENUM_LFGEventDifficulty_Hard", 2)

__zone = "TESTZONE"
__battle = nil        -- matchMaking.GetCurrentBattleInfo() -> LFG-инстанс (гейт Обсерватории)
__buffsByObj = {}     -- objectId -> hash<buffId, {name=...}> для object.GetBuffsInfo
__names = {}          -- objectId -> display name
__store = {}
__writes = 0          -- сколько раз аддон записал секцию конфига

local function adjustFilterClaim(event, filter, personal, method)
	if filter and personal ~= false then
		for _, value in pairs(filter) do
			if type(value) == "number" then common[method](event, value) end
		end
	end
end

common = setmetatable({
	GetLocalization = function() return "rus" end,
	GetAddonSysName = function() return "UserAddon/ModernBossMod" end,
	GetAbsTimeMs = function() return _absms end,
	GetIntIdFromResource = function(resource) return resource.intId end,
	GetResourceFromIntId = function(id) return resources[id] end,
	RegisterEventHandler = function(fn, event, filter, personal)
		_events[event] = _events[event] or {}
		table.insert(_events[event], { fn = fn, filter = filter, personal = personal })
		adjustFilterClaim(event, filter, personal, "EnablePersonalEvent")
	end,
	UnRegisterEventHandler = function(fn, event, filter, personal)
		local handlers = _events[event] or {}
		for i, handler in ipairs(handlers) do
			if handler.fn == fn and handler.filter == filter and handler.personal == personal then
				table.remove(handlers, i)
				adjustFilterClaim(event, filter, personal, "DisablePersonalEvent")
				return
			end
		end
	end,
	RegisterFrameHandler = function(fn) table.insert(_frames, fn) end,
	UnRegisterFrameHandler = function() for i = #_frames, 1, -1 do _frames[i] = nil end end,
	-- AceTimer v2: one-shot ScheduleTimer ездит на движковом DelayedCall
	DelayedCall = function(ms, fn, ...)
		_delayedNext = _delayedNext + 1
		_delayed[_delayedNext] = { ends = _absms + ms, fn = fn, args = { ... }, argn = select("#", ...) }
		return _delayedNext
	end,
	CancelDelayedCall = function(ref)
		if _delayed[ref] then _delayed[ref] = nil; return true end
		return false
	end,
	EnablePersonalEvent = function(e, id)
		local k = pekey(e, id); _pe.on[k] = true; _pe.en[k] = (_pe.en[k] or 0) + 1
	end,
	DisablePersonalEvent = function(e, id)
		local k = pekey(e, id); _pe.on[k] = nil; _pe.dis[k] = (_pe.dis[k] or 0) + 1
	end,
	LogInfo = function() end,
}, { __index = function() return function() end end })
userMods = setmetatable({
	GetGlobalConfigSection = function(n) return __store[n] end,
	SetGlobalConfigSection = function(n, t) __store[n] = t; __writes = __writes + 1 end,
	ToWString = function(s) return { ws = tostring(s) } end,
	FromWString = function(w) if type(w) == "table" then return w.ws end return tostring(w) end,
	SendSelfChatMessage = function(ws, level)
		_chat[#_chat + 1] = (type(ws) == "table" and ws.ws) or tostring(ws)
	end,
}, { __index = function() return function() end end })
function apitype(v)
	if type(v) == "table" then
		if v.apiType then return v.apiType end
		if v.ws ~= nil then return "WString" end
	end
	return type(v)
end
avatar = setmetatable({
	GetId = function() return 42 end, IsExist = function() return true end,
	GetTarget = function() return __targetId end,
}, { __index = function() return function() end end })
object = setmetatable({
	GetName = function(id) return { ws = __names[id] or "Tester" } end,
	IsExist = function(id) return id ~= nil and not (__despawned and __despawned[id]) end,
	IsDead = function(id) return __deadIds and __deadIds[id] or false end,
	IsInCombat = function(id) return __inCombat and __inCombat[id] or false end,
	IsMob = function(id)
		assert(not (__despawned and __despawned[id]), "IsMob called on a despawned object")
		return not (__nonMobs and __nonMobs[id])
	end,
	GetHealthInfo = function() return { valuePercents = 80 } end,
	GetBuffs = function() return {} end,
	GetBuffsInfo = function(id) return __buffsByObj and __buffsByObj[id] or nil end,
	IsValidBuff = function(id) return id ~= nil and not invalidBuffs[id] end,
	GetBuffInfo = function(id)
		assert(not invalidBuffs[id], "GetBuffInfo called on an expired buff instance")
		buffInfoReads[id] = (buffInfoReads[id] or 0) + 1
		if apitype(id) == "BuffId" then return { buffId = id, texture = id.texture } end
		return buffInfoById[id]
	end,
	GetBuffTooltipInfo = function(id)
		if apitype(id) == "BuffId" then return { texture = id.texture, description = id.text and { ws = id.text } } end
	end,
	GetBuffDynamicInfo = function(buffId) return __buffDyn and __buffDyn[buffId] end,
}, { __index = function() return function() end end })
unit = setmetatable({
	GetMobActionProgress = function(id) __mobProgCalls = (__mobProgCalls or 0) + 1; return nil end,
	IsPlayer = function() return false end,
}, { __index = function() return function() end end })
cartographer = setmetatable({
	GetCurrentZoneInfo = function() return { sysZoneName = __zone } end,
}, { __index = function() return function() end end })
spellLib = setmetatable({
	GetIcon = function(resource) return resource.texture end,
	GetDescription = function(resource)
		if not resource.text then return nil end
		return { description = { apiType = "ValuedText", ToWString = function() return { ws = resource.text } end } }
	end,
}, { __index = function() return function() end end })
itemLib = setmetatable({}, { __index = function() return function() end end })
mission = setmetatable({}, { __index = function() return function() end end })
group = setmetatable({ GetMembers = function() return nil end },
	{ __index = function() return function() end end })
raid = setmetatable({ IsExist = function() return false end },
	{ __index = function() return function() end end })
matchMaking = setmetatable({
	GetCurrentBattleInfo = function() return __battle end,
}, { __index = function() return function() end end })
mainForm = setmetatable({}, { __index = function() return function() end end })

local personalBuffEvents = {
	EVENT_OBJECT_BUFF_ADDED = true, EVENT_OBJECT_BUFF_CHANGED = true, EVENT_OBJECT_BUFF_REMOVED = true,
}
function FIRE(event, params)
	if event == "EVENT_OBJECT_COMBAT_STATUS_CHANGED" then
		__inCombat = __inCombat or {}
		__inCombat[params.objectId] = params.inCombat or nil
	end
	if personalBuffEvents[event] and not _pe.on[pekey(event, params.objectId)] then return end
	for _, handler in ipairs(_events[event] or {}) do
		local matches = true
		for field, value in pairs(handler.filter or {}) do
			if not params or params[field] ~= value then matches = false; break end
		end
		if matches then handler.fn(params) end
	end
end
function PUMP(ms)
	_absms = _absms + (ms or 0)
	-- сперва созревшие DelayedCall (снапшот ref-ов: колбэк может завести новые)
	local due, n = {}, 0
	for ref, d in pairs(_delayed) do
		if d.ends <= _absms then n = n + 1; due[n] = ref end
	end
	for i = 1, n do
		local d = _delayed[due[i]]
		if d then _delayed[due[i]] = nil; d.fn(unpack(d.args, 1, d.argn)) end
	end
	for _, fn in ipairs(_frames) do fn(ms or 0, _absms) end
end
function PE_ON(e, id) return _pe.on[pekey(e, id)] == true end
function PE_EN(e, id) return _pe.en[pekey(e, id)] or 0 end
function PE_DIS(e, id) return _pe.dis[pekey(e, id)] or 0 end
function CHAT_TAIL() return _chat[#_chat] end
local function setTarget(id)
	__targetId = id
	FIRE("EVENT_AVATAR_TARGET_CHANGED", {})
end

--------------------------------------------------------------- load: AddonDesc order
local ADDON = "src/ModernBossMod"
local function readfile(path)
	local fh = assert(io.open(path, "r")); local s = fh:read("*a"); fh:close(); return s
end
local desc = readfile(ADDON .. "/AddonDesc.(UIAddon).xdb")

-- Строгий режим глобалов как в Allods: implicit global *переменные* запрещены рантаймом
-- (функции — ок). Ловит баги вроде `MBM_X = 5` без Global("MBM_X",...) в Globals.lua,
-- которые в игре падают с LuaDemandExplicitGlobalDeclaration, а раньше проходили тесты.
-- Только для first-party (Scripts/, НЕ Scripts/Libs/): вендор-Ace игро-чист по факту.
local _declared, _strict = {}, false
local _rawGlobal = Global
function Global(name, value) _declared[name] = true; return _rawGlobal(name, value) end
setmetatable(_G, { __newindex = function(t, k, v)
	if _strict and not _declared[k] and type(v) ~= "function" then
		error(("Can't write to undeclared global variable: %s (add Global(\"%s\", ...) to Globals.lua)")
			:format(tostring(k), tostring(k)), 2)
	end
	rawset(t, k, v)
end,
-- ЧТЕНИЕ необъявленного глобала клиент тоже не прощает: `if mbmFoo then` на имени,
-- которого никто не объявил, бросает (так падали `/mbm diag` и смена профиля).
-- Сюда попадают только отсутствующие ключи, то есть ровно такие чтения. Судим код
-- аддона (Scripts/, не Libs/) и не трогаем константы движка (EA_*, WIDGET_ALIGN_* …),
-- которых в заглушке нет.
__index = function(_, k)
	if _declared[k] or type(k) ~= "string" then return nil end
	if k:find("^[A-Z][A-Z0-9_]*$") and not k:find("^MBM_") then return nil end
	local info = debug.getinfo(2, "S")
	local src = info and info.source or ""
	if src:find("/Scripts/", 1, true) and not src:find("/Libs/", 1, true) then
		error(("Can't read undeclared global: %s"):format(k), 2)
	end
	return nil
end })

local n = 0
for href in desc:gmatch('Item%s+href="(Scripts/[^"]+%.lua)"') do
	n = n + 1
	_strict = not href:find("/Libs/", 1, true)   -- строгий режим только для first-party MBM
	assert(loadfile(ADDON .. "/" .. href))()
end
_strict = false   -- тесты ниже ставят __-хелперы байром, вне строгого режима
print(("loaded %d scripts (libs + addon) in AddonDesc order"):format(n))

--------------------------------------------------------------- assertions
local pass, fail = 0, 0
local function ok(cond, msg)
	if cond then pass = pass + 1 else fail = fail + 1; print("  FAIL: " .. msg) end
end

-- render layer: stub out (widgets are nil headless)
local bars, liveBars = {}, {}
mbmRenderBars = function() end
mbmRenderMessages = function() end
mbmRenderFlash = function() end
mbmRenderProximity = function() end
mbmStartBar = function(mod, key, len, text, _icon, isCD, _color, countdown, barId)
	local bar = { mod = mod, key = key, len = len, text = text, isCD = isCD, countdown = countdown,
		id = barId or key, expiryMs = _absms + len * 1000 }
	bars[#bars + 1] = bar
	mod = mod or false
	if not liveBars[mod] then liveBars[mod] = {} end
	liveBars[mod][bar.id] = bar
	return bar
end
mbmStopBar = function(mod, id)
	local active = liveBars[mod or false]
	if active then active[id] = nil end
end
mbmStopCastBars = function(id)
	for _, active in pairs(liveBars) do
		for barId, bar in pairs(active) do
			if bar.casterId == id then active[barId] = nil end
		end
	end
end
mbmStopAllBars = function(mod)
	if mod then liveBars[mod] = nil else liveBars = {} end
end
mbmCloseProximity = function() end
mbmMessage = function() end
mbmAnnounce = function() end
mbmPlaySound = function() end
mbmFlash = function() end

------------------------------------------------------- bootstrap sanity
do
	ok(ModernBossMod and ModernBossMod.RegisterEvent ~= nil,
		"ModernBossMod is an AceAddon (AceEvent embedded)")
	ok(settings == nil and MBM_db == nil, "nothing is loaded before the avatar-gated lifecycle")
	ok(__writes == 0, "no config write at script load")
	FIRE("EVENT_SECOND_TIMER") -- AceAddon lifecycle drain (avatar exists): OnInitialize -> Init
	ok(settings ~= nil and settings.enabled == true, "AceDB settings loaded with defaults")
	ok(ModernBossMod:IsEnabled(), "lifecycle drained on the first event")
	ok(MBM_db.keys.char == "Tester", "the profile key is the avatar's name, not the pre-avatar fallback")
end

------------------------------------------------------- test boss module
local mod = ModernBossMod:NewBoss("THarness", "TESTZONE")
mod:RegisterEnableMob("Гарнес")
mod.spellNames = { smash = "Сокрушение", curse = "Проклятие", armor = "Раскол" }
function mod:GetOptions() return { "smash", { "curse", "PROXIMITY" }, "armor" } end
local got = { casts = 0, buffs = 0, removed = 0, stacks = {}, engaged = 0, won = 0, wiped = 0 }
function mod:OnBossEnable()
	self:RegisterCast("smash", "OnSmash")
	self:RegisterBuff("curse", "OnCurse")
	self:RegisterStack("armor", "OnArmor")
end
function mod:OnSmash(args) got.casts = got.casts + 1; got.lastCast = args end
function mod:OnCurse(args)
	if args.removed then got.removed = got.removed + 1 else got.buffs = got.buffs + 1 end
end
function mod:OnArmor(args) got.stacks[#got.stacks + 1] = args.stackCount end
function mod:OnEngage() got.engaged = got.engaged + 1; self:CDBar("smash", 12) end
function mod:OnWin() got.won = got.won + 1 end
function mod:OnWipe() got.wiped = got.wiped + 1 end

------------------------------------------------------- Loader: zone flip
do
	__zone = "TESTZONE"
	MBM_currentZone = nil -- the lifecycle drain already visited this zone pre-module
	mbmReloadZoneModules()
	ok(mod.enabled == true and mod:IsEnabled(), "zone entry enabled the module via AceAddon")
	__zone = "ELSEWHERE"
	MBM_currentZone = nil -- force re-evaluation
	mbmReloadZoneModules()
	ok(mod.enabled == false, "zone exit disabled the module")
	__zone = "TESTZONE"
	MBM_currentZone = nil
	mbmReloadZoneModules()
	ok(mod.enabled == true, "re-entry re-enabled")
end

------------------------------------------------------- timers on AceTimer
do
	local fired = {}
	mod:ScheduleTimer(function(m) fired[#fired + 1] = m end, 0.3)
	PUMP(100)
	ok(#fired == 0, "timer not due yet")
	PUMP(300)
	ok(#fired == 1 and fired[1] == mod, "ScheduleTimer fired with the MODULE argument")
	local reps = 0
	mod:ScheduleRepeatingTimer(function() reps = reps + 1 end, 0.2)
	PUMP(210); PUMP(210)
	ok(reps >= 2, "repeating timer ticks")
	mod:CancelAllTimers()
	local r0 = reps
	PUMP(500)
	ok(reps == r0, "CancelAllTimers stops the module's timers")
	local simple = 0
	mod:SimpleTimer(function() simple = simple + 1 end, 0.1)
	mod:CancelAllTimers() -- must NOT kill the detached SimpleTimer
	PUMP(200)
	ok(simple == 1, "SimpleTimer survives the module's CancelAllTimers")
end

------------------------------------------------------- router: engage + claims
do
	__names[700] = "Гарнес"
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 700, inCombat = true })
	ok(mod.engaged and got.engaged == 1, "combat status engaged the module")
	ok(#bars >= 1 and bars[#bars].key == "smash", "OnEngage started the CD bar")
	ok(PE_ON("EVENT_OBJECT_BUFF_ADDED", 700) and PE_ON("EVENT_OBJECT_BUFF_CHANGED", 700),
		"boss claims enabled (token boss)")
	ok(PE_ON("EVENT_OBJECT_BUFF_REMOVED", 700), "off-target enemies also deliver buff removals")
	ok(PE_ON("EVENT_OBJECT_BUFF_ADDED", 42), "encounter claims cover the avatar")

	-- cast via the global action event + dedup
	local foreignSpell = fakeResource("SpellId", 141, "Чужой каст", {})
	FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = 701, name = { ws = "Сокрушение" }, duration = 2000, spellId = foreignSpell })
	local icon, desc = mbmAbilityInfo(mod, "smash")
	ok(got.casts == 0 and icon == nil and desc == nil, "a same-named cast by an unrelated mob cannot alert or populate the boss card")
	local bossSpell = fakeResource("SpellId", 142, "Описание боссового каста", {})
	FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = 700, name = { ws = "Сокрушение" }, duration = 2000, progress = 0 })
	ok(got.casts == 1 and got.lastCast.key == "smash", "cast routed to the module handler")
	FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = 700, name = { ws = "Сокрушение" }, duration = 2000, progress = 100, spellId = bossSpell })
	ok(got.casts == 1 and settings.abilityInfo.THarness.smash.spellResourceId == 142,
		"metadata from a late SpellId is learned without dispatching a second cast")
	FIRE("EVENT_MOB_ACTION_PROGRESS_FINISH", { id = 700 })
	FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = 700, name = { ws = "Сокрушение" }, duration = 2000, progress = 0, spellId = bossSpell })
	ok(got.casts == 2, "next cast after FINISH fires again")
	PUMP(2100)
	FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = 700, name = { ws = "Сокрушение" }, duration = 2000, spellId = bossSpell })
	ok(got.casts == 3, "the next identical START fires when the previous FINISH was missed")

	-- buffs: add + remove (no GetBuff* on remove)
	local curse = fakeResource("BuffId", 143, "Дебафф Гарнеса", {})
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 42, casterId = 701, buffId = 9001, resourceId = curse, buffName = { ws = "Проклятие" } })
	ok(got.buffs == 0 and settings.abilityInfo.THarness.curse == nil, "a same-named debuff from an unrelated caster cannot alert")
	buffInfoById[9001] = { casterId = 701 }
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 700, buffId = 9001, resourceId = curse, buffName = { ws = "Проклятие" } })
	ok(got.buffs == 0 and settings.abilityInfo.THarness.curse == nil and buffInfoReads[9001] == 1,
		"a buff on the boss is not attributed to the boss when the instance names another caster")
	buffInfoById[9001] = { casterId = 700 }
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 42, buffId = 9001, resourceId = curse, buffName = { ws = "Проклятие" } })
	ok(got.buffs == 1 and settings.abilityInfo.THarness.curse.buffResourceId == 143 and buffInfoReads[9001] == 2,
		"a known debuff on the avatar learns its resource when only the instance identifies the caster")
	invalidBuffs[9001] = true
	ok(not PE_ON("EVENT_OBJECT_BUFF_REMOVED", 42), "buff removals require a separate claim")
	mod:WatchUnit(42)
	FIRE("EVENT_OBJECT_BUFF_REMOVED", { objectId = 42, casterId = 700, buffId = 9001, resourceId = curse, buffName = { ws = "Проклятие" } })
	ok(got.removed == 1, "buff remove routed (args.removed)")
	invalidBuffs[9001] = nil
	local bossBuff = fakeResource("BuffId", 144, "Эффект Гарнеса", {})
	__buffsByObj[700] = { [9003] = { name = { ws = "Сокрушение" }, buffId = bossBuff, texture = bossBuff.texture } }
	mbmScanBuffs(700)
	ok(settings.abilityInfo.THarness.smash.buffResourceId == 144 and buffInfoReads[9003] == nil,
		"the scan learns an owned buff using the data already returned by GetBuffsInfo")
	__buffsByObj[700] = nil

	-- stacks: ADDED then CHANGED with real stack growth only
	buffInfoById[9002] = { buffId = fakeResource("BuffId", 145, "Раскол Гарнеса", {}), casterId = 700 }
	__buffDyn = { [9002] = { durationMs = 10000, remainingMs = 10000, stackCount = 1 } }
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 42, buffId = 9002, buffName = { ws = "Раскол" } })
	ok(settings.abilityInfo.THarness.armor.buffResourceId == 145 and buffInfoReads[9002] == 1,
		"a legacy buff event shares a single instance lookup between metadata and the stack handler")
	local writesBeforeTick = __writes
	FIRE("EVENT_SECOND_TIMER")
	ok(__writes == writesBeforeTick, "ability discoveries wait for the in-combat save interval")
	FIRE("EVENT_ADDON_LOAD_STATE_CHANGED", { name = "UserAddon/ModernBossMod", state = ADDON_STATE_RELOADING })
	ok(__writes == writesBeforeTick + 1 and __store.ModernBossMod_Settings.profiles.Default.abilityInfo.THarness.armor.buffResourceId == 145,
		"addon reload persists pending resources even during an encounter")
	__buffDyn[9002].stackCount = 2
	FIRE("EVENT_OBJECT_BUFF_CHANGED", { objectId = 42, buffId = 9002, buffName = { ws = "Раскол" } })
	FIRE("EVENT_OBJECT_BUFF_CHANGED", { objectId = 42, buffId = 9002, buffName = { ws = "Раскол" } })
	ok(#got.stacks == 2 and got.stacks[1] == 1 and got.stacks[2] == 2,
		"stack handler: first apply + real growth only (duration ticks deduped)")
end

------------------------------------------------------- router: poll gate (object.IsExist)
-- Регресс на спам-баг (mods.txt: 3886 дампов): engaged-босс деспавнится, а бой не
-- закрылся штатным WIN/WIPE -> mod.engaged остаётся true. pollMobCast обязан
-- пропустить unit.GetMobActionProgress на несуществующем id, иначе движок C-логирует
-- «Mob ... not found (not a Mob?)» + 11-строчный стек НА КАЖДЫЙ тик (pcall не глушит).
do
	-- mod ещё engaged с bossId=700 из блока выше
	setTarget(nil)                      -- никакой цели -> хвостовой поллинг молчит
	mbmResetCasts()                    -- снять гейт «свежего START-события» по боссу
	__mobProgCalls = 0
	__despawned = { [700] = true }     -- моб исчез, mod.engaged всё ещё true
	MBM_PollCasts()
	ok(__mobProgCalls == 0, "poll skips GetMobActionProgress when boss object is gone (no C-spam)")
	__despawned = nil                  -- моб снова существует
	mbmResetCasts()
	MBM_PollCasts()
	ok(__mobProgCalls == 1, "poll calls GetMobActionProgress for a live engaged boss")
	__nonMobs = { [702] = true }
	setTarget(702)
	MBM_PollCasts()
	ok(__mobProgCalls == 2, "poll skips a non-mob target while still polling the boss")
	__despawned = { [703] = true }
	setTarget(703)
	MBM_PollCasts()
	ok(__mobProgCalls == 3, "a despawned target is not classified or polled")
	__despawned = nil
	FIRE("EVENT_UNITS_CHANGED", { spawned = { 703 } })
	MBM_PollCasts()
	ok(__mobProgCalls == 5, "a target that becomes available is classified and polled")
	setTarget(nil)
	__nonMobs = nil
end

------------------------------------------------------- v2 claims: cross-set refcount
do
	-- scan claims the avatar id while the encounter set also holds it
	MBM_handleSlash("scan on")
	ok(PE_EN("EVENT_OBJECT_BUFF_ADDED", 42) == 1, "scan + encounter share ONE engine enable")
	-- wipe: combat ends -> encounter set releases; scan must keep the filter
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 700, inCombat = false })
	ok(got.wiped == 1 and not mod.engaged, "combat end wiped the module")
	ok(not PE_ON("EVENT_OBJECT_BUFF_ADDED", 700), "boss claims released")
	ok(not PE_ON("EVENT_OBJECT_BUFF_REMOVED", 700), "boss removal claim released")
	ok(PE_ON("EVENT_OBJECT_BUFF_ADDED", 42),
		"avatar filter SURVIVES the encounter release (scan still claims it) — v2 payoff")
	MBM_handleSlash("scan off")
	ok(not PE_ON("EVENT_OBJECT_BUFF_ADDED", 42), "scan off releases the last claim")
end

------------------------------------------------------- WatchUnit claims (module owns the claim)
do
	__names[701] = "Гарнес"
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 701, inCombat = true })
	mod:WatchUnit(800)
	ok(PE_ON("EVENT_OBJECT_BUFF_ADDED", 800) and PE_ON("EVENT_OBJECT_BUFF_REMOVED", 800),
		"WatchUnit claimed the add's buff events")
	__deadIds = { [701] = true }
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 701, inCombat = false })
	ok(got.won == 1, "boss death -> Win")
	ok(not PE_ON("EVENT_OBJECT_BUFF_ADDED", 800), "Reset released the WatchUnit claims")
end

------------------------------------------------------- watchdog: vanished-boss auto-end
-- Босс исчезает, а combat-off по нему НЕ приходит (движок не всегда шлёт inCombat=false
-- на деспавн) -> без watchdog-а mod.engaged/bossId залипают навсегда (первопричина
-- поллинг-спама). MBM_PollCasts обязан авто-завершить бой по грейсу MBM_BOSS_GONE_MS.
do
	__deadIds = nil                    -- босс не «мёртв» -> авто-конец = Wipe (нейтрально)
	__targetId = nil                   -- никакой цели -> хвостовой поллинг молчит
	__despawned = nil
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 700, inCombat = true })
	ok(mod.engaged and mod.bossId == 700, "re-engaged for watchdog test")

	__despawned = { [700] = true }     -- босс исчез; combat-off НЕ шлём
	PUMP(1000); MBM_PollCasts()
	ok(mod.engaged, "within grace: boss briefly gone, NOT auto-wiped (survives phase/reload)")
	PUMP(MBM_BOSS_GONE_MS + 1000); MBM_PollCasts()
	ok(not mod.engaged and mod.bossId == nil, "grace elapsed: vanished boss auto-ended")
	ok(not PE_ON("EVENT_OBJECT_BUFF_ADDED", 700),
		"auto-end went through the real combat-off path (boss PE released)")
	__despawned = nil
end

------------------------------------------------------- AceDB: legacy conversion
do
	-- бои выше оставили замеры таймеров несброшенными в ПРЕЖНЕМ сторе: слить их до
	-- подмены секции, иначе флашер запишет старый стор поверх нового (в игре стор один)
	FIRE("EVENT_SECOND_TIMER")
	__store["ModernBossMod_Settings"] = {
		version = 1, barWidth = 333,
		moduleOptions = { THarness = { smash = true, curse = false } },
	}
	local s = loadSettings()
	ok(s.bars.width == 333 and s.barWidth == nil, "legacy value survived the AceDB conversion (and moved to v6)")
	ok(s.moduleOptions.THarness.smash == MBM_FLAG_STD and s.moduleOptions.THarness.curse == 0,
		"v3 migration transformed bool ability options into flag masks")
	ok(s.version == MBM_SETTINGS_VERSION, "version stamped")
	ok(s.proximityOn == true and s.bars.icon == true and s.messages.useicons == true, "v1->v2->v3 defaults filled")
	saveSettings(); FIRE("EVENT_SECOND_TIMER")
	local stored = __store["ModernBossMod_Settings"]
	ok(type(stored.profiles) == "table" and stored.profiles.Default.version == MBM_SETTINGS_VERSION,
		"flushed in AceDB layout with the version persisted")
	-- re-login idempotence
	local s2 = loadSettings()
	ok(s2.bars.width == 333 and s2.moduleOptions.THarness.smash == MBM_FLAG_STD,
		"second boot: no re-migration, values intact")
end

------------------------------------------------------- запись конфига
do
	FIRE("EVENT_SECOND_TIMER")
	local w0 = __writes
	for _ = 1, 100 do saveSettings() end
	ok(__writes == w0, "saveSettings does not write the section by itself")
	PUMP(16); PUMP(16)
	ok(__writes == w0, "no config write from the frame handler")
	FIRE("EVENT_SECOND_TIMER")
	ok(__writes == w0 + 1, "a burst of changes is one write on the second timer")
	FIRE("EVENT_SECOND_TIMER")
	ok(__writes == w0 + 1, "nothing dirty -> nothing written")

	local spellIcon, buffIcon = {}, {}
	local spell = fakeResource("SpellId", 211, "Каст", spellIcon)
	local buff = fakeResource("BuffId", 212, "<html>Эффект</html>", buffIcon)
	mbmCacheAbility(mod, "curse", "buff", buff)
	mbmCacheAbility(mod, "curse", "spell", spell)
	mbmCacheAbility(mod, "armor", "buff", fakeResource("BuffId", 213, "Стек", buffIcon))
	FIRE("EVENT_SECOND_TIMER")
	local w1 = __writes
	for _ = 1, 50 do
		mbmCacheAbility(mod, "curse", "buff", buff)
		mbmCacheAbility(mod, "curse", "spell", spell)
	end
	FIRE("EVENT_SECOND_TIMER")
	ok(__writes == w1, "a known ability seen again dirties nothing")
	local saved = __store.ModernBossMod_Settings.profiles.Default.abilityInfo.THarness.curse
	ok(saved.spellResourceId == 211 and saved.buffResourceId == 212 and saved.spellDesc == "Каст" and saved.buffDesc == "Эффект",
		"cast and buff resources and plain fallback text are persisted separately")
	for _, value in pairs(saved) do
		ok(type(value) == "number" or type(value) == "string", "saved ability metadata contains only scalars")
	end
	local icon, desc = mbmAbilityInfo(mod, "curse")
	ok(icon == spellIcon and desc == "Каст", "the spell supplies both fields when the option also has a buff")
	local refreshedSpellIcon, refreshedBuffIcon = {}, {}
	fakeResource("SpellId", 211, "Новый каст", refreshedSpellIcon)
	fakeResource("BuffId", 213, "Новый стек", refreshedBuffIcon)
	__store.ModernBossMod_Settings = deepCopy(__store.ModernBossMod_Settings)
	loadSettings()
	icon, desc = mbmAbilityInfo(mod, "curse")
	ok(icon == refreshedSpellIcon and desc == "Новый каст", "reloading restores the spell before the first encounter")
	icon, desc = mbmAbilityInfo(mod, "armor")
	ok(icon == refreshedBuffIcon and desc == "Новый стек", "reloading restores a buff-only option from its resource")
	fakeResource("BuffId", 211, "Другой ресурс", {})
	resources[212] = nil
	mbmResetAbilityCache()
	icon, desc = mbmAbilityInfo(mod, "curse")
	ok(icon == nil and desc == "Каст", "missing or mistyped saved resources leave the fallback text")
	settings.abilityInfo.THarness.smash = { desc = "Старое описание" }
	icon, desc = mbmAbilityInfo(mod, "smash")
	ok(icon == nil and desc == "Старое описание", "description-only records still display")
	local transientIcon = {}
	mbmCacheAbility(mod, "smash", "spell", fakeResource("SpellId", nil, nil, transientIcon))
	icon, desc = mbmAbilityInfo(mod, "smash")
	ok(icon == transientIcon and desc == nil, "a live cast without a numeric ID keeps its icon and avoids old buff text")
	MBM_db:SetProfile("AbilityTest")
	icon, desc = mbmAbilityInfo(mod, "smash")
	ok(icon == nil and desc == nil, "a different profile starts with its own ability cache")
	MBM_db:CopyProfile("Default")
	icon, desc = mbmAbilityInfo(mod, "armor")
	ok(icon == refreshedBuffIcon and desc == "Новый стек", "a copied profile restores the copied resources")
	MBM_db:ResetProfile()
	icon, desc = mbmAbilityInfo(mod, "armor")
	ok(icon == nil and desc == nil, "resetting a profile clears its resolved metadata")
	MBM_db:SetProfile("Default")
	MBM_db:DeleteProfile("AbilityTest")

	-- v4 -> v5: userdata из старых настроек убирается
	__store["MBM_T5"] = nil
	local prof = { version = 4, abilityInfo = { B = { k = { sid = 1, tex = 2, desc = "d" } } }, scanThrottleMs = 500 }
	__store["ModernBossMod_Settings"].profiles.Default.abilityInfo = prof.abilityInfo
	__store["ModernBossMod_Settings"].profiles.Default.version = 4
	local s5 = loadSettings()
	local k = s5.abilityInfo.B.k
	ok(s5.version == MBM_SETTINGS_VERSION and k.sid == nil and k.tex == nil and k.desc == "d",
		"v4->v5 strips sid/tex from the stored encyclopedia")
	s5.abilityInfo.B = nil

	-- v5 -> v6: плоские ключи разъезжаются по подсистемам; профиль без штампа версии,
	-- но со старым ключом, тоже мигрирует (иначе значения терялись бы молча)
	local raw = __store["ModernBossMod_Settings"]
	raw.profiles.V5 = { version = 5, barHeight = 31, maxBars = 7, barGrowUp = true, iconsOn = false,
		messagesOn = false, messageTimeMs = 4500, soundOn = false, emphasizeMult = 1.7 }
	raw.profiles.NoStamp = { barSpacing = 9 }
	loadSettings()
	MBM_db:SetProfile("V5")
	local v = settings
	ok(v.bars.height == 31 and v.bars.visibleBarLimit == 7 and v.bars.growup == true
		and v.bars.icon == false and v.messages.useicons == false
		and v.messages.enabled == false and v.messages.displaytime == 4.5
		and v.sounds.enabled == false and v.bars.emphasizeMultiplier == 1.7,
		"v5->v6 moves the flat keys into their subsystem tables")
	ok(v.barHeight == nil and v.iconsOn == nil and v.messageTimeMs == nil, "v5 keys are gone after the move")
	ok(v.bars.width == 180 and v.messages.fadetime == 1.2, "untouched values take the v6 defaults")
	MBM_db:SetProfile("NoStamp")
	ok(settings.bars.spacing == 9 and settings.barSpacing == nil,
		"a profile without a version stamp but with a v5 key is migrated too")
	MBM_db:SetProfile("Default")
	MBM_db:DeleteProfile("V5"); MBM_db:DeleteProfile("NoStamp")
end

------------------------------------------------------- профили и применение настроек
do
	local okSet, err = pcall(function() MBM_db:SetProfile("Второй") end)
	ok(okSet, "SetProfile does not throw (" .. tostring(err) .. ")")
	ok(settings == MBM_db.profile and settings.version == MBM_SETTINGS_VERSION,
		"settings rebound to the new profile")
	ok(pcall(function() MBM_db:ResetProfile() end), "ResetProfile does not throw")
	ok(pcall(function() MBM_db:SetProfile("Default") end), "back to Default")

	-- «Аддон включён»: выкл снимает модули зоны, вкл возвращает их без смены зоны
	__zone = "TESTZONE"; MBM_currentZone = nil; mbmReloadZoneModules()
	ok(mod.enabled, "module on before the toggle")
	local opt = buildMbmOptions().args.general.args.enabled
	opt.set(nil, false)
	ok(not mod.enabled and #MBM_enabledModules == 0, "disabling the addon drops the zone modules")
	opt.set(nil, true)
	ok(mod.enabled, "enabling it brings them back in the same zone")

	-- /mbm demo: выключение возвращает модули зоны
	MBM_handleSlash("demo")
	MBM_handleSlash("DEMO")
	ok(not MBM_demoMode and mod.enabled, "demo off restores the zone's modules; arguments are case-blind")

	-- /mbm diag дважды: флаг — upvalue, чтение необъявленного глобала не бросает
	local okD, errD = pcall(function() MBM_handleSlash("diag"); MBM_handleSlash("diag") end)
	ok(okD, "/mbm diag twice does not throw (" .. tostring(errD) .. ")")
end

------------------------------------------------------- конец боя и выключение модуля
do
	function mod:OnBossEnable()
		self:RegisterCast("smash", "OnSmash")
		self:RegisterBuff("curse", "OnCurse")
		self:RegisterStack("armor", "OnArmor")
		self:RegisterHealth(50, "OnHalf")
	end
	function mod:OnHalf() end
	disableModule(mod); enableModule(mod)
	disableModule(mod); enableModule(mod)
	ok(#mod._healthTriggers == 1, "HP triggers are not duplicated by re-enabling the module")

	__names[710] = "Гарнес"
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 710, inCombat = true })
	ok(mod.engaged and MBM_inEncounter, "engaged again")
	mod:TargetMessage("curse", "Кто-то", false)
	disableModule(mod)   -- вайп + смена зоны: модуль выключают посреди боя
	ok(not mod.engaged and not MBM_inEncounter, "disabling an engaged module ends the encounter")
	ok(not PE_ON("EVENT_OBJECT_BUFF_ADDED", 710) and not PE_ON("EVENT_OBJECT_BUFF_CHANGED", 710),
		"boss claims released on disable")
	ok(not PE_ON("EVENT_OBJECT_BUFF_ADDED", 42), "encounter claims released on disable")
	ok(next(MBM_trackedMobs) == nil and mod._tgtBuf == nil, "tracked mobs and the target buffer are gone")
	enableModule(mod)

	-- стаки: повторное наложение с тем же числом стаков — новый экземпляр, алерт есть
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 710, inCombat = true })
	got.stacks = {}
	__buffDyn = { [9101] = { stackCount = 1 }, [9102] = { stackCount = 1 } }
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 42, buffId = 9101, buffName = { ws = "Раскол" } })
	FIRE("EVENT_OBJECT_BUFF_CHANGED", { objectId = 42, buffId = 9101, buffName = { ws = "Раскол" } })
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 42, buffId = 9102, buffName = { ws = "Раскол" } })
	ok(#got.stacks == 2, "a re-applied x1 debuff alerts again; a duration tick does not (" .. #got.stacks .. ")")

	-- TargetMessage: механика на мне — личное сообщение не затирается общим списком
	local shown = {}
	local realMessage = mbmMessage
	local realAnnounce = mbmAnnounce
	mbmMessage = function(_text, color) shown[#shown + 1] = color end
	mbmAnnounce = mbmMessage
	mod:SetFlags("curse", mod:DefaultFlags("curse"))   -- тест миграции выше выключил её
	mod:TargetMessage("curse", "Я", true)
	mod:TargetMessage("curse", "Сосед", false)
	PUMP(400)
	ok(#shown == 1 and shown[1] == "blue", "on-me target message is not overwritten by the group flush")
	mod:TargetMessage("curse", "Сосед", false)
	PUMP(400)
	ok(#shown == 2 and shown[2] == "red", "a target list without me still shows")

	-- /mbm reset: тот же путь конца боя
	MBM_handleSlash("reset")
	ok(not mod.engaged and next(MBM_trackedMobs) == nil and not PE_ON("EVENT_OBJECT_BUFF_ADDED", 710),
		"/mbm reset releases the router's claims too")
	ok(shown[#shown] == "white", "a wipe is announced")
	mbmMessage, mbmAnnounce = realMessage, realAnnounce

	-- /mbm scan on дважды: заявки не утекают
	__targetId = 720
	MBM_handleSlash("scan on"); MBM_handleSlash("scan on"); MBM_handleSlash("scan off")
	ok(not PE_ON("EVENT_OBJECT_BUFF_ADDED", 720) and not PE_ON("EVENT_OBJECT_BUFF_ADDED", 42),
		"scan on twice + off leaves no claim behind")
	__targetId = nil
end

------------------------------------------------------- босс с аддами: кто решает исход
do
	local pack = ModernBossMod:NewBoss("TPack", "TESTZONE")
	pack:RegisterEnableMob("Вожак", "Щенок")
	pack.spellNames = { howl = "Вой", mark = "Метка" }
	function pack:GetOptions() return { "howl", "mark" } end
	local seen = { win = 0, wipe = 0, howl = 0, mark = 0 }
	function pack:OnBossEnable()
		self:RegisterCast("howl", "OnHowl")
		self:RegisterBuff("mark", "OnMark")
	end
	function pack:OnHowl() seen.howl = seen.howl + 1 end
	function pack:OnMark() seen.mark = seen.mark + 1 end
	function pack:OnWin() seen.win = seen.win + 1 end
	function pack:OnWipe() seen.wipe = seen.wipe + 1 end
	enableModule(pack)
	ok(pack.primaryMob == "Вожак", "the first enable mob is the boss")

	-- каст вне боя алерта не даёт
	FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = 801, name = { ws = "Вой" }, duration = 1000 })
	ok(seen.howl == 0, "a matching cast while not engaged is ignored")
	FIRE("EVENT_MOB_ACTION_PROGRESS_FINISH", { id = 801 })

	-- первым в бой входит адд; его смерть — не победа
	__names[801], __names[802] = "Вожак", "Щенок"
	__inCombat = { [801] = true, [802] = true }
	__deadIds = {}
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 802, inCombat = true })
	ok(pack.engaged and pack.bossId == nil, "an add engages the module without becoming the boss")
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 801, inCombat = true })
	ok(pack.bossId == 801, "the boss binds bossId when it joins")
	__deadIds[802] = true; __inCombat[802] = nil
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 802, inCombat = false })
	ok(pack.engaged and seen.win == 0 and seen.wipe == 0, "the add's death ends nothing")
	FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = 801, name = { ws = "Вой" }, duration = 1000 })
	ok(seen.howl == 1, "casts are routed while engaged")

	-- бафф на постороннем объекте (чужая заявка) модуль не трогает
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 999, buffId = 1, buffName = { ws = "Метка" } })
	ok(seen.mark == 0, "a buff on an object outside the encounter is ignored")
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 801, buffId = 2, buffName = { ws = "Метка" } })
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 42, buffId = 3, buffName = { ws = "Метка" } })
	ok(seen.mark == 2, "buffs on the boss and on a raid member are routed")

	-- босс мёртв, второй адд ещё в бою: победа — когда вышел и он
	__names[803] = "Щенок"; __inCombat[803] = true
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 803, inCombat = true })
	__deadIds[801] = true; __inCombat[801] = nil
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 801, inCombat = false })
	ok(pack.engaged and seen.win == 0, "boss dead, an add still fighting: not over yet")
	__inCombat[803] = nil
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 803, inCombat = false })
	ok(not pack.engaged and seen.win == 1 and seen.wipe == 0, "last mob out after the boss died: victory")

	-- босс вышел из боя живым: вайп сразу, хоть адд и дерётся
	__deadIds = {}; __inCombat = { [801] = true, [802] = true }
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 801, inCombat = true })
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 802, inCombat = true })
	__inCombat[801] = nil
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 801, inCombat = false })
	ok(not pack.engaged and seen.wipe == 1 and seen.win == 1, "the boss leaving combat alive is a wipe")
	ok(next(MBM_trackedMobs) == nil, "the add's claim went with the encounter")

	-- сторож: труп исчез до combat-off — победа, а не вайп
	__inCombat = { [801] = true }
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 801, inCombat = true })
	__deadIds[801] = true
	PUMP(1100); PUMP(200)                 -- тик сторожа увидел смерть
	__despawned = { [801] = true }
	for _ = 1, 60 do PUMP(100) end        -- грейс MBM_BOSS_GONE_MS
	ok(not pack.engaged and seen.win == 2, "a boss seen dead before it vanished counts as a win")

	__despawned, __deadIds = nil, {}
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 802, inCombat = true })
	__despawned = { [802] = true }
	FIRE("EVENT_UNITS_CHANGED", { despawned = { 802 } })
	PUMP(MBM_BOSS_GONE_MS + 1000)
	ok(not pack.engaged and seen.wipe == 2 and not PE_ON("EVENT_OBJECT_BUFF_ADDED", 802),
		"an add disappearing before the boss arrives ends the encounter")

	__despawned = nil
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 801, inCombat = true })
	__inCombat[801] = nil
	PUMP(1100)
	ok(not pack.engaged and seen.wipe == 3, "the watchdog detects a live boss leaving combat without an event")

	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 801, inCombat = true })
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 802, inCombat = true })
	__deadIds[801] = true
	FIRE("EVENT_UNIT_DEAD_CHANGED", { unitId = 801 })
	__despawned = { [801] = true, [802] = true }
	FIRE("EVENT_UNITS_CHANGED", { despawned = { 801, 802 } })
	PUMP(MBM_BOSS_GONE_MS + 1000)
	ok(not pack.engaged and seen.win == 3, "a death event preserves the outcome across the boss and last add despawning")

	__despawned, __deadIds = nil, nil
	local oldList = avatar.GetUnitList
	avatar.GetUnitList = function() return {801} end
	__inCombat = { [42] = true, [801] = true }
	mbmResumeEncounter()
	ok(pack.engaged and pack.bossId == 801 and pack.stage == 0, "resuming a visible fight leaves its opening phase unknown")
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 801, inCombat = false })
	avatar.GetUnitList = oldList
	__despawned, __deadIds, __inCombat = nil, nil, nil
	disableModule(pack)
end

------------------------------------------------------- personal claims follow the party
do
	local members = { { id = 740, name = { ws = "A" } }, { name = { ws = "B" } } }
	local oldExist, oldMembers = group.IsExist, group.GetMembers
	group.IsExist = function() return true end
	group.GetMembers = function() return members end
	local event = "EVENT_OBJECT_BUFF_ADDED"
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 700, inCombat = true })
	ok(PE_ON(event, 740) and not PE_ON(event, 741), "only visible party members begin with a claim")
	members = { { id = 741, name = { ws = "B" } } }
	FIRE("EVENT_GROUP_CHANGED", {})
	PUMP(100)
	ok(not PE_ON(event, 740) and PE_ON(event, 741), "the roster releases the old ID and claims the new one")
	members = { { id = 740 } }
	FIRE("EVENT_RAID_CHANGED", {})
	PUMP(100)
	ok(PE_ON(event, 740) and not PE_ON(event, 741), "raid change alone refreshes claims")
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 700, inCombat = false })
	ok(not PE_ON(event, 740), "closing the encounter releases the new ID")
	group.IsExist, group.GetMembers = oldExist, oldMembers
end

------------------------------------------------------- тик по требованию и /mbm perf
do
	PUMP(5000); PUMP(100)   -- сообщения прошлых блоков погасли
	ok(#_frames == 0, "idle: the frame handler is not registered at all")
	mbmWakeFrame()
	ok(#_frames == 1, "work arrives -> the tick is registered")
	PUMP(200)
	ok(#_frames == 0, "nothing to do -> the tick unregisters itself")

	MBM_handleSlash("perf on")
	ok(mbmPerfIsOn(), "/mbm perf on")
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 700, inCombat = true })
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 42, buffId = 1, buffName = { ws = "Постороннее" } })
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = 42, buffId = 2, buffName = { ws = "Проклятие" } })
	FIRE("EVENT_SECOND_TIMER")
	local sum, secs = mbmPerfSum()
	ok(secs == 1 and sum.buffEv == 2 and sum.buffHit == 1, "perf counts buff events and the ones a module wants")
	MBM_handleSlash("perf dump")
	MBM_handleSlash("perf off")
	FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = 700, inCombat = false })
	ok(not mbmPerfIsOn() and mbmPerfB == nil, "/mbm perf off drops the bucket")
end

------------------------------------------------------- slash via AceConsole
do
	local before = #bars
	FIRE("EVENT_UNKNOWN_SLASH_COMMAND", { text = userMods.ToWString("/mbm test") })
	ok(#bars == before + 1 and CHAT_TAIL() ~= nil, "/mbm test dispatched through AceConsole")
	FIRE("EVENT_UNKNOWN_SLASH_COMMAND", { text = userMods.ToWString("/other test") })
	ok(#bars == before + 1, "foreign slash ignored")
end

------------------------------------------------------- options table + ACD render
do
	local opts = buildMbmOptions()
	ok(type(opts) == "table" and opts.args.general and opts.args.modules,
		"options tree built (general + modules)")
	ok(opts.args.profiles and opts.args.profiles.type == "group",
		"profiles group from AceDBOptions over MBM_db")
	-- BigWigs-структура меню полос: раздел Bars с под-вкладками Размер/Выделение
	-- страницы по образцу плагинов BigWigs: кнопки над вкладками и сами вкладки
	local pb = opts.args.bars
	ok(pb and pb.childGroups == "tab" and pb.args.anchors.type == "execute" and pb.args.testBar.type == "execute",
		"Bars page: anchors and test buttons above the tabs")
	ok(pb.args.general.args.fontName.type == "select" and pb.args.general.args.texture.type == "select"
		and pb.args.normal.args.visibleBarLimit and pb.args.emphasize.args.emphasizeMove
		and pb.args.position.args.barsX and pb.args.position.args.expWidth,
		"Bars page: General / Bars / Emphasized / Exact Positioning tabs")
	local pm = opts.args.messages
	ok(pm.childGroups == "tab" and pm.args.normal.args.fadetime and pm.args.emphasized.args.emphUppercase
		and pm.args.position.args.messagesEmphX,
		"Messages page: Messages / Emphasized / Exact Positioning tabs")
	-- опция страницы читает и пишет таблицу своей подсистемы через get / set группы
	do
		local info = { "bars", "general", "spacing", option = pb.args.general.args.spacing }
		ok(pb.get(info) == settings.bars.spacing, "group get reads settings.bars by the option key")
		pb.set(info, 7)
		ok(settings.bars.spacing == 7, "group set writes it")
		pb.args.general.args.resetAll.func()
		ok(settings.bars.spacing == 1, "Reset all restores the page defaults")
	end
	-- цвета: hex-строка в настройках, r g b a в виджете
	do
		local pc = opts.args.colors
		local red = pc.args.red
		local info = { "colors", "red", option = red }
		local r, g, b = pc.get(info)
		ok(math.abs(r - 1) < 0.01 and math.abs(g - 0.2) < 0.01 and math.abs(b - 0.2) < 0.01, "color get decodes the hex")
		pc.set(info, 0, 1, 0, 1)
		ok(settings.colors.red == "00ff00", "color set stores rrggbb for an opaque colour")
		local bg = pc.args.barBackground
		pc.set({ "colors", "barBackground", option = bg }, 0, 0, 0, 0.5)
		ok(settings.colors.barBackground == "00000080", "a colour with alpha stores rrggbbaa")
		pc.args.resetAll.func()
		ok(settings.colors.red == "ff3333", "colour reset")
	end
	-- якоря: смещение от центра, в настройках только сдвинутые
	do
		local x, y = mbmAnchorPos("bars")
		ok(x == 450 and y == -200, "default anchor position (BigWigs normalPosition)")
		mbmAnchorSet("bars", 100.4, -50)
		ok(settings.pos.bars == "100;-50", "a moved anchor is stored as x;y")
		local px = pb.args.position.args.barsX
		ok(px.get() == 100, "the position slider reads the anchor")
		px.set(nil, 120)
		ok(select(1, mbmAnchorPos("bars")) == 120, "and writes it")
		pb.args.position.args.barsReset.func()
		ok(settings.pos.bars == nil and mbmAnchorPos("bars") == 450, "reset drops the stored position")
		settings.pos.messages = "5;6"
		mbmApplySettings()
		ok(mbmAnchorPos("messages") == 5, "a profile's positions are picked up on apply")
		settings.pos.messages = nil
		mbmApplySettings()
	end
	-- BigWigs-структура: Зона ▸ Босс ▸ способности — босс лежит под зональной группой
	local function findBoss(o, bossName)
		for _, zg in pairs(o.args.modules.args) do
			if type(zg) == "table" and zg.type == "group" and zg.args then
				for _, m in pairs(zg.args) do
					if m.name == bossName then return m end
				end
			end
		end
	end
	ok(rawget(_G, "mbmToggleConfig") == nil and rawget(_G, "mbmBindConfig") == nil, "the legacy form is gone")
	for _, page in ipairs({ "bars", "messages", "colors", "sounds", "countdown", "encounter" }) do
		ok(opts.args[page] and opts.args[page].type == "group", "page " .. page)
	end
	local mg = findBoss(opts, "THarness")
	ok(mg ~= nil, "boss grouped under a zone node (BigWigs Zone > Boss)")
	-- BigWigs LIST mode: master tristate (0.85) + ">>" expander (0.15), flags collapsed
	ok(mg and mg.args.smash_master and mg.args.smash_master.type == "toggle" and mg.args.smash_master.tristate,
		"list: per-ability master tristate toggle")
	ok(mg.args.smash_master.get() == true, "master reflects non-zero default mask")
	ok(mg.args.smash_more and mg.args.smash_more.type == "execute", "list: >> expander button present")
	ok(mg.args.smash_BAR == nil, "list: per-flag toggles collapsed (behind >>)")

	-- click ">>" -> DETAIL mode for THarness/smash (reopen is a no-op headless)
	mg.args.smash_more.func()
	local mgd = findBoss(buildMbmOptions(), "THarness")
	ok(mgd.args.bw_back and mgd.args.bw_back.type == "execute", "detail: back button")
	ok(mgd.args.bw_master and mgd.args.bw_master.tristate, "detail: master tristate")
	ok(mgd.childGroups == "tab" and mgd.args.bw_flags and mgd.args.bw_colors and mgd.args.bw_sound,
		"detail: Advanced options / Colors / Sound tabs")
	local bar = mgd.args.bw_flags.args.smash_BAR
	ok(bar and bar.type == "toggle", "detail: per-flag toggle (BAR in default mask)")
	-- свой цвет способности: вкладка пишет переопределение, форвардер его отдаёт выводу
	do
		local ct = mgd.args.bw_colors
		local info = { "message", option = ct.args.message }
		local r, g, b = ct.get(info)
		ok(r == 1 and g == 1 and b == 1, "no override yet: the tab shows the shared colour")
		ct.set(info, 0, 0, 1, 1)
		ok(settings.abilityColors.THarness.smash.message == "0000ff", "the tab stores the ability's own colour")
		local seen
		local real = mbmMessage
		mbmMessage = function(_, color) seen = color end
		mod:Message("smash", "red", "x")
		ok(seen == "0000ff", "Message() hands the override to the display")
		ct.args.reset.func()
		ok(settings.abilityColors.THarness == nil, "reset drops the override and prunes the empty tables")
		mod:Message("smash", "red", "x")
		ok(seen == "red", "without an override the module's colour is used")
		mbmMessage = real
		-- свой звук: равный общему переопределением не становится
		local stab = mgd.args.bw_sound
		stab.args.warning.set(nil, "Info")
		ok(settings.abilitySounds.THarness.smash.warning == "Info", "the Sound tab stores the ability's own sound")
		stab.args.warning.set(nil, settings.sounds.media.warning)
		ok(settings.abilitySounds.THarness == nil, "choosing the shared sound removes the override")
	end
	ok(bar.get() == true, "flag get reads the mask")
	bar.set(nil, false)
	ok(mod:HasFlag("smash", MBM_C.BAR) == false, "flag set clears the bit")
	bar.set(nil, true)
	ok(mod:HasFlag("smash", MBM_C.BAR) == true, "flag set restores the bit")
	mgd.args.bw_master.set(nil, false)
	ok(mod:GetFlags("smash") == 0, "master off zeroes the ability mask")
	mgd.args.bw_master.set(nil, true)
	ok(mod:GetFlags("smash") == MBM_FLAG_STD, "master on restores the default mask")

	-- "back" -> LIST mode again
	mgd.args.bw_back.func()
	local mgl = findBoss(buildMbmOptions(), "THarness")
	ok(mgl.args.bw_flags == nil and mgl.args.smash_more ~= nil, "back returns to the list")

	local AceConfig = LibStub("AceConfig-3.0")
	local regOk = pcall(function() AceConfig:RegisterOptionsTable("MBM_TestApp", buildMbmOptions()) end)
	ok(regOk, "registry validates the generated tree")

	local ACD = LibStub("AceConfigDialog-Allods")
	local rendered = 0
	ACD:SetWidgetProvider({
		CreateWindow = function() return { "w" } end,
		CreateGroup = function(_, p) return p end,
		CreateDropdownGroup = function(_, p, groups, onSelect, status)
			local pick = status and status.selected or (groups[1] and groups[1].value)
			if pick and onSelect then onSelect(pick, p) end
			return p
		end,
		CreateTabGroup = nil, CreateTreeGroup = nil, -- tree falls back to dropdown nav
		AddToggle = function() rendered = rendered + 1 end,
		AddRange = function() rendered = rendered + 1 end,
		AddSelect = function() rendered = rendered + 1 end,
		AddInput = function() rendered = rendered + 1 end,
		AddColor = function() rendered = rendered + 1 end,
		AddExecute = function() rendered = rendered + 1 end,
		AddMultiSelect = function() rendered = rendered + 1 end,
		AddLabel = function() end,
		Finish = function() end, Close = function() end,
	})
	AceConfig:RegisterOptionsTable("ModernBossMod_T", buildMbmOptions())
	local openOk, openErr = pcall(function() ACD:Open("ModernBossMod_T") end)
	ok(openOk, "ACD renders through a mock provider (" .. tostring(openErr) .. ")")
	ok(rendered > 0, "leaf controls rendered (" .. rendered .. ")")
end

------------------------------------------------------- тема окна настроек
do
	local AceGUI = LibStub("AceGUI-Allods")
	ok(type(AceGUI.SetTheme) == "function" and type(AceGUI.GetThemes) == "function",
		"vendored AceGUI has the theme API")
	local opt = buildMbmOptions().args.general.args.aceTheme
	ok(opt and opt.type == "select", "General has the window theme select")
	ok(opt.get() == "ElvUI", "theme defaults to ElvUI")
	for _, t in ipairs(AceGUI:GetThemes()) do
		ok(opt.values[t.key] ~= nil and opt.values[t.key]:sub(1, 1) ~= "?",
			"theme '" .. tostring(t.key) .. "' is offered and labelled")
	end
	local seen = {}
	local realSet = AceGUI.SetTheme
	AceGUI.SetTheme = function(_, key) seen[#seen + 1] = key; return true end
	opt.set(nil, "Tetra")
	ok(settings.aceTheme == "Tetra" and seen[#seen] == "Tetra", "picking a theme stores it and hands it to AceGUI")
	opt.set(nil, "ElvUI")
	AceGUI.SetTheme = realSet
end

------------------------------------------------------- locales
do
	ok(type(Locales.rus) == "table", "language files intact")
	local known = next(Locales.rus)
	if known then
		ok(L[known] == Locales.rus[known], "L resolves through AceLocale (rus)")
	end
	ok(L.TOTALLY_MISSING == "?TOTALLY_MISSING?", "missing key keeps the ?KEY? marker")
end

------------------------------------------ Observatory: gate by LFG instance
-- Обсерватория даёт map.sysName="ZonesMapUnknown" -> раньше её модули висели на world
-- (грузились ВЕЗДЕ). Теперь гейт по имени LFG-инстанса (matchMaking.GetCurrentBattleInfo).
do
	local obs = ModernBossMod:GetBoss(L.BOSS_KANAAN)   -- реальный модуль Обсерватории
	ok(obs ~= nil and obs.zoneId == L.INSTANCE_OBSERVATORY,
		"Observatory boss keyed by LFG instance, not world (zoneId ~= nil)")

	-- вне инстанса (обычная зона, не в сражении) -> НЕ включён (раньше был бы включён везде)
	__zone = "OPEN_WORLD"; __battle = nil; MBM_currentZone = nil
	mbmReloadZoneModules()
	ok(obs.enabled == false, "Observatory module NOT enabled outside the instance")

	-- карта не резолвится + LFG-сражение = Обсерватория -> резолв в инстанс + включение
	__zone = ""; __battle = { id = 1, name = L.INSTANCE_OBSERVATORY }; MBM_currentZone = nil
	ok(mbmCurrentInstance() == L.INSTANCE_OBSERVATORY, "mbmCurrentInstance reads LFG battle name")
	ok(mbmCurrentZone() == L.INSTANCE_OBSERVATORY, "zone resolves to LFG instance when map is unknown")
	mbmReloadZoneModules()
	ok(obs.enabled == true, "Observatory module enabled inside the LFG instance")

	-- ZonesMapUnknown тоже трактуется как «карта не резолвится» (фолбэк на инстанс)
	cartographer.GetCurrentZoneInfo = function()
		return { sysZoneName = "", zonesMapId = 7 }
	end
	cartographer.GetZonesMapInfo = function() return { sysName = "ZonesMapUnknown" } end
	ok(mbmCurrentZone() == L.INSTANCE_OBSERVATORY, "ZonesMapUnknown falls back to LFG instance")
	cartographer.GetCurrentZoneInfo = function() return { sysZoneName = __zone } end
	cartographer.GetZonesMapInfo = nil

	-- покидание инстанса -> выключение
	__zone = "OPEN_WORLD"; __battle = nil; MBM_currentZone = nil
	mbmReloadZoneModules()
	ok(obs.enabled == false, "Observatory module disabled after leaving the instance")
end

-------------------------------- Observatory: per-boss difficulty (boss "Вызов")
-- matchMaking отдаёт лишь инстанс-дефолт; реальная сложность per-boss = hard-бафф «Вызов»
-- на самом боссе (см. mbmDetectObsDifficulty).
do
	MBM_currentZone = L.INSTANCE_OBSERVATORY
	local BOSS = 900
	-- сложный режим: у босса бафф «Вызов»
	__buffsByObj[BOSS] = { [1] = { name = { ws = "Вызов" } } }
	MBM_obsDifficulty = nil
	mbmDetectObsDifficulty(BOSS)
	ok(MBM_obsDifficulty == "HARD", "boss 'Вызов' buff -> HARD override in Observatory")
	ok(mbmDifficulty() == "HARD", "mbmDifficulty() honors per-boss HARD override")

	-- обычный режим: у босса баффов нет -> override не выставлен (фолбэк на matchMaking)
	__buffsByObj[BOSS] = {}
	MBM_obsDifficulty = nil
	mbmDetectObsDifficulty(BOSS)
	ok(MBM_obsDifficulty == nil, "no boss challenge buff -> no HARD override")

	-- вне Обсерватории детект сложность не трогает
	MBM_currentZone = "Raid_16_0"
	MBM_obsDifficulty = nil
	__buffsByObj[BOSS] = { [1] = { name = { ws = "Вызов" } } }
	mbmDetectObsDifficulty(BOSS)
	ok(MBM_obsDifficulty == nil, "difficulty detection is Observatory-only")

	__buffsByObj[BOSS] = nil; MBM_currentZone = "TESTZONE"; MBM_obsDifficulty = nil
end

------------------------------------------------------- boss forecasts and recording
do
	local lines = {}
	common.LogInfo = function(_cat, line) lines[#lines + 1] = line end
	local function countLogged(fragment)
		local count = 0
		for _, line in ipairs(lines) do
			if line:find(fragment, 1, true) then count = count + 1 end
		end
		return count
	end
	local function logged(fragment) return countLogged(fragment) > 0 end
	local mod = ModernBossMod:GetBoss(L.BOSS_BARTOSH)
	local originalHealth, hp = object.GetHealthInfo, 100
	object.GetHealthInfo = function() return { valuePercents = hp } end
	local boss, add = 900, 901
	local event = "EVENT_UNIT_DAMAGE_RECEIVED"
	local update = "EVENT_UNIT_DAMAGE_RECEIVED_UPDATE"
	local castResource = fakeResource("SpellId", 301, "Взрыв Бартоша", {})
	local buffResource = fakeResource("BuffId", 302, "Эффект Бартоша", {})
	local abilityResource = fakeResource("AbilityId", 303)
	local drakeResource = fakeResource("SpellId", 304, "Залп драконида", {})
	local phaseResource = fakeResource("BuffId", 305)
	local drinkResource = fakeResource("SpellId", 306, "Выпивание Искры", {})
	local originalResourceIds = mod.abilityResourceIds
	mod.abilityResourceIds = { spell = { [301] = "blast", [306] = "sparkdrink" }, buff = { [305] = "phase2" } }
	local diff = "Normal"
	local oldEventInfo = matchMaking.GetEventInfo
	__battle = { id = 31 }
	matchMaking.GetEventInfo = function() return { difficultyMode = _G["ENUM_LFGEventDifficulty_" .. diff] } end
	__names[boss], __names[add] = L.BOSS_BARTOSH, Locales.rus.MOBS_CASTERS_BARTOSH.bigvolley
	enableModule(mod)
	if not mod:HasFlag("blast", MBM_C.COUNTDOWN) then mod:ToggleFlag("blast", MBM_C.COUNTDOWN) end
	local function pull() FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = boss, inCombat = true }) end
	local function leave() FIRE("EVENT_OBJECT_COMBAT_STATUS_CHANGED", { objectId = boss, inCombat = false }) end
	local function cast(key, progress, caster, spellId, name)
		caster = caster or boss
		FIRE("EVENT_MOB_ACTION_PROGRESS_START",
			{ id = caster, name = { ws = name or mod.spellNames[key] }, duration = 4000, progress = progress or 0, spellId = spellId })
	end
	local function buff(key, target)
		FIRE("EVENT_OBJECT_BUFF_ADDED",
			{ objectId = target or boss, buffId = 1, buffName = { ws = mod.spellNames[key] } })
	end
	local function forecast(key)
		return liveBars[mod] and liveBars[mod][key .. "\1cd"]
	end
	local function liveCast(key, caster)
		return liveBars[mod] and liveBars[mod][key .. "\1cast:" .. tostring(caster or boss)]
	end

	MBM_handleSlash("rec on")
	PUMP(5001)
	pull()
	ok(PE_ON(event, 42), "damage claim on the avatar during a recorded Bartosh pull")
	ok(PE_EN(update, 42) == 0, "the native update filter inherits the one base personal claim")
	ok(forecast("hound") and forecast("hound").len == 27 and not forecast("blast"), "hound is timed and the opening blast is live")
	ok(forecast("hungry") and forecast("hungry").len == 13, "hungry first forecast")
	cast("hungry")
	ok(not forecast("hungry") and liveCast("hungry"), "hungry cast replaces forecast")
	__names[902] = Locales.rus.MOBS_CASTERS_BARTOSH.proryv
	cast("proryv", nil, 902)
	buff("rec_shadowdance", 902)
	buff("rec_shadowdance", 902)
	PUMP(1000)
	cast("blast")
	buff("blast")
	ok(liveCast("blast") and not forecast("blast"), "first cast opens only the live bar")
	FIRE("EVENT_MOB_ACTION_PROGRESS_FINISH", { id = boss })
	ok(not liveCast("blast") and forecast("hound"), "FINISH ends a live cast but preserves a forecast")
	cast("summon")
	ok(not forecast("hound"), "an early summon removes the forecast")
	PUMP(21500)
	cast("blast", 1000, boss, castResource, "Translated blast")
	ok(not forecast("blast") and liveCast("blast") and liveCast("blast").len == 3, "a translated cast matches its ID and uses the corrected interval")
	FIRE("EVENT_MOB_ACTION_PROGRESS_FINISH", { id = boss })
	cast("blast", nil, boss, fakeResource("SpellId", 307))
	ok(not liveCast("blast"), "a conflicting spell ID rejects a known display name")
	PUMP(19500)
	cast("blast", nil, add)
	ok(not forecast("blast"), "a same-named cast by another mob does not train Bartosh")
	cast("blast")
	local blast = forecast("blast")
	ok(blast and blast.len == 20.5 and blast.text == "~" .. mod.spellNames.blast,
		"two agreeing intervals corrected for event progress show an approximate forecast")
	ok(blast and liveCast("blast") and blast.id ~= liveCast("blast").id, "live and future bars have separate ids")
	PUMP(1000)
	buff("phase2", 42)
	ok(mod.stage == 1 and forecast("blast"), "a phase buff on someone else does not change Bartosh's phase")
	FIRE(event, { targetId = 42, amount = 71, spellId = castResource, sequenceId = 7 })
	FIRE(update, { targetId = 84, sequenceId = 7, sourceId = boss, isFinalEvent = true })
	FIRE(update, { targetId = 42, sequenceId = 7, sourceId = 9998 })
	buff("rec_defeated1")
	ok(mod.stage == 0 and not forecast("blast"), "intermission removes the previous phase forecast")
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = boss, buffId = 1, resourceId = buffResource,
		buffName = { ws = mod.spellNames.phase2 } })
	ok(mod.stage == 0, "a conflicting buff ID rejects a known display name")
	FIRE("EVENT_OBJECT_BUFF_ADDED", { objectId = boss, buffId = 1, resourceId = phaseResource })
	ok(mod.stage == 2 and not forecast("blast"), "the phase buff matches by ID even without a display name")
	cast("blast", 1500)
	ok(not forecast("blast"), "a delayed cast from phase one cannot seed phase two")
	PUMP(1000)
	FIRE(update, { targetId = 42, sequenceId = 7, sourceMasterId = boss, isFinalEvent = true })
	FIRE(update, { targetId = 42, sequenceId = 7, sourceMasterId = boss, isFinalEvent = true })
	PUMP(9000)
	FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = boss, name = { ws = "Translated spark drink" }, duration = 4000 })
	ok(not liveCast("sparkdrink"), "an unknown translated name waits for the resource ID")
	FIRE("EVENT_MOB_ACTION_PROGRESS_START", { id = boss, spellId = drinkResource, duration = 4000 })
	ok(liveCast("sparkdrink"), "a late resource ID dispatches a previously unmatched cast")
	FIRE("EVENT_MOB_ACTION_PROGRESS_FINISH", { id = boss })
	FIRE(event, { targetId = 84, sourceId = boss, amount = 100, ability = { ws = "Incoming elsewhere" } })
	FIRE(event, { targetId = 42, sourceId = 9999, amount = 100, ability = { ws = "Unrelated damage" }, spellId = castResource })
	FIRE(event, { targetId = 42, sourceId = boss, amount = 123, ability = { ws = mod.spellNames.furious }, spellId = castResource, sequenceId = 8 })
	FIRE(update, { targetId = 42, sequenceId = 8, sourceId = boss, isFinalEvent = true })
	FIRE(event, { targetId = 42, amount = 72, ability = { ws = "Expired chain" }, sequenceId = 9 })
	FIRE(event, { targetId = 42, amount = 73, ability = { ws = "Boundary hit" }, sequenceId = 10 })
	cast("bigvolley", nil, add, drakeResource)
	ok(mod._watched[add] and settings.abilityInfo[mod.moduleName].bigvolley.spellResourceId == 304,
		"WatchUnit inside a handler associates the add's first cast with the encounter")
	FIRE(event, { targetId = 42, sourceId = add, amount = 44, ability = { ws = "Damage by an add" }, buffId = buffResource })
	FIRE(event, { targetId = 42, sourceId = 9998, sourceMasterId = boss, amount = 55, abilityId = abilityResource })
	local buffEvent = { objectId = add, casterId = boss, buffId = 9004, resourceId = buffResource, buffName = { ws = mod.spellNames.blast } }
	FIRE("EVENT_OBJECT_BUFF_ADDED", buffEvent)
	invalidBuffs[9004] = true
	FIRE("EVENT_OBJECT_BUFF_REMOVED", buffEvent)
	invalidBuffs[9004] = nil
	PUMP(5000)
	FIRE(update, { targetId = 42, sequenceId = 10, sourceId = boss, isFinalEvent = true })
	PUMP(1)
	FIRE(update, { targetId = 42, sequenceId = 9, sourceId = boss, isFinalEvent = true })
	local oldProgress = unit.GetMobActionProgress
	unit.GetMobActionProgress = function(id)
		if id == boss then return { name = { ws = mod.spellNames.blast }, duration = 4000, progress = 700 } end
	end
	PUMP(3699)
	unit.GetMobActionProgress = oldProgress
	ok(liveCast("blast") and liveCast("blast").len == 3.3 and not forecast("blast"), "a polled cast uses its real start and this phase's samples")
	FIRE("EVENT_MOB_ACTION_PROGRESS_FINISH", { id = boss })
	PUMP(11300)
	cast("blast")
	ok(not forecast("blast"), "one phase-two interval is still insufficient")
	PUMP(12000)
	cast("blast")
	ok(forecast("blast") and forecast("blast").len == 12, "phase two learns a different repeat interval")
	ok(MBM_db.global.timerSamples == nil, "combat samples are saved after the encounter")
	leave()
	ok(not PE_ON(event, 42) and not forecast("sparkdrink") and not liveBars[mod], "wipe releases the claim and bars")
	FIRE("EVENT_SECOND_TIMER")

	ok(countLogged(" B key=rec_shadowdance id=902") == 2 and not PE_ON("EVENT_OBJECT_BUFF_ADDED", 902),
		"record every observed shadow dance and release the add")
	local phases = MBM_db.global.timerSamples[mod.moduleName].NORMAL
	ok(#phases[1].blast.ints == 2 and phases[1].blast.ints[1] == 20.5 and phases[1].blast.ints[2] == 20.5,
		"the live event and its echo are counted once at the corrected time")
	ok(#phases[2].blast.ints == 2 and phases[2].blast.ints[1] == 12 and phases[2].sparkdrink.firsts[1] == 10,
		"phase two stores only its intervals and uses its own first-use anchor")
	ok(logged("REC 21.500 C key=blast id=900") and logged("REC 43.000 S 2 "), "the recorder uses cast start and phase time")
	local blastBuffFields = ' key=blast id=901 on=w dur=0.0 name="' .. mod.spellNames.blast .. '" kind=buff rid=302'
	ok(logged('name="Translated blast" kind=spell rid=301') and
			logged("REC 53.000 B" .. blastBuffFields) and logged("REC 53.000 R" .. blastBuffFields),
		"the recorder includes resources in cast, application and removal records")
	ok(countLogged("REC 53.000 D stage=2 key=blast source=900 target=42 amount=123") == 1 and
		not logged("Incoming elsewhere") and not logged("Unrelated damage"),
		"damage recording filters by both the avatar and the encounter source")
	ok(countLogged("REC 43.000 D stage=1 key=blast source=9998 target=42 amount=71") == 1 and not logged("Expired chain") and logged("Boundary hit"),
		"late source updates restore one row with the original time and phase and ignore expired chains")
	ok(#(_events[event] or {}) == 0 and #(_events[update] or {}) == 0,
		"ending the encounter removes both native handlers")
	ok(logged('name="Damage by an add" kind=buff rid=302') and logged('name="" kind=ability rid=303'),
		"the recorder identifies damage by an add or a boss-owned source even if the ability is unnamed")

	pull()
	PUMP(2000)
	cast("blast")
	blast = forecast("blast")
	ok(blast and blast.len == 20.5, "a confirmed phase-one timer is used on the first cast of a new pull")
	if blast then blast.lastCountSec = 1 end
	PUMP(20000)
	cast("blast")
	ok(liveCast("blast") and not liveCast("blast").countdown, "cast countdown is suppressed when the forecast already spoke")
	settings.bars.learnedTimers = false
	mbmApplySettings()
	ok(not forecast("blast"), "turning off learned timers removes their active bars")
	settings.bars.learnedTimers = true
	buff("phase2")
	PUMP(11000)
	cast("sparkdrink")
	leave()
	FIRE("EVENT_SECOND_TIMER")
	pull()
	ok(not forecast("sparkdrink"), "a phase-two first-use estimate does not start on the pull")
	buff("phase2")
	local first = forecast("sparkdrink")
	ok(first and first.len == 10 and first.text:sub(1, 1) == "~", "two first-use samples start a forecast at phase two")
	PUMP(8000)
	cast("sparkdrink")
	ok(not forecast("sparkdrink"), "an early actual cast clears the first-use forecast")
	mod:Win()
	leave()
	ok(not liveBars[mod] and not PE_ON(event, 42), "victory clears bars and damage claim")

	diff = "Easy"
	PUMP(5001)
	pull()
	cast("blast")
	buff("phase2")
	ok(not forecast("blast") and not forecast("sparkdrink"), "learning is not shared across difficulties")
	MBM_handleSlash("rec off")
	ok(not PE_ON(event, 42), "turning recording off mid-fight releases the damage claim")
	ok(countLogged(" X CUT ") == 1, "stopping the recording flushes an explicit cut")
	leave()
	MBM_handleSlash("timers")
	FIRE("EVENT_SECOND_TIMER")
	ok(logged('TIMERS mod="' .. mod.moduleName .. '" diff=NORMAL stage=2 key=sparkdrink'), "the dump identifies the phase")
	MBM_handleSlash("timers reset")
	ok(MBM_db.global.timerSamples == nil, "reset forgets learned timings")
	setTarget(add)
	MBM_handleSlash("scan on")
	pull()
	local oldProducer = object.GetBuffProducer
	object.GetBuffProducer = function(id)
		assert(id == 9004, "producer lookup must use a live instance ID")
		return { casterId = boss, spellId = castResource }
	end
	cast("blast", nil, boss, castResource)
	FIRE("EVENT_OBJECT_BUFF_ADDED", buffEvent)
	FIRE("EVENT_SECOND_TIMER")
	ok(logged("dur=4.0 rid=301") and logged("rid=302 caster=900 producerKind=spell producerRid=301"),
		"scan shows the IDs of a cast, a buff and its producer")
	object.GetBuffProducer = oldProducer
	MBM_handleSlash("scan off")
	leave()
	setTarget(nil)
	hp = 70
	pull()
	ok(mod.partial and not forecast("hungry") and not forecast("hound"), "late Bartosh has no opening forecasts")
	leave()
	object.GetHealthInfo = originalHealth
	disableModule(mod)
	mod.abilityResourceIds = originalResourceIds
	__battle = nil
	matchMaking.GetEventInfo = oldEventInfo
	common.LogInfo = function() end
end

------------------------------------------------------- 18.0 and legacy LFG difficulty
do
	local old = matchMaking.GetEventInfo
	local info = { difficultyMode = ENUM_LFGEventDifficulty_Easy }
	__battle = { id = 120 }
	matchMaking.GetEventInfo = function() return info end
	mbmResetDifficulty()
	ok(mbmDifficulty() == "EASY", "numeric-only LFG difficulty is supported")
	info = { sysDifficultyMode = "ENUM_LFGEventDifficulty_Hard" }
	FIRE("EVENT_MATCH_MAKING_CURRENT_BATTLE_CHANGED", {})
	ok(mbmDifficulty() == "HARD", "the battle-change event invalidates the cache and legacy difficulty still works")
	matchMaking.GetEventInfo = old
	__battle = nil
end

dofile("tests/encounters.lua")(ok, fakeResource, function(boss, id) return liveBars[boss] and liveBars[boss][id] end, setTarget, _chat)
dofile("tests/raid2612.lua")(ok, bars, liveBars)
dofile("tests/grigoriy.lua")(ok, fakeResource, function(boss, id) return liveBars[boss] and liveBars[boss][id] end)
dofile("tests/raid.lua")(ok)
dofile("tests/consumables.lua")(ok)
print(string.format("\n%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
