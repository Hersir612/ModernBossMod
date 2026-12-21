--------------------------------------------------------------------------------
-- Modules/Dragon.lua — Великий Дракон (Обсерватория, world-by-mob).
-- Адды-длани: Шуица дракона (левая, наводится — «Поиск цели») и Десница дракона.
-- Каст: Огненное дыхание / Сгусток пламени. «Сигил Вечного Пламени» — стак-механика.
-- Данные из /mbm scan; механики — догадки до боя.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_DRAGON, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 10
mod:RegisterEnableMob(unpack(Locales.rus.MOBS_DRAGON))   -- дракон + длани
mod.spellNames = Locales.rus.SN_DRAGON
mod.castMobs = { furyhit = Locales.rus.MOBS_DRAGON[2] }

mod.optionHeaders = {
	firebreath = L.HDR_CASTS,
	sigil      = L.HDR_MECHANICS,
	furyhit    = L.HDR_HANDS,
}

function mod:GetOptions()
	return {
		{ "firebreath", "CASTBAR", "EMPHASIZE" },
		{ "fireball",   "CASTBAR" },
		"sigil",                     -- стак Вечного Пламени
		{ "furyhit", "CASTBAR" },    -- Шуица
		"seek",                      -- наведение длани на игрока
		"runes",
	}
end

function mod:OnBossEnable()
	self:RegisterCast("firebreath", "OnCast")
	self:RegisterCast("fireball",   "OnCast")
	self:RegisterCast("furyhit",    "OnCast")   -- Шуица
	self:RegisterStack("sigil",     "OnStack")
	self:RegisterStack("seek",      "OnSeek")
	self:RegisterBuff("runes",      "OnBossSignal")
end

function mod:OnEngage() self:Message(nil, "green", L.ENGAGE) end

function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnStack(args)
	self:StackMessage("sigil", args.objectId, args.stackCount)
end

-- «Поиск цели» — длань наводится на игрока: ник цели, на МНЕ — персонально.
function mod:OnSeek(args)
	self:TargetMessage("seek", mbmObjectName(args.objectId), self:Me(args.objectId))
end

function mod:OnBossSignal(args)
	if args.removed then return end
	self:Message(args.key, "orange")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture) end
end

function mod:OnWin()  end
function mod:OnWipe() end
