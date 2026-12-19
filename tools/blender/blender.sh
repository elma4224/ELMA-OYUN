#!/usr/bin/env bash
# Runs a Blender asset script headless: tools/blender/blender.sh <script.py> [-- args]
# Uses $BLENDER_BIN if set, else `blender` on PATH. Needs Blender 4.x or newer.
# Exits non-zero if the script raises (--python-exit-code).
set -eu
bin="${BLENDER_BIN:-$(command -v blender || true)}"
if [ -z "$bin" ] || [ ! -x "$bin" ]; then
	echo "Blender not found: install it (bash tools/install-blender.sh) or set BLENDER_BIN to its full path." >&2
	exit 2
fi
major=$("$bin" --version 2>/dev/null | sed -n 's/^Blender \([0-9]*\)\..*/\1/p' | head -1)
if [ -z "$major" ] || [ "$major" -lt 4 ]; then
	echo "Blender 4.x or newer needed, found: $("$bin" --version 2>/dev/null | head -1)" >&2
	exit 2
fi
script="$1"
shift
exec "$bin" -b --factory-startup --python-exit-code 1 --python "$script" "$@"
