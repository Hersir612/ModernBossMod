-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- InfoBox.lua — плагин «инфо-таблица» (аналог BigWigs InfoBox).
-- Список строк «слева: справа» (например стаки дебаффа по игрокам, счётчики фаз).
-- Clone-pattern: 1 XDB-шаблон строки -> N клонов, переиспользуются между боями.
-- Модуль зовёт mbmOpenInfo -> mbmSetInfoLine* -> mbmCloseInfo.
--------------------------------------------------------------------------------

MBM_info = { open = false }

local rowWidgets = {}  -- i -> TextView clone
local rowDesc          -- кэш desc шаблона строки
local rowH = 22
local lines = {}
local palette = { danger = "ff7068", action = "ffda63", personal = "71d9ff", heading = "ffffff" }
local function resize(n)
	local h = 36 + n * rowH
	mbmAnchorSize("infobox", 340, h)
	if wtInfoBoxFrame then
		local p = wtInfoBoxFrame:GetPlacementPlain()
		if p and (p.sizeX ~= 340 or p.sizeY ~= h) then
			p.sizeX, p.sizeY = 340, h
			wtInfoBoxFrame:SetPlacementPlain(p)
		end
	end
end

-- Получить (создав при нужде) виджет строки i ---------------------------------
local function ensureRow(i)
	if rowWidgets[i] then return rowWidgets[i] end
	if not wtInfoBoxFrame or not wtInfoBoxRow then return nil end
	if not rowDesc then
		rowDesc = wtInfoBoxRow:GetWidgetDesc()
		wtInfoBoxRow:Show(false) -- прячем прототип
	end
	if not rowDesc then return nil end
	local clone = wtInfoBoxFrame:CreateChildByDesc(rowDesc)
	if not (clone and clone.IsValid and clone:IsValid()) then return nil end
	clone:SetName("MBMInfoRow" .. i)
	local p = clone:GetPlacementPlain()
	if type(p) == "table" then
		p.posY, p.highPosY = 30 + (i - 1) * rowH, 30 + (i - 1) * rowH
		clone:SetPlacementPlain(p)
	end
	rowWidgets[i] = clone
	return clone
end

--------------------------------------------------------------------------------
-- Публичные функции (зовёт BossPrototype)
--------------------------------------------------------------------------------

--- Открыть инфо-бокс с заголовком (text — уже готовая строка/локаль-ключ резолвит модуль).
function mbmOpenInfo(module, title)
	if not (settings and settings.enabled) then return end
	if MBM_info.open and MBM_info.module == module and MBM_info.title == title then return end
	MBM_info.open, MBM_info.title = true, title
	MBM_info.module = module
	if wtInfoBoxTitle then wtInfoBoxTitle:SetVal("text", ToWS(title or "")) end
	if wtInfoBoxFrame then
		-- полупрозрачный тёмный фон (как BG_IDLE у Proximity); иначе EmptyScalingLayer непрозрачен
		wtInfoBoxFrame:SetBackgroundColor({ r = 0.05, g = 0.05, b = 0.05, a = 0.55 })
		wtInfoBoxFrame:Show(true)
	end
end

--- Задать строку i: "left" + (": right"). right может быть nil. color — CSS-класс или nil.
function mbmSetInfoLine(i, left, right, color)
	if not MBM_info.open then return end
	local text = tostring(left or "")
	if right ~= nil then text = text .. ": " .. tostring(right) end
	local old = lines[i]
	if old and old.text == text and old.color == color then return end
	local growing = i > #lines
	lines[i] = { text = text, color = color }
	if growing and not MBM_info.rendering then resize(i) end
	local w = ensureRow(i)
	if not w then return end
	if not old or old.color ~= color then
		if palette[color] then
			w:SetFormat(mbmTextFormat("Allods Fantasy", 13, "NONE", "LEFT", palette[color]))
		else
			w:SetFormat(ToWS([[<body alignx="left" shadow="1" fontsize="13"><rs class="color"><r name="text"/></rs></body>]]))
			w:SetClassVal("color", color or "ColorWhite")
		end
	end
	w:SetVal("text", ToWS(text))
	w:Show(true)
end

--- Скрыть строки начиная с i (когда строк стало меньше).
function mbmClearInfoFrom(i)
	for j = i, #lines do
		lines[j] = nil
		if rowWidgets[j] then rowWidgets[j]:Show(false) end
	end
end

--- Закрыть инфо-бокс. Если module задан — только если он владелец.
function mbmCloseInfo(module)
	if module and MBM_info.module ~= module then return end
	MBM_info.open, MBM_info.module, MBM_info.preview, MBM_info.rows = false, nil, nil, nil
	mbmClearInfoFrom(1)
	if wtInfoBoxFrame then wtInfoBoxFrame:Show(false) end
end

local function renderRole(phase, role, add)
	if not role or not phase[role] then return end
	local titles = { TANK = L.HINT_TANK, HEALER = L.HINT_HEALER, SUPPORT = L.HINT_SUPPORT, DAMAGE = L.HINT_DAMAGE }
	add(titles[role], "personal")
	add(phase[role], "personal")
end

function mbmRenderTactics(mod, preview)
	if not settings.enabled or not mod.tactics or not (preview or mod.engaged) then return end
	local stage = preview and 1 or mod.stage
	local phase = mod.tactics[stage]
	if not phase or not (preview or settings.showTactics) then mbmCloseInfo(mod); return end
	MBM_info.preview, MBM_info.rendering = preview, true
	mbmOpenInfo(mod, phase.title or string.format(L.HINT_PHASE, mod.title, stage))
	local n = 0
	local function add(text, color, value)
		n = n + 1
		mbmSetInfoLine(n, text, value, color or "action")
	end
	if not preview and mod.TacticValues then mod:TacticValues(add) end
	if not mod.hardTactics or mod:Hard() then
		for _, text in ipairs(phase) do add(text) end
		if phase.danger then add(phase.danger, "danger") end
		if settings.roleHints then renderRole(phase, mbmMyRole() or (preview and "TANK"), add) end
	end
	mbmClearInfoFrom(n + 1)
	MBM_info.rendering = nil
	if MBM_info.rows ~= n then resize(n) end
	MBM_info.rows = n
end

function mbmRefreshTactics()
	if MBM_info.preview then mbmRenderTactics(MBM_info.module, true); return end
	for _, mod in ipairs(MBM_enabledModules) do
		if mod.engaged and mod.tactics then mbmRenderTactics(mod) end
	end
end
