-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Options/Colors.lua — страница «Цвета» (BigWigs Plugins/Colors.lua): палитра
-- сообщений и цвета полос. Сверх BigWigs — белый и раздельные цвета каста и
-- кастбара: MBM отличает каст от перезарядки цветом.
--------------------------------------------------------------------------------

local O = MBM_opt

--- get / set группы цветов поверх таблицы hex-строк. Опция с альфой — hasAlpha.
function O.colorGetSet(read, write)
	return function(info)
		local c = mbmRGBA(read(info[#info]))
		return c.r, c.g, c.b, c.a
	end, function(info, r, g, b, a)
		write(info[#info], mbmHexColor(r, g, b, info.option.hasAlpha and a or nil))
	end
end

O.pages.colors = function(ACH)
	local get, set = O.colorGetSet(
		function(k) return settings.colors[k] end,
		function(k, hex) settings.colors[k] = hex; O.commit() end)
	local g = ACH:Group(L.OPT_COLORS, nil, 4, nil, get, set)

	local a = g.args
	a.messagesHeader = ACH:Header(L.OPT_MESSAGES, 0)
	a.red    = ACH:Color(L.OPT_COLOR_RED, nil, 1)
	a.blue   = ACH:Color(L.OPT_COLOR_BLUE, nil, 2)
	a.orange = ACH:Color(L.OPT_COLOR_ORANGE, nil, 3)
	a.green  = ACH:Color(L.OPT_COLOR_GREEN, nil, 4)
	a.yellow = ACH:Color(L.OPT_COLOR_YELLOW, nil, 5)
	a.cyan   = ACH:Color(L.OPT_COLOR_CYAN, nil, 6)
	a.purple = ACH:Color(L.OPT_COLOR_PURPLE, nil, 7)
	a.white  = ACH:Color(L.OPT_COLOR_WHITE, nil, 8)

	a.barsHeader    = ACH:Header(L.OPT_BARS, 10)
	a.barColor      = ACH:Color(L.OPT_COLOR_BAR, nil, 11, true)
	a.barCast       = ACH:Color(L.OPT_COLOR_BAR_CAST, nil, 12, true)
	a.barCastbar    = ACH:Color(L.OPT_COLOR_BAR_CASTBAR, nil, 13, true)
	a.barEmphasized = ACH:Color(L.OPT_COLOR_BAR_EMPH, nil, 14, true)
	a.barBackground = ACH:Color(L.OPT_COLOR_BAR_BG, nil, 15, true)
	a.barText       = ACH:Color(L.OPT_COLOR_BAR_TEXT, nil, 16)
	a.resetHeader   = ACH:Header("", 20)

	g.args.resetAll = O.resetAll(ACH, "colors", 21)
	return g
end
