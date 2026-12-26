-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Anchors.lua — якоря вывода (полосы, выделенные полосы, сообщения, отсчёт, радар,
-- инфо-бокс) и режим их перетаскивания («Показать якоря» в BigWigs).
-- Положение якоря — смещение от ЦЕНТРА экрана в пикселях интерфейса: оно переживает
-- смену разрешения. В настройки (settings.pos[id] = "x;y") идут только сдвинутые.
-- В режиме настройки у каждого якоря есть ручка — клон одного шаблона; тянет её
-- LibDnD, а записывает положение этот файл (своя запись LibDnD пишет секцию конфига
-- сразу и мимо профилей).
--------------------------------------------------------------------------------

local anchors, order = {}, {}
local shown = false
local handleDesc
local handleCount = 0
local HANDLE_COLOR = { r = 0.15, g = 0.45, b = 0.85, a = 0.4 }

local function parse(s)
	if type(s) ~= "string" then return nil end
	local x, y = string.match(s, "^(-?%d+);(-?%d+)$")
	if not x then return nil end
	return tonumber(x), tonumber(y)
end

local function loadPos(a)
	local x, y = parse(settings and settings.pos and settings.pos[a.id])
	a.x, a.y = x or a.defX, y or a.defY
end

local function placeHandle(a)
	local h = a.handle
	if not h then return end
	local p = h:GetPlacementPlain()
	if type(p) ~= "table" then return end
	p.posX, p.posY, p.sizeX, p.sizeY = a.x, a.y, a.w, a.h
	h:SetPlacementPlain(p)
end

--- Завести якорь. onMove(x, y) зовётся при каждой смене положения (и при загрузке).
function mbmAnchorRegister(id, label, defX, defY, w, h, onMove)
	local a = { id = id, label = label, defX = defX, defY = defY, w = w, h = h, onMove = onMove }
	anchors[id] = a
	order[#order + 1] = a
	loadPos(a)
	return a
end

--- Положение якоря: x, y от центра экрана.
function mbmAnchorPos(id)
	local a = anchors[id]
	if not a then return 0, 0 end
	return a.x, a.y
end

--- Размер ручки (она повторяет размер того, что стоит на якоре).
function mbmAnchorSize(id, w, h)
	local a = anchors[id]
	if not a or (a.w == w and a.h == h) then return end
	a.w, a.h = w, h
	placeHandle(a)
end

local function store(a)
	if a.x == a.defX and a.y == a.defY then
		settings.pos[a.id] = nil
	else
		settings.pos[a.id] = a.x .. ";" .. a.y
	end
	saveSettings()
end

--- Поставить якорь (ползунки «Точное положение», перетаскивание ручки).
function mbmAnchorSet(id, x, y)
	local a = anchors[id]
	if not a then return end
	x, y = math.floor(x + 0.5), math.floor(y + 0.5)
	if a.x == x and a.y == y then return end
	a.x, a.y = x, y
	store(a)
	placeHandle(a)
	a.onMove(x, y)
end

function mbmAnchorReset(id)
	local a = anchors[id]
	if a then mbmAnchorSet(id, a.defX, a.defY) end
end

--- Перечитать положения из настроек (загрузка, смена профиля) и расставить всё.
function mbmAnchorsApply()
	for i = 1, #order do
		local a = order[i]
		local ox, oy = a.x, a.y
		loadPos(a)
		if a.applied ~= true or ox ~= a.x or oy ~= a.y then
			a.applied = true
			placeHandle(a)
			a.onMove(a.x, a.y)
		end
	end
end

-- Ручки ------------------------------------------------------------------------

local function makeHandle(a)
	if not (wtMainForm and wtAnchorTemplate) then return nil end
	if not handleDesc then handleDesc = wtAnchorTemplate:GetWidgetDesc() end
	if not handleDesc then return nil end
	local h = wtMainForm:CreateChildByDesc(handleDesc)
	if not (h and h.IsValid and h:IsValid()) then return nil end
	handleCount = handleCount + 1
	h:SetName("MBMAnchor" .. handleCount)
	h:SetBackgroundColor(HANDLE_COLOR)
	local lbl = h:GetChildChecked("AnchorLabel", false)
	if lbl then
		lbl:SetFormat(mbmTextFormat("Allods Fantasy", 12, "OUTLINE", "CENTER", "ffffff"))
		lbl:SetVal("text", ToWS(a.label))
	end
	DnD.Init(h, h, false, true)
	return h
end

-- Ручку отпустили: LibDnD уже поставил её; читаем, куда. Отложено на тик — порядок
-- обработчиков одного события движок не обещает.
local function readHandles()
	for i = 1, #order do
		local a = order[i]
		if a.handle then
			local p = a.handle:GetPlacementPlain()
			if type(p) == "table" and (p.posX ~= a.x or p.posY ~= a.y) then
				mbmAnchorSet(a.id, p.posX, p.posY)
			end
		end
	end
end

function mbmAnchorsShown() return shown end

--- Показать / спрятать ручки якорей.
function mbmAnchorsToggle()
	shown = not shown
	for i = 1, #order do
		local a = order[i]
		if shown and not a.handle then a.handle = makeHandle(a) end
		if a.handle then
			if shown then placeHandle(a) end
			a.handle:Show(shown)
			DnD.Enable(a.handle, shown)
		end
	end
	if shown then
		ModernBossMod:RegisterEvent("EVENT_DND_DROP_ATTEMPT", function()
			ModernBossMod:ScheduleTimer(readHandles, 0.05)
		end)
	else
		ModernBossMod:UnregisterEvent("EVENT_DND_DROP_ATTEMPT")
	end
	return shown
end

-- Реестр ------------------------------------------------------------------------

local function mover(getWidget)
	return function(x, y)
		local w = getWidget()
		if not w then return end
		local p = w:GetPlacementPlain()
		if type(p) ~= "table" then return end
		p.posX, p.posY = x, y
		w:SetPlacementPlain(p)
	end
end

--- Завести все якоря аддона. Умолчания — как в BigWigs (normalPosition / emphPosition
--- плагинов; там Y вверх, здесь вниз). Зовётся из Init после привязки виджетов.
function mbmAnchorsInit()
	local function bars() mbmBarsApply() end
	local function messages() mbmMessagesApply() end
	mbmAnchorRegister("bars",         L.ANCHOR_BARS,          450, -200, 180, 18, bars)
	mbmAnchorRegister("barsEmph",     L.ANCHOR_BARS_EMPH,       0,  100, 260, 22, bars)
	mbmAnchorRegister("messages",     L.ANCHOR_MESSAGES,        0, -290, 320, 30, messages)
	mbmAnchorRegister("messagesEmph", L.ANCHOR_MESSAGES_EMPH,   0,    0, 420, 56, messages)
	mbmAnchorRegister("countdown",    L.ANCHOR_COUNTDOWN,       0, -130,  96, 60, mover(function() return wtCountdownText end))
	mbmAnchorRegister("proximity",    L.ANCHOR_PROXIMITY,    -450, -150, 240, 80, mover(function() return wtProximityFrame end))
	mbmAnchorRegister("infobox",      L.ANCHOR_INFOBOX,      -450,   40, 340, 146, mover(function() return wtInfoBoxFrame end))
	mbmAnchorRegister("consumables", L.CONS_TITLE, 410, 40, 360, 146, mover(function() return MBM_opt.raid.consumablesFrame end))
end
