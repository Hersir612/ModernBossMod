-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Options/Countdown.lua — страница «Отсчёт» (BigWigs Plugins/Countdown.lua).
-- Выбора голоса нет: в банке аддона один голос.
--------------------------------------------------------------------------------

local O = MBM_opt

O.pages.countdown = function(ACH)
	local get, set = O.dbGetSet("countdown")
	local g = ACH:Group(L.OPT_COUNTDOWN, nil, 6, nil, get, set)
	local a = g.args
	a.heading = ACH:Description(L.OPT_COUNTDOWN_DESC, 1)
	a.time = ACH:Range(L.OPT_COUNTDOWN_AT, nil, 2, { min = 3, max = 10, step = 1 })
	a.test = ACH:Execute(L.OPT_TEST_COUNTDOWN, nil, 3, function() mbmCountdownTest() end)
	a.textHeader  = ACH:Header(L.OPT_COUNTDOWN_TEXT_HEADER, 8)
	a.textEnabled = ACH:Toggle(L.OPT_COUNTDOWN_TEXT, nil, 9, nil, nil, "full")
	a.fontName  = ACH:Select(L.OPT_FONT, nil, 10, mbmFontList())
	a.outline   = ACH:Select(L.OPT_OUTLINE, nil, 11, O.outlineValues())
	local cget, cset = O.colorGetSet(
		function(k) return settings.countdown[k] end,
		function(k, hex) settings.countdown[k] = hex; O.commit() end)
	a.fontColor = ACH:Color(L.OPT_COUNTDOWN_COLOR, nil, 12, nil, nil, cget, cset)
	a.fontSize  = ACH:Range(L.OPT_FONT_SIZE, nil, 13, { min = 20, max = 96, step = 1 })
	a.posHeader = ACH:Header(L.OPT_POSITION, 20)
	O.anchorArgs(ACH, a, "countdown", 21)
	a.resetHeader = ACH:Header("", 40)
	a.resetAll = O.resetAll(ACH, "countdown", 41)
	return g
end
