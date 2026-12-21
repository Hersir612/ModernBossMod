--------------------------------------------------------------------------------
-- Modules/Kanaan.lua — Канаан (Обсерватория, world-by-mob: зона не резолвится).
-- Адды: Авелина, Вурдалак, Охотник на вампиров (их касты — в этом модуле).
-- Тактика (гайд alloder.pro): «близнецы» Канаан+Авелина — одного держит игрок,
-- Авелину танк; 2 фазы (вторая — вращающиеся секторы). «Жертва» = метка Призрачного
-- убийцы. Вампиризм: помеченных НЕ хилить (кормить пленником). Адды-Охотники.
-- Имена — из /mbm scan; точные имена вампиризма/секторов нужно до-сканить.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_KANAAN, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 5
mod:RegisterEnableMob(unpack(Locales.rus.MOBS_KANAAN))   -- босс + адды
mod.spellNames = Locales.rus.SN_KANAAN
mod.castMobs = {
	holyfire = Locales.rus.MOBS_KANAAN[2],
	exorcism = Locales.rus.MOBS_KANAAN[2],
}

mod.optionHeaders = {
	defile    = L.HDR_BOSS_CASTS,
	sacrifice = L.HDR_ON_PLAYERS,
	holyfire  = L.HDR_ADDS,
}

function mod:GetOptions()
	return {
		{ "defile",        "CASTBAR" },
		{ "deathcall",     "CASTBAR", "EMPHASIZE" },
		{ "greedyshadows", "CASTBAR" },
		{ "sacrifice",     "FLASH" },   -- «Призрачный убийца атакует эту цель»
		"anathema",
		"virus",
		{ "holyfire", "CASTBAR" },      -- адд Авелина
		{ "exorcism", "CASTBAR" },
	}
end

function mod:OnBossEnable()
	self:RegisterCast("defile",        "OnCast")
	self:RegisterCast("deathcall",     "OnCast")
	self:RegisterCast("greedyshadows", "OnCast")
	self:RegisterCast("holyfire",      "OnCast")   -- Авелина
	self:RegisterCast("exorcism",      "OnCast")   -- Авелина
	self:RegisterBuff("sacrifice",     "OnPlayerMark")  -- метка Призрачного убийцы
	self:RegisterBuff("anathema",      "OnPlayerMark")
	self:RegisterBuff("virus",         "OnPlayerMark")
end

function mod:OnEngage() self:Message(nil, "green", L.ENGAGE) end

function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnPlayerMark(args)
	if args.removed then return end
	self:TargetMessage(args.key, mbmObjectName(args.objectId), self:Me(args.objectId))
end

function mod:OnWin()  end
function mod:OnWipe() end
