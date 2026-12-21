-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Options/Bosses.lua — страница «Боссы»: Зона ▸ Босс ▸ способности (BigWigs
-- Options.lua). ДВА режима страницы босса:
--   • список (expand == nil): на способность — заголовок секции (optionHeaders) +
--     мастер-tristate (имя, ширина 0.85) + кнопка «>>» (0.15), как
--     getDefaultToggleOption;
--   • деталь (expand == этот босс + key): «назад» + мастер + вкладки: СЕТКА флагов
--     чекбоксами относительной ширины 0.33 (≈3 в ряд), как advancedToggles, свои
--     цвета и свои звуки способности.
-- Как BigWigs (buttonClicked -> ReleaseChildren + AddChildren), мы подменяем контент
-- листа, но ACD не перерисовывает окно на лету, поэтому переоткрываем его (навигация
-- переживает Close + Open — вернёмся на того же босса).
--------------------------------------------------------------------------------

local O = MBM_opt
local expand = nil   -- { boss = moduleName, key = ... } раскрытая способность

-- мастер-tristate get/set способности key (всё дефолт = X, ничего = пусто, часть = «-»)
local function masterGetSet(mod, key, dmask)
	return function()
		local m = mod:GetFlags(key)
		if m == 0 then return false end
		if m == dmask then return true end
		return nil
	end, function(_, v) mod:SetFlags(key, v and dmask or 0) end
end

local function addFlagGrid(ACH, mg, mod, key, dmask, ord)
	for _, fname in ipairs(MBM_FLAG_ORDER) do
		local flag = MBM_C[fname]
		if O.hasBit(dmask, flag) then
			ord = ord + 1
			mg.args[tostring(key) .. "_" .. fname] = ACH:Toggle(O.flagLabel(fname), nil, ord, nil, nil, 0.33,
				function() return mod:HasFlag(key, flag) end,
				function(_, v)
					local m, has = mod:GetFlags(key), mod:HasFlag(key, flag)
					if v and not has then mod:SetFlags(key, m + flag)
					elseif not v and has then mod:SetFlags(key, m - flag) end
				end)
		end
	end
	return ord
end

-- Вкладка «Цвета» способности: свой цвет сообщения и полосы поверх того, что просит
-- модуль (BigWigs: та же таблица цветов с arg = {модуль, ключ}). Пока своего цвета
-- нет, показан общий; «Сброс» снимает все переопределения способности.
local COLOR_FALLBACK = { message = "white", bar = "barColor", barEmphasized = "barEmphasized" }
local function colorsTab(ACH, mod, key, dmask)
	local get, set = O.colorGetSet(
		function(slot) return mbmAbilityColor(mod, key, slot) or mbmColorHex(COLOR_FALLBACK[slot]) end,
		function(slot, hex) mbmSetAbilityOverride("abilityColors", mod, key, slot, hex); O.commit() end)
	local g = ACH:Group(L.OPT_COLORS, nil, 21, nil, get, set)
	local hasMsg, hasBar = O.hasBit(dmask, MBM_C.MESSAGE), O.hasBit(dmask, MBM_C.BAR)
	g.args.heading = ACH:Description(L.OPT_ABILITY_COLORS_DESC, 1)
	if hasMsg then g.args.message = ACH:Color(L.OPT_MESSAGES, nil, 2) end
	if hasBar then
		g.args.bar = ACH:Color(L.OPT_BARS, nil, 3, true)
		g.args.barEmphasized = ACH:Color(L.OPT_EMPH_BARS, nil, 4, true)
	end
	g.args.reset = ACH:Execute(L.OPT_RESET, nil, 9, function()
		for slot in pairs(COLOR_FALLBACK) do mbmSetAbilityOverride("abilityColors", mod, key, slot, nil) end
		O.commit()
		O.reopen()
	end)
	return g
end

-- Вкладка «Звук»: свой звук на каждое логическое имя и своя секунда начала отсчёта.
-- Выбор, равный общему, переопределением не становится.
local function setCountdownFrom(mod, key, v)
	local root = settings.abilityCountdown
	local m = root[mod.moduleName]
	if v == settings.countdown.time then v = nil end
	if v == nil then
		if not m then return end
		m[key] = nil
		if next(m) == nil then root[mod.moduleName] = nil end
		return
	end
	if not m then m = {}; root[mod.moduleName] = m end
	m[key] = v
end
local function soundTab(ACH, mod, key, dmask)
	local g = ACH:Group(L.OPT_SOUND, nil, 22)
	local media = settings.sounds.media
	O.soundArgs(ACH, g.args, 0,
		function(name)
			local m = settings.abilitySounds[mod.moduleName]
			local k = m and m[key]
			return k and k[name] or media[name]
		end,
		function(name, v)
			if v == media[name] then v = nil end
			mbmSetAbilityOverride("abilitySounds", mod, key, name, v)
			O.commit()
		end)
	if O.hasBit(dmask, MBM_C.COUNTDOWN) then
		g.args.countdownTime = ACH:Range(L.OPT_COUNTDOWN_AT, nil, 10, { min = 3, max = 10, step = 1 }, nil,
			function() return mbmCountdownFrom(mod, key) end,
			function(_, v) setCountdownFrom(mod, key, v); O.commit() end)
	end
	g.args.reset = ACH:Execute(L.OPT_RESET, nil, 19, function()
		for _, name in ipairs({ "warning", "alarm", "info", "onyou", "underyou" }) do
			mbmSetAbilityOverride("abilitySounds", mod, key, name, nil)
		end
		setCountdownFrom(mod, key, nil)
		O.commit()
		O.reopen()
	end)
	return g
end

-- Расширенный вид способности (BigWigs getAdvancedToggleOption): «назад», мастер и
-- описание над вкладками «Расширенные настройки / Цвета / Звук».
local function fillDetail(ACH, mg, mod, key)
	local dmask, spell = mod:DefaultFlags(key), mod:SpellText(key)
	local mget, mset = masterGetSet(mod, key, dmask)
	local icon, desc = mbmAbilityInfo(mod, key)
	mg.childGroups = "tab"
	mg.args.bw_back   = ACH:Execute(L.OPT_BACK, nil, 1, function() expand = nil; O.reopen() end)
	mg.args.bw_master = ACH:Toggle(spell, desc or spell, 3, true, nil, "full", mget, mset)
	mg.args.bw_master.image = icon
	-- описание способности (BuffEncyclopedia tooltip) — inline, как descStyle BigWigs
	if desc then mg.args.bw_desc = ACH:Description(desc, 4) end
	local flags = ACH:Group(L.OPT_ADVANCED, nil, 20)
	mg.args.bw_flags = flags
	addFlagGrid(ACH, flags, mod, key, dmask, 0)
	if O.hasBit(dmask, MBM_C.MESSAGE) or O.hasBit(dmask, MBM_C.BAR) then
		mg.args.bw_colors = colorsTab(ACH, mod, key, dmask)
	end
	if O.hasBit(dmask, MBM_C.SOUND) or O.hasBit(dmask, MBM_C.COUNTDOWN) then
		mg.args.bw_sound = soundTab(ACH, mod, key, dmask)
	end
end

local function fillList(ACH, mg, mod)
	local headers = mod.optionHeaders or {}
	local ord = 0
	for ki = 1, #(mod.options or {}) do
		local key   = mod.options[ki]
		local dmask = mod:DefaultFlags(key)
		local spell = mod:SpellText(key)
		if headers[key] then
			ord = ord + 1
			mg.args["hdr_" .. tostring(key)] = ACH:Header(headers[key], ord)
		end
		local mget, mset = masterGetSet(mod, key, dmask)
		ord = ord + 1
		local icon, desc = mbmAbilityInfo(mod, key)
		local mnode = ACH:Toggle(spell, desc or spell, ord, true, nil, 0.85, mget, mset)
		mnode.image = icon
		mg.args[tostring(key) .. "_master"] = mnode
		ord = ord + 1
		mg.args[tostring(key) .. "_more"] = ACH:Execute(">>", spell, ord,
			function() expand = { boss = mod.moduleName, key = key }; O.reopen() end,
			nil, nil, 0.15)
	end
end

O.pages.modules = function(ACH)
	-- Дерево: modules(tree) -> зона(tree) -> босс(лист со способностями).
	local g = ACH:Group(L.OPT_BOSSES, nil, 20, "tree")
	local zorder, zmap = O.zonesSorted()
	for zi = 1, #zorder do
		local z = zmap[zorder[zi]]
		local zg = ACH:Group(O.zoneLabel(z.zoneId), nil, zi, "tree")   -- зона = под-нав боссов
		g.args["z" .. zi] = zg
		for bi = 1, #z.mods do
			local mod = z.mods[bi]
			local mg = ACH:Group(mod.moduleName, nil, bi)
			zg.args["b" .. bi] = mg
			if expand and expand.boss == mod.moduleName then
				fillDetail(ACH, mg, mod, expand.key)
			else
				fillList(ACH, mg, mod)
			end
		end
	end
	return g
end
