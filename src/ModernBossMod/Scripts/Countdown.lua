-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Countdown.lua — отсчёт последних секунд полосы с флагом COUNTDOWN (BigWigs
-- Plugins/Countdown.lua): голос (звуки countdown1..5 банка) и крупная цифра на
-- якоре «countdown». С какой секунды считать — общая настройка или своя у способности.
--------------------------------------------------------------------------------

local cd = { on = true }
local hideAtMs = 0
local shownFmt

--- Применить настройки отсчёта (загрузка, правка из меню, смена профиля).
function mbmCountdownApply()
	local c = settings.countdown
	cd.on = c.textEnabled
	cd.fmt = mbmTextFormat(c.fontName, c.fontSize, c.outline, "CENTER", c.fontColor)
	mbmAnchorSize("countdown", c.fontSize * 2, c.fontSize + 12)
	if wtCountdownText then
		local p = wtCountdownText:GetPlacementPlain()
		if type(p) == "table" and p.sizeY ~= c.fontSize + 12 then
			p.sizeY = c.fontSize + 12
			wtCountdownText:SetPlacementPlain(p)
		end
	end
	if not cd.on then mbmCountdownHide() end
end

--- С какой секунды считать у способности (module, key).
function mbmCountdownFrom(mod, key)
	if mod and key ~= nil then
		local m = settings.abilityCountdown[mod.moduleName]
		local own = m and m[key]
		if own then return own end
	end
	return settings.countdown.time or 5
end

--- Секунда отсчёта: звук и цифра.
function mbmCountdownTick(sec)
	mbmPlaySound("countdown" .. sec)   -- в банке голоса 1..5; остальных секунд он не называет
	if not (cd.on and wtCountdownText) then return end
	if shownFmt ~= cd.fmt then
		shownFmt = cd.fmt
		wtCountdownText:SetFormat(cd.fmt)
	end
	wtCountdownText:SetVal("text", ToWS(tostring(sec)))
	if hideAtMs == 0 then wtCountdownText:Show(true) end
	hideAtMs = common.GetAbsTimeMs() + 1200
	mbmWakeFrame()
end

function mbmCountdownHide()
	if hideAtMs ~= 0 then
		hideAtMs = 0
		if wtCountdownText then wtCountdownText:Show(false) end
	end
end

function mbmCountdownBusy() return hideAtMs ~= 0 end

--- Рендер: убрать цифру через секунду после последней.
function mbmRenderCountdown(nowMs)
	if hideAtMs ~= 0 and nowMs >= hideAtMs then mbmCountdownHide() end
end
