#!/usr/bin/env bash
set -e

SRC="$(cd "$(dirname "$0")" && pwd)"
BUILD="$SRC/build"
JOBS="${JOBS:-$(nproc)}"

B='\033[0;34m' G='\033[0;32m' Y='\033[1;33m' N='\033[0m'
info() { echo -e "${B}[kino]${N} $*"; }
ok()   { echo -e "${G}[kino]${N} $*"; }
warn() { echo -e "${Y}[kino]${N} $*"; }

GEN=""
command -v ninja &>/dev/null && GEN="-G Ninja" && info "Using Ninja"

CLEAN=0; INSTALL=0; RUN=1
for arg in "$@"; do
    case "$arg" in
        clean)   CLEAN=1 ;;
        install) INSTALL=1; RUN=0 ;;
        norun)   RUN=0 ;;
        run)     RUN=1 ;;
        -h|--help) echo "Usage: ./install.sh [clean] [install] [norun] [run]"; exit 0 ;;
    esac
done

[ "$CLEAN" = "1" ] && { info "Cleaning..."; rm -rf "$BUILD"; }

# Detect stale generator
if [ -f "$BUILD/CMakeCache.txt" ] && [ -n "$GEN" ]; then
    grep -q "ninja" "$BUILD/CMakeCache.txt" 2>/dev/null || { warn "Generator mismatch"; rm -rf "$BUILD"; }
fi

mkdir -p "$BUILD"
[ ! -f "$BUILD/CMakeCache.txt" ] && {
    info "Configuring..."
    cmake -S "$SRC" -B "$BUILD" $GEN -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
}

info "Building..."
cmake --build "$BUILD" -j "$JOBS"
ok "Build complete"

if [ "$INSTALL" = "1" ]; then
    info "Installing (may require password)..."
    [ "$EUID" -eq 0 ] && SUDO="" || SUDO="sudo"
    $SUDO cmake --install "$BUILD"
    ok "Installed — launch 'Kino' from app menu or run 'kino' in terminal"
fi

[ "$RUN" = "1" ] && exec "$BUILD/kino"
