#!/bin/bash

# Shared loader for the repository's ignored, flat test credential file.
# Callers may report configured/absent state, but must never print values.
#
# Only the keys below are exported: the Plex server and token for the live
# library tests, and the live Seerr test's keys (`SeerrLiveTests`). Any other
# key in the file is ignored.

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

load_plinx_test_credentials() {
  local credentials_file="$1"
  [[ -f "$credentials_file" ]] || return 1

  while IFS= read -r raw_line || [[ -n "$raw_line" ]]; do
    local line key value
    line="$(plinx_trim "$raw_line")"
    [[ -z "$line" || "$line" == \#* || "$line" != *:* ]] && continue

    key="$(plinx_trim "${line%%:*}")"
    value="$(plinx_trim "${line#*:}")"
    value="$(plinx_strip_yaml_quotes "$value")"

    case "$key" in
      PLINX_PLEX_SERVER_URL|PLINX_PLEX_TOKEN|PLINX_SEERR_URL|PLINX_SEERR_KID_PROFILE|PLINX_SEERR_KID_PIN|PLINX_SEERR_REQUEST_TMDB_ID)
        export "$key=$value"
        ;;
    esac
  done < "$credentials_file"

  [[ -n "${PLINX_PLEX_SERVER_URL:-}" && -n "${PLINX_PLEX_TOKEN:-}" ]]
}

# The live Seerr test needs the family's Seerr address, the owner's Plex token
# (only to switch to the kid on plex.tv) and the kid's Plex Home user name.
plinx_has_seerr_test_credentials() {
  [[ -n "${PLINX_SEERR_URL:-}" && -n "${PLINX_PLEX_TOKEN:-}" && -n "${PLINX_SEERR_KID_PROFILE:-}" ]]
}
