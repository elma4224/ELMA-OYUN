#!/usr/bin/env bash
# Exports the game. Usage: tools/export.sh <"Windows Desktop"|Linux|Android> <debug|release>
set -euo pipefail

if [ $# -ne 2 ]; then
	echo "usage: $0 <\"Windows Desktop\"|Linux|Android> <debug|release>" >&2
	exit 1
fi
preset=$1
mode=$2

case "$preset" in
	"Windows Desktop") out="build/windows/ElmaOyun.exe" ;;
	"Linux") out="build/linux/ElmaOyun.x86_64" ;;
	"Android") out="build/android/ElmaOyun.apk" ;;
	*) echo "ERROR: unknown preset '$preset' (expected: Windows Desktop, Linux, Android)" >&2; exit 1 ;;
esac
case "$mode" in
	debug|release) ;;
	*) echo "ERROR: unknown mode '$mode' (expected: debug or release)" >&2; exit 1 ;;
esac

cd "$(dirname "${BASH_SOURCE[0]}")/.."
mkdir -p "$(dirname "$out")"
rm -f "$out"

# The black box (scripts/game/black_box.gd) names the build it ran in.
info=scripts/game/build_info.gd
cp "$info" "$info.keep"
trap 'mv -f "$info.keep" "$info"' EXIT
sed -i "s/^const NAME := .*/const NAME := \"$(git rev-parse --short HEAD 2>/dev/null || echo bilinmiyor) $(date -u +%Y-%m-%d) $mode\"/" "$info"

godot --headless --path . --import || { echo "ERROR: godot --import failed" >&2; exit 1; }
godot --headless --path . "--export-$mode" "$preset" "$out" || { echo "ERROR: godot export of '$preset' ($mode) failed" >&2; exit 1; }

if [ ! -s "$out" ]; then
	echo "ERROR: export output '$out' is missing or empty" >&2
	exit 1
fi

# The licence texts travel with the game (everything in the folder is zipped).
godot --headless --path . -s res://tools/licenses.gd -- "$PWD/$(dirname "$out")"
grep -q "Permission is hereby granted" "$(dirname "$out")/LISANSLAR.txt" \
	|| { echo "ERROR: LISANSLAR.txt is missing or empty" >&2; exit 1; }
echo "OK: $out ($(stat -c %s "$out") bytes)"
