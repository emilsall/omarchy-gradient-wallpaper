#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
QSB="${QSB:-/usr/lib/qt6/bin/qsb}"

if [[ ! -x "$QSB" ]]; then
  QSB="$(command -v qsb || true)"
fi

if [[ -z "$QSB" || ! -x "$QSB" ]]; then
  echo "Error: Qt6 qsb shader compiler not found." >&2
  exit 1
fi

"$QSB" --glsl "100 es,120,150" --hlsl 50 --msl 12 \
  -o "$DIR/gradient.frag.qsb" \
  "$DIR/gradient.frag"

echo "Compiled $DIR/gradient.frag.qsb"
