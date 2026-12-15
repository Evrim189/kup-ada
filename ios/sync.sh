#!/bin/sh
# Copies the real game file (../index.html) into the app's Web folder.
# Run by hand, and also by the "Sync game file" build phase in Xcode.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/../index.html"
DEST_DIR="$HERE/KupAda/Web"
if [ ! -f "$SRC" ]; then
  echo "error: game file not found: $SRC" >&2
  exit 1
fi
mkdir -p "$DEST_DIR"
cp "$SRC" "$DEST_DIR/index.html"
echo "sync.sh: copied $SRC -> $DEST_DIR/index.html"
