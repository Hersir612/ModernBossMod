-- SPDX-License-Identifier: GPL-3.0-or-later
-- libace-loadorder.lua — Phase-0 smoke test for the vendored LibAce-Allods subset.
--
-- Stubs the Allods engine, parses AddonDesc.(UIAddon).xdb, loads ONLY the
-- Scripts/Libs/Ace/*.lua refs in their DECLARED order, then asserts that every
-- expected library registered via LibStub (and that the trimmed-out libs are
-- ABSENT). Catches load-order / missing-dependency / parse errors before paying
-- the cost of an in-game run (there is no /reload on Allods).
--
--   Run from the ModernBossMod repo root:
--     luajit tests/libace-loadorder.lua
--   (override the addon root with MBM_ADDON_ROOT=...)

local ADDON = os.getenv("MBM_ADDON_ROOT") or "src/ModernBossMod"

------------------------------------------------------------------ engine stubs
-- Load-time only: the libs merely self-register and resolve deps at file scope;
-- a permissive metatable (every unknown field -> no-op fn) keeps any incidental
-- engine reference from exploding without modelling real behaviour.
local function noop() end
local function permissive(explicit)
	return setmetatable(explicit or {}, { __index = function() return noop end })
end

function Global(name, value) _G[name] = value end

common = permissive({
	GetLocalization = function() return "eng" end,
	GetAbsTimeMs    = function() return 0 end,
})
userMods = permissive({
	ToWString              = function(s) return { ws = s } end,
	FromWString            = function(w) return type(w) == "table" and w.ws or tostring(w) end,
	GetGlobalConfigSection = function() return nil end,
	SetGlobalConfigSection = function() end,
})
function apitype(v)
	if type(v) == "table" and v.ws ~= nil then return "WString" end
	return type(v)
end
avatar       = permissive({ GetId = function() return 42 end, IsExist = function() return true end })
object       = permissive({ GetName = function() return { ws = "Tester" } end })
widget       = permissive()
cartographer = permissive({ GetCurrentZoneInfo = function() return { sysZoneName = "TEST" } end })
mainForm     = permissive()

------------------------------------------------------------------ parse AddonDesc
local function readfile(path)
	local fh = assert(io.open(path, "r"))
	local s = fh:read("*a"); fh:close(); return s
end

local desc  = readfile(ADDON .. "/AddonDesc.(UIAddon).xdb")
local order = {}
for href in desc:gmatch('Item%s+href="([^"]+)"') do
	if href:match("^Scripts/Libs/Ace/.*%.lua$") then order[#order + 1] = href end
end
assert(#order > 0, "no Scripts/Libs/Ace/*.lua refs found in AddonDesc")

------------------------------------------------------------------ load in order
print(("Loading %d LibAce file(s) in AddonDesc order from %s ..."):format(#order, ADDON))
for _, href in ipairs(order) do
	local chunk, err = loadfile(ADDON .. "/" .. href)
	if not chunk then
		print("LOAD ERROR (parse): " .. href .. " :: " .. tostring(err)); os.exit(1)
	end
	local ok, rerr = pcall(chunk)
	if not ok then
		print("LOAD ERROR (run): " .. href .. " :: " .. tostring(rerr)); os.exit(1)
	end
end
print("All LibAce files loaded without error.\n")

------------------------------------------------------------------ assertions
assert(LibStub, "LibStub global missing after load")

local mustHave = {
	"AceCore-3.0", "CallbackHandler-1.0", "AceEvent-3.0", "AceTimer-3.0",
	"AceConsole-3.0", "AceDB-3.0", "AceAddon-3.0", "AceLocale-3.0",
	"LibSharedMedia-3.0", "AceConfigRegistry-3.0", "AceConfigCmd-3.0",
	"AceConfig-3.0", "AceConfigDialog-Allods", "AceDBOptions-3.0", "AceGUI-Allods",
	"LibAceConfigHelper",
}
-- Deliberately trimmed from the lean subset; their presence would mean the
-- vendor step or AddonDesc drifted back to the full tree.
local mustNotHave = { "AceBucket-3.0", "AceComm-3.0", "AceTab-3.0", "AceHook-3.0", "AceSerializer-3.0" }

local fail = 0
for _, name in ipairs(mustHave) do
	if LibStub(name, true) then
		print("  ok       " .. name)
	else
		print("  MISSING  " .. name); fail = fail + 1
	end
end
for _, name in ipairs(mustNotHave) do
	if LibStub(name, true) then
		print("  UNWANTED " .. name .. " (should have been trimmed)"); fail = fail + 1
	else
		print("  trimmed  " .. name)
	end
end

print("")
if fail == 0 then
	print(("LIBACE LOAD-ORDER OK: %d files, all %d libs registered, %d trimmed libs absent.")
		:format(#order, #mustHave, #mustNotHave))
	os.exit(0)
else
	print(("LIBACE LOAD-ORDER FAILED: %d problem(s) above."):format(fail))
	os.exit(1)
end
