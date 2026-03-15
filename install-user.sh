#!/usr/bin/env bash
set -e
SRC="$(cd "$(dirname "$0")" && pwd)"
BUILD="$SRC/build"
PREFIX="$HOME/.local"

GEN=""; command -v ninja &>/dev/null && GEN="-G Ninja"

rm -rf "$BUILD" && mkdir -p "$BUILD"
cmake -S "$SRC" -B "$BUILD" $GEN -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX"
cmake --build "$BUILD" -j "$(nproc)"
cmake --install "$BUILD"
echo "Installed to ~/.local — ensure ~/.local/bin is in PATH"
