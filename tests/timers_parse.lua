-- SPDX-License-Identifier: GPL-3.0-or-later
-- tools/timers/parse.lua на синтетической записи боя (tests/fixtures/rec.txt): строки
-- чужого аддона и шапка выгрузки пропускаются, бои режутся по E..X, первое
-- применение считается от входа босса или начала новой стадии.
-- Run: scripts/test.sh

local pipe = assert(io.popen("luajit tools/timers/parse.lua tests/fixtures/rec.txt"))
local out = pipe:read("*a")
pipe:close()

local pass, fail = 0, 0
local function has(needle, msg)
	if out:find(needle, 1, true) then pass = pass + 1 else fail = fail + 1; print("  FAIL: " .. msg) end
end
local function hasNot(needle, msg)
	if out:find(needle, 1, true) then fail = fail + 1; print("  FAIL: " .. msg) else pass = pass + 1 end
end

has("== Тест / HARD — боёв: 2, побед: 1", "two fights, cut by E..X, difficulty from the end of the fight")
has('blast  [cast]  "Взрыв" · Тест — применений 5 в 2 боях', "casts counted per key and caster; the one outside a fight is not")
has("стадия 1, первое: оценка 12.0 | 12.0 12.5", "first use is measured from the boss joining (17.5 - 5.0)")
has("стадия 1, повторы: оценка 30.1, медиана 30.3, мин 30.1, макс 30.5 | 30.1 30.5",
	"intervals and the estimate exclude the transition between phases")
has("стадия 2, первое: оценка - | 12.0", "phase-two first cast is measured from phase entry")
has('mark  [buff:pl]  "Метка" — применений 2 в 1 боях', "a wave of marks within two seconds is one use")
has('-  [cast]  "Неучтённое" · Адд', "casts the module has no key for are listed by name")
hasNot("noise", "another addon's lines are ignored")
has('strike  [cast]  "Удар" · Второй — применений 1 в 1 боях', "overlapping fights are routed by module")
has('late  [cast]  "Залп" · Первый — применений 2 в 1 боях', "echo buffs and damage hits do not add a cast")
hasNot('late  [buff:', "a near same-phase buff echo does not get its own row")
has("стадия 1, повторы: оценка -, медиана 6.0, мин 6.0, макс 6.0 | 6.0",
	"delayed casts are sorted by corrected start time")
has("== Границы / HARD — боёв: 1, побед: 0", "manual CUT closes one fight without adding a win")
hasNot("afterCut", "events after a manual CUT are ignored")
has('boundary  [cast]  "Удар" · Границы — применений 3 в 1 боях', "casts on either side of an equal-time phase change are separate")
has("стадия 1, повторы: оценка -, медиана 15.01, мин 15.01, макс 15.01 | 15.01",
	"the cast just before the equal-time transition stays in phase one")
has("стадия 2, первое: оценка - | 0.0", "the cast just after the transition starts phase two")
has('bridge  [buff:me]  "Метка" — применений 4 в 1 боях', "only nearby echoes in the same phase are removed")
has("стадия 1, первое: оценка - | 3.111", "the parser preserves milliseconds in the report")
has("стадия 2, первое: оценка - | 6.108", "a same-key buff far from both casts remains a separate use")

has("== Мирах / HARD — боёв: 2, побед: 1", "Citadel legacy unknown difficulty joins HARD")
has('dragontongue  [cast]  "Драконье наречие" · Мирах — применений 1', "merge repeated starts in old traces")
hasNot("6.789", "partial pull has no reliable first use")
has("стадия 2, повторы: оценка -, медиана 14.2", "partial pull keeps same-stage intervals")

has("== Иранох / HARD — боёв: 2, побед: 0", "Citadel instance name in legacy REC")
has("стадия 1, первое: оценка - | 7.1", "modern full pull is authoritative")
hasNot("первое: оценка - | 0.9", "98% opening is excluded")
has("стадия 1, повторы: оценка -, медиана 38.7", "late opening keeps intervals")
has("стадия 2, первое: оценка - | 11.5", "late opening keeps observed phase changes")

print(string.format("timers parse: %d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
