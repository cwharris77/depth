#!/usr/bin/env bash
# Turns an editor export bundle into App Store Connect upload sets, one folder per iPhone
# display slot. Each slot accepts only its own pixel sizes and rejects alpha channels, so
# every output file is flattened and checked.
#
# Usage: scripts/prepare-appstore-upload.sh <export.zip> [-r <version>]
#   -r <ver>   Release folder. Default: CFBundleShortVersionString from project.yml.
#
# Writes app-store-screenshots/releases/<ver>/upload/{6.9in,6.5in,6.3in}/, replacing it.
set -euo pipefail

SLOTS="6.9in:1320x2868 6.5in:1284x2778 6.3in:1206x2622"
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
for slot in $SLOTS; do
  name=${slot%%:*}
  size=${slot#*:}
  unzip -q "$ZIP" "ios/iphone/$size/en/*.png" -d "$WORK/in" \
    || { echo "ERROR: no $size images in $ZIP" >&2; exit 1; }
  mkdir -p "$WORK/out/$name"
  count=0
  for f in "$WORK/in/ios/iphone/$size/en"/*.png; do
    out="$WORK/out/$name/$(basename "$f" .png).jpg"
    sips -s format jpeg -s formatOptions 100 "$f" --out "$out" >/dev/null
    actual=$(sips -g pixelWidth -g pixelHeight -g hasAlpha "$out" | awk 'NR>1{printf "%s ",$2}')
    [ "$actual" = "${size%x*} ${size#*x} no " ] \
      || { echo "ERROR: $name/$(basename "$out") is '$actual', expected $size without alpha" >&2; exit 1; }
    count=$((count + 1))
  done
  [ "$count" -le 10 ] || { echo "ERROR: $count images; App Store Connect takes at most 10" >&2; exit 1; }
  echo "$name: $count images at $size"
done

mkdir -p "$RELEASE_DIR/export"
[ "$ZIP" -ef "$RELEASE_DIR/export/$(basename "$ZIP")" ] || cp "$ZIP" "$RELEASE_DIR/export/"
rm -rf "$RELEASE_DIR/upload"
cp -R "$WORK/out" "$RELEASE_DIR/upload"
echo "Upload sets in $RELEASE_DIR/upload"
