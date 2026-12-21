#!/usr/bin/env bash
# Headless regression suite: stubs the Allods engine, loads the vendored Ace
# libs + every MBM script in AddonDesc order, exercises the migrated stack.
set -u
cd "$(dirname "$0")/.." || exit 2
rc=0
luajit tests/harness.lua || rc=1
luajit tests/sound.lua || rc=1
luajit tests/libace-loadorder.lua || rc=1
luajit tests/libace-vendor.lua || rc=1
luajit tests/locale.lua || rc=1
luajit tests/perf.lua || rc=1
luajit tests/timers_parse.lua || rc=1
exit "$rc"
