#!/usr/bin/env bash
set -e

SRC="$(cd "$(dirname "$0")" && pwd)"
BUILD="$SRC/build"
JOBS="${JOBS:-$(nproc)}"

R='\033[0;31m' G='\033[0;32m' Y='\033[1;33m' B='\033[0;34m' N='\033[0m'
info()  { echo -e "${B}[kino]${N} $*"; }
ok()    { echo -e "${G}[kino]${N} $*"; }
warn()  { echo -e "${Y}[kino]${N} $*"; }

# Pick generator
if command -v ninja &>/dev/null; then
    GEN="-G Ninja"; BUILDER="ninja"; info "Using Ninja"
elif command -v ninja-build &>/dev/null; then
    GEN="-G Ninja"; BUILDER="ninja-build"; info "Using ninja-build"
else
    GEN=""; BUILDER="make"; warn "Ninja not found, falling back to Make"
fi

CLEAN=0; RUN=1; INSTALL=0
for arg in "$@"; do
    case "$arg" in
        clean)   CLEAN=1 ;;
        install) INSTALL=1 ;;
        norun)   RUN=0 ;;
        run)     RUN=1 ;;
        -h|--help)
            echo "Usage: ./install.sh [clean] [install] [norun] [run]"
            echo "  clean   — remove build dir and rebuild"
            echo "  install — install binary + desktop entry (needs sudo)"
            echo "  norun   — build only"
            echo "  run     — build and launch (default)"
            exit 0 ;;
    esac
done

if [ "$CLEAN" = "1" ]; then
    info "Cleaning..."; rm -rf "$BUILD"
fi

# Detect stale generator
if [ -f "$BUILD/CMakeCache.txt" ]; then
    if [ "$BUILDER" = "ninja" ] || [ "$BUILDER" = "ninja-build" ]; then
        grep -q "CMAKE_MAKE_PROGRAM.*ninja" "$BUILD/CMakeCache.txt" 2>/dev/null || {
            warn "Generator mismatch — cleaning"; rm -rf "$BUILD"
        }
    fi
fi

mkdir -p "$BUILD"
if [ ! -f "$BUILD/CMakeCache.txt" ]; then
    info "Configuring..."
    cmake -S "$SRC" -B "$BUILD" $GEN -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX=/usr/local
fi

info "Building with $JOBS jobs..."
cmake --build "$BUILD" -j "$JOBS"
ok "Build complete"

if [ "$INSTALL" = "1" ]; then
    info "Installing binary..."
    sudo install -Dm755 "$BUILD/kino" /usr/local/bin/kino

    info "Installing desktop entry..."
    sudo install -Dm644 "$SRC/resources/kino.desktop" /usr/share/applications/kino.desktop

    info "Installing icon..."
    sudo install -Dm644 "$SRC/resources/kino.svg" /usr/share/icons/hicolor/scalable/apps/kino.svg

    # Generate icon cache sizes from SVG
    for size in 48 64 128 256; do
        dir="/usr/share/icons/hicolor/${size}x${size}/apps"
        sudo mkdir -p "$dir"
        if command -v rsvg-convert &>/dev/null; then
            rsvg-convert -w $size -h $size "$SRC/resources/kino.svg" | sudo tee "$dir/kino.png" >/dev/null
        elif command -v magick &>/dev/null; then
            magick "$SRC/resources/kino.svg" -resize ${size}x${size} png:- | sudo tee "$dir/kino.png" >/dev/null
        fi
    done

    # Update desktop database
    sudo update-desktop-database /usr/share/applications 2>/dev/null || true
    sudo gtk-update-icon-cache /usr/share/icons/hicolor 2>/dev/null || true

    # Update MIME database so file associations work
    sudo update-mime-database /usr/share/mime 2>/dev/null || true

    ok "Installed — Kino should appear in your app launcher"
    ok "Video files can now be opened with Kino from file manager"
fi

if [ "$RUN" = "1" ]; then
    info "Launching Kino..."
    exec "$BUILD/kino"
fi
