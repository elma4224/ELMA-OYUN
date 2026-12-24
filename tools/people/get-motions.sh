#!/bin/bash
# Fetches the recorded walks, runs and jumps the player's gait is measured from:
#   bash tools/people/get-motions.sh <folder>
# Only motion data, no program code. Where it comes from and under which terms:
# assets/models/people/KAYNAKLAR.md.
set -euo pipefail
to=${1:?folder}
mkdir -p "$to"
cd "$to"
fetch() {   # folder, repository, commit, paths...
	local dir=$1 from=$2 commit=$3; shift 3
	[ -d "$dir/.git" ] || git init -q "$dir"
	git -C "$dir" remote get-url origin >/dev/null 2>&1 || git -C "$dir" remote add origin "$from"
	git -C "$dir" sparse-checkout set --no-cone "$@"
	git -C "$dir" fetch -q --depth 1 --filter=blob:none origin "$commit"
	git -C "$dir" checkout -q FETCH_HEAD
}
fetch cmu https://github.com/una-dinosauria/cmu-mocap 09a07f54f3bbb58797325f009282d0b2048a2871 '/README*' \
	'/data/002/02_0[23].bvh' '/data/007/07_*.bvh' '/data/008/08_*.bvh' '/data/013/13_*.bvh' '/data/016/16_*.bvh' '/data/035/35_*.bvh' '/data/118/118_0*.bvh'
fetch uni https://github.com/J-Ponzo/gltf-universal-animation-library e24c23cf2a1323488a3faa226ea7ea21f644b73e '/LICENSE' '/README.md' '/glTF/*'
ls "$PWD"
