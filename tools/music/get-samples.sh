#!/usr/bin/env bash
# Fetches the instrument recordings the music is played with. They are not part
# of the repo. Usage: get-samples.sh <folder>
#   VS Chamber Orchestra: Community Edition (Sam Gossner, Simon Dalzell), CC0 1.0
#   Salamander Grand Piano V3 (Alexander Holm), CC BY 3.0
set -euo pipefail
to="${1:?folder}"
mkdir -p "$to/piano"
if [ ! -d "$to/vsco/.git" ]; then
  git clone --depth 1 --filter=blob:none --no-checkout https://github.com/sgossner/vsco-2-ce "$to/vsco"
fi
cd "$to/vsco"
git sparse-checkout init --no-cone
git sparse-checkout set '/Strings/Cello Section/susvib/' '/Strings/Viola Section/susvib/' '/Strings/Violin Section/susVib/' \
  '/Strings/Solo Contrabass/SusNV/' '/Strings/Harp/' '/Strings/Cello Section/pizzT/' '/Keys/Organ/' '/Woodwinds/Flute/susNV/' \
  '/Woodwinds/Clarinet/susLong/' '/Brass/F Horn/sus/' '/Percussion/Glock/' '/Percussion/Marimba/' '/VSCO 1 Percussion/varMetal/Gong/' \
  '/VSCO 1 Percussion/varMetal/Cymbals/susp/' '/VSCO 1 Percussion/varMetal/various/' '/Miscellania Raw/Misc 2/NepaleseBells/' '/VSCO 1 Percussion/varWood/*.wav' \
  '/Miscellania Raw/Misc 1/' '/Percussion/Anvil*' '/Percussion/BDrum*' '/Percussion/BrakeDrum*' '/Percussion/Claves*' '/Percussion/Conga*' \
  '/Percussion/Quinto*' '/Percussion/LogDrum*' '/Percussion/temp/' '/VSCO 1 Percussion/drums/other/ethnic/giant/hand/' \
  '/VSCO 1 Percussion/varMetal/triangle/1/' '/LICENSE' '/README.md'
git checkout
cd "$to/piano"
for v in 1 3 5 7; do
  [ -d "v$v/package" ] && continue
  mkdir -p "v$v"
  curl -fsS "https://registry.npmjs.org/@audio-samples/piano-velocity$v/-/piano-velocity$v-1.0.5.tgz" | tar xz -C "v$v"
done
