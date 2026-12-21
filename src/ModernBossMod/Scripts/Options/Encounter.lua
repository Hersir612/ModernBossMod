-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Options/Encounter.lua — страница «Бой»: конец боя (BigWigs Plugins/Victory.lua
-- и Wipe.lua). Полосы возрождения и таймера пулла нет.
--------------------------------------------------------------------------------

local O = MBM_opt

local function soundSelect(ACH, label, order, tbl, field)
	return ACH:Select(label, nil, order, mbmSoundList(), nil, "full",
		function() return settings[tbl][field] end,
		function(_, v)
			settings[tbl][field] = v
			O.commit()
			if v ~= "None" then mbmPlaySound(v) end
		end)
end

O.pages.encounter = function(ACH)
	local g = ACH:Group(L.OPT_ENCOUNTER, nil, 7)
	local a = g.args
	a.victoryHeader = ACH:Header(L.OPT_VICTORY, 1)
	a.victoryDesc   = ACH:Description(L.OPT_VICTORY_DESC, 2)
	a.victorySound  = soundSelect(ACH, L.OPT_VICTORY_SOUND, 3, "victory", "soundName")
	a.victoryMessage = ACH:Toggle(L.OPT_VICTORY_MESSAGE, nil, 4, nil, nil, "full",
		function() return settings.victory.message end,
		function(_, v) settings.victory.message = v; O.commit() end)
	a.wipeHeader = ACH:Header(L.OPT_WIPE, 10)
	a.wipeSound  = soundSelect(ACH, L.OPT_WIPE_SOUND, 11, "wipe", "wipeSound")
	return g
end
