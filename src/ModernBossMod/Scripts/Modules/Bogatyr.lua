--------------------------------------------------------------------------------
-- Modules/Bogatyr.lua — Механический богатырь (Обсерватория, world-by-mob).
-- Адд: Воздушное копьё. Ключевая механика — РОТАЦИЯ СТИХИЙ: активная стихия (бафф
-- 42с) телеграфит следующую, каст босса соответствует стихии. «Стабилизация» (8м)
-- = энрейдж-подготовка. «Горный ветер» = самохил. Данные из /mbm scan.
-- Тактика (гайд alloder.pro): на каждой стихии выживают через хазард среды (мёрзлые
-- лужи/огненные обломки). Танк копит «Обморожение» (снижает вход. хил); помеченные
-- кайтят ледяной след. Ротация по скану: …вода→огонь→воздух→земля→… (телеграф).
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_BOGATYR, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 8
mod:RegisterEnableMob(unpack(Locales.rus.MOBS_BOGATYR))   -- босс + адд
mod.spellNames = Locales.rus.SN_BOGATYR

mod.optionHeaders = {
	elemfire = L.HDR_ELEMENTS,
	castfire = L.HDR_CASTS,
	heal     = L.HDR_OTHER,
}

function mod:GetOptions()
	return {
		{ "elemfire",  "MESSAGE", "EMPHASIZE" },
		{ "elemair",   "MESSAGE", "EMPHASIZE" },
		{ "elemwater", "MESSAGE", "EMPHASIZE" },
		{ "elemearth", "MESSAGE", "EMPHASIZE" },
		{ "castfire",    "CASTBAR" },
		{ "castcyclone", "CASTBAR" },
		{ "castrumble",  "CASTBAR" },
		"heal",
		{ "stabilize", "MESSAGE", "EMPHASIZE" },   -- 8м: энрейдж-подготовка
	}
end

function mod:OnBossEnable()
	self:RegisterBuff("elemfire",  "OnElement")
	self:RegisterBuff("elemair",   "OnElement")
	self:RegisterBuff("elemwater", "OnElement")
	self:RegisterBuff("elemearth", "OnElement")
	self:RegisterCast("castfire",    "OnCast")
	self:RegisterCast("castcyclone", "OnCast")
	self:RegisterCast("castrumble",  "OnCast")
	self:RegisterBuff("heal",      "OnBossSignal")
	self:RegisterBuff("stabilize", "OnBossSignal")
end

function mod:OnEngage() self:Message(nil, "green", L.ENGAGE) end

-- смена активной стихии (бафф 42с телеграфит следующую): анонс + бар на длительность
function mod:OnElement(args)
	if args.removed then return end
	self:Message(args.key, "yellow")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture, "castbar") end
end

function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnBossSignal(args)
	if args.removed then return end
	self:Message(args.key, "red")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture) end
end

function mod:OnWin()  end
function mod:OnWipe() end
