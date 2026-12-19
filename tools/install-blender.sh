#!/usr/bin/env bash
# Installs Blender (Ubuntu package, 4.0.x on 24.04) for the headless asset
# scripts in tools/blender/. Safe to run again: does nothing if blender works.
set -eu
# python3-numpy: the glTF exporter of the Ubuntu build imports numpy from the system Python.
if command -v blender >/dev/null 2>&1 && blender --version 2>/dev/null | grep -q '^Blender [4-9]' \
	&& dpkg -s python3-numpy >/dev/null 2>&1; then
	blender --version | head -1
	exit 0
fi
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq blender python3-numpy >/dev/null
blender --version | head -1
