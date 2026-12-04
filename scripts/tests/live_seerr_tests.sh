#!/bin/bash

# Runs the live Seerr check (`SeerrLiveTests`) against the family's own Seerr
# server, for the owner's verification before Seerr ships to kids
# (docs/product/seerr-discover.md, step 8).
#
# Reads PLINX_SEERR_URL, PLINX_PLEX_TOKEN and PLINX_SEERR_KID_PROFILE (and the
# optional PLINX_SEERR_KID_PIN) from repository-root test_creds.yaml. Values are
# never printed.
#
# Usage:
#   scripts/tests/live_seerr_tests.sh [--request] [destination]
#
# Without --request no request is ever sent, even when test_creds.yaml sets
# PLINX_SEERR_REQUEST_TMDB_ID: the shared loader never exports that key. With
# --request and that key set, the script also sets PLINX_SEERR_SEND_REQUEST=1,
# and the test asks for that title as the kid only with both: a real pending
# request on the server, owned by the kid's Seerr user, which a parent
# approves or declines in Seerr.

if [ -z "${BASH_VERSION:-}" ]; then
  exec /bin/bash "$0" "$@"
fi

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
source "$PROJECT_ROOT/scripts/build_environment.sh"
source "$PROJECT_ROOT/scripts/support/test_credentials.sh"

SENDS_REQUEST=0
if [[ "${1:-}" == "--request" ]]; then
  SENDS_REQUEST=1
  shift
fi

CREDENTIALS_FILE="${PLINX_TEST_CREDENTIALS_FILE:-$PROJECT_ROOT/test_creds.yaml}"
LOG_PATH="${TMPDIR:-/tmp}/plinx_live_seerr.log"
RESULT_BUNDLE="$(mktemp -d "${TMPDIR:-/tmp}/plinx-live-seerr-result.XXXXXX")/Plinx_live_seerr.xcresult"
LIVE_DERIVED_DATA="$(mktemp -d "${TMPDIR:-/tmp}/plinx-live-seerr-derived.XXXXXX")"
TEST_CLASS="Plinx-iOS-UnitTests/SeerrLiveTests"
REQUIRED_TEST_CASE="test_liveSeerr_kidSignsInSeesOnlyAllowedTitlesAndLogsOut"
REQUEST_TEST_CASE="test_liveSeerr_optInRequestIsTheKidsOwnAndWaitsForAParent"
RED=$'\033[0;31m'
GREEN=$'\033[0;32m'
BLUE=$'\033[0;34m'
YELLOW=$'\033[1;33m'
NC=$'\033[0m'

info() { echo "${BLUE}[info]${NC} $*"; }
warn() { echo "${YELLOW}[warn]${NC} $*"; }
pass() { echo "${GREEN}[pass]${NC} $*"; }
fail() { echo "${RED}[fail]${NC} $*"; }

# The result bundle records the test run's environment, so it never outlives
# the run; the log keeps the summary the test prints.
cleanup() {
  rm -rf "$(dirname "$RESULT_BUNDLE")" "$LIVE_DERIVED_DATA"
}
trap cleanup EXIT

# XCTest's own failure and skip lines; their messages never carry a value.
print_failures() {
  grep -E "error: -\[|Test skipped|Test Case .*(failed|skipped)|\*\* TEST FAILED \*\*" "$LOG_PATH" | tail -20 || true
}

discover_ios_destination() {
  python3 - <<'PY'
import json
import subprocess
import sys

try:
    raw = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"], text=True)
    data = json.loads(raw)
except Exception:
    sys.exit(1)

for runtime, devices in data.get("devices", {}).items():
    if "iOS" not in runtime:
        continue
    for device in devices:
        if device.get("isAvailable", True) and device.get("name", "").startswith("iPhone") and device.get("udid"):
            print(f"platform=iOS Simulator,id={device['udid']}")
            sys.exit(0)
sys.exit(1)
PY
}

load_credentials() {
  # The Plex server URL is not needed here, so the loader's own check is not used.
  load_plinx_test_credentials "$CREDENTIALS_FILE" || true
  if ! plinx_has_seerr_test_credentials; then
    fail "PLINX_SEERR_URL, PLINX_PLEX_TOKEN and PLINX_SEERR_KID_PROFILE must be set in test_creds.yaml"
    return 1
  fi
  pass "Seerr live credentials loaded"
  if [[ -n "${PLINX_SEERR_KID_PIN:-}" ]]; then
    info "The kid's Plex Home PIN is set"
  fi

  # The shell may carry the request keys from an earlier run; only --request
  # sets them, from test_creds.yaml.
  unset PLINX_SEERR_REQUEST_TMDB_ID PLINX_SEERR_SEND_REQUEST
  if [[ "$SENDS_REQUEST" -eq 1 ]]; then
    if ! plinx_export_seerr_request "$CREDENTIALS_FILE"; then
      fail "--request needs PLINX_SEERR_REQUEST_TMDB_ID in test_creds.yaml"
      return 1
    fi
    warn "--request: the test will create a real pending request on the Seerr server as the kid"
  elif (plinx_export_seerr_request "$CREDENTIALS_FILE"); then
    # Checked in a subshell, so nothing is exported.
    info "PLINX_SEERR_REQUEST_TMDB_ID is set, but no request is sent without --request"
  fi
}

run_tests() {
  local destination="$1"

  info "Generating Xcode project"
  (
    cd "$PROJECT_ROOT/PlinxApp"
    bash "$PROJECT_ROOT/scripts/generate_xcodeproj.sh" >"${TMPDIR:-/tmp}/plinx_xcodegen_live_seerr.log" 2>&1
  )

  : >"$LOG_PATH"
  info "Running $TEST_CLASS"
  info "Destination: $destination"

  set +e
  (
    cd "$PROJECT_ROOT"
    xcodebuild test \
      -project PlinxApp/Plinx.xcodeproj \
      -scheme Plinx-iOS \
      -destination "$destination" \
      -derivedDataPath "$LIVE_DERIVED_DATA" \
      -resultBundlePath "$RESULT_BUNDLE" \
      -only-testing:"$TEST_CLASS"
  ) >"$LOG_PATH" 2>&1
  local exit_code=$?
  set -e

  # Only the test's own tagged summary and XCTest's results are printed. The
  # full log can also hold the system's networking messages, which may name
  # the server; it stays on this Mac.
  grep -F "[seerr-live]" "$LOG_PATH" | awk '!seen[$0]++' || true
  grep -E "Executed [0-9]+ tests" "$LOG_PATH" | tail -1 || true

  if ! grep -q "$REQUIRED_TEST_CASE.*passed" "$LOG_PATH"; then
    fail "$REQUIRED_TEST_CASE did not pass"
    print_failures
    echo "Full log: $LOG_PATH"
    return 1
  fi
  pass "$REQUIRED_TEST_CASE passed"

  if [[ "$SENDS_REQUEST" -eq 1 ]]; then
    if grep -q "$REQUEST_TEST_CASE.*passed" "$LOG_PATH"; then
      pass "$REQUEST_TEST_CASE passed: the request is the kid's own and waits in Seerr"
    else
      fail "$REQUEST_TEST_CASE did not pass"
      exit_code=1
    fi
  fi

  if [[ $exit_code -ne 0 ]]; then
    print_failures
    echo "Full log: $LOG_PATH"
    return $exit_code
  fi
  echo "Log: $LOG_PATH"
}

main() {
  load_credentials
  # Tooling contract: stop after reading the credentials, saying only whether
  # a request would be sent (scripts/tests/test_tooling_contracts.sh).
  if [[ "${PLINX_LIVE_SEERR_PREFLIGHT:-0}" == "1" ]]; then
    if [[ -n "${PLINX_SEERR_REQUEST_TMDB_ID:-}" && "${PLINX_SEERR_SEND_REQUEST:-}" == "1" ]]; then
      echo "preflight: sends a request"
    else
      echo "preflight: sends no request"
    fi
    return 0
  fi
  local destination="${1:-}"
  if [[ -z "$destination" ]]; then
    destination="$(discover_ios_destination || true)"
  fi
  if [[ -z "$destination" ]]; then
    destination='platform=iOS Simulator,name=iPhone 17'
  fi
  run_tests "$destination"
}

main "$@"
