#!/usr/bin/env bash
# Runs the headless test suite. Usage: tools/run-tests.sh [--dir=res://tests]
# Fails (exit 1) if any test fails or Godot reports script/parse errors.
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
exit "$code"
