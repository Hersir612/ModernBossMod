-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Bars.lua — таймер-бары (Bar/CDBar). Clone-pattern: 1 XDB-шаблон -> N клонов.
-- Логика боя зовёт mbmStartBar/mbmStopBar; рендер дренится из OnFrame (mbmRenderBars).
-- Настройки — как у плагина Bars в BigWigs: шрифт, текстура, иконка, выравнивание,
-- два списка (обычные и выделенные) со своими якорями, размерами и пределами.
--------------------------------------------------------------------------------

MBM_activeBars = {}

local barDesc          -- кэш desc шаблона (берём ОДИН раз до первого клона)
local barCloneCount = 0

-- Геометрия в стиле ModernUI AuraBar: квадрат-иконка сбоку + fill-«жёлоб» с отступами.
-- Тёмный фон полосы виден в отступах вокруг fill (верт. 2px заданы в BarFill.xdb).
local BAR_GUTTER = 2    -- зазор иконка ↔ fill
local BAR_PAD    = 2    -- отступ fill от края без иконки
local TEXT_PAD   = 4    -- отступ текста от края / иконки

--------------------------------------------------------------------------------
-- Стиль: всё, что берётся из настроек, собрано в одну таблицу. Пересчитывается
-- только в mbmBarsApply (правка из меню, смена профиля) — в бою настройки не читаются.
--------------------------------------------------------------------------------
local st = { gen = 0, key = "" }

local function refreshStyle()
	local b, c = settings.bars, settings.colors
	st.w, st.h, st.sp = b.width, b.height, b.spacing
	st.up, st.cap = b.growup, b.visibleBarLimit
	st.emphasize = b.emphasize
	st.emphMs = (b.emphasizeTime or 11) * 1000
	st.restart = b.emphasizeRestart
	st.move = b.emphasize and b.emphasizeMove
	if st.move then
		st.ew, st.eh = b.expWidth, b.expHeight
	else
		local m = b.emphasize and b.emphasizeMultiplier or 1
		st.ew, st.eh = math.floor(b.width * m + 0.5), math.floor(b.height * m + 0.5)
	end
	st.eup, st.ecap = b.emphasizeGrowup, b.visibleBarLimitEmph
	st.fill = b.fill
	st.icon, st.iconRight = b.icon, b.iconPosition == "RIGHT"
	st.text, st.time = b.text, b.time
	st.texture = b.texture
	st.fmtText  = mbmTextFormat(b.fontName, b.fontSize, b.outline, b.alignText, c.barText)
	st.fmtTime  = mbmTextFormat(b.fontName, b.fontSize, b.outline, b.alignTime, c.barText)
	st.fmtTextE = mbmTextFormat(b.fontName, b.fontSizeEmph, b.outline, b.alignText, c.barText)
	st.fmtTimeE = mbmTextFormat(b.fontName, b.fontSizeEmph, b.outline, b.alignTime, c.barText)
	st.bg = mbmRGBA(c.barBackground)
	st.ax, st.ay = mbmAnchorPos("bars")
	st.ex, st.ey = mbmAnchorPos("barsEmph")
	local key = table.concat({
		st.w, st.h, st.ew, st.eh, st.sp, tostring(st.up), st.cap, tostring(st.eup), st.ecap,
		tostring(st.emphasize), st.emphMs, tostring(st.restart), tostring(st.move),
		tostring(st.fill), tostring(st.icon), tostring(st.iconRight), tostring(st.text),
		tostring(st.time), st.texture, b.fontName, b.fontSize, b.fontSizeEmph, b.outline,
		b.alignText, b.alignTime, c.barText, c.barBackground, c.barColor, c.barCast,
		c.barCastbar, c.barEmphasized, st.ax, st.ay, st.ex, st.ey,
	}, "|")
	if key == st.key then return false end
	st.key = key
	st.gen = st.gen + 1
	return true
end

local function barSize(r)
	if r.emph then return st.ew, st.eh end
	return st.w, st.h
end

-- отступы fill слева / справа: со стороны иконки — её квадрат и зазор
local function fillPads(r, h)
	local iconPad = h + BAR_GUTTER
	if r.hasIcon then
		if st.iconRight then return BAR_PAD, iconPad end
		return iconPad, BAR_PAD
	end
	return BAR_PAD, BAR_PAD
end

-- Цвет fill. color — имя палитры ("red", "castbar", ...), таблица Color или nil
-- (по типу: перезарядка / каст). Свой цвет способности из меню сильнее всего.
local function fillColor(r)
	local own = mbmAbilityColor(r.module, r.key, r.emph and "barEmphasized" or "bar")
	if own then return mbmRGBA(own) end
	if r.emph then return mbmRGBA(settings.colors.barEmphasized) end
	local color = r.baseColor
	if type(color) == "table" then return color end
	local colors = settings.colors
	if color == "castbar" then return mbmRGBA(colors.barCastbar) end
	if color and colors[color] then return mbmRGBA(colors[color]) end
	return mbmRGBA(r.isCD and colors.barColor or colors.barCast)
end

-- Заливка движком (приём CoolBuffs MobActionPanel): анимируем highPosX fill за
-- остаток времени через PlayMoveEffect — движок сам плавно интерполирует (60 fps),
-- без потиковой работы в OnFrame. FinishMoveEffect снимает прошлую анимацию. Если
-- виджет не отдаёт PlayMoveEffect (headless-стаб) -> r.animated=false и рисуем потиково.
-- Видимая доля: опустошение — остаток времени, заполнение (настройка fill) — прошедшее.
local EASE = EA_MONOTONOUS_INCREASE
local function fillHigh(r, visible)
	local w, h = barSize(r)
	local left, right = fillPads(r, h)
	return right + (w - left - right) * (1 - visible), left
end
local function startFillAnim(r, remMs)
	local fill = r.fill
	if not fill then return end
	if r.animated then fill:FinishMoveEffect() end
	local from = fill:GetPlacementPlain()
	if type(from) ~= "table" then return end
	local frac = remMs / r.fillMs                   -- остаток от того, с чего заливка стартовала
	if frac > 1 then frac = 1 elseif frac < 0 then frac = 0 end
	local left
	from.highPosX, left = fillHigh(r, st.fill and (1 - frac) or frac)
	from.posX = left
	if r.animated and remMs > 0 then
		local to = fill:GetPlacementPlain()
		to.posX, to.highPosX = left, fillHigh(r, st.fill and 1 or 0)
		fill:SetPlacementPlain(from)
		fill:PlayMoveEffect(from, to, remMs, EASE, false)   -- события конца эффекта никто не слушает
	else
		fill:SetPlacementPlain(from)                -- фолбэк: потик дорисует
	end
end

-- Найти запись бара по (module, id) ------------------------------------------
-- id полосы — обычно ключ способности; у таймера «до следующего применения» он свой
-- (см. Timers.lua): ключ способности уже занят полосой каста или длительности баффа.
local function findBar(module, id)
	for i = 1, #MBM_activeBars do
		local r = MBM_activeBars[i]
		if r.module == module and r.id == id then return r, i end
	end
	return nil
end

-- Пул виджетов полос: отработавшая полоса прячется и ждёт следующую вместе со ссылками
-- на своих детей. Раньше каждая полоса была CreateChildByDesc + 4 GetChildChecked на
-- старте и DestroyWidget в конце — в бою это несколько раз в десять секунд.
local barPool = {}   -- { { widget, fill, iconW, textW, timeW, gen, ... }, ... }

local function releaseBar(r)
	local w = r.w
	if not w then return end
	if r.animated and w.fill then w.fill:FinishMoveEffect() end
	w.widget:Show(false)
	barPool[#barPool + 1] = w
	r.w, r.widget, r.fill = nil, nil, nil
end

-- Создать клон бара из шаблона ------------------------------------------------
local function makeBarClone()
	if not wtBarsAnchor or not wtBarTemplate then return nil end
	if not barDesc then
		barDesc = wtBarTemplate:GetWidgetDesc()
		wtBarTemplate:Show(false) -- прячем прототип
	end
	if not barDesc then return nil end
	local clone = wtBarsAnchor:CreateChildByDesc(barDesc)
	if not (clone and clone.IsValid and clone:IsValid()) then return nil end
	barCloneCount = barCloneCount + 1
	clone:SetName("MBMBar" .. barCloneCount)
	return {
		widget = clone,
		fill = clone:GetChildChecked("BarFill", false),
		iconW = clone:GetChildChecked("BarIcon", false),
		textW = clone:GetChildChecked("BarText", false),
		timeW = clone:GetChildChecked("BarTime", false),
	}
end

-- Привести виджеты полосы к стилю. Что уже стоит, помнит сам набор виджетов (w.*),
-- поэтому в движок идём только за изменившимся: полоса из пула при том же стиле
-- не стоит ничего.
local function setPads(tv, left, right)
	local p = tv:GetPlacementPlain()
	if type(p) ~= "table" then return end
	p.posX, p.highPosX = left, right
	tv:SetPlacementPlain(p)
end
local function styleBar(r)
	local w = r.w
	local bw, h = barSize(r)
	if w.bg ~= st.bg then
		w.bg = st.bg
		w.widget:SetBackgroundColor(st.bg)          -- тёмный жёлоб под fill
	end
	if w.texture ~= st.texture and w.fill then
		w.texture = st.texture
		if w.overlay then w.overlay:DestroyWidget(); w.overlay = nil end
		local desc = mbmStatusbarDesc(st.texture)
		if desc then w.overlay = w.fill:CreateChildByDesc(desc) end
	end
	-- иконка: квадрат по высоте полосы у левого или правого края
	local iconKey = (r.hasIcon and (st.iconRight and "R" or "L") or "-") .. h
	if w.iconKey ~= iconKey then
		w.iconKey = iconKey
		if w.iconW and r.hasIcon then
			local p = w.iconW:GetPlacementPlain()
			if type(p) == "table" then
				p.alignX = st.iconRight and WIDGET_ALIGN_HIGH or WIDGET_ALIGN_LOW
				p.posX, p.highPosX, p.sizeX = 0, 0, h
				w.iconW:SetPlacementPlain(p)
			end
		end
		local iconPad = (r.hasIcon and h or 0) + TEXT_PAD
		local left  = (st.iconRight and TEXT_PAD) or iconPad
		local right = (st.iconRight and iconPad) or TEXT_PAD
		if w.textW then setPads(w.textW, left, right) end
		if w.timeW then setPads(w.timeW, left, right) end
	end
	local fmtText = r.emph and st.fmtTextE or st.fmtText
	if w.textW and w.fmtText ~= fmtText then
		w.fmtText = fmtText
		w.textW:SetFormat(fmtText)
		w.label = nil                                -- SetFormat сбросил подставленный текст
	end
	local fmtTime = r.emph and st.fmtTimeE or st.fmtTime
	if w.timeW and w.fmtTime ~= fmtTime then
		w.fmtTime = fmtTime
		w.timeW:SetFormat(fmtTime)
		r.timeKey = nil
	end
	if w.textOn ~= st.text and w.textW then w.textOn = st.text; w.textW:Show(st.text) end
	if w.timeOn ~= st.time and w.timeW then w.timeOn = st.time; w.timeW:Show(st.time) end
	if w.textW and w.label ~= r.label then
		w.label = r.label
		w.textW:SetVal("text", ToWS(r.label))
	end
	if w.fill then w.fill:SetBackgroundColor(fillColor(r)) end
	w.sizeKey = bw .. "x" .. h
end

-- Разложить активные бары от своих якорей; sort по остатку, предел на список ---
-- Обычные полосы идут от якоря «bars», выделенные (если им задан свой якорь) — от
-- «barsEmph»; у каждого списка своё направление и свой предел. Видны первые (с
-- наименьшим остатком, как в BigWigs); остальные тикают, но скрыты, пока не
-- освободится слот. Каждая полоса помнит, куда её поставили в прошлый раз
-- (lx / ly / lw / lh / shown): в движок идём только за теми, у кого что-то изменилось.
local function byExpiry(a, b) return a.expiryMs < b.expiryMs end
local function relayoutBars()
	-- сортировка по времени истечения (раньше истекает — ближе к якорю)
	table.sort(MBM_activeBars, byExpiry)

	local nEdge, eEdge, nCount, eCount = nil, nil, 0, 0
	local pb = mbmPerfB
	for i = 1, #MBM_activeBars do
		local r = MBM_activeBars[i]
		if r.widget then
			local own = r.emph and st.move
			local w, h = barSize(r)
			local over
			if own then eCount = eCount + 1; over = eCount > st.ecap
			else nCount = nCount + 1; over = nCount > st.cap end
			if over then
				if r.shown ~= false then   -- переполнение: скрыть
					r.shown = false
					r.widget:Show(false)
				end
			else
				local x, y, up, edge
				if own then x, y, up, edge = st.ex, st.ey, st.eup, eEdge
				else x, y, up, edge = st.ax, st.ay, st.up, nEdge end
				if edge == nil then edge = -h / 2 end       -- первая полоса стоит ровно на якоре
				local cy = edge + h / 2
				y = up and (y - cy) or (y + cy)
				edge = edge + h + st.sp
				if own then eEdge = edge else nEdge = edge end
				if r.lx ~= x or r.ly ~= y or r.lh ~= h or r.lw ~= w then
					local p = r.widget:GetPlacementPlain()
					if type(p) == "table" then
						p.posX, p.posY = x, y
						p.sizeX, p.sizeY = w, h
						r.widget:SetPlacementPlain(p)
					end
					r.lx, r.ly, r.lh, r.lw = x, y, h, w
					if pb then pb.relayout = pb.relayout + 1 end
				end
				if r.shown ~= true then
					r.shown = true
					r.widget:Show(true)
				end
			end
		end
	end
end

--------------------------------------------------------------------------------
-- Публичные функции (зовёт BossPrototype)
--------------------------------------------------------------------------------

--- Применить настройки полос к живым. Зовётся из mbmApplySettings: при загрузке,
--- после правки из меню и при смене профиля. Без изменений не стоит ничего.
function mbmBarsApply()
	if not refreshStyle() then return end
	mbmAnchorSize("bars", st.w, st.h)
	mbmAnchorSize("barsEmph", st.ew, st.eh)
	if #MBM_activeBars == 0 then return end
	local nowMs = common.GetAbsTimeMs()
	for i = 1, #MBM_activeBars do
		local r = MBM_activeBars[i]
		if r.w then
			r.hasIcon = r.iconTex ~= nil and st.icon
			local iconW = r.w.iconW
			if iconW then
				if r.hasIcon then iconW:SetBackgroundTexture(r.iconTex) end
				iconW:Show(r.hasIcon and true or false)
			end
			styleBar(r)
			startFillAnim(r, r.expiryMs - nowMs)     -- размер и отступы могли смениться
		end
	end
	relayoutBars()
end

--- Запустить/перезапустить бар. module может быть nil (кастомный бар).
-- color — имя палитры ("red"/"castbar"/...) или таблица Color; nil -> по типу.
-- countdown — считать ли вслух и текстом последние секунды.
-- barId — свой идентификатор полосы (nil -> key): две полосы одной способности живут
-- рядом, а цвет, отсчёт и подпись обе берут по key.
function mbmStartBar(module, key, length, text, icon, isCD, color, countdown, barId)
	if not (settings and settings.enabled) then return end
	if not length or length <= 0 then return end

	local nowMs = common.GetAbsTimeMs()
	local id = barId or key
	local r = findBar(module, id)
	if not r then
		local w = table.remove(barPool) or makeBarClone()
		if not w then return end
		r = { module = module, key = key, id = id, w = w, widget = w.widget, fill = w.fill, timeW = w.timeW,
			shown = false }   -- из пула полоса приходит спрятанной; раскладка покажет
		MBM_activeBars[#MBM_activeBars + 1] = r
	end
	r.length   = length
	r.startMs  = nowMs
	r.expiryMs = nowMs + length * 1000
	r.casterId = nil
	r.fillMs   = length * 1000
	r.isCD     = isCD and true or false
	-- флаг COUNTDOWN: отсчёт последних секунд; с какой секунды — общая настройка или
	-- своя у способности
	r.countFrom = countdown and mbmCountdownFrom(module, key) or nil
	r.lastCountSec = nil
	r.baseColor   = color   -- запрошенный цвет (выделение временно перекрашивает)
	-- Выделение — для таймера, который ДОЖИЛ до порога. Полоса, родившаяся короче него
	-- (каст на 2–10 с), выделенной не становится: иначе все касты были бы красными и
	-- крупными, а свой цвет (CASTBAR, цвет модуля) не показался бы никогда.
	r.short = (length * 1000 <= st.emphMs)
	r.emph = false
	r.timeKey = nil   -- текст времени перерисуется на ближайшем тике
	r.label = text or tostring(key)
	r.iconTex = icon
	r.hasIcon = (icon ~= nil) and st.icon
	local iconW = r.w.iconW
	if iconW then
		if r.hasIcon then iconW:SetBackgroundTexture(icon) end
		iconW:Show(r.hasIcon and true or false)
	end
	styleBar(r)
	-- движок анимирует заливку, если виджет это умеет; иначе потиковый фолбэк
	r.animated = (r.fill and type(r.fill.PlayMoveEffect) == "function") and true or false
	startFillAnim(r, r.fillMs)
	relayoutBars()  -- сам решает видимость (предел списка)
	mbmWakeFrame()  -- время на полосе и её конец ведёт тик
	return r
end

--- Тестовая полоса (кнопка страницы «Полосы», /mbm test). Каждое нажатие — новая,
--- случайной длины: видно и раскладку списка, и переход в выделенные.
local testCount = 0
function mbmBarsTest()
	testCount = testCount + 1
	local length = 8 + (testCount * 7) % 22
	mbmStartBar(nil, "__test_bar" .. (testCount % 8), length, L.TEST_BAR .. " " .. testCount, nil, testCount % 2 == 0)
end

--- Тест отсчёта: короткий каст с отсчётом последних секунд.
function mbmCountdownTest()
	mbmStartBar(nil, "__test_count", (settings.countdown.time or 5) + 1, L.TEST_BAR, nil, false, "cast", true)
end

--- Остановить бар (module, id); id полосы модуля — ключ способности.
function mbmStopBar(module, id)
	local r, i = findBar(module, id)
	if r then
		releaseBar(r)
		table.remove(MBM_activeBars, i)
		relayoutBars()
	end
end

--- Остановить все бары модуля (или вообще все, если module == nil).
function mbmStopCastBars(casterId)
	local changed = false
	for i = #MBM_activeBars, 1, -1 do
		local bar = MBM_activeBars[i]
		if bar.casterId == casterId then
			releaseBar(bar)
			table.remove(MBM_activeBars, i)
			changed = true
		end
	end
	if changed then relayoutBars() end
end

function mbmStopAllBars(module)
	local removed = false
	for i = #MBM_activeBars, 1, -1 do
		local r = MBM_activeBars[i]
		if module == nil or r.module == module then
			releaseBar(r)
			table.remove(MBM_activeBars, i)
			removed = true
		end
	end
	if removed then relayoutBars() end
end

--- Рендер: обновить fill + время, удалить истёкшие. Зовётся каждый тик из OnFrame.
-- Ключ текста времени: меняется тогда же, когда меняется сам текст fmtRemainingMs
-- (минуты / секунды / десятые). Тик идёт 10 раз в секунду, а текст «25s» живёт секунду
-- и «3m» — минуту: формат, ToWString и SetVal нужны только на смене ключа.
local floor = math.floor
local function timeKey(ms)
	if ms < 10000 then return floor(ms / 100) end
	if ms < 60000 then return 10000 + floor(ms / 1000 + 0.5) end
	return 100000 + floor(ms / 60000 + 0.5)
end

function mbmRenderBars(nowMs)
	if #MBM_activeBars == 0 then return end
	local changed = false
	local pb = mbmPerfB
	for i = #MBM_activeBars, 1, -1 do
		local r = MBM_activeBars[i]
		local remMs = r.expiryMs - nowMs
		if remMs <= 0 then
			releaseBar(r)
			table.remove(MBM_activeBars, i)
			changed = true
		else
			-- COUNTDOWN: отсчёт последних секунд (раз в секунду): голос и крупная цифра
			if r.countFrom then
				local sec = math.ceil(remMs / 1000)
				if sec >= 1 and sec <= r.countFrom and sec ~= r.lastCountSec then
					r.lastCountSec = sec
					mbmCountdownTick(sec)
				end
			end
			-- ВЫДЕЛЕНИЕ (BigWigs emphasize): таймер подошёл к порогу -> крупнее, другим
			-- цветом, на своём якоре; заливка заново на остаток (emphasizeRestart). Один раз.
			if st.emphasize and not r.emph and not r.short and remMs <= st.emphMs then
				r.emph = true
				if st.restart then r.fillMs = remMs end
				styleBar(r)
				startFillAnim(r, remMs)               -- в новом размере
				changed = true                        -- relayout: размер и якорь
			end
			-- заливку обычно крутит движок (PlayMoveEffect, см. startFillAnim);
			-- потиково дорисовываем ТОЛЬКО фолбэк (когда анимация недоступна).
			if not r.animated and r.fill then
				local p = r.fill:GetPlacementPlain()
				if type(p) == "table" then
					local frac = remMs / r.fillMs
					p.highPosX, p.posX = fillHigh(r, st.fill and (1 - frac) or frac)
					r.fill:SetPlacementPlain(p)
				end
			end
			-- спрятанной за пределом maxBars полосе текст не нужен: покажут — нарисуем
			if r.timeW and r.shown then
				local tk = timeKey(remMs)
				if tk ~= r.timeKey then
					r.timeKey = tk
					r.timeW:SetVal("text", ToWS(fmtRemainingMs(remMs)))
					if pb then pb.barText = pb.barText + 1 end
				end
			end
		end
	end
	if changed then relayoutBars() end
end

