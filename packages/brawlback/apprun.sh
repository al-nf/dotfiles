#!/bin/bash
set -euo pipefail
export OWD="$PWD"
export APPIMAGE
APPIMAGE=$(readlink -f "$0")
export APPDIR="$APPIMAGE.appdir"
export APPIMAGE_SILENT_INSTALL=1
unset QT_PLUGIN_PATH
exec "$APPDIR/AppRun" "$@"
