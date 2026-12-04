#!/bin/bash

# Shared loader for the repository's ignored, flat test credential file.
# Callers may report configured/absent state, but must never print values.
#
# `load_plinx_test_credentials` exports only the keys below: the Plex server
# and token for the live library tests, and the live Seerr test's sign-in keys
# (`SeerrLiveTests`). Any other key in the file is ignored.
#
# PLINX_SEERR_REQUEST_TMDB_ID creates a real request on the family's Seerr
# server, so the shared loader never exports it: only
# `plinx_export_seerr_request` does, and only
# `scripts/tests/live_seerr_tests.sh --request` calls that.

plinx_trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

plinx_strip_yaml_quotes() {
  local value="$1"
  if [[ ${#value} -ge 2 && "$value" == \"*\" ]]; then
    value="${value:1:${#value}-2}"
  elif [[ ${#value} -ge 2 && "$value" == \'*\' ]]; then
    value="${value:1:${#value}-2}"
  fi
  printf '%s' "$value"
}

# Exports the named keys from the flat credential file. Never prints a value.
plinx_export_credential_keys() {
  local credentials_file="$1"
  shift
  [[ -f "$credentials_file" ]] || return 1

  while IFS= read -r raw_line || [[ -n "$raw_line" ]]; do
    local line key value wanted
    line="$(plinx_trim "$raw_line")"
    [[ -z "$line" || "$line" == \#* || "$line" != *:* ]] && continue

    key="$(plinx_trim "${line%%:*}")"
    value="$(plinx_trim "${line#*:}")"
    value="$(plinx_strip_yaml_quotes "$value")"

    for wanted in "$@"; do
      if [[ "$key" == "$wanted" ]]; then
        export "$key=$value"
      fi
    done
  done < "$credentials_file"
}

load_plinx_test_credentials() {
  plinx_export_credential_keys "$1" \
    PLINX_PLEX_SERVER_URL PLINX_PLEX_TOKEN \
    PLINX_SEERR_URL PLINX_SEERR_KID_PROFILE PLINX_SEERR_KID_PIN || return 1

  [[ -n "${PLINX_PLEX_SERVER_URL:-}" && -n "${PLINX_PLEX_TOKEN:-}" ]]
}

# The live Seerr test's opt-in request: exports PLINX_SEERR_REQUEST_TMDB_ID and
# PLINX_SEERR_SEND_REQUEST=1, which the test needs both of before it sends a
# request. Only `live_seerr_tests.sh --request` calls this.
plinx_export_seerr_request() {
  plinx_export_credential_keys "$1" PLINX_SEERR_REQUEST_TMDB_ID || return 1
  [[ -n "${PLINX_SEERR_REQUEST_TMDB_ID:-}" ]] || return 1
  export PLINX_SEERR_SEND_REQUEST=1
}

# The live Seerr test needs the family's Seerr address, the owner's Plex token
# (only to switch to the kid on plex.tv) and the kid's Plex Home user name.
plinx_has_seerr_test_credentials() {
  [[ -n "${PLINX_SEERR_URL:-}" && -n "${PLINX_PLEX_TOKEN:-}" && -n "${PLINX_SEERR_KID_PROFILE:-}" ]]
}
