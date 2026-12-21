-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Options/Root.lua — сборка дерева настроек и окно /mbm (AceConfigDialog-Allods
-- поверх AceGUI). Дерево регистрируется ФУНКЦИЕЙ и пересобирается на каждом
-- открытии, так что список боссов всегда отражает текущую зону / демо-режим.
--------------------------------------------------------------------------------

local O = MBM_opt

-- Порядок страниц в дереве слева — как в BigWigs (order в pluginOptions).
local PAGE_ORDER = { "general", "bars", "messages", "colors", "sounds", "countdown", "encounter", "raid", "modules" }

function buildMbmOptions()
	local ACH = LibStub("LibAceConfigHelper", true)
	if not ACH then return nil end

	local opts = ACH:Group("ModernBossMod", nil, nil, "tree")
	for i = 1, #PAGE_ORDER do
		local key = PAGE_ORDER[i]
		opts.args[key] = O.pages[key](ACH)
	end

	-- профили (AceDB)
	local AceDBOptions = LibStub("AceDBOptions-3.0", true)
	if MBM_db and AceDBOptions then
		local prof = AceDBOptions:GetOptionsTable(MBM_db, {
			title = L.PROFILE_TITLE, desc = L.PROFILE_DESC, current = L.PROFILE_CURRENT,
			choose = L.PROFILE_CHOOSE, new = L.PROFILE_NEW, new_desc = L.PROFILE_NEW_DESC,
			copy = L.PROFILE_COPY, delete = L.PROFILE_DELETE, delete_confirm = L.PROFILE_DELETE_CONFIRM,
			reset = L.PROFILE_RESET, reset_confirm = L.PROFILE_RESET_CONFIRM,
		})
		prof.order = 99
		opts.args.profiles = prof
	end
	return opts
end

-- Регистрация + AceGUI-хост. Зовётся из ModernBossMod:OnEnable.
function mbmSetupAceConfig()
	local AceConfig = LibStub("AceConfig-3.0", true)
	if not AceConfig then return end
	-- function-app: AceConfigRegistry пересобирает дерево на каждый Open
	AceConfig:RegisterOptionsTable("ModernBossMod", buildMbmOptions)

	-- Дефолт-размер окна (иначе CreateWindow берёт 360×420 — мелкое). Широкое, как
	-- BigWigs: дерево слева + страница справа. Грип позволит ресайз.
	local ACD = LibStub("AceConfigDialog-Allods", true)
	if ACD and ACD.SetDefaultSize then ACD:SetDefaultSize("ModernBossMod", 760, 560) end

	local AceGUI = LibStub("AceGUI-Allods", true)
	local backend = AceGUI and AceGUI.AllodsBackend
	local host = mainForm and mainForm:GetChildUnchecked("AceGUIHost", false)
	if backend and host then
		backend:SetHost(host)
		backend:RegisterReactions()
		mbmApplyAceTheme()
		MBM_aceConfigReady = true
	end
end

-- /mbm diag — включить scroll/nav-диагностику AceGUI/ACD в игровой лог (категория
-- ModernBossMod). Один флаг гейтит и backend `[scroll]`-строки, и acdDiag/DumpPane.
-- Помогает локализовать пустой лист (высота канваса, добавились ли виджеты), не
-- редеплоя код. Возвращает новое состояние.
-- Флаг — upvalue, а не глобал: необъявленный глобал клиент не даёт даже прочитать
-- (conventions.md G.2).
local scrollDiag = false
function mbmToggleScrollDiag()
	local AceGUI = LibStub("AceGUI-Allods", true)
	local backend = AceGUI and AceGUI.AllodsBackend
	if not backend or not backend.SetScrollDiag then return nil end
	scrollDiag = not scrollDiag
	if backend.SetLogCategory then backend:SetLogCategory("ModernBossMod") end
	backend:SetScrollDiag(scrollDiag)
	return scrollDiag
end

--- Открыть окно настроек; false — окно не готово (нет хоста AceGUI).
function mbmOpenAceConfig()
	local ACD = LibStub("AceConfigDialog-Allods", true)
	if MBM_aceConfigReady and ACD then
		ACD:Open("ModernBossMod")
		return true
	end
	return false
end
