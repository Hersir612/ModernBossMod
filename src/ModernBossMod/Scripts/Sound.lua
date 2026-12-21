-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Sound.lua — проигрывание именованных звуков.
-- В Allods звук = Sound2DId из RelatedSounds-группы -> common.CreateSound -> :Play().
-- Группа "MBMSounds" регистрируется в AddonDesc <soundsGroups> (банк mbm.bsb/.bev,
-- собран из BigWigs-исходников через FMOD Designer + AOSoundConverter, см. docs/audio.md).
-- Группа берётся через common.GetAddonRelatedSoundGroup (НЕ ребёнок MainForm).
--
-- Как в стоковом ScriptRelatedSoundsAPI: при выключенном звуке звуковые API не
-- трогаем вовсе (CreateSound там C-логирует «Can't create Sound2D»), а Sound2DLua
-- создаём ОДИН раз на sysName и дальше только перезапускаем — не плодим экземпляр
-- на каждый алерт. Неудачное создание кэшируется как false (лог — раз за сессию).
--------------------------------------------------------------------------------

-- Маппинг логических имён (как зовут модули) на sysName звуков в группе MBMSounds.
-- sysName-ы заданы в Sounds/MBMSounds.(UIRelatedSounds).xdb (события FMOD-проекта mbm).
local SOUND_SYSNAME = {
	warning  = "Alert",
	alarm    = "Alarm",
	info     = "Info",
	onyou    = "Spell_on_you",
	underyou = "Spell_under_you",
	-- countdown1..countdown5 и сами Alarm/Alert/Info/... доступны по имени напрямую.
}

-- Все звуки группы — для прогрева (ресурс начинает грузиться только на CreateSound).
local PRELOAD = {
	"Alarm", "Alert", "Info", "Spell_on_you", "Spell_under_you",
	"countdown1", "countdown2", "countdown3", "countdown4", "countdown5",
}

local soundGroup           -- RelatedSoundsLua
local soundGroupTried       -- ленивая инициализация: пробуем достать группу один раз
local soundCache = {}       -- sysName -> Sound2DLua | false (не создался / нет в группе)

local function ensureGroup()
	if soundGroup == nil and not soundGroupTried then
		soundGroupTried = true
		-- IsSoundEnabled константен в рамках запуска игры; без звука группу не берём
		if not common.IsSoundEnabled or common.IsSoundEnabled() then
			-- optional=true -> nil без ошибки, если группа/банк не подключены
			soundGroup = common.GetAddonRelatedSoundGroup("MBMSounds", true)
		end
	end
	return soundGroup
end

local function getSound(sysName)
	local snd = soundCache[sysName]
	if snd == nil then
		snd = false
		local group = ensureGroup()
		if group and group:HasSound(sysName) then
			local soundId = group:GetSound(sysName)    -- Sound2DId or nil (звук не найден)
			if soundId then
				snd = common.CreateSound(soundId) or false -- Sound2DLua or nil (режим без звука)
			end
		end
		soundCache[sysName] = snd
	end
	return snd
end

--- Создать все звуки группы заранее, чтобы первое срабатывание не ждало подгрузки.
function mbmPreloadSounds()
	for i = 1, #PRELOAD do getSound(PRELOAD[i]) end
end

--- Звуки банка, из которых выбирают на странице «Звуки» (отсчёт — отдельно).
local CHOICES = { "Alarm", "Alert", "Info", "Spell_on_you", "Spell_under_you" }
function mbmSoundList()
	local t = { None = L.OPT_NONE }
	for i = 1, #CHOICES do t[CHOICES[i]] = CHOICES[i] end
	return t
end

-- Логическое имя ("warning" / "alarm" / ...) -> звук банка: своё у способности, затем
-- выбранное на странице «Звуки», затем заводское. Не логическое имя — уже sysName.
local function resolve(name, mod, key)
	local sounds = settings.sounds
	local media = sounds.media
	if media and (media[name] or SOUND_SYSNAME[name]) then
		if mod and key ~= nil and settings.abilitySounds then
			local m = settings.abilitySounds[mod.moduleName]
			local k = m and m[key]
			if k and k[name] then return k[name] end
		end
		return media[name] or SOUND_SYSNAME[name]
	end
	return SOUND_SYSNAME[name] or name
end

--- Проиграть звук по логическому имени ("warning"/"alarm"/"info"/...) или по sysName
--- напрямую ("Alarm"/"countdown3"/...). mod, key — способность, от имени которой
--- играют (у неё может быть свой звук); "None" — тишина.
function mbmPlaySound(name, mod, key)
	if not (settings and settings.enabled and settings.sounds.enabled) then return end
	if not name then return end
	local sysName = resolve(name, mod, key)
	if sysName == "None" then return end
	local snd = getSound(sysName)
	if not snd then return end
	-- Play на играющем звуке ничего не делает — алерт должен прозвучать заново.
	-- immediate = true: оборвать сразу, без затухания под новым запуском.
	if snd:IsPlaying() then snd:Stop(true) end
	snd:Play()
end
