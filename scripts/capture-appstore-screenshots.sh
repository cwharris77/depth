#!/usr/bin/env bash
# capture-appstore-screenshots.sh — deterministic App Store screenshot capture for depth.
#
# The one command that turns a clean checkout into the ten raw App Store capture PNGs.
# Everything the capture needs to be reproducible lives here, so a human can run it from a
# clean checkout without hand-editing project.yml:
#
#   1. Picks the newest simulator device type in the 1284×2778 (6.5-inch display) class —
#      iPhone 13 Pro Max, falling back to iPhone 12 Pro Max — and boots a DISPOSABLE
#      instance of it (nothing is left booted afterward, so parallel worktrees don't
#      pile up sims and exhaust RAM).
#   2. Overrides the status bar via `simctl status_bar` — the same "9:41" / charged /
#      full-signal baseline on every capture, since the XCUITest process runs inside the
#      simulator and cannot call simctl itself. This is what makes the status-bar time
#      identical across all ten PNGs.
#   3. Runs AppStoreScreenshotsUITests against the dedicated Depth-AppStoreScreenshots
#      scheme (which does NOT carry the default-run `skippedTests` entry the Depth scheme
#      has, so `-only-testing:` works without regenerating project.yml).
#   4. Exports the ten XCTAttachment PNGs from the .xcresult and writes them raw — no
#      bezel, no framing, no caption — to a deterministic output directory:
#
#          app-store-screenshots/releases/<version>/raw/01-depth-chart-offense.png
#          app-store-screenshots/releases/<version>/raw/02-depth-chart-defense.png
#          app-store-screenshots/releases/<version>/raw/03-player-profile.png
#          app-store-screenshots/releases/<version>/raw/04-team-stats.png
#          app-store-screenshots/releases/<version>/raw/05-postseason.png
#          app-store-screenshots/releases/<version>/raw/06-compare.png
#          app-store-screenshots/releases/<version>/raw/07-uniform-archive.png
#          app-store-screenshots/releases/<version>/raw/08-schedule-regular.png
#          app-store-screenshots/releases/<version>/raw/09-uniform-team-detail.png
#          app-store-screenshots/releases/<version>/raw/10-uniform-kit-detail.png
#
#   5. Verifies the artifacts automatically: exactly ten files, each at the exact current
#      capture resolution (1284×2778) with no alpha
#      channel. The remaining checks in the spec's item 38 (clipping, stale data, placeholder
#      artifacts, simulator chrome, personal information, unlicensed assets) are visual
#      and stay a human-in-the-loop step — the script prints the checklist when done.
#
# The captured PNGs are release artifacts, never source — they're written under a
# gitignored directory and copied into the inputs of the connected-canvas editor that frames
# them (app-store-screenshots/editor/). They are not the upload files: those come from
# scripts/prepare-appstore-upload.sh.
#
# Usage:
#   scripts/capture-appstore-screenshots.sh [-d <derivedDataDir>] [-r <version>] [-p] [-s] [-h]
#
# Flags:
#   -d <path>  DerivedData dir. Default: .derivedData (gitignored, worktree-local)
#   -r <ver>   Release folder to write into. Default: CFBundleShortVersionString from
#              project.yml. The PNGs land in app-store-screenshots/releases/<ver>/raw/.
#   -p         Preview: capture the current checkout even if it differs from the release build.
#   -s         Capture against the Staging backend instead of production.
#   -h         Help
#
# Dependencies: xcodegen, xcodebuild, xcrun (simctl/xcresulttool), jq, sips.
#
# Backend: captures read the PRODUCTION backend by default (signed out, read-only, the
# same publishable key the App Store binary ships with) so every team, roster and color
# matches the build users install; the Staging project is seeded test data and renders
# different rosters and formations. Pass -s to capture against Staging instead. The
# build is still the Staging config (it carries the screenshot-mode seam); in screenshot
# mode feature flags resolve to their shipped `launched` values, as in a Release build.
# Pinned teams/seasons (Seahawks for the offense hero, Broncos for defense + the QB
# profile, Chargers for stats, Patriots for the 2025 postseason ladder, and Chiefs/Eagles
# for compare) keep reruns comparable.
set -euo pipefail

# ---- flags ----
DERIVED=""
USE_STAGING=0
PREVIEW=0
RELEASE=""
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
while [ $# -gt 0 ]; do
  case "$1" in
    -d) DERIVED="${2:?}"; shift 2 ;;
    -r) RELEASE="${2:?}"; shift 2 ;;
    -p) PREVIEW=1; shift ;;
    -s) USE_STAGING=1; shift ;;
    -h) grep '^#' "$0" | sed '1d;s/^# \?//'; exit 0 ;;
    *) echo "unknown flag: $1" >&2; exit 1 ;;
  esac
done

[ -z "$DERIVED" ] && DERIVED="$REPO_ROOT/.derivedData"
[ -z "$RELEASE" ] && RELEASE=$(sed -n "s/.*CFBundleShortVersionString: *'\([^']*\)'.*/\1/p" "$REPO_ROOT/project.yml" | head -n1)
[ -z "$RELEASE" ] && { echo "ERROR: no CFBundleShortVersionString in project.yml; pass -r <version>" >&2; exit 1; }

# Screenshots must show the build being submitted, so the app sources have to match its tag.
TAG="ios-v$RELEASE"
if [ "$PREVIEW" -ne 1 ]; then
  git -C "$REPO_ROOT" rev-parse -q --verify "refs/tags/$TAG" >/dev/null \
    || { echo "ERROR: no tag $TAG; fetch tags, or pass -p for a preview capture" >&2; exit 1; }
  CHANGED=$({ git -C "$REPO_ROOT" diff --name-only "refs/tags/$TAG" -- Depth project.yml xcconfig
              git -C "$REPO_ROOT" ls-files --others --exclude-standard -- Depth xcconfig; })
  [ -z "$CHANGED" ] || {
    echo "ERROR: app sources differ from $TAG. Capture from a checkout of that tag" >&2
    echo "       (see app-store-screenshots/README.md), or pass -p for a preview capture." >&2
    exit 1
  }
fi
SHOTS_ROOT="$REPO_ROOT/app-store-screenshots"
OUT_DIR="$SHOTS_ROOT/releases/$RELEASE/raw"
EDITOR_INPUTS="$SHOTS_ROOT/editor/public/screenshots/apple/iphone/en"

# Capture resolution: iPhone 13 Pro Max, 428×926pt @3x. The editor scales the framed output
# to the upload size.
EXPECT_W=1284
EXPECT_H=2778

# ---- resolve a disposable 1284×2778 (6.5-inch display class) simulator device type ----
RUNTIME=$(xcrun simctl list runtimes -j | jq -r '[.runtimes[] | select(.platform == "iOS" and .isAvailable)] | sort_by(.version) | last | .identifier')
if [ -z "$RUNTIME" ] || [ "$RUNTIME" = "null" ]; then
  echo "ERROR: no available iOS simulator runtime found" >&2
  exit 1
fi

# The 1284×2778 class is exactly the iPhone 12/13 Pro Max devices (428×926pt @3x); iPhone
# 14 Pro Max and later moved to 1290×2796 and are NOT accepted by this app record's upload
# flow. Prefer the newest. A device type being *installed* doesn't mean it's *creatable*
# against the newest runtime (same trap ios-ci.yml's resolve-devices calls out) — test-create
# and delete each candidate newest-first, keep the first that works.
try_create() {
  local name="$1"
  local device_id
  if device_id=$(xcrun simctl create "appstore-shot-$$-$RANDOM" "$name" "$RUNTIME" 2>/dev/null); then
    xcrun simctl delete "$device_id" >/dev/null 2>&1 || true
    return 0
  fi
  return 1
}

# The 1284×2778 class in the simulator is exactly iPhone 12/13 Pro Max (428×926pt @3x).
# Order newest-first; try_create picks the first candidate that is creatable.
CANDIDATES=$'iPhone 13 Pro Max\niPhone 12 Pro Max'
DEVICE_TYPE=""
while IFS= read -r candidate; do
  [ -z "$candidate" ] && continue
  if try_create "$candidate"; then
    DEVICE_TYPE="$candidate"
    break
  fi
done <<< "$CANDIDATES"
if [ -z "$DEVICE_TYPE" ]; then
  echo "ERROR: no 1284×2778-class device type (iPhone 13/12 Pro Max) is both installed and creatable against runtime $RUNTIME" >&2
  exit 1
fi

# ---- boot a disposable sim, tear everything down on exit ----
DEVICE_ID=$(xcrun simctl create "appstore-shot-$$-$RANDOM" "$DEVICE_TYPE" "$RUNTIME")
cleanup() {
  xcrun simctl status_bar "$DEVICE_ID" clear >/dev/null 2>&1 || true
  xcrun simctl shutdown "$DEVICE_ID" >/dev/null 2>&1 || true
  xcrun simctl delete "$DEVICE_ID" >/dev/null 2>&1 || true
}
trap cleanup EXIT
echo "Booted disposable 1284×2778-class simulator: $DEVICE_TYPE ($DEVICE_ID)" >&2
xcrun simctl boot "$DEVICE_ID"
xcrun simctl bootstatus "$DEVICE_ID" -b >/dev/null 2>&1 || true

# ---- normalize the status bar so every capture shares the same time/signal ----
# Use a fixed status-bar baseline so every capture has the same system chrome.
xcrun simctl status_bar "$DEVICE_ID" override \
  --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularBars 4 --wifiBars 3 >/dev/null 2>&1

# ---- build + run the capture test ----
echo "Building + running AppStoreScreenshotsUITests (Staging)…" >&2
( cd "$REPO_ROOT" && xcodegen generate ) >/dev/null 2>&1
mkdir -p "$DERIVED" "$OUT_DIR"
XCRESULT="$DERIVED/.appstore-screenshots.xcresult"
EXPORT_DIR="$DERIVED/.appstore-screenshots-export"
rm -rf "$XCRESULT" "$EXPORT_DIR"
# Release.xcconfig is the source of truth for the production endpoints; values keep their
# literal "$()" so xcconfig's comment parser doesn't truncate the URL.
BACKEND_ARGS=()
if [ "$USE_STAGING" -ne 1 ]; then
  for key in SUPABASE_URL SUPABASE_PUBLISHABLE_KEY STAT_FILES_BASE_URL; do
    val=$(grep -E "^${key}[[:space:]]*=" "$REPO_ROOT/xcconfig/Release.xcconfig" | head -n1 | sed -E 's/^[^=]*=[[:space:]]*//')
    [ -z "$val" ] && { echo "ERROR: $key missing from xcconfig/Release.xcconfig" >&2; exit 1; }
    BACKEND_ARGS+=("$key=$val")
  done
  echo "Capturing against the production backend (read-only)." >&2
fi
# Build first, stamp the app with the build number an archive would get, then run the test:
# the production update gate blocks any build below app_config.minimum_supported_build, and a
# plain Staging build carries CFBundleVersion 1.
xcodebuild \
  -project "$REPO_ROOT/Depth.xcodeproj" \
  -scheme Depth-AppStoreScreenshots \
  -configuration Staging \
  -destination "platform=iOS Simulator,id=$DEVICE_ID" \
  -derivedDataPath "$DERIVED" \
  ${BACKEND_ARGS[@]+"${BACKEND_ARGS[@]}"} \
  build-for-testing 2>&1 | tail -5
APP="$DERIVED/Build/Products/Staging-iphonesimulator/Depth.app"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(git -C "$REPO_ROOT" rev-list --count HEAD)" "$APP/Info.plist"
codesign --force --sign - --preserve-metadata=entitlements "$APP" >/dev/null 2>&1 || true
xcodebuild \
  -project "$REPO_ROOT/Depth.xcodeproj" \
  -scheme Depth-AppStoreScreenshots \
  -configuration Staging \
  -destination "platform=iOS Simulator,id=$DEVICE_ID" \
  -derivedDataPath "$DERIVED" \
  -only-testing:DepthUITests/AppStoreScreenshotsUITests \
  -resultBundlePath "$XCRESULT" \
  test-without-building 2>&1 | tail -20

# ---- export the XCTAttachment PNGs ----
mkdir -p "$EXPORT_DIR"
xcrun xcresulttool export attachments --path "$XCRESULT" --output-path "$EXPORT_DIR" 2>/dev/null \
  || xcrun xcresulttool get test-results attachments --path "$XCRESULT" --output-path "$EXPORT_DIR" 2>/dev/null \
  || { echo "ERROR: could not export attachments from $XCRESULT" >&2; exit 1; }

# The ten attachment names (AppStoreScreenshotsUITests.attachScreenshot). `export
# attachments` writes each as a UUID-named file and records the human-readable name in
# manifest.json — map via the manifest and rename to the deterministic
# "<index>-<name>.png" the docs and App Store Connect workflow expect.
declare -a NAMES=(
  "01-depth-chart-offense"
  "02-depth-chart-defense"
  "03-player-profile"
  "04-team-stats"
  "05-postseason"
  "06-compare"
  "07-uniform-archive"
  "08-schedule-regular"
  "09-uniform-team-detail"
  "10-uniform-kit-detail"
)
rm -rf "$OUT_DIR"/*.png 2>/dev/null || true
for name in "${NAMES[@]}"; do
  exported=$(jq -r --arg prefix "${name}_" \
    '.[] | .attachments[] | select(.suggestedHumanReadableName | startswith($prefix)) | .exportedFileName' \
    "$EXPORT_DIR/manifest.json" | head -n1)
  [ -z "$exported" ] && { echo "ERROR: no exported attachment for '$name' in $EXPORT_DIR/manifest.json" >&2; exit 1; }
  cp "$EXPORT_DIR/$exported" "$OUT_DIR/$name.png"
done

# ---- verify: exactly ten, exact resolution, no alpha ----
PASS=1
COUNT=0
for f in "$OUT_DIR"/*.png; do
  [ -e "$f" ] || continue
  COUNT=$((COUNT + 1))
  W=$(sips -g pixelWidth "$f" | awk '/pixelWidth:/{print $2}')
  H=$(sips -g pixelHeight "$f" | awk '/pixelHeight:/{print $2}')
  ALPHA=$(sips -g hasAlpha "$f" | awk '/hasAlpha:/{print $2}')
  printf '  %-34s %sx%s alpha:%s\n' "$(basename "$f")" "$W" "$H" "$ALPHA"
  if [ "$W" != "$EXPECT_W" ] || [ "$H" != "$EXPECT_H" ]; then
    echo "ERROR: $(basename "$f") is ${W}x${H}, expected ${EXPECT_W}x${EXPECT_H} — the resolved device ($DEVICE_TYPE) is not in the 1284×2778 class." >&2
    PASS=0
  fi
  if [ "$ALPHA" != "no" ]; then
    echo "ERROR: $(basename "$f") has an alpha channel (alpha:$ALPHA) — captures must be opaque." >&2
    PASS=0
  fi
done
if [ "$COUNT" -ne 10 ]; then
  echo "ERROR: expected 10 screenshots, found $COUNT" >&2
  PASS=0
fi
[ "$PASS" -eq 1 ] || { echo "FAILED verification — fix and re-run." >&2; exit 1; }

mkdir -p "$EDITOR_INPUTS"
cp "$OUT_DIR"/*.png "$EDITOR_INPUTS/"

echo
echo "Done. Raw captures (unframed, no alpha, ${EXPECT_W}x${EXPECT_H}) in:"
echo "  $OUT_DIR"
for name in "${NAMES[@]}"; do
  echo "    $OUT_DIR/$name.png"
done
echo
echo "Before uploading, inspect every PNG at full size for (design spec item 38):"
echo "  - clipping or placeholder/shimmer artifacts"
echo "  - stale data or inconsistent status-bar time"
echo "  - simulator chrome (bezel — should be none: the framebuffer excludes it)"
echo "  - personal information (none expected: signed-out, public roster data only)"
echo "  - unlicensed assets"
echo "Marketing framing (bezel, copy, backgrounds) is now the connected-canvas editor:"
echo "  cd app-store-screenshots/editor && bun install && bun dev   # http://localhost:3000"
