#!/usr/bin/env bash
set -euo pipefail

SRC_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ID="emilsall.gradient-wallpaper"
DEST_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/$PLUGIN_ID"
SYMLINK=0
ENABLE=1

for arg in "$@"; do
  case "$arg" in
    --symlink) SYMLINK=1 ;;
    --no-enable) ENABLE=0 ;;
    -h|--help)
      echo "Usage: ./install.sh [--symlink] [--no-enable]"
      exit 0
      ;;
  esac
done

# Ensure compiled Qt6 shader exists
if [[ ! -f "$SRC_DIR/shaders/gradient.frag.qsb" ]]; then
  "$SRC_DIR/shaders/compile.sh"
fi

# Validate manifest before installing
if command -v omarchy >/dev/null 2>&1; then
  omarchy plugin validate "$SRC_DIR"
fi

mkdir -p "$(dirname "$DEST_DIR")"

if [[ "$SRC_DIR" != "$DEST_DIR" ]]; then
  if [[ "$SYMLINK" -eq 1 ]]; then
    rm -rf "$DEST_DIR"
    ln -s "$SRC_DIR" "$DEST_DIR"
    echo "Linked $DEST_DIR -> $SRC_DIR"
  else
    if [[ -L "$DEST_DIR" ]]; then
      rm -f "$DEST_DIR"
    fi
    mkdir -p "$DEST_DIR/shaders"
    cp "$SRC_DIR/manifest.json" \
       "$SRC_DIR/Service.qml" \
       "$SRC_DIR/BarWidget.qml" \
       "$SRC_DIR/Panel.qml" \
       "$SRC_DIR/GradientCanvas.qml" \
       "$SRC_DIR/GradientModel.js" \
       "$SRC_DIR/README.md" \
       "$SRC_DIR/LICENSE" \
       "$SRC_DIR/install.sh" \
       "$SRC_DIR/uninstall.sh" \
       "$DEST_DIR/"
    [[ -f "$SRC_DIR/preview.png" ]] && cp "$SRC_DIR/preview.png" "$DEST_DIR/"
    cp "$SRC_DIR/shaders/gradient.frag" \
       "$SRC_DIR/shaders/gradient.frag.qsb" \
       "$SRC_DIR/shaders/compile.sh" \
       "$DEST_DIR/shaders/"
    chmod +x "$DEST_DIR/install.sh" "$DEST_DIR/uninstall.sh" "$DEST_DIR/shaders/compile.sh"
    echo "Installed plugin to $DEST_DIR"
  fi
fi

if [[ "$ENABLE" -eq 1 ]] && command -v omarchy >/dev/null 2>&1; then
  if command -v omarchy-shell >/dev/null 2>&1; then
    omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
  fi
  omarchy plugin enable "$PLUGIN_ID"
fi
