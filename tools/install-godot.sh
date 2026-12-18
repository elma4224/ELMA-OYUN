#!/usr/bin/env bash
# Godot kurulum betigi (idempotent).
# Ortam: GODOT_VERSION (varsayilan 4.8), GODOT_INSTALL_DIR (varsayilan /opt/godot).
set -euo pipefail

GODOT_VERSION="${GODOT_VERSION:-4.8}"
GODOT_INSTALL_DIR="${GODOT_INSTALL_DIR:-/opt/godot}"
TAG="${GODOT_VERSION}-stable"
BASE_URL="https://github.com/godotengine/godot/releases/download/${TAG}"
EDITOR_ZIP="Godot_v${TAG}_linux.x86_64.zip"
EDITOR_BIN="Godot_v${TAG}_linux.x86_64"
TEMPLATES_TPZ="Godot_v${TAG}_export_templates.tpz"
TEMPLATE_DIR="${HOME}/.local/share/godot/export_templates/${GODOT_VERSION}.stable"

# Tutulacak sablon dosyalari.
TEMPLATE_FILES=(
  version.txt icudt_godot.dat
  windows_debug_x86_64.exe windows_release_x86_64.exe
  windows_debug_x86_64_console.exe windows_release_x86_64_console.exe
  linux_debug.x86_64 linux_release.x86_64
  android_debug.apk android_release.apk
)

SUDO=""
if [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
  SUDO="sudo"
fi

# /usr/local/bin/godot -> $GODOT_INSTALL_DIR/godot (her iki yolda da).
link_godot() {
  $SUDO ln -sf "${GODOT_INSTALL_DIR}/godot" /usr/local/bin/godot
}

# Xvfb ve Mesa yoksa kur (apt-get update yalnizca o zaman).
ensure_apt_packages() {
  local missing=()
  command -v Xvfb >/dev/null 2>&1 || missing+=(xvfb)
  dpkg -s libgl1-mesa-dri >/dev/null 2>&1 || missing+=(libgl1-mesa-dri)
  if [ "${#missing[@]}" -gt 0 ]; then
    echo "Eksik paketler kuruluyor: ${missing[*]}"
    $SUDO env DEBIAN_FRONTEND=noninteractive apt-get update -qq
    $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${missing[@]}"
  fi
}

installed_ok() {
  [ -x "${GODOT_INSTALL_DIR}/godot" ] || return 1
  local f ver tver
  # Tum sablon dosyalari var ve bos degil mi (yalnizca version.txt yetmez).
  for f in "${TEMPLATE_FILES[@]}"; do
    [ -s "${TEMPLATE_DIR}/${f}" ] || return 1
  done
  ver="$("${GODOT_INSTALL_DIR}/godot" --version 2>/dev/null || true)"
  tver="$(tr -d '[:space:]' < "${TEMPLATE_DIR}/version.txt")"
  case "$ver" in "${GODOT_VERSION}.stable"*) ;; *) return 1 ;; esac
  [ "$tver" = "${GODOT_VERSION}.stable" ]
}

ensure_apt_packages

if installed_ok; then
  link_godot
  echo "Godot ${GODOT_VERSION} zaten kurulu (${GODOT_INSTALL_DIR})."
  exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Godot ${GODOT_VERSION} indiriliyor..."
curl -fsSL --retry 3 -o "${TMP}/editor.zip" "${BASE_URL}/${EDITOR_ZIP}"
curl -fsSL --retry 3 -o "${TMP}/templates.tpz" "${BASE_URL}/${TEMPLATES_TPZ}"

mkdir -p "${TMP}/out/templates"
python3 -I - "$TMP" "$EDITOR_BIN" "${TEMPLATE_FILES[@]}" <<'PY'
import sys, zipfile, os, shutil
tmp, editor, *files = sys.argv[1:]
out = os.path.join(tmp, "out")
with zipfile.ZipFile(os.path.join(tmp, "editor.zip")) as z:
    with z.open(editor) as src, open(os.path.join(out, "godot"), "wb") as dst:
        shutil.copyfileobj(src, dst)
with zipfile.ZipFile(os.path.join(tmp, "templates.tpz")) as z:
    for name in files:
        with z.open("templates/" + name) as src, \
             open(os.path.join(out, "templates", name), "wb") as dst:
            shutil.copyfileobj(src, dst)
PY
chmod +x "${TMP}/out/godot"

# Hedefe tasi (indirme basarili oldugu icin eski kurulum ancak simdi degisir).
$SUDO mkdir -p "$GODOT_INSTALL_DIR"
$SUDO install -m 0755 "${TMP}/out/godot" "${GODOT_INSTALL_DIR}/godot"
mkdir -p "$TEMPLATE_DIR"
for f in "${TEMPLATE_FILES[@]}"; do
  install -m 0644 "${TMP}/out/templates/${f}" "${TEMPLATE_DIR}/${f}"
done

link_godot
echo "Godot ${GODOT_VERSION} kuruldu: $("${GODOT_INSTALL_DIR}/godot" --version)"
