-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Options/Messages.lua — страница «Сообщения» (BigWigs Plugins/Messages.lua):
-- вкладки «Сообщения / Выделенные сообщения / Точное положение». Не перенесено:
-- monochrome, slug rendering, цвета классов в именах.
--------------------------------------------------------------------------------

local O = MBM_opt

O.pages.messages = function(ACH)
	local get, set = O.dbGetSet("messages")
	local g = ACH:Group(L.OPT_MESSAGES, nil, 3, "tab", get, set)

	g.args.anchors        = O.anchorsButton(ACH, 1)
	g.args.testMessage    = ACH:Execute(L.OPT_TEST_MESSAGE, nil, 2, function() mbmMessagesTest(false) end)
	g.args.testEmphasized = ACH:Execute(L.OPT_TEST_EMPH, nil, 3, function() mbmMessagesTest(true) end)

	local normal = ACH:Group(L.OPT_MESSAGES, nil, 4)
	g.args.normal = normal
	local a = normal.args
	a.enabled     = ACH:Toggle(L.OPT_ENABLE, nil, 0, nil, nil, "full")
	a.fontName    = ACH:Select(L.OPT_FONT, nil, 1, mbmFontList())
	a.outline     = ACH:Select(L.OPT_OUTLINE, nil, 2, O.outlineValues())
	a.fontSize    = ACH:Range(L.OPT_FONT_SIZE, nil, 5, { min = 14, max = 72, step = 1 })
	a.align       = ACH:Select(L.OPT_ALIGN, nil, 6, O.alignValues())
	a.useicons    = ACH:Toggle(L.OPT_USE_ICONS, nil, 7)
	a.growUpwards = ACH:Toggle(L.OPT_GROW_UP, nil, 9)
	a.displaytime = ACH:Range(L.OPT_DISPLAY_TIME, nil, 10, { min = 1, max = 10, step = 0.5 })
	a.fadetime    = ACH:Range(L.OPT_FADE_TIME, nil, 11, { min = 1, max = 10, step = 0.1 })
	a.chat        = ACH:Toggle(L.OPT_CHAT, L.OPT_CHAT_DESC, 13)
	a.resetHeader = ACH:Header("", 14)
	a.resetAll    = O.resetAll(ACH, "messages", 15)

	local emph = ACH:Group(L.OPT_EMPH_MESSAGES, nil, 5)
	g.args.emphasized = emph
	a = emph.args
	a.heading       = ACH:Description(L.OPT_EMPH_MESSAGES_DESC, 1)
	a.emphFontName  = ACH:Select(L.OPT_FONT, nil, 2, mbmFontList())
	a.emphOutline   = ACH:Select(L.OPT_OUTLINE, nil, 3, O.outlineValues())
	a.emphFontSize  = ACH:Range(L.OPT_FONT_SIZE, nil, 4, { min = 20, max = 96, step = 1 })
	a.emphUppercase = ACH:Toggle(L.OPT_UPPERCASE, nil, 6)

	local pos = ACH:Group(L.OPT_POSITION, nil, 6)
	g.args.position = pos
	a = pos.args
	a.normalHeader = ACH:Header(L.OPT_MESSAGES, 1)
	O.anchorArgs(ACH, a, "messages", 2)
	a.emphHeader = ACH:Header(L.OPT_EMPH_MESSAGES, 20)
	O.anchorArgs(ACH, a, "messagesEmph", 21)
	return g
end
