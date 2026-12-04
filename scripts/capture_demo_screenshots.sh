#!/usr/bin/env bash
# Captures the App Store screens from the in-app sample library on one simulator.
#
# Runs AppStoreCaptureUITests (the sample library with the Debug Seerr fixture), exports its screenshot
# attachments, and writes them as numbered PNGs. The captures are raw device screenshots; nothing here adds
# captions or frames.
#
# Usage:
#   scripts/capture_demo_screenshots.sh --device "iPhone 17 Pro Max" --name iphone-6.9
#   scripts/capture_demo_screenshots.sh --device <UDID> --name iphone-duo-open [--output <folder>]
#
# The simulator is used as it is: set an iPhone Duo's posture before the run. Output defaults to
# demo-screenshots/<name> in the build root of scripts/build_environment.sh, outside the source tree.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$REPO_ROOT/scripts/build_environment.sh"

DEVICE=""
NAME=""
OUTPUT=""
while [[ "$#" -gt 0 ]]; do
  case "$1" in
    --device) DEVICE="${2:?--device needs a simulator name or UDID}"; shift 2 ;;
    --name) NAME="${2:?--name needs a folder name}"; shift 2 ;;
    --output) OUTPUT="${2:?--output needs a folder}"; shift 2 ;;
    *) echo "Usage: $0 --device <name or UDID> --name <folder name> [--output <folder>]" >&2; exit 2 ;;
  esac
done
[[ -n "$DEVICE" && -n "$NAME" ]] || { echo "Pass --device and --name." >&2; exit 2; }
OUTPUT="${OUTPUT:-$PLINX_REPO_BUILD_ROOT/demo-screenshots/$NAME}"

# Captures in App Store order. A screen the walk could not reach is reported and left out.
ORDER=(home library detail-movie detail-show discover discover-movies discover-title discover-videos search
  parent-gate parental-controls settings-about settings-sample-credits)

UDID="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
wanted = sys.argv[1]
for devices in json.load(sys.stdin)["devices"].values():
    for device in devices:
        if wanted in (device["udid"], device["name"]):
            print(device["udid"]); raise SystemExit
' "$DEVICE")"
[[ -n "$UDID" ]] || { echo "No available simulator matches: $DEVICE" >&2; exit 1; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/plinx-demo-capture.XXXXXX")"
trap 'xcrun simctl status_bar "$UDID" clear >/dev/null 2>&1 || true; rm -rf "$WORK"' EXIT

xcrun simctl bootstatus "$UDID" -b >/dev/null
# Presentation only: a full battery, full signal and Apple's customary 9:41.
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 \
  --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true

echo "Capturing on $DEVICE ($UDID)..."
set +e
xcodebuild test \
  -project "$REPO_ROOT/PlinxApp/Plinx.xcodeproj" -scheme Plinx-iOS \
  -destination "platform=iOS Simulator,id=$UDID" \
  -derivedDataPath "$PLINX_XCODE_DERIVED_DATA_PATH" \
  -resultBundlePath "$WORK/capture.xcresult" \
  -only-testing:Plinx-iOS-UITests/AppStoreCaptureUITests >"$WORK/xcodebuild.log" 2>&1
TEST_STATUS=$?
set -e
if [[ ! -d "$WORK/capture.xcresult" ]]; then
  tail -40 "$WORK/xcodebuild.log" >&2
  echo "The capture run produced no result bundle." >&2
  exit 1
fi

xcrun xcresulttool export attachments --path "$WORK/capture.xcresult" --output-path "$WORK/attachments" >/dev/null

rm -rf "$OUTPUT"
mkdir -p "$OUTPUT"
set +e
node "$REPO_ROOT/scripts/release/normalize_demo_captures.mjs" "$WORK/attachments" "$OUTPUT" "${ORDER[@]}"
CAPTURE_STATUS=$?
set -e

echo "Wrote $OUTPUT"
if [[ "$TEST_STATUS" -ne 0 ]]; then
  grep -E "error:|XCTAssert|failed" "$WORK/xcodebuild.log" | tail -20 >&2 || true
  echo "The capture walk reported failures; check the list above." >&2
  exit 1
fi
exit "$CAPTURE_STATUS"
