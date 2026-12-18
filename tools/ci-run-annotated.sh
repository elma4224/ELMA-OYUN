#!/usr/bin/env bash
# CI helper: runs a command; if it fails, posts the last 40 lines of its
# output as a GitHub Actions error annotation (readable without log access).
# Usage: tools/ci-run-annotated.sh <command> [args...]
set -u
log=$(mktemp)
trap 'rm -f "$log"' EXIT
"$@" 2>&1 | tee "$log"
code=${PIPESTATUS[0]}
if [ "$code" -ne 0 ]; then
	msg=$(tail -n 40 "$log" | sed 's/%/%25/g; s/\r/%0D/g' | awk '{printf "%s%%0A", $0}')
	echo "::error title=$1 failed (exit $code)::$msg"
fi
exit "$code"
