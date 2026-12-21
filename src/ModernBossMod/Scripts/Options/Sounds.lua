-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Options/Sounds.lua — страница «Звуки» (BigWigs Plugins/Sound.lua): какой звук
-- банка играет на каждое логическое имя, которым зовут модули. Выбор сразу
-- проигрывается, как в BigWigs. Новых звуков сверх банка аддона нет.
--------------------------------------------------------------------------------

local O = MBM_opt

--- Опции выбора звука по логическим именам: общие для страницы и для вкладки
--- «Звук» способности (тогда read / write смотрят в её переопределения).
function O.soundArgs(ACH, args, order, read, write)
	local values = mbmSoundList()
	local function add(name, label, n)
		args[name] = ACH:Select(label, nil, order + n, values, nil, "full",
			function() return read(name) end,
			function(_, v)
				write(name, v)
				if v ~= "None" then mbmPlaySound(v) end
			end)
	end
	add("warning", L.OPT_SOUND_WARNING, 1)
	add("alarm", L.OPT_SOUND_ALARM, 2)
	add("info", L.OPT_SOUND_INFO, 3)
	add("onyou", L.OPT_SOUND_ONYOU, 4)
	add("underyou", L.OPT_SOUND_UNDERYOU, 5)
end

O.pages.sounds = function(ACH)
	local get, set = O.dbGetSet("sounds")
	local g = ACH:Group(L.OPT_SOUNDS, nil, 5, nil, get, set)
	g.args.enabled = ACH:Toggle(L.OPT_ENABLE, nil, 1, nil, nil, "full")
	g.args.heading = ACH:Description(L.OPT_SOUNDS_DESC, 2)
	O.soundArgs(ACH, g.args, 2,
		function(name) return settings.sounds.media[name] end,
		function(name, v) settings.sounds.media[name] = v; O.commit() end)
	g.args.resetHeader = ACH:Header("", 20)
	g.args.resetAll = O.resetAll(ACH, "sounds", 21)
	return g
end
