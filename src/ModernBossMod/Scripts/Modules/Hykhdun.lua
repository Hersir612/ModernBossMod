--------------------------------------------------------------------------------
-- Modules/Hykhdun.lua — Хыхдун Третий (циклоп, Обсерватория, world-by-mob).
-- Адд: Болотная гидра. Данные из /mbm scan; механики — догадки до боя.
-- Тактика (гайд alloder.pro): 2 фазы, 4 балкона. Летающие бьют «Тёмное око», на земле
-- держат «Ловчих». Во 2 фазе кидают помеченные предметы (под иконкой босса), чтобы
-- циклоп не раскрошил балкон («Неистовство»). «Тёмное око»/«Ловчих» — до-сканить.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_HYKHDUN, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 7
mod:RegisterEnableMob(unpack(Locales.rus.MOBS_HYKHDUN))   -- босс + адд
mod.spellNames = Locales.rus.SN_HYKHDUN

mod.optionHeaders = {
	stomp  = L.HDR_BOSS,
	frenzy = L.HDR_MECHANICS,
}

function mod:GetOptions()
	return {
		{ "stomp",  "CASTBAR" },           -- Нескончаемый топот
		{ "frenzy", "MESSAGE", "EMPHASIZE" }, -- «раскрошит балкон»
		"gems",                            -- 3 стака -> перестаёт топтать
	}
end

function mod:OnBossEnable()
	self:RegisterCast("stomp",  "OnCast")
	self:RegisterBuff("frenzy", "OnBossSignal")
	self:RegisterStack("gems",  "OnStack")
end

function mod:OnEngage() self:Message(nil, "green", L.ENGAGE) end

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

function mod:OnStack(args)
	self:StackMessage("gems", args.objectId, args.stackCount)
end

function mod:OnWin()  end
function mod:OnWipe() end
