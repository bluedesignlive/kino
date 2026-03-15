#!/usr/bin/env bash
set -e
[ "$EUID" -eq 0 ] && S="" || S="sudo"
$S rm -f /usr/bin/kino /usr/share/applications/kino.desktop /usr/share/icons/hicolor/scalable/apps/kino.svg
echo "Uninstalled"
