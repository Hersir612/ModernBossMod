-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Options/Common.lua — общее для страниц окна настроек (/mbm). Раскладка страниц —
-- как в BigWigs (Options/Options.lua + options-таблицы плагинов): каждая страница
-- лежит в своём файле и регистрирует построитель в MBM_opt.pages, а Root.lua
-- собирает из них дерево на каждом открытии окна.
--------------------------------------------------------------------------------

MBM_opt = { pages = {} }
local O = MBM_opt

--- Правка из меню: пометить настройки изменёнными и применить к живому аддону.
function O.commit()
	saveSettings()
	mbmApplySettings()
end

--- Пересобрать окно. ACD не перерисовывает открытое окно by design, поэтому всё
--- зависимое (серые / скрытые опции, раскрытая способность, подписи кнопок) —
--- через переоткрытие; положение окна и навигация его переживают. Отложено
--- таймером, чтобы не разрушить виджет прямо в его колбэке.
function O.reopen()
	local ACD = LibStub("AceConfigDialog-Allods", true)
	if not (MBM_aceConfigReady and ACD) then return end
	ModernBossMod:ScheduleTimer(function() ACD:Open("ModernBossMod") end, 0)
end

--- get / set группы поверх таблицы настроек подсистемы: опция с ключом `k` читает
--- и пишет settings[name][k] (приём плагинов BigWigs: info[#info]).
function O.dbGetSet(name)
	return function(info)
		return settings[name][info[#info]]
	end, function(info, v)
		settings[name][info[#info]] = v
		O.commit()
	end
end

-- Общие значения выпадающих списков (BigWigs: outline, align).
function O.outlineValues()
	return { NONE = L.OPT_NONE, OUTLINE = L.OPT_THIN, THICKOUTLINE = L.OPT_THICK }
end
function O.alignValues()
	return { LEFT = L.OPT_LEFT, CENTER = L.OPT_CENTER, RIGHT = L.OPT_RIGHT }
end

--- Кнопка «Показать / спрятать якоря» (BigWigs anchorsButton). При показе пускает
--- пробные полосу и сообщение — видно, что именно стоит на якоре.
function O.anchorsButton(ACH, order)
	local name = mbmAnchorsShown() and L.OPT_ANCHORS_HIDE or L.OPT_ANCHORS_SHOW
	return ACH:Execute(name, L.OPT_ANCHORS_DESC, order, function()
		if mbmAnchorsToggle() then
			mbmBarsTest()
			mbmMessagesTest(false)
		end
		O.reopen()   -- подпись кнопки и ползунки положения
	end)
end

--- Пара ползунков положения якоря + сброс (BigWigs «Точное положение»).
function O.anchorArgs(ACH, args, id, order)
	args[id .. "X"] = ACH:Range(L.OPT_POS_X, nil, order, { min = -2048, max = 2048, step = 1 }, nil,
		function() return (mbmAnchorPos(id)) end,
		function(_, v) local _, y = mbmAnchorPos(id); mbmAnchorSet(id, v, y) end)
	args[id .. "Y"] = ACH:Range(L.OPT_POS_Y, nil, order + 1, { min = -1200, max = 1200, step = 1 }, nil,
		function() local _, y = mbmAnchorPos(id); return y end,
		function(_, v) local x = mbmAnchorPos(id); mbmAnchorSet(id, x, v) end)
	args[id .. "Reset"] = ACH:Execute(L.OPT_RESET, nil, order + 8, function()
		mbmAnchorReset(id)
		O.reopen()
	end)
end

--- Кнопка «Сбросить всё» страницы: таблица подсистемы — к умолчаниям.
function O.resetAll(ACH, name, order)
	return ACH:Execute(L.OPT_RESET_ALL, nil, order, function()
		mbmResetSettings(name)
		O.commit()
		O.reopen()
	end, nil, true)
end

-- Боссы по зонам ---------------------------------------------------------------

local function zoneKeyOf(mod) return mod.zoneId or "\3world" end

--- Все модули, сгруппированные по зоне (стабильный порядок; options строим лениво).
function O.zonesSorted()
	local zmap, zorder = {}, {}
	for _, mod in pairs(MBM_bossModules or {}) do
		if not mod.options then mod:BuildOptions() end
		if not mod.isTemplate and type(mod.options) == "table" and #mod.options > 0 then
			local zkey = zoneKeyOf(mod)
			local z = zmap[zkey]
			if not z then z = { zkey = zkey, zoneId = mod.zoneId, mods = {} }; zmap[zkey] = z; zorder[#zorder + 1] = zkey end
			z.mods[#z.mods + 1] = mod
		end
	end
	table.sort(zorder)
	-- боссы в ПОРЯДКЕ ЭНКАУНТЕРА (mod.order), фолбэк — по имени.
	for _, zkey in ipairs(zorder) do
		table.sort(zmap[zkey].mods, function(a, b)
			local oa, ob = a.order or 999, b.order or 999
			if oa ~= ob then return oa < ob end
			return a.moduleName < b.moduleName
		end)
	end
	return zorder, zmap
end

function O.zoneLabel(zoneId)
	if not zoneId then return L.OPT_ZONE_WORLD end
	-- L[missing] возвращает МАРКЕР "?KEY?" (не nil), поэтому просто `or tostring` не
	-- срабатывает. Берём перевод, только если это НЕ маркер; иначе zoneId (для
	-- инстансов он уже читаемое имя).
	local v = L and L["ZONE_" .. zoneId]
	if type(v) == "string" and v:sub(1, 1) ~= "?" then return v end
	return tostring(zoneId)
end

function O.hasBit(mask, flag) return math.floor((mask or 0) / flag) % 2 >= 1 end

function O.flagLabel(fname)
	local s = L["CFG_FLAG_" .. fname]
	return (type(s) == "string" and s:sub(1, 1) ~= "?") and s or fname
end
