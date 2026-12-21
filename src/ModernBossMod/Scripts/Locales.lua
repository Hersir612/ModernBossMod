-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Locales.lua — инфраструктура локализации (ElvUI-стиль: таблица на язык).
-- L.KEY ленится резолвит активную локаль; фолбэк на eng; ?KEY? как баг-маркер.
--------------------------------------------------------------------------------

Locales = {}

-- Phase 5 (docs/MIGRATION-libace.md): резолюция — AceLocale-3.0. Языковые
-- файлы НЕ меняются (Locales.<lang> = {...}); при первом обращении их таблицы
-- скармливаются AceLocale (eng — default-локаль, язык движка поверх), прокси
-- кэшируется. Непереведённые ключи сохраняют маркер "?KEY?".
local AceLocale = LibStub("AceLocale-3.0")

--- Ключ — игровой идентификатор, а не перевод (см. resolve и tests/locale.lua).
function mbmIsGameIdKey(key)
	return key:find("^BOSS_") ~= nil or key:find("^OBS_") ~= nil or key:find("^INSTANCE_") ~= nil
end

local active = nil
local function resolve()
	local eng = AceLocale:NewLocale("ModernBossMod", "eng", true)
	if eng then
		for k, v in pairs(Locales.eng or {}) do eng[k] = v end
		-- Игровые идентификаторы (имена боссов, инстанса, маркеры сложности) — русские
		-- в любой локали и живут только в rus.lua: это единственный файл, который
		-- cp1251-архив перекодирует, а строка должна совпасть с тем, что отдаёт клиент.
		for k, v in pairs(Locales.rus or {}) do
			if type(v) == "string" and mbmIsGameIdKey(k) then eng[k] = v end
		end
	end
	local lang = common.GetLocalization()
	if lang ~= "eng" and Locales[lang] then
		local loc = AceLocale:NewLocale("ModernBossMod", lang)
		if loc then
			for k, v in pairs(Locales[lang]) do loc[k] = v end
		end
	end
	active = AceLocale:GetLocale("ModernBossMod", true) or {}
end

L = setmetatable({}, {
	__index = function(_, key)
		if active == nil then resolve() end
		---@cast active -nil -- resolve() always sets it, at worst to {}
		local v = active[key]
		-- silent-фолбэк AceLocale возвращает сам ключ — переводим обратно в
		-- видимый баг-маркер "?KEY?"
		if v ~= nil and v ~= key then return v end
		return "?" .. tostring(key) .. "?"
	end,
})
