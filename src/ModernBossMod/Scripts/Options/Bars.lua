-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Options/Bars.lua — страница «Полосы» (BigWigs Plugins/Bars.lua, pluginOptions):
-- кнопки якорей и теста над вкладками, вкладки «Общие / Полосы / Выделенные полосы /
-- Точное положение». Не перенесено из BigWigs: monochrome, стили полос (скины WoW),
-- подсказка иконки (полосы прозрачны для мыши), свой якорь-кадр, spell indicators.
--------------------------------------------------------------------------------

local O = MBM_opt

O.pages.bars = function(ACH)
	local get, set = O.dbGetSet("bars")
	local g = ACH:Group(L.OPT_BARS, nil, 2, "tab", get, set)
	local b = settings.bars

	-- опции вне вкладок ACD рисует полосой над ними — как кнопки страницы BigWigs
	g.args.anchors = O.anchorsButton(ACH, 1)
	g.args.testBar = ACH:Execute(L.OPT_TEST_BAR, nil, 2, function() mbmBarsTest() end)

	local general = ACH:Group(L.OPT_GENERAL, nil, 3)
	g.args.general = general
	local a = general.args
	a.fontName  = ACH:Select(L.OPT_FONT, nil, 1, mbmFontList())
	a.outline   = ACH:Select(L.OPT_OUTLINE, nil, 2, O.outlineValues())
	a.header1   = ACH:Header("", 4)
	a.spacing   = ACH:Range(L.OPT_SPACING, nil, 6, { min = 0, max = 20, step = 1 })
	a.fill      = ACH:Toggle(L.OPT_FILL, L.OPT_FILL_DESC, 7)
	a.texture   = ACH:Select(L.OPT_TEXTURE, nil, 8, mbmStatusbarList())
	a.header2   = ACH:Header("", 9)
	a.text      = ACH:Toggle(L.OPT_TEXT, nil, 10)
	a.alignText = ACH:Select(L.OPT_ALIGN_TEXT, nil, 11, O.alignValues())
	a.textSpacer = ACH:Spacer(12, "full")
	a.time      = ACH:Toggle(L.OPT_TIME, nil, 13)
	a.alignTime = ACH:Select(L.OPT_ALIGN_TIME, nil, 14, O.alignValues())
	a.timeSpacer = ACH:Spacer(15, "full")
	a.icon      = ACH:Toggle(L.OPT_ICON, nil, 16)
	a.iconPosition = ACH:Select(L.OPT_ICON_POSITION, nil, 17, { LEFT = L.OPT_LEFT, RIGHT = L.OPT_RIGHT })
	-- таймеры до способностей по интервалам, которые аддон намерил сам (Timers.lua)
	a.learnedHeader = ACH:Header("", 18)
	a.learnedTimers = ACH:Toggle(L.OPT_LEARNED_TIMERS, L.OPT_LEARNED_TIMERS_DESC, 19)
	a.learnedReset  = ACH:Execute(L.OPT_LEARNED_RESET, L.OPT_LEARNED_RESET_DESC, 20, function() mbmTimersReset() end)
	a.resetHeader = ACH:Header("", 23)
	a.resetAll  = O.resetAll(ACH, "bars", 24)

	local normal = ACH:Group(L.OPT_BARS, nil, 4)
	g.args.normal = normal
	a = normal.args
	a.growup   = ACH:Toggle(L.OPT_GROW_UP, nil, 1)
	a.fontSize = ACH:Range(L.OPT_FONT_SIZE, nil, 2, { min = 8, max = 32, step = 1 })
	a.visibleBarLimit = ACH:Range(L.OPT_BAR_LIMIT, nil, 3, { min = 1, max = 30, step = 1 })

	-- что зависит от «Перемещения», сереет: окно перерисовывается только переоткрытием
	local function moveSet(info, v) set(info, v); O.reopen() end
	local emph = ACH:Group(L.OPT_EMPH_BARS, nil, 5)
	g.args.emphasize = emph
	a = emph.args
	a.emphasize        = ACH:Toggle(L.OPT_ENABLE, nil, 1, nil, nil, nil, nil, moveSet)
	a.emphasizeRestart = ACH:Toggle(L.OPT_RESTART, L.OPT_RESTART_DESC, 2)
	a.emphasizeGrowup  = ACH:Toggle(L.OPT_GROW_UP, nil, 3, nil, nil, nil, nil, nil, not b.emphasizeMove)
	a.emphasizeMove    = ACH:Toggle(L.OPT_MOVE, L.OPT_MOVE_DESC, 4, nil, nil, nil, nil, moveSet)
	a.emphasizeMultiplier = ACH:Range(L.OPT_EMPH_MULT, L.OPT_EMPH_MULT_DESC, 5,
		{ min = 1, max = 3, step = 0.01 }, nil, nil, nil, b.emphasizeMove)
	a.emphasizeTime    = ACH:Range(L.OPT_EMPH_AT, nil, 6, { min = 6, max = 60, step = 1 })
	a.fontSizeEmph     = ACH:Range(L.OPT_FONT_SIZE, nil, 7, { min = 8, max = 40, step = 1 })
	a.visibleBarLimitEmph = ACH:Range(L.OPT_BAR_LIMIT, nil, 8, { min = 1, max = 30, step = 1 })

	-- два якоря на одной странице под заголовками (у BigWigs — две под-вкладки)
	local pos = ACH:Group(L.OPT_POSITION, nil, 6)
	g.args.position = pos
	a = pos.args
	a.normalHeader = ACH:Header(L.OPT_BARS, 1)
	O.anchorArgs(ACH, a, "bars", 2)
	a.width  = ACH:Range(L.OPT_WIDTH, nil, 4, { min = 120, max = 550, step = 1 })
	a.height = ACH:Range(L.OPT_HEIGHT, nil, 5, { min = 10, max = 100, step = 1 })
	a.emphHeader = ACH:Header(L.OPT_EMPH_BARS, 20)
	O.anchorArgs(ACH, a, "barsEmph", 21)
	a.expWidth  = ACH:Range(L.OPT_WIDTH, nil, 23, { min = 120, max = 550, step = 1 }, nil, nil, nil, not b.emphasizeMove)
	a.expHeight = ACH:Range(L.OPT_HEIGHT, nil, 24, { min = 10, max = 100, step = 1 }, nil, nil, nil, not b.emphasizeMove)
	return g
end
