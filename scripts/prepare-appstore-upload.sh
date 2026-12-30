#!/usr/bin/env bash
# Turns an editor export bundle into the files App Store Connect accepts: no alpha channel,
# 1206x2622 for the required 6.3-inch iPhone slot and, when the bundle has it, 1320x2868 for
# the 6.9-inch slot. Fails if any file does not match.
#
# Usage: scripts/prepare-appstore-upload.sh <export.zip> [-r <version>]
#   -r <ver>   Release folder. Default: CFBundleShortVersionString from project.yml.
#
# Writes app-store-screenshots/releases/<ver>/upload/ (6.3-inch) and upload/1320x2868/
# (6.9-inch), replacing upload/.
set -euo pipefail

REQUIRED_SIZE=1206x2622
OPTIONAL_SIZE=1320x2868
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
entries=$(unzip -Z1 "$ZIP") || { echo "ERROR: cannot read $ZIP" >&2; exit 1; }
required_count=0
for size in "$REQUIRED_SIZE" "$OPTIONAL_SIZE"; do
  if ! grep -q "^ios/iphone/$size/en/.*\.png$" <<<"$entries"; then
    [ "$size" = "$OPTIONAL_SIZE" ] && { echo "No $size images in the bundle; skipping the 6.9-inch set"; continue; }
    echo "ERROR: no $size images in $ZIP" >&2
    exit 1
  fi
  unzip -q "$ZIP" "ios/iphone/$size/en/*.png" -d "$WORK/in" \
    || { echo "ERROR: could not extract the $size images from $ZIP" >&2; exit 1; }
  # The required set sits in upload/ itself; the optional one in a folder named for its size.
  dest="$WORK/out"
  [ "$size" = "$OPTIONAL_SIZE" ] && dest="$WORK/out/$size"
  mkdir -p "$dest"
  count=0
  for f in "$WORK/in/ios/iphone/$size/en"/*.png; do
    out="$dest/$(basename "$f" .png).jpg"
    sips -s format jpeg -s formatOptions 100 "$f" --out "$out" >/dev/null
    actual=$(sips -g pixelWidth -g pixelHeight -g hasAlpha "$out" | awk 'NR>1{printf "%s ",$2}')
    [ "$actual" = "${size%x*} ${size#*x} no " ] \
      || { echo "ERROR: $(basename "$out") is '$actual', expected $size without alpha" >&2; exit 1; }
    count=$((count + 1))
  done
  [ "$count" -le 10 ] || { echo "ERROR: $count images; App Store Connect takes at most 10" >&2; exit 1; }
  # The editor still downloads a bundle when some renders fail.
  if [ "$size" = "$REQUIRED_SIZE" ]; then
    required_count=$count
  elif [ "$count" -ne "$required_count" ]; then
    echo "ERROR: $count images at $size but $required_count at $REQUIRED_SIZE; export again" >&2
    exit 1
  fi
  echo "$count images at $size"
done

mkdir -p "$RELEASE_DIR/export"
[ "$ZIP" -ef "$RELEASE_DIR/export/$(basename "$ZIP")" ] || cp "$ZIP" "$RELEASE_DIR/export/"
rm -rf "$RELEASE_DIR/upload"
cp -R "$WORK/out" "$RELEASE_DIR/upload"
echo "Upload set in $RELEASE_DIR/upload"
