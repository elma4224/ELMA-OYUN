#!/usr/bin/env bash
# Runs the headless test suite. Usage: tools/run-tests.sh [--dir=res://tests]
# Fails (exit 1) if any test fails or Godot reports script/parse errors.
# Also boots the main scene and the workshop scene for 120 frames each (so
# _ready/_process/_physics_process really run) and fails if a boot prints a
# script error.
set -u
cd "$(dirname "$0")/.."
godot --headless --path . --import >/dev/null 2>&1 || true
log=$(mktemp)
trap 'rm -f "$log"' EXIT
godot --headless --path . --script res://tests/run_tests.gd -- "$@" 2>&1 | tee "$log"
code=${PIPESTATUS[0]}
if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script" "$log"; then
	echo "FAIL: Godot reported script errors" >&2
	[ "$code" -eq 0 ] && code=1
fi

# Boot test: run the game itself for 120 frames. Godot exits 0 even when
# _ready() hits a SCRIPT ERROR, so the output is checked instead.
echo "Boot test: main scene, 120 frames"
godot --headless --path . --quit-after 120 2>&1 | tee "$log"
boot=${PIPESTATUS[0]}
if [ "$boot" -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error|Failed to load" "$log"; then
	echo "FAIL: boot test (exit $boot or script errors while running the game)" >&2
	[ "$code" -eq 0 ] && code=1
else
	echo "PASS boot test"
fi

# The workshop scene too (walking player, bench, physics), 120 frames.
echo "Boot test: workshop scene, 120 frames"
godot --headless --path . res://scenes/workshop_room.tscn --quit-after 120 2>&1 | tee "$log"
boot=${PIPESTATUS[0]}
if [ "$boot" -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error|Failed to load" "$log"; then
	echo "FAIL: workshop boot test (exit $boot or script errors while running the scene)" >&2
	[ "$code" -eq 0 ] && code=1
else
	echo "PASS workshop boot test"
fi
exit "$code"
