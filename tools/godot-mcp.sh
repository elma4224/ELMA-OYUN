#!/usr/bin/env bash
# godot-mcp-runtime sarmalayicisi: Godot yolunu ve sanal ekrani hazirlar.
set -u

if [ -z "${GODOT_PATH:-}" ]; then
  GODOT_PATH="$(command -v godot || true)"
  [ -n "$GODOT_PATH" ] || GODOT_PATH=/opt/godot/godot
fi
export GODOT_PATH

if [ -z "${DISPLAY:-}" ]; then
  # Surece gore karar ver: /tmp diskte kalir, konteyner yeniden basladiginda
  # eski /tmp/.X99-lock ve /tmp/.X11-unix/X99 kalabilir ama Xvfb calismaz.
  # Zombi (<defunct>) Xvfb calismiyor sayilir: npx/node olu cocugunu toplamaz.
  if ! ps -C Xvfb -o stat= 2>/dev/null | grep -qv '^Z'; then
    rm -f /tmp/.X99-lock /tmp/.X11-unix/X99
    # setsid: Xvfb, MCP sunucusu kapansa da yasasin ve ikinci kez baslatilmasin
    setsid Xvfb :99 -screen 0 1280x720x24 >/dev/null 2>&1 &
  fi
  # Her zaman soketi bekle (ayni anda acilan ikinci sarmalayici da hazir olani bekler).
  for _ in $(seq 1 50); do
    [ -e /tmp/.X11-unix/X99 ] && break
    sleep 0.1
  done
  export DISPLAY=:99
fi

export GODOT_MCP_DISABLE_ELICITATION=true
exec npx -y godot-mcp-runtime@4.0.1
