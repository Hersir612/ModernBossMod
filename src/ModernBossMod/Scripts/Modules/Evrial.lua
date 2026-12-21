--------------------------------------------------------------------------------
-- Modules/Evrial.lua — Эвриаль (Обсерватория, world-by-mob).
-- Адды: Сияющий страж, Каменное изваяние, Лунный отблеск.
-- Тактика (гайд alloder.pro): 3 фазы. Танк держит дебафф снижения урона + хазард пола.
-- «Тёмные воды» = дум-метка (нужна защита/спасалка). Стены-препятствия. На 25% приходит
-- Най и чистит дебаффы. «Зов» = чарм. Имена — из /mbm scan; «Звездопад» до-сканить.
--------------------------------------------------------------------------------

local mod = ModernBossMod:NewBoss(L.BOSS_EVRIAL, L.INSTANCE_OBSERVATORY)
if not mod then return end

mod.order = 6
mod:RegisterEnableMob(unpack(Locales.rus.MOBS_EVRIAL))   -- босс + адды
mod.spellNames = Locales.rus.SN_EVRIAL

mod.optionHeaders = {
	touch = L.HDR_BOSS_CASTS,
	call  = L.HDR_ON_PLAYERS,
	chase = L.HDR_ADDS,
}

function mod:GetOptions()
	return {
		{ "touch",     "CASTBAR" },
		"call",                       -- чарм
		"surge",                      -- отбрасывание волной
		{ "darkwater", "FLASH", "EMPHASIZE" },   -- дум 16с
		{ "chase", "MESSAGE" },       -- Сияющий страж разгоняется
		"root",
		"vuln",
	}
end

function mod:OnBossEnable()
	self:RegisterCast("touch", "OnCast")
	self:RegisterBuff("call",      "OnPlayerMark")
	self:RegisterBuff("surge",     "OnPlayerMark")
	self:RegisterBuff("darkwater", "OnPlayerMark")
	self:RegisterBuff("chase",     "OnBossSignal")  -- бафф разгона на адде
	self:RegisterBuff("root",      "OnPlayerMark")
	self:RegisterBuff("vuln",      "OnPlayerMark")
end

function mod:OnEngage() self:Message(nil, "green", L.ENGAGE) end

function mod:OnCast(args)
	self:Message(args.key, "orange")
	self:CastBar(args.key, (args.durationMs or 0) / 1000, nil, args.texture, args.progressMs, args.objectId)
end

function mod:OnBossSignal(args)
	if args.removed then return end
	self:Message(args.key, "orange")
	local secs = (args.durationMs or 0) / 1000
	if secs >= 1 then self:CDBar(args.key, secs, nil, args.texture) end
end

function mod:OnPlayerMark(args)
	if args.removed then return end
	self:TargetMessage(args.key, mbmObjectName(args.objectId), self:Me(args.objectId))
end

function mod:OnWin()  end
function mod:OnWipe() end
