-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Utils.lua — низкоуровневые хелперы (нет зависимостей от других модулей)
--------------------------------------------------------------------------------

-- WString helpers -------------------------------------------------------------

-- Lua string -> WString
function ToWS(s)
	if type(s) == "userdata" then return s end -- уже WString
	return userMods.ToWString(tostring(s or ""))
end

-- WString -> Lua string (или "")
function FromWS(ws)
	if type(ws) == "string" then return ws end
	local s = userMods.FromWString(ws)
	return s or ""
end

-- Логирование ----------------------------------------------------------------
-- В mods.txt (категория ModernBossMod), активируется LuaLogInfo в DebugGame.
-- ГЕЙТ: пишем ТОЛЬКО при /mbm scan on (MBM_scanMode). Иначе mods.txt флудит служебка
-- (enabled module ×13, zone ->, ENGAGE/WIN/WIPE …) на каждую смену зоны/бой. Диагностика
-- скана сама включает MBM_scanMode перед своими log-строками, так что она не теряется.
-- ОЧЕРЕДЬ: common.Log* из frame handler ЗАПРЕЩЁН движком, а log() достижим из OnFrame
-- (watchdog endEncounterIfBossGone -> Win/Wipe). Поэтому строки копим и сливаем из
-- EVENT_SECOND_TIMER (MBM_FlushScan -> mbmFlushLog) — как scanQueue в EventRouter.
local logQueue = {}
function log(...)
	if not MBM_scanMode then return end
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring((select(i, ...)))
	end
	logQueue[#logQueue + 1] = table.concat(parts, " ")
end

-- Слить очередь в mods.txt. Зовётся из EVENT_SECOND_TIMER (событие, Log* разрешён).
function mbmFlushLog()
	if #logQueue == 0 then return end
	for i = 1, #logQueue do
		common.LogInfo("ModernBossMod", logQueue[i])
	end
	logQueue = {}
end

-- Сообщение в чат "Дополнения" с префиксом [MBM] (всегда видно пользователю).
function chatSay(text, kind)
	userMods.SendSelfChatMessage(ToWS("[MBM] " .. tostring(text)), kind or "notice")
end

-- Deep copy таблицы -----------------------------------------------------------
function deepCopy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do
		c[k] = deepCopy(v)
	end
	return c
end

-- Формат оставшегося времени (мс) -> "30s" / "5m" / "1.5" -------------------
function fmtRemainingMs(ms)
	local s = ms / 1000
	if s >= 60 then
		return string.format("%dm", math.floor(s / 60 + 0.5))
	elseif s >= 10 then
		return string.format("%ds", math.floor(s + 0.5))
	else
		return string.format("%.1f", math.floor(s * 10) / 10)
	end
end
