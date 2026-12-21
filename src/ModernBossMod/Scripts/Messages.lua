-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Messages.lua — сообщения-алерты (BigWigs Plugins/Messages.lua) и вспышка.
-- Обычные сообщения идут стопкой до MAX_LINES строк от якоря «messages»: новое
-- встаёт у якоря и сдвигает прежние. Выделенное (флаг EMPHASIZE) — одно, крупное,
-- на своём якоре «messagesEmph». Строка — клон одного шаблона (MessageFrame).
-- Показ displaytime секунд, затем затухание за fadetime. Шрифт, размер, обводка и
-- цвет — format-строкой (Media.lua): CSS-классов на произвольный цвет нет.
--------------------------------------------------------------------------------

local MAX_LINES = 4
local LINE_W    = 700     -- ширина строки (MessageFrame.xdb)

local lines = {}          -- обычные: lines[1..visible] на экране, [1] — у якоря (новейшее)
local visible = 0
local emphLine            -- строка выделенного сообщения (создаётся при первом показе)
local lineDesc
local lineCount = 0

-- Стиль из настроек: пересчитывается в mbmMessagesApply, в бою настройки не читаются.
local ms = { key = "", on = true }

local function refreshStyle()
	local m = settings.messages
	ms.on, ms.icons, ms.up, ms.chat = m.enabled, m.useicons, m.growUpwards, m.chat
	ms.showMs, ms.fadeMs = m.displaytime * 1000, m.fadetime * 1000
	ms.font, ms.size, ms.outline, ms.align = m.fontName, m.fontSize, m.outline, m.align
	ms.efont, ms.esize, ms.eoutline, ms.upper = m.emphFontName, m.emphFontSize, m.emphOutline, m.emphUppercase
	ms.lineH, ms.elineH = m.fontSize + 10, m.emphFontSize + 12
	ms.x, ms.y = mbmAnchorPos("messages")
	ms.ex, ms.ey = mbmAnchorPos("messagesEmph")
	local key = table.concat({ tostring(ms.up), ms.size, ms.esize, ms.x, ms.y, ms.ex, ms.ey }, "|")
	if key == ms.key then return false end
	ms.key = key
	return true
end

local function makeLine()
	if not (wtMainForm and wtMessageFrame) then return nil end
	if not lineDesc then lineDesc = wtMessageFrame:GetWidgetDesc() end
	if not lineDesc then return nil end
	local w = wtMainForm:CreateChildByDesc(lineDesc)
	if not (w and w.IsValid and w:IsValid()) then return nil end
	lineCount = lineCount + 1
	w:SetName("MBMMessage" .. lineCount)
	return {
		widget = w,
		textW = w:GetChildChecked("MessageText", false),
		iconW = w:GetChildChecked("MessageIcon", false),
		shown = false, hideAt = 0, fadeAt = 0,
	}
end

-- поставить строку: центр в (x, y), высота h
local function placeLine(line, x, y, h)
	if line.px == x and line.py == y and line.ph == h then return end
	local p = line.widget:GetPlacementPlain()
	if type(p) ~= "table" then return end
	p.posX, p.posY, p.sizeY = x, y, h
	line.widget:SetPlacementPlain(p)
	line.px, line.py, line.ph = x, y, h
end

-- Иконка стоит слева от текста. Ширину текста движок не отдаёт — оцениваем по числу
-- знаков; для подгонки значка к строке этого хватает.
local function textLeft(text, size, align)
	local n = select(2, string.gsub(text, "[^\128-\191]", ""))
	local est = n * size * 0.55
	if est > LINE_W then est = LINE_W end
	if align == "LEFT" then return -LINE_W / 2 end
	if align == "RIGHT" then return LINE_W / 2 - est end
	return -est / 2
end

local function hideLine(line)
	line.hideAt, line.fadeAt = 0, 0
	if line.shown then
		line.shown = false
		line.widget:Show(false)
	end
end

-- ws — текст для показа (WString), text — он же строкой (для оценки ширины)
local function showLine(line, ws, text, fmt, icon, size, align, nowMs)
	local w = line.widget
	if line.fmt ~= fmt then
		line.fmt = fmt
		line.textW:SetFormat(fmt)
	end
	line.textW:SetVal("text", ws)
	local iconW = line.iconW
	if iconW then
		if icon and ms.icons then
			local isz = size + 6
			local p = iconW:GetPlacementPlain()
			if type(p) == "table" then
				p.posX = math.floor(textLeft(text, size, align) - isz / 2 - 6)
				p.sizeX, p.sizeY = isz, isz
				iconW:SetPlacementPlain(p)
			end
			iconW:SetBackgroundTexture(icon)
			iconW:Show(true)
			line.iconOn = true
		elseif line.iconOn ~= false then
			line.iconOn = false
			iconW:Show(false)
		end
	end
	if line.fading then        -- строку перехватили посреди затухания
		line.fading = false
		if type(w.FinishFadeEffect) == "function" then w:FinishFadeEffect() end
		w:SetFade(1)
	end
	if not line.shown then
		line.shown = true
		w:Show(true)
	end
	line.fadeAt = nowMs + ms.showMs
	line.hideAt = line.fadeAt + ms.fadeMs
end

-- расставить видимые строки стопки от якоря
local function relayout()
	local step = ms.up and -ms.lineH or ms.lineH
	for i = 1, visible do
		placeLine(lines[i], ms.x, ms.y + (i - 1) * step, ms.lineH)
	end
end

--- Применить настройки сообщений (загрузка, правка из меню, смена профиля).
function mbmMessagesApply()
	local changed = refreshStyle()
	mbmAnchorSize("messages", 320, ms.lineH)
	mbmAnchorSize("messagesEmph", 420, ms.elineH)
	if not ms.on then mbmHideMessage() end
	if not changed then return end
	relayout()
	if emphLine and emphLine.shown then placeLine(emphLine, ms.ex, ms.ey, ms.elineH) end
end

--- Показать сообщение. color — имя палитры ("red", "orange", ...) или "rrggbb";
--- emphasize -> выделенный вид на своём якоре.
function mbmMessage(text, color, icon, emphasize)
	if not (settings and settings.enabled and ms.on) then return end
	text = text or ""
	local colors = settings.colors
	local hex = colors[color] or (type(color) == "string" and #color >= 6 and color) or colors.white
	if ms.chat and text ~= "" then chatSay(text) end
	local nowMs = common.GetAbsTimeMs()
	if emphasize then
		if not emphLine then emphLine = makeLine() end
		if not emphLine then return end
		-- регистр меняет движок: строка аддона в игре — cp1251, string.upper её не знает
		local ws = ToWS(text)
		if ms.upper and ws.ToUpper then ws = ws:ToUpper() end
		placeLine(emphLine, ms.ex, ms.ey, ms.elineH)
		showLine(emphLine, ws, text, mbmTextFormat(ms.efont, ms.esize, ms.eoutline, "CENTER", hex),
			nil, ms.esize, "CENTER", nowMs)
	else
		-- строка для нового сообщения: свободная, а если стопка полна — самая старая
		local from = visible < MAX_LINES and visible + 1 or MAX_LINES
		local line = lines[from]
		if not line then
			line = makeLine()
			if not line then return end
			lines[from] = line
		end
		if from > 1 then
			table.remove(lines, from)
			table.insert(lines, 1, line)
		end
		if visible < MAX_LINES then visible = visible + 1 end
		showLine(line, ToWS(text), text, mbmTextFormat(ms.font, ms.size, ms.outline, ms.align, hex),
			icon, ms.size, ms.align, nowMs)
		relayout()
	end
	mbmWakeFrame()   -- затухание и скрытие ведёт тик
end

--- Тестовое сообщение (кнопки страницы «Сообщения», /mbm test).
local testCount = 0
local TEST_COLORS = { "orange", "red", "yellow", "green", "blue", "cyan", "purple", "white" }
function mbmMessagesTest(emphasized)
	testCount = testCount + 1
	mbmMessage(L.TEST_MESSAGE .. " " .. testCount, TEST_COLORS[(testCount - 1) % #TEST_COLORS + 1], nil, emphasized)
end

--- Системный анонс (engage/win/wipe) — то же отображение.
function mbmAnnounce(text, color)
	mbmMessage(text, color)
end

--- Погасить сообщения и вспышку сразу (аддон выключили — тик больше не придёт).
function mbmHideMessage()
	for i = 1, visible do hideLine(lines[i]) end
	visible = 0
	if emphLine then hideLine(emphLine) end
	mbmStopFlash()
end

local function fade(line)
	line.fading = true
	local w = line.widget
	if type(w.PlayFadeEffect) == "function" then
		w:PlayFadeEffect(1, 0, ms.fadeMs, EA_MONOTONOUS_INCREASE, false)
	end
end

--- Рендер: затухание и скрытие по сроку. Зовётся каждый тик из OnFrame.
function mbmRenderMessages(nowMs)
	-- сроки в стопке одинаковые: первой истекает самая дальняя от якоря строка
	while visible > 0 and nowMs >= lines[visible].hideAt do
		hideLine(lines[visible])
		visible = visible - 1
	end
	for i = 1, visible do
		local line = lines[i]
		if not line.fading and nowMs >= line.fadeAt then fade(line) end
	end
	local e = emphLine
	if e and e.shown then
		if nowMs >= e.hideAt then hideLine(e)
		elseif not e.fading and nowMs >= e.fadeAt then fade(e) end
	end
end

--------------------------------------------------------------------------------
-- Flash — полноэкранная вспышка (флаг FLASH). Затухает за FLASH_MS.
--------------------------------------------------------------------------------
local FLASH_MS = 450
local flashStartMs = 0
local FLASH_COLOR = { r = 0.85, g = 0.10, b = 0.10 }  -- база (альфа гасится в рендере)

--- Пыхнуть вспышкой. color — таблица {r,g,b} или nil (по умолчанию красная).
function mbmFlash(color)
	if not (settings and settings.enabled and settings.messages.enabled) then return end
	if not wtFlashFrame then return end
	FLASH_COLOR = (type(color) == "table") and color or FLASH_COLOR
	flashStartMs = common.GetAbsTimeMs()
	wtFlashFrame:SetBackgroundColor({ r = FLASH_COLOR.r, g = FLASH_COLOR.g, b = FLASH_COLOR.b, a = 0.55 })
	wtFlashFrame:Show(true)
	mbmWakeFrame()   -- гасит вспышку тик
end

--- Ждёт ли слой сообщений тика (сообщение на экране или вспышка гаснет).
function mbmMessagesBusy()
	return visible > 0 or (emphLine ~= nil and emphLine.shown) or flashStartMs ~= 0
end

function mbmStopFlash()
	flashStartMs = 0
	if wtFlashFrame then wtFlashFrame:Show(false) end
end

--- Рендер вспышки: линейно гасит альфу до 0, затем прячет. Зовётся из OnFrame.
local flashFade = { r = 0, g = 0, b = 0, a = 0 }   -- одна таблица на все шаги затухания
function mbmRenderFlash(nowMs)
	if flashStartMs == 0 or not wtFlashFrame then return end
	local t = (nowMs - flashStartMs) / FLASH_MS
	if t >= 1 then
		flashStartMs = 0
		wtFlashFrame:Show(false)
	else
		flashFade.r, flashFade.g, flashFade.b = FLASH_COLOR.r, FLASH_COLOR.g, FLASH_COLOR.b
		flashFade.a = 0.55 * (1 - t)
		wtFlashFrame:SetBackgroundColor(flashFade)
	end
end
