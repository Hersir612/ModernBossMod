--------------------------------------------------------------------------------
-- Modules/DiDuser.lua — Семья ди Дусер (Обсерватория, world-by-mob).
-- Энкаунтер из шести: Арманд (главный) + Виго/Кора/Пьер/Тина/Луи ди Дусер.
-- Виго — кастер (Взрыв тени/Кровавый рывок/Упоение тьмой), Кора/Тина — наскоки и
-- «Кровавая ярость/бал», Арманд копит стак «Боль потери». Данные из /mbm scan.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_DIDUSER, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 9
mod:RegisterEnableMob(unpack(Locales.rus.MOBS_DIDUSER))   -- вся семья
mod.spellNames = Locales.rus.SN_DIDUSER
local family = Locales.rus.MOBS_DIDUSER
mod.castMobs = {
	shadowburst = family[2],
	bloodrush = family[2],
	darkjoy = family[2],
	passrush = { [family[3]] = true, [family[5]] = true },
}

mod.buffMobs = { greedygaze = family[1] }

mod.optionHeaders = {
	shadowburst = L.HDR_FAMILY_CASTS,
	bloodrage   = L.HDR_STATES,
	painloss    = L.HDR_ARMAND,
}

function mod:GetOptions()
	return {
		{ "shadowburst", "CASTBAR" },   -- Виго
		{ "bloodrush",   "CASTBAR" },
		{ "darkjoy",     "CASTBAR" },
		{ "passrush",    "CASTBAR" },   -- Кора/Тина
		{ "bloodrage", "MESSAGE", "EMPHASIZE" },  -- ярость
		{ "bloodball", "MESSAGE" },
		"painloss",                     -- стак на Арманде
		"greedygaze",
	}
end

function mod:OnBossEnable()
	self:RegisterBuff("greedygaze", "OnBossSignal")
	self:RegisterCast("shadowburst", "OnCast")
	self:RegisterCast("bloodrush",   "OnCast")
	self:RegisterCast("darkjoy",     "OnCast")
	self:RegisterCast("passrush",    "OnCast")
	self:RegisterBuff("bloodrage",   "OnBossSignal")
	self:RegisterBuff("bloodball",   "OnBossSignal")
	self:RegisterStack("painloss",   "OnStack")
end

function mod:OnEngage() self:Message(nil, "green", L.ENGAGE) end

function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnBossSignal(args)
	if args.key == "greedygaze" then
		if not args.removed then self:Message(args.key, "orange") end
		self:BuffBar(args)
		return
	end
	if args.removed then return end
	self:Message(args.key, "orange")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture) end
end

function mod:OnStack(args)
	self:StackMessage("painloss", args.objectId, args.stackCount)
end

function mod:OnWin()  end
function mod:OnWipe() end
