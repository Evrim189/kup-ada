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
# The app must open without internet: the page inside it loads the bundled copy of three.js (Web/three.min.js).
CDN='https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js'
sed "s|$CDN|three.min.js|" "$SRC" > "$DEST_DIR/index.html"
if grep -q "$CDN" "$DEST_DIR/index.html" || [ ! -f "$DEST_DIR/three.min.js" ]; then
  echo "error: bundled three.js is missing or the page still points at the network" >&2
  exit 1
fi
echo "sync.sh: copied $SRC -> $DEST_DIR/index.html"
