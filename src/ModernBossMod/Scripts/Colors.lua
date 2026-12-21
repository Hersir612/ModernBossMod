-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Colors.lua — палитра (BigWigs Plugins/Colors.lua). Цвет хранится строкой
-- "rrggbb" / "rrggbbaa"; для SetBackgroundColor разворачивается в таблицу и
-- кэшируется по строке, так что в бою разбор не повторяется.
--------------------------------------------------------------------------------

local rgbaCache = {}

--- "rrggbb[aa]" -> { r, g, b, a } (0..1). Таблицу не менять: она общая.
function mbmRGBA(hex)
	local c = rgbaCache[hex]
	if not c then
		local r = tonumber(string.sub(hex, 1, 2), 16) or 255
		local g = tonumber(string.sub(hex, 3, 4), 16) or 255
		local b = tonumber(string.sub(hex, 5, 6), 16) or 255
		local a = tonumber(string.sub(hex, 7, 8), 16) or 255
		c = { r = r / 255, g = g / 255, b = b / 255, a = a / 255 }
		rgbaCache[hex] = c
	end
	return c
end

local function byte(v)
	v = math.floor((v or 1) * 255 + 0.5)
	if v < 0 then v = 0 elseif v > 255 then v = 255 end
	return v
end

--- Компоненты 0..1 -> строка. Без a — "rrggbb".
function mbmHexColor(r, g, b, a)
	if a == nil then return string.format("%02x%02x%02x", byte(r), byte(g), byte(b)) end
	return string.format("%02x%02x%02x%02x", byte(r), byte(g), byte(b), byte(a))
end

--- Общий цвет палитры по имени ("red", "barColor", ...).
function mbmColorHex(name)
	local colors = settings.colors
	return colors[name] or colors.white
end

--- Переопределение на способность: slot = "message" / "bar" / "barEmphasized".
--- nil — своего цвета у способности нет.
function mbmAbilityColor(mod, key, slot)
	if not mod or key == nil then return nil end
	local m = settings.abilityColors[mod.moduleName]
	local k = m and m[key]
	return k and k[slot] or nil
end

--- Записать / снять (hex == nil) переопределение; пустые таблицы подрезаются, чтобы
--- в user.cfg не оставалось пустых веток.
function mbmSetAbilityOverride(tableName, mod, key, slot, value)
	local root = settings[tableName]
	local m = root[mod.moduleName]
	if value == nil then
		local k = m and m[key]
		if not k then return end
		k[slot] = nil
		if next(k) == nil then m[key] = nil end
		if next(m) == nil then root[mod.moduleName] = nil end
		return
	end
	if not m then m = {}; root[mod.moduleName] = m end
	local k = m[key]
	if not k then k = {}; m[key] = k end
	k[slot] = value
end
