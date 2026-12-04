#!/usr/bin/env bash
# Turns an editor export bundle into the files App Store Connect accepts for the 6.5-inch
# iPhone slot: 1284x2778, no alpha channel. Fails if any file does not match.
#
# Usage: scripts/prepare-appstore-upload.sh <export.zip> [-r <version>]
#   -r <ver>   Release folder. Default: CFBundleShortVersionString from project.yml.
#
# Writes app-store-screenshots/releases/<ver>/upload/, replacing its previous images.
set -euo pipefail

EXPECT_W=1284
EXPECT_H=2778
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ZIP=""
RELEASE=""
while [ $# -gt 0 ]; do
  case "$1" in
    -r) RELEASE="${2:?}"; shift 2 ;;
    -h) sed -n '2,/^set /p' "$0" | sed '$d;s/^# \{0,1\}//'; exit 0 ;;
    *) ZIP="$1"; shift ;;
  esac
done
[ -f "$ZIP" ] || { echo "ERROR: pass the editor export zip" >&2; exit 1; }
[ -z "$RELEASE" ] && RELEASE=$(sed -n "s/.*CFBundleShortVersionString: *'\([^']*\)'.*/\1/p" "$REPO_ROOT/project.yml" | head -n1)
[ -z "$RELEASE" ] && { echo "ERROR: no CFBundleShortVersionString in project.yml; pass -r <version>" >&2; exit 1; }
RELEASE_DIR="$REPO_ROOT/app-store-screenshots/releases/$RELEASE"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
unzip -q "$ZIP" "ios/iphone/${EXPECT_W}x${EXPECT_H}/en/*.png" -d "$WORK/in" \
  || { echo "ERROR: no ${EXPECT_W}x${EXPECT_H} iPhone images in $ZIP" >&2; exit 1; }
mkdir -p "$WORK/out"
COUNT=0
for f in "$WORK/in/ios/iphone/${EXPECT_W}x${EXPECT_H}/en"/*.png; do
  out="$WORK/out/$(basename "$f" .png).jpg"
  sips -s format jpeg -s formatOptions 100 "$f" --out "$out" >/dev/null
  size=$(sips -g pixelWidth -g pixelHeight -g hasAlpha "$out" | awk 'NR>1{printf "%s ",$2}')
  [ "$size" = "$EXPECT_W $EXPECT_H no " ] \
    || { echo "ERROR: $(basename "$out") is '$size', expected '$EXPECT_W $EXPECT_H no'" >&2; exit 1; }
  COUNT=$((COUNT + 1))
done
[ "$COUNT" -le 10 ] || { echo "ERROR: $COUNT images; App Store Connect takes at most 10" >&2; exit 1; }

mkdir -p "$RELEASE_DIR/export" "$RELEASE_DIR/upload"
[ "$ZIP" -ef "$RELEASE_DIR/export/$(basename "$ZIP")" ] || cp "$ZIP" "$RELEASE_DIR/export/"
rm -f "$RELEASE_DIR/upload"/*.png "$RELEASE_DIR/upload"/*.jpg
cp "$WORK/out"/*.jpg "$RELEASE_DIR/upload/"
echo "$COUNT images (${EXPECT_W}x${EXPECT_H}, no alpha) ready for the 6.5-inch slot in:"
echo "  $RELEASE_DIR/upload"
