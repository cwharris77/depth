#!/usr/bin/env bash
# Starts booting the newest "iPhone N" or "iPhone N Pro" simulator on the newest iOS
# runtime, unless it is already up, and prints its UDID. Returns without waiting;
# callers block with `xcrun simctl bootstatus <udid> -b` before using it.
# Uses a device the runner image already has, which skips creating one.
set -euo pipefail

RUNTIME=$(xcrun simctl list runtimes -j \
  | jq -r '[.runtimes[] | select(.platform == "iOS" and .isAvailable)] | sort_by(.version) | last | .identifier')
DEVICE=$(xcrun simctl list devices available -j | jq -r --arg runtime "$RUNTIME" '
  [.devices[$runtime][]?
    | select(.name | test("^iPhone [0-9]+( Pro)?$"))
    | . + {num: (.name | capture("^iPhone (?<n>[0-9]+)") | .n | tonumber)}]
  | sort_by(.num) | last | select(.) | "\(.udid) \(.state)"')
read -r UDID STATE <<<"$DEVICE"
if [ -z "$UDID" ]; then
  echo "::error::No iPhone simulator is available on runtime $RUNTIME." >&2
  exit 1
fi
# A full CI run calls this once per suite, and the previous suite leaves the device booted.
# `simctl boot` fails on a device that is already up.
case "$STATE" in
  Booted | Booting) ;;
  *) xcrun simctl boot "$UDID" >&2 ;;
esac
echo "$UDID"
