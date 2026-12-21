-- SPDX-License-Identifier: GPL-3.0-or-later
-- Сторож вендора LibAce: то, что ресинк (sync-into.sh) ломает молча.
--   1. AceGUIHost ссылается только на существующие шаблоны (тема без файла =
--      пустое окно настроек в игре, а не ошибка загрузки);
--   2. дерево XDB одно — Widgets/AceGUI; копии внутри Scripts/Libs/Ace нет;
--   3. пять обрезанных библиотек не вернулись;
--   4. AceGUI не зовёт методы TextView, удалённые клиентом 18.0.
-- Запуск из корня репозитория: luajit tests/libace-vendor.lua
local ADDON = "src/ModernBossMod/"
local fails = 0
local function check(ok, msg)
	if not ok then fails = fails + 1; print("FAIL: " .. msg) end
end
local function exists(path)
	local f = io.open(path, "rb")
	if f then f:close() end
	return f ~= nil
end

local hostPath = ADDON .. "Widgets/AceGUI/AceGUIHost.(WidgetPanel).xdb"
local f = io.open(hostPath, "rb")
check(f ~= nil, "no host template: " .. hostPath)
local refs, themes = 0, {}
if f then
	local text = f:read("*a")
	f:close()
	for href in text:gmatch('href="([^"]+)"') do
		refs = refs + 1
		href = href:gsub("#.*$", "")   -- встроенные элементы: файл#xpointer(/Тип)
		check(exists(ADDON .. "Widgets/AceGUI/" .. href), "host points at a missing file: " .. href)
		local theme = href:match("^Themes/([^/]+)/")
		if theme then themes[theme] = true end
	end
	check(text:find('href="AceGUITooltip.(WidgetPanel).xdb"', 1, true) ~= nil,
		"AceGUITooltip is not a direct child of the host")
end
check(refs > 0, "host template lists no children")
check(themes.ElvUI and themes.Classic, "host lists no ElvUI / Classic templates")

-- каталог открывается как файл только если существует (Linux: fopen каталога на
-- чтение удаётся) — проверяем по заведомому файлу внутри.
check(not exists(ADDON .. "Scripts/Libs/Ace/AceGUI-Allods/Widgets/AceGUIHost.(WidgetPanel).xdb"),
	"second XDB tree is back under Scripts/Libs/Ace/AceGUI-Allods/Widgets")

for _, lib in ipairs({ "AceBucket-3.0", "AceComm-3.0", "AceTab-3.0", "AceHook-3.0", "AceSerializer-3.0" }) do
	check(not exists(ADDON .. "Scripts/Libs/Ace/" .. lib .. "/" .. lib .. ".lua"),
		"trimmed lib is back: " .. lib)
end
check(exists(ADDON .. "Scripts/Libs/Ace/VENDOR.txt"), "VENDOR.txt is missing")

-- Client 18.0 removed TextView:SetMultiline / SetWrapText (and the other text-style
-- setters); the vendored AceGUI must style text through SetTextStyle only. The lint
-- gate does not look into Libs/Ace, so this guard does.
local REMOVED = { "SetMultiline", "SetWrapText", "SetEllipsis", "SetLinespacing", "ShowClippedLine", "ShowClippedSymbol" }
for _, file in ipairs({ "AceGUI-Allods-Backend.lua", "AceGUI-Allods-Widgets.lua", "AceGUI-Allods.lua" }) do
	local fh = io.open(ADDON .. "Scripts/Libs/Ace/AceGUI-Allods/" .. file, "rb")
	check(fh ~= nil, "vendored AceGUI file missing: " .. file)
	if fh then
		local src = fh:read("*a")
		fh:close()
		for _, name in ipairs(REMOVED) do
			check(not src:find(":" .. name .. "(", 1, true), file .. " calls " .. name .. ", removed in client 18.0")
		end
	end
end

if fails > 0 then
	print(("libace-vendor: %d failure(s)"):format(fails))
	os.exit(1)
end
print(("LIBACE VENDOR OK: host lists %d templates, one XDB tree, 5 trimmed libs absent."):format(refs))
