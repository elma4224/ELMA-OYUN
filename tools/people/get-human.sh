#!/bin/bash
# Fetches the human base mesh the player's heads start from, into a folder:
#   bash tools/people/get-human.sh <folder>      -> <folder>/src/mpfb/data
# Only data files of the MakeHuman project (mesh, shape files, region
# pictures). They are CC0 1.0 (LICENSE.ASSETS.md in the folder); the
# project's program code (GPL) is neither fetched nor used.
set -euo pipefail
to=${1:?folder}
commit=30c159e4632ce72a6c0c6ec9650987cf432608cc
mkdir -p "$to"
cd "$to"
[ -d .git ] || git init -q
git remote get-url origin >/dev/null 2>&1 || git remote add origin https://github.com/makehumancommunity/mpfb2
git sparse-checkout set --no-cone '/LICENSE.md' '/LICENSE.ASSETS.md' '/src/mpfb/data/3dobjs/*' '/src/mpfb/data/targets/*' '!/src/mpfb/data/targets/_images/*' '/src/mpfb/data/textures/*'
git fetch -q --depth 1 --filter=blob:none origin "$commit"
git checkout -q FETCH_HEAD
ls "$PWD/src/mpfb/data"
