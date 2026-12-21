-- SPDX-License-Identifier: GPL-3.0-or-later
-- Sound.lua standalone suite: гейт common.IsSoundEnabled, кэш Sound2DLua на sysName
-- (CreateSound один раз, неудача кэшируется), перезапуск играющего звука, прогрев.
-- harness.lua подменяет mbmPlaySound заглушкой, поэтому Sound.lua гоняется отдельно.
-- Run: scripts/test.sh

local pass, fail = 0, 0
local function ok(cond, msg)
	if cond then pass = pass + 1 else fail = fail + 1; print("FAIL: " .. msg) end
end

local SOUNDS = {
	Alarm = true, Alert = true, Info = true, Spell_on_you = true, Spell_under_you = true,
	countdown1 = true, countdown2 = true, countdown3 = true, countdown4 = true, countdown5 = true,
}

-- Свежий движок + свежая загрузка Sound.lua (upvalue-кэш сбрасывается).
-- opts.enabled — IsSoundEnabled; opts.createFails — CreateSound возвращает nil.
local function load(opts)
	local st = { groupCalls = 0, creates = {}, log = {} }
	local group = {
		HasSound = function(_, n) return SOUNDS[n] == true end,
		GetSound = function(_, n) return { id = n } end,
	}
	common = {
		IsSoundEnabled = function() return opts.enabled end,
		GetAddonRelatedSoundGroup = function(name, optional)
			st.groupCalls = st.groupCalls + 1
			assert(name == "MBMSounds" and optional == true)
			return group
		end,
		CreateSound = function(soundId)
			local n = soundId.id
			st.creates[n] = (st.creates[n] or 0) + 1
			if opts.createFails then return nil end
			local snd = { playing = false }
			function snd:IsPlaying() return self.playing end
			function snd:Stop() st.log[#st.log + 1] = "stop:" .. n; self.playing = false end
			function snd:Play() st.log[#st.log + 1] = "play:" .. n; self.playing = true end
			return snd
		end,
	}
	settings = { enabled = true, sounds = { enabled = true } }
	mbmPlaySound, mbmPreloadSounds = nil, nil
	dofile("src/ModernBossMod/Scripts/Sound.lua")
	return st
end

local function count(t, prefix)
	local c = 0
	for i = 1, #t do if t[i]:sub(1, #prefix) == prefix then c = c + 1 end end
	return c
end

------------------------------------------------ звук выключен в клиенте
do
	local st = load({ enabled = false })
	mbmPreloadSounds()
	mbmPlaySound("warning")
	ok(st.groupCalls == 0, "sound off: sound group never requested")
	ok(next(st.creates) == nil, "sound off: CreateSound never called")
end

------------------------------------------------ один экземпляр на sysName
do
	local st = load({ enabled = true })
	for _ = 1, 5 do mbmPlaySound("warning") end
	ok(st.creates.Alert == 1, "5x warning: CreateSound(Alert) called once")
	ok(count(st.log, "play:Alert") == 5, "5x warning: Play called 5 times")
	ok(count(st.log, "stop:Alert") == 4, "replay of a playing sound restarts it (Stop first)")
	ok(st.log[2] == "stop:Alert" and st.log[3] == "play:Alert", "Stop precedes Play")
	mbmPlaySound("Alert")
	ok(st.creates.Alert == 1, "logical and direct sysName share the cached sound")
	ok(st.groupCalls == 1, "sound group requested once")
end

------------------------------------------------ неудача кэшируется
do
	local st = load({ enabled = true, createFails = true })
	mbmPlaySound("warning")
	mbmPlaySound("warning")
	ok(st.creates.Alert == 1, "failed CreateSound is not retried (logged once per session)")
end

------------------------------------------------ неизвестный звук / настройки
do
	local st = load({ enabled = true })
	mbmPlaySound("nosuch")
	ok(next(st.creates) == nil, "unknown sysName: no CreateSound")
	settings.sounds.enabled = false
	mbmPlaySound("warning")
	ok(next(st.creates) == nil, "soundOn=false: nothing created")
end

------------------------------------------------ выбор звука в настройках
do
	local st = load({ enabled = true })
	local mod = { moduleName = "Boss" }
	settings.sounds.media = { warning = "Info" }
	mbmPlaySound("warning")
	ok(st.creates.Info == 1 and st.creates.Alert == nil, "the Sounds page choice replaces the stock sound")
	mbmPlaySound("alarm")
	ok(st.creates.Alarm == 1, "a name the page left alone keeps its stock sound")
	settings.abilitySounds = { Boss = { smash = { warning = "Spell_on_you" } } }
	mbmPlaySound("warning", mod, "smash")
	ok(st.creates.Spell_on_you == 1, "an ability's own sound wins over the page")
	mbmPlaySound("warning", mod, "other")
	ok(st.creates.Info == 1 and count(st.log, "play:Info") == 2, "another ability still uses the page's choice")
	settings.sounds.media.alarm = "None"
	mbmPlaySound("alarm")
	ok(count(st.log, "play:Alarm") == 1, "None is silence")
	settings.sounds.media, settings.abilitySounds = nil, nil
end

------------------------------------------------ прогрев
do
	local st = load({ enabled = true })
	mbmPreloadSounds()
	local n, allOnce = 0, true
	for name in pairs(SOUNDS) do
		n = n + (st.creates[name] and 1 or 0)
		if st.creates[name] ~= 1 then allOnce = false end
	end
	ok(n == 10 and allOnce, "preload creates all 10 sounds exactly once")
	ok(#st.log == 0, "preload does not play anything")
	mbmPlaySound("countdown3")
	ok(st.creates.countdown3 == 1, "play after preload reuses the preloaded sound")
end

print(string.format("\nsound: %d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
