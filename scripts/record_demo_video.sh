#!/usr/bin/env bash
# Records the beats of the demo video on one simulator.
#
# Runs each test of AppStorePreviewUITests (one beat of the video each) while `simctl io recordVideo` records the
# simulator's screen, then writes the recordings and where in them each step the beats marked falls.
# scripts/release/render_demo_video.mjs makes the video from the two.
#
# Usage:
#   scripts/record_demo_video.sh --device "Plinx Review iPhone 17 Pro Max" --name iphone [--output <folder>]
#   scripts/record_demo_video.sh --device <UDID> --name iphone --only test_3_library     record one beat again
#
# Output defaults to demo-video/<name> in the build root of scripts/build_environment.sh: one .mov a test, and
# marks.json. The simulator is used as it is.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$REPO_ROOT/scripts/build_environment.sh"

DEVICE=""
NAME=""
OUTPUT=""
ONLY=""
while [[ "$#" -gt 0 ]]; do
  case "$1" in
    --device) DEVICE="${2:?--device needs a simulator name or UDID}"; shift 2 ;;
    --name) NAME="${2:?--name needs a folder name}"; shift 2 ;;
    --output) OUTPUT="${2:?--output needs a folder}"; shift 2 ;;
    --only) ONLY="${2:?--only needs a test name}"; shift 2 ;;
    *) echo "Usage: $0 --device <name or UDID> --name <folder name> [--output <folder>] [--only <test>]" >&2; exit 2 ;;
  esac
done
[[ -n "$DEVICE" && -n "$NAME" ]] || { echo "Pass --device and --name." >&2; exit 2; }
OUTPUT="${OUTPUT:-$PLINX_REPO_BUILD_ROOT/demo-video/$NAME}"

UDID="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
wanted = sys.argv[1]
for devices in json.load(sys.stdin)["devices"].values():
    for device in devices:
        if wanted in (device["udid"], device["name"]):
            print(device["udid"]); raise SystemExit
' "$DEVICE")"
[[ -n "$UDID" ]] || { echo "No available simulator matches: $DEVICE" >&2; exit 1; }

# A full run starts clean; recording one beat again keeps the others.
[[ -n "$ONLY" ]] || rm -rf "$OUTPUT"
mkdir -p "$OUTPUT"
RECORDER=""
cleanup() {
  [[ -n "$RECORDER" ]] && kill -INT "$RECORDER" >/dev/null 2>&1 || true
  xcrun simctl status_bar "$UDID" clear >/dev/null 2>&1 || true
}
trap cleanup EXIT

xcrun simctl bootstatus "$UDID" -b >/dev/null
status_bar() {
  xcrun simctl status_bar "$UDID" override --time "$1" --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
}
status_bar "9:41"

# Build first, so the recording holds the walk and not the compiler.
echo "Building the beats for $DEVICE ($UDID)..."
xcodebuild build-for-testing \
  -project "$REPO_ROOT/PlinxApp/Plinx.xcodeproj" -scheme Plinx-iOS \
  -destination "platform=iOS Simulator,id=$UDID" \
  -derivedDataPath "$PLINX_XCODE_DERIVED_DATA_PATH" >"$OUTPUT/build.log" 2>&1 \
  || { tail -30 "$OUTPUT/build.log" >&2; echo "The build failed." >&2; exit 1; }

# One recording a test. A recording's clock is not the wall clock (it runs slow while the screen is busy), so each
# test presses Home before its beat and after it, at moments it marks, and the marks are placed between the two
# frames where the Home Screen comes up.
TEST_STATUS=0
for TEST in ${ONLY:-test_1_home test_2_play test_3_library test_4_ask test_5_search test_6_parents}; do
  rm -f "$OUTPUT/recorder-ready"
  xcrun simctl bootstatus "$UDID" -b >/dev/null
  xcrun simctl terminate "$UDID" com.bballdavis.plinx >/dev/null 2>&1 || true
  sleep 1
  python3 - "$UDID" "$OUTPUT/$TEST.mov" "$OUTPUT/recorder-ready" <<'PY' &
import subprocess, sys, time, signal
udid, movie, started = sys.argv[1:4]
recorder = subprocess.Popen(["xcrun", "simctl", "io", udid, "recordVideo", "--codec", "h264", "--force", movie],
                            stderr=subprocess.PIPE, text=True)
signal.signal(signal.SIGINT, lambda *_: recorder.send_signal(signal.SIGINT))
for line in recorder.stderr:
    if "Recording started" in line:
        open(started, "w").write(f"{time.time():.3f}\n")
recorder.wait()
PY
  RECORDER=$!
  for _ in $(seq 1 100); do [[ -f "$OUTPUT/recorder-ready" ]] && break; sleep 0.1; done
  [[ -f "$OUTPUT/recorder-ready" ]] || { echo "The recorder did not start." >&2; exit 1; }

  echo "Recording $TEST..."
  set +e
  xcodebuild test-without-building \
    -project "$REPO_ROOT/PlinxApp/Plinx.xcodeproj" -scheme Plinx-iOS \
    -destination "platform=iOS Simulator,id=$UDID" \
    -derivedDataPath "$PLINX_XCODE_DERIVED_DATA_PATH" \
    -only-testing:"Plinx-iOS-UITests/AppStorePreviewUITests/$TEST" >"$OUTPUT/$TEST.log" 2>&1 &
  RUNNER=$!
  # A beat takes under a minute. xcodebuild has been seen to hang before the test starts; give up on it then.
  for _ in $(seq 1 180); do kill -0 "$RUNNER" 2>/dev/null || break; sleep 1; done
  if kill -0 "$RUNNER" 2>/dev/null; then
    kill "$RUNNER" 2>/dev/null
    echo "$TEST did not finish in three minutes and was stopped." >&2
    TEST_STATUS=1
  fi
  wait "$RUNNER" 2>/dev/null || TEST_STATUS=1
  set -e

  kill -INT "$RECORDER" >/dev/null 2>&1 || true
  wait "$RECORDER" 2>/dev/null || true
  RECORDER=""
done

python3 - "$OUTPUT" <<'PY'
import json, re, subprocess, sys
from pathlib import Path

output = Path(sys.argv[1])
FPS, SIDE = 30, 16
# How long after the Home press the Home Screen has settled back into place.
SETTLE = 0.55


def home_screen_moments(movie):
    """Seconds into the movie at which the Home Screen comes up: before the beat, and at its end."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(movie), "-vf", f"fps={FPS},scale={SIDE}:{SIDE},format=gray",
                          "-f", "rawvideo", "-"], capture_output=True, check=True).stdout
    size = SIDE * SIDE
    frames = [raw[i:i + size] for i in range(0, len(raw) - size + 1, size)]
    last = frames[-1]
    home = [sum(abs(a - b) for a, b in zip(frame, last)) / size < 6 for frame in frames]
    # Runs of Home Screen frames at least a third of a second long, as (first frame, one past the last).
    runs, start = [], None
    for index, shown in enumerate(home + [False]):
        if shown and start is None:
            start = index
        elif not shown and start is not None:
            if index - start >= FPS // 3:
                runs.append((start, index))
            start = None
    if len(runs) < 2 or runs[-1][1] != len(frames):
        raise SystemExit(f"{movie.name}: could not find the Home Screen twice; the beat may not have run to its end.")
    # The first run is the Home Screen before the app launched, when the recording caught it.
    return runs[-2][0] / FPS, runs[-1][0] / FPS


marks = {}
for log in sorted(output.glob("test_*.log")):
    times = {}
    for line in log.read_text(errors="replace").splitlines():
        found = re.search(r"PREVIEW_MARK (\S+) ([0-9.]+)", line)
        if found:
            times[found.group(1)] = float(found.group(2))
    if "sync" not in times or "sync.begin" not in times:
        print(f"{log.stem}: no sync marks, so its steps are left out", file=sys.stderr)
        continue
    movie = output / f"{log.stem}.mov"
    began, ended = home_screen_moments(movie)
    pressed_first, pressed_last = times.pop("sync.begin"), times.pop("sync")
    # Between the two presses the recording runs at its own steady rate, a little slower than the clock.
    rate = (ended - began) / (pressed_last - pressed_first)
    for name, time in times.items():
        marks[name] = {"file": movie.name, "at": round(began - SETTLE + (time - pressed_first) * rate, 3), "rate": round(rate, 4)}
json.dump(marks, open(output / "marks.json", "w"), indent=2)
print(f"{len(marks)} marks: " + ", ".join(f"{name} {mark['at']:.1f}s" for name, mark in marks.items()))
PY

echo "Wrote $OUTPUT"
if [[ "$TEST_STATUS" -ne 0 ]]; then
  grep -hE "error:|XCTAssert|failed" "$OUTPUT"/test_*.log | tail -20 >&2 || true
  echo "A beat reported failures; a step above may be missing from its recording." >&2
  exit 1
fi
