#!/usr/bin/env bash
# Import settings for Blender models. Run it after `godot --headless --path . --import`
# has created the .import files of a new .glb, then import again.
#
# Textures (Paket 3, VRAM compression):
#   albedo, roughness, metallic-roughness (ORM) and emission:
#     VRAM compressed, high quality: BPTC (BC7) on desktop, ASTC 4x4 on mobile.
#   normal maps:
#     VRAM compressed as normal maps: RGTC (BC5) on desktop, ETC2 RG11 on mobile.
#   files listed in tools/blender/lossless-textures.txt stay lossless
#     (compression left visible blocks in fine lines).
#   Mipmaps on; never auto-switched by Godot (detect_3d/compress_to=0).
# assets/space (tools/space): the sky, the planet and the belt, same settings.
# assets/ui/pics, assets/ui/memories (tools/ui): lossless, with mipmaps.
# Models: automatic LODs for what is modelled finely (furniture, people, drone, ship,
#   tools): from a few metres away, and in every shadow map, half the triangles look
#   the same. None for the hangar's tiles and the moon's ground (gaps would open
#   between the pieces) nor for stones and minerals (their triangles are read).
set -euo pipefail
cd "$(dirname "$0")/../.."
keep="tools/blender/lossless-textures.txt"

is_lossless() {
  [ -f "$keep" ] && grep -v '^#' "$keep" | grep -qxF "$1"
}

find assets/models assets/space \( -name '*.png.import' -o -name '*.webp.import' -o -name '*.jpg.import' \) -print0 | while IFS= read -r -d '' f; do
  png="${f%.import}"
  if is_lossless "$png"; then
    mode=0; hq=false; normal=2
  elif [[ "$png" == *_normal.png ]]; then
    mode=2; hq=false; normal=1
  else
    mode=2; hq=true; normal=2
  fi
  sed -i \
    -e "s/^compress\/mode=.*/compress\/mode=$mode/" \
    -e "s/^compress\/high_quality=.*/compress\/high_quality=$hq/" \
    -e "s/^compress\/normal_map=.*/compress\/normal_map=$normal/" \
    -e 's/^mipmaps\/generate=.*/mipmaps\/generate=true/' \
    -e 's/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/' "$f"
done
# pictures of the menus: shown much smaller than they are, so with mipmaps
find assets/ui/pics assets/ui/memories -name '*.png.import' -print0 | xargs -0 -r sed -i \
  -e 's/^mipmaps\/generate=.*/mipmaps\/generate=true/' \
  -e 's/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/'
find assets/models assets/space/moon.glb.import -name '*.glb.import' -print0 | xargs -0 -r sed -i \
  -e 's/^meshes\/generate_lods=.*/meshes\/generate_lods=false/'
find assets/models/{hangar_props,people,drone,ship,tools,bench} -name '*.glb.import' -print0 | xargs -0 -r sed -i \
  -e 's/^meshes\/generate_lods=.*/meshes\/generate_lods=true/'
echo "import settings fixed"
