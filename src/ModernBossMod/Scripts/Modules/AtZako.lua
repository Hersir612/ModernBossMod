--------------------------------------------------------------------------------
-- Modules/AtZako.lua — Ат-Зако (Обсерватория, world-by-mob).
-- Стихийно-кристаллический босс. Сканом пойманы баффы-телеграфы (кастов как
-- отдельных событий нет): «Скоро сделает Разряд» = предупреждение об ударе,
-- «Кристальная ярость» — стак-ярость, «Последняя битва» — вероятно энрейдж.
-- Данные из /mbm scan; механики — догадки до боя.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_ATZAKO, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 11
mod:RegisterEnableMob(unpack(Locales.rus.MOBS_ATZAKO))
mod.spellNames = Locales.rus.SN_ATZAKO

mod.optionHeaders = {
	discharge = L.HDR_MECHANICS,
	thunder   = L.HDR_OTHER,
}

function mod:GetOptions()
	return {
		{ "discharge",   "MESSAGE", "EMPHASIZE" },   -- телеграф Разряда
		"crystalrage",                               -- стак-ярость
		"thunder",
		"fog",
		"gust",
		{ "lastbattle", "MESSAGE", "EMPHASIZE" },     -- энрейдж?
	}
end

function mod:OnBossEnable()
	self:RegisterBuff("discharge",  "OnSignal")
	self:RegisterStack("crystalrage", "OnStack")
	self:RegisterBuff("thunder",    "OnSignal")
	self:RegisterBuff("fog",        "OnSignal")
	self:RegisterBuff("gust",       "OnSignal")
	self:RegisterBuff("lastbattle", "OnSignal")
end

function mod:OnEngage() self:Message(nil, "green", L.ENGAGE) end

function mod:OnSignal(args)
	if args.removed then return end
	local emph = (args.key == "discharge" or args.key == "lastbattle")
	self:Message(args.key, emph and "red" or "orange")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture) end
end

function mod:OnStack(args)
	self:StackMessage("crystalrage", args.objectId, args.stackCount)
end

function mod:OnWin()  end
function mod:OnWipe() end
