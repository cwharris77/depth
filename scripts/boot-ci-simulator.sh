#!/usr/bin/env bash
# Starts booting the newest "iPhone N" or "iPhone N Pro" simulator on the newest iOS
# runtime and prints its UDID. Returns without waiting; callers block with
# `xcrun simctl bootstatus <udid> -b` before using it, so a build can run meanwhile.
# Uses a device the runner image already has, which skips creating one.
set -euo pipefail

RUNTIME=$(xcrun simctl list runtimes -j \
  | jq -r '[.runtimes[] | select(.platform == "iOS" and .isAvailable)] | sort_by(.version) | last | .identifier')
UDID=$(xcrun simctl list devices available -j | jq -r --arg runtime "$RUNTIME" '
  [.devices[$runtime][]?
    | select(.name | test("^iPhone [0-9]+( Pro)?$"))
    | . + {num: (.name | capture("^iPhone (?<n>[0-9]+)") | .n | tonumber)}]
  | sort_by(.num) | last | .udid // empty')
if [ -z "$UDID" ]; then
  echo "::error::No iPhone simulator is available on runtime $RUNTIME." >&2
  exit 1
fi
xcrun simctl boot "$UDID" >&2
echo "$UDID"
