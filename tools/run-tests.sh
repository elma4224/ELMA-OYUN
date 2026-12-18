#!/usr/bin/env bash
# Runs the headless test suite. Usage: tools/run-tests.sh [--dir=res://tests]
set -u
cd "$(dirname "$0")/.."
godot --headless --path . --import >/dev/null 2>&1 || true
exec godot --headless --path . --script res://tests/run_tests.gd -- "$@"
