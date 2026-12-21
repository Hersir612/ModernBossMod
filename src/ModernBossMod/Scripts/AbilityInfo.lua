-- SPDX-License-Identifier: GPL-3.0-or-later
-- Encounter resources and fallback text for the ability options.

local cache = {}
local saveAtMs
local SAVE_INTERVAL_MS = 10000
local kinds = { "spell", "buff" }
local fields = {
	spell = { id = "spellResourceId", desc = "spellDesc", apiType = "SpellId" },
	buff  = { id = "buffResourceId", desc = "buffDesc", apiType = "BuffId" },
}

function mbmResetAbilityCache()
	cache = {}
end

-- Batch discoveries during combat. Queue an AceDB write on the next timer after combat.
function mbmFlushAbilityInfo()
	if saveAtMs and (not MBM_inEncounter or common.GetAbsTimeMs() >= saveAtMs) then
		saveAtMs = nil
		saveSettings()
	end
end

function mbmFlushAbilityOnAddonState(_event, params)
	if saveAtMs and params and (params.state == ADDON_STATE_UNLOADING or params.state == ADDON_STATE_RELOADING)
		and params.name == common.GetAddonSysName() then
		saveAtMs = nil
		MBM_db:Save()
	end
end

local function validResourceId(id)
	return type(id) == "number" and id > 0 and id <= 2147483647 and id % 1 == 0
end

function mbmAbilityResourceId(resource)
	if resource and common.GetIntIdFromResource then
		local id = common.GetIntIdFromResource(resource)
		if validResourceId(id) then return id end
	end
	return nil
end

function mbmSourceResource(source)
	if source.spellId then return "spell", source.spellId end
	if source.buffId then return "buff", source.buffId end
	if source.abilityId then return "ability", source.abilityId end
	if source.mapModifierId then return "map_modifier", source.mapModifierId end
	return "none", nil
end

function mbmPlainAbilityDescription(text)
	if not text then return nil end
	if apitype(text) == "ValuedText" then text = text:ToWString() end
	if not text then return nil end
	local desc = FromWS(text):gsub("<[^>]+>", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if desc ~= "" then return desc end
	return nil
end

local function readAbility(kind, resource, texture, instanceId)
	if kind == "spell" then
		local info = spellLib.GetDescription(resource)
		return { texture = texture or spellLib.GetIcon(resource), desc = mbmPlainAbilityDescription(info and info.description) }
	end
	local tipId = resource or instanceId
	local info = tipId and object.GetBuffTooltipInfo(tipId)
	texture = texture or (info and info.texture)
	if not texture and resource then
		local buff = object.GetBuffInfo(resource)
		texture = buff and buff.texture
	end
	return { texture = texture, desc = mbmPlainAbilityDescription(info and info.description) }
end

local function cachedAbility(mod, key, create)
	local boss = cache[mod.moduleName]
	if not create then return boss and boss[key] end
	if not boss then boss = {}; cache[mod.moduleName] = boss end
	if not boss[key] then boss[key] = {} end
	return boss[key]
end

local function savedAbility(mod, key)
	local boss = settings and settings.abilityInfo and settings.abilityInfo[mod.moduleName]
	return boss and boss[key]
end

function mbmAbilityObserved(mod, key, kind, resource)
	local entries = cachedAbility(mod, key, false)
	local card = entries and entries[kind]
	return card and card.observed and (card.hasResource or not resource)
end

function mbmCacheAbility(mod, key, kind, resource, texture, instanceId)
	if not settings or mbmAbilityObserved(mod, key, kind, resource) then return end
	local entry = cachedAbility(mod, key, true)
	local card = readAbility(kind, resource, texture, instanceId)
	card.observed = true
	card.hasResource = resource ~= nil
	entry[kind] = card

	local id = mbmAbilityResourceId(resource)
	if not (id or card.desc) then return end
	local f = fields[kind]
	local saved = savedAbility(mod, key)
	if not saved then
		settings.abilityInfo = settings.abilityInfo or {}
		local all = settings.abilityInfo
		local boss = all[mod.moduleName]
		if not boss then boss = {}; all[mod.moduleName] = boss end
		saved = {}
		boss[key] = saved
	end
	local previousId, previousDesc = saved[f.id], saved[f.desc]
	if id then
		saved[f.id] = id
		if card.desc or (previousId and id ~= previousId) then saved[f.desc] = card.desc end
	elseif not previousId and card.desc then
		saved[f.desc] = card.desc
	end
	if not saveAtMs and (saved[f.id] ~= previousId or saved[f.desc] ~= previousDesc) then
		saveAtMs = common.GetAbsTimeMs() + SAVE_INTERVAL_MS
	end
end

-- Resolve once per profile and choose an icon and description from the same source.
function mbmAbilityInfo(mod, key)
	local saved = savedAbility(mod, key)
	local entries = cachedAbility(mod, key, saved ~= nil)
	if not entries then return nil, nil end
	for i = 1, #kinds do
		local kind = kinds[i]
		local f = fields[kind]
		local card = entries[kind]
		local id = saved and saved[f.id]
		if not card and validResourceId(id) and common.GetResourceFromIntId then
			local resource = common.GetResourceFromIntId(id)
			card = resource and apitype(resource) == f.apiType and readAbility(kind, resource) or {}
			entries[kind] = card
		end
		local desc = (card and card.desc) or (saved and saved[f.desc])
		if kind == "buff" and not desc then desc = saved and saved.desc end
		local texture = card and card.texture
		if texture or desc then return texture, desc end
	end
	return nil, nil
end
