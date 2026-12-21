-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Media.lua — шрифты и текстуры полос (LibSharedMedia) и формат текста.
-- Шрифт, размер, обводка, выравнивание и цвет TextView задаются одной format-строкой
-- (SetFormat): CSS-классов на произвольный RGB и размер у движка нет. SetFormat
-- сбрасывает подставленные значения — после него обязателен SetVal.
--------------------------------------------------------------------------------

local LSM = LibStub("LibSharedMedia-3.0", true)

-- обводка BigWigs (NONE / OUTLINE / THICKOUTLINE) -> атрибут outline формата
local OUTLINE = { NONE = 0, OUTLINE = 1, THICKOUTLINE = 2 }

local fmtCache = {}   -- ключ стиля -> WString формата

--- Формат строки. fontName — ключ LibSharedMedia, hex — "rrggbb" (альфа игнорируется).
function mbmTextFormat(fontName, size, outline, align, hex)
	local key = fontName .. "|" .. size .. "|" .. outline .. "|" .. align .. "|" .. hex
	local f = fmtCache[key]
	if not f then
		local extra = ""
		local family = LSM and LSM:Fetch("font", fontName, true)
		if type(family) == "string" and family ~= "" then extra = " fontname='" .. family .. "'" end
		local o = OUTLINE[outline] or 0
		if o > 0 then extra = extra .. " outline='" .. o .. "'" end
		f = ToWS(string.format(
			"<body alignx='%s' shadow='1' fontsize='%d' color='0xff%s'%s><r name='text'/></body>",
			string.lower(align), size, string.sub(hex, 1, 6), extra))
		fmtCache[key] = f
	end
	return f
end

local function listOf(kind)
	local t = {}
	if LSM then
		for _, name in ipairs(LSM:List(kind)) do t[name] = name end
	end
	return t
end

--- Значения выпадающего списка шрифтов / текстур полос: ключ = подпись.
function mbmFontList() return listOf("font") end
function mbmStatusbarList() return listOf("statusbar") end

--- Описание виджета-накладки текстуры полосы (или nil для «None»).
function mbmStatusbarDesc(name)
	if not LSM or name == nil or name == "None" then return nil end
	local AceGUI = LibStub("AceGUI-Allods", true)
	local backend = AceGUI and AceGUI.AllodsBackend
	if not (backend and backend.GetStatusbarDesc) then return nil end
	return backend:GetStatusbarDesc(LSM:Fetch("statusbar", name, true))
end
