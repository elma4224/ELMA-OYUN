#!/usr/bin/env bash
# Runs the headless test suite. Usage: tools/run-tests.sh [--dir=res://tests]
# Fails (exit 1) if any test fails or Godot reports script/parse errors.
# Also boots the game (main scene) for 120 frames, so
# _ready/_process/_physics_process really run, and fails if the boot prints a
# script error. And a robot plays the first minutes with nothing but key presses
# and mouse clicks (tools/balance/robot.gd).
# The tests are shared by several Godot processes at once (one per CPU core, at
# most 4; TEST_JOBS overrides it). Every test still runs exactly once, and the
# run fails if a test has no result (for example when a process crashed).
set -u
cd "$(dirname "$0")/.."
godot --headless --path . --import >/dev/null 2>&1 || true

jobs=${TEST_JOBS:-$(nproc 2>/dev/null || echo 2)}
[ "$jobs" -gt 4 ] && jobs=4
[ "$jobs" -lt 1 ] && jobs=1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/queue"

boot_test() {
	godot --headless --path . --quit-after 120 >"$work/boot.log" 2>&1
	echo $? >"$work/boot.code"
}

# One worker: worker 1 boots the game first, then helps with the tests.
worker() {
	[ "$1" -eq 1 ] && boot_test
	godot --headless --path . --script res://tests/run_tests.gd -- --queue="$work/queue" "${@:2}" >"$work/tests-$1.log" 2>&1
	echo $? >"$work/tests-$1.code"
}

robot_test() {
	timeout 300 godot --headless --fixed-fps 30 --path . -s res://tools/balance/robot.gd -- 4 new 1 >"$work/robot.log" 2>&1
}

for i in $(seq 1 "$jobs"); do
	worker "$i" "$@" &
done
robot_test 2>/dev/null &          # it ends itself with a kill, bash would tell
wait

code=0
passed=0
failed=0
total=-1
for i in $(seq 1 "$jobs"); do
	log="$work/tests-$i.log"
	grep -E "^(PASS|FAIL|TIMEOUT) " "$log"
	n=$(sed -nE 's/^([0-9]+) passed, [0-9]+ failed$/\1/p' "$log" | tail -1)
	m=$(sed -nE 's/^[0-9]+ passed, ([0-9]+) failed$/\1/p' "$log" | tail -1)
	t=$(sed -nE 's/^TOTAL ([0-9]+)$/\1/p' "$log" | tail -1)
	passed=$((passed + ${n:-0}))
	failed=$((failed + ${m:-0}))
	[ -n "$t" ] && total=$t
	bad=0
	[ "$(cat "$work/tests-$i.code")" -ne 0 ] && bad=1
	if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script" "$log"; then
		echo "FAIL: Godot reported script errors (worker $i)" >&2
		bad=1
	fi
	if [ "$bad" -ne 0 ]; then
		code=1
		echo "--- log of test worker $i ---"
		tail -n 200 "$log"
	fi
done
if ! grep -qE "^COMPILE checked$" "$work"/tests-*.log; then
	echo "FAIL: the compile check did not run" >&2
	code=1
fi
if [ $((passed + failed)) -lt "$total" ] || [ "$total" -lt 0 ]; then
	echo "FAIL: only $((passed + failed)) of $total tests have a result" >&2
	code=1
fi
echo "$passed passed, $failed failed"

# Boot test: the game itself ran for 120 frames. Godot exits 0 even when
# _ready() hits a SCRIPT ERROR, so the output is checked too.
echo "Boot test: main scene, 120 frames"
boot=$(cat "$work/boot.code")
if [ "$boot" -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error|Failed to load" "$work/boot.log"; then
	cat "$work/boot.log"
	echo "FAIL: boot test (exit $boot or script errors while running the game)" >&2
	code=1
elif grep -qE "(leaked|still in use) at exit" "$work/boot.log"; then
	# a node that was made and never put into the scene: the exported game can crash over it when it closes
	cat "$work/boot.log"
	echo "FAIL: boot test (something was left over when the game closed; run it with --verbose to see what)" >&2
	code=1
else
	echo "PASS boot test"
fi

# The robot prints one line per thing it does; a FAIL line is something a player
# would have run into.
echo "Robot test: 4 minutes of play with keys and mouse"
if ! grep -qE "^ROBOT new: 0 fails$" "$work/robot.log" || grep -qE "SCRIPT ERROR|Parse Error|Failed to load" "$work/robot.log"; then
	cat "$work/robot.log"
	echo "FAIL: robot test" >&2
	code=1
else
	echo "PASS robot test"
fi

# The end of the output is all one can read of a run on GitHub without logging
# in (tools/ci-run-annotated.sh): what went wrong stands there once more.
if [ "$code" -ne 0 ]; then
	echo "--- what went wrong ---"
	grep -hE -B 9 "^(FAIL|TIMEOUT) " "$work"/tests-*.log | cut -c 1-220 | tail -n 26
	grep -hE "SCRIPT ERROR|Parse Error|Failed to load|(leaked|still in use) at exit" "$work"/*.log | sort | uniq -c | head -n 6
	grep -hE "^FAIL" "$work/robot.log" | head -n 4
	echo "boot exit $boot"
fi

exit "$code"
