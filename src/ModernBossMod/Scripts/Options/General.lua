-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Options/General.lua — страница «Общие»: то, чего нет на страницах подсистем.
--------------------------------------------------------------------------------

local O = MBM_opt
local ACE_THEME_DEFAULT = "ElvUI"

-- Тема окна настроек -> AceGUI. Дёшево и идемпотентно: повтор текущего ключа
-- библиотека игнорирует. Тема действует на виджеты, созданные ПОСЛЕ вызова, поэтому
-- смена из меню пересобирает окно (O.reopen).
function mbmApplyAceTheme()
	local AceGUI = LibStub("AceGUI-Allods", true)
	if AceGUI and AceGUI.SetTheme then
		AceGUI:SetTheme(settings and settings.aceTheme or ACE_THEME_DEFAULT)
	end
end

local function testProximity()
	if MBM_proximity and MBM_proximity.open then mbmCloseProximity(nil)
	else mbmOpenProximity(nil, "__test", 8, false) end
end

local function testInfoBox()
	if MBM_info.preview then mbmCloseInfo(nil)
	elseif not MBM_inEncounter then mbmRenderTactics(MBM_bossModules[L.BOSS_MIRAH], true) end
end

O.pages.general = function(ACH)
	local g = ACH:Group(L.OPT_GENERAL, nil, 1)
	local function flat(key)
		return function() return settings[key] end,
			function(_, v) settings[key] = v; O.commit() end
	end
	local get, set = flat("enabled")
	g.args.enabled = ACH:Toggle(L.OPT_ADDON_ENABLED, nil, 1, nil, nil, "full", get, set)
	get, set = flat("proximityOn")
	g.args.proximityOn = ACH:Toggle(L.OPT_PROXIMITY, nil, 2, nil, nil, "full", get, set)
	get, set = flat("tickMs")
	g.args.tickMs = ACH:Range(L.OPT_TICK_MS, nil, 3, { min = 50, max = 500, step = 50 }, nil, get, set)
	-- Пересборка окна — следующим тиком: мы внутри колбэка самого выпадающего списка,
	-- а пересборка его уничтожает.
	g.args.aceTheme = ACH:Select(L.OPT_THEME, nil, 4, {
			ElvUI   = L.OPT_THEME_ELVUI,
			Tetra   = L.OPT_THEME_TETRA,
			Classic = L.OPT_THEME_CLASSIC,
		}, nil, nil,
		function() return settings.aceTheme or ACE_THEME_DEFAULT end,
		function(_, v)
			settings.aceTheme = v
			O.commit()
			O.reopen()
		end)

	get, set = flat("showTactics")
	g.args.showTactics = ACH:Toggle(L.OPT_TACTICS, nil, 5, nil, nil, "full", get, set)
	get, set = flat("roleHints")
	g.args.roleHints = ACH:Toggle(L.OPT_ROLE_HINTS, nil, 6, nil, nil, "full", get, set)

	g.args.testHeader   = ACH:Header(L.OPT_TESTS, 10)
	g.args.testFlash    = ACH:Execute(L.OPT_TEST_FLASH, nil, 11, function() mbmFlash() end)
	g.args.testProximity = ACH:Execute(L.OPT_TEST_PROXIMITY, nil, 12, testProximity)
	g.args.testInfoBox  = ACH:Execute(L.OPT_TEST_INFOBOX, nil, 13, testInfoBox)
	return g
end
