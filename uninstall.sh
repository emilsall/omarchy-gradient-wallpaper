#!/usr/bin/env bash
set -euo pipefail

PLUGIN_ID="emilsall.gradient-wallpaper"
DEST_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/$PLUGIN_ID"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/gradient-wallpaper"
PURGE_STATE=0

for arg in "$@"; do
  case "$arg" in
    --purge-state) PURGE_STATE=1 ;;
  esac
done

if command -v omarchy >/dev/null 2>&1; then
  omarchy plugin disable "$PLUGIN_ID" || true
fi

if [[ -e "$DEST_DIR" || -L "$DEST_DIR" ]]; then
  rm -rf "$DEST_DIR"
  echo "Removed $DEST_DIR"
fi

if [[ "$PURGE_STATE" -eq 1 && -d "$STATE_DIR" ]]; then
  rm -rf "$STATE_DIR"
  echo "Removed state directory $STATE_DIR"
fi
