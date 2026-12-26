--------------------------------------------------------------------------------
-- Modules/Kayradzh.lua — Кайрадж (Обсерватория, world-by-mob).
-- Демон-звуковик: касты Демоническая хватка / Пронзающий звук; «Акустическая
-- волна», «Дисгармония», «Демоническая ярость», «Тантрум» (истерика/энрейдж).
-- Данные из /mbm scan; механики — догадки до боя.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_KAYRADZH, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 12
mod:RegisterEnableMob(unpack(Locales.rus.MOBS_KAYRADZH))
mod.spellNames = Locales.rus.SN_KAYRADZH

mod.buffMobs = { flight = L.BOSS_KAYRADZH }

mod.optionHeaders = {
	grab     = L.HDR_CASTS,
	acoustic = L.HDR_STATES,
}

function mod:GetOptions()
	return {
		{ "grab",   "CASTBAR" },
		{ "pierce", "CASTBAR" },
		{ "acoustic", "MESSAGE" },
		{ "demonrage", "MESSAGE", "EMPHASIZE" },
		"disharmony",
		{ "tantrum", "MESSAGE", "EMPHASIZE" },   -- истерика
		"flight",
	}
end

function mod:OnBossEnable()
	self:RegisterBuff("flight", "OnBossSignal")
	self:RegisterCast("grab",      "OnCast")
	self:RegisterCast("pierce",    "OnCast")
	self:RegisterBuff("acoustic",  "OnBossSignal")
	self:RegisterBuff("demonrage", "OnBossSignal")
	self:RegisterBuff("disharmony","OnBossSignal")
	self:RegisterBuff("tantrum",   "OnBossSignal")
end

function mod:OnEngage() self:Message(nil, "green", L.ENGAGE) end

function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnBossSignal(args)
	if args.key == "flight" then
		if not args.removed then self:Message(args.key, "orange") end
		self:BuffBar(args)
		return
	end
	if args.removed then return end
	local emph = (args.key == "tantrum" or args.key == "demonrage")
	self:Message(args.key, emph and "red" or "orange")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture) end
end

function mod:OnWin()  end
function mod:OnWipe() end
