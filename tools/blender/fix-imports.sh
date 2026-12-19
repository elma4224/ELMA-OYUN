#!/usr/bin/env bash
# Import settings for Blender models (run after `godot --headless --path . --import`
# has created the .import files of a new .glb, then import again):
#   textures: lossless with mipmaps, never auto-switched to VRAM compression
#   (detect_3d/compress_to=0); models: no automatic LODs (silhouette and the
#   triangles Godot reads for aiming stay exact at any distance).
set -euo pipefail
cd "$(dirname "$0")/../.."
find assets/models -name '*.png.import' -print0 | xargs -0 -r sed -i \
  -e 's/^compress\/mode=.*/compress\/mode=0/' \
  -e 's/^mipmaps\/generate=.*/mipmaps\/generate=true/' \
  -e 's/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/'
find assets/models -name '*.glb.import' -print0 | xargs -0 -r sed -i \
  -e 's/^meshes\/generate_lods=.*/meshes\/generate_lods=false/'
echo "import settings fixed"
