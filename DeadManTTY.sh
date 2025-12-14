#!/usr/bin/env bash
set -Eeuo pipefail

############################################
# CONFIG
############################################
START_TS="$(date '+%Y-%m-%d_%H-%M-%S')"
LOGFILE="./deadmantty_${START_TS}.txt"

WATCH_UTMP="/var/run/utmp"
WATCH_SESS="/run/systemd/sessions"

EVENT_COOLDOWN=5   # seconds to suppress duplicate semantic events

############################################
# COLORS
############################################
RED="\033[31m"
GREEN="\033[32m"
CYAN="\033[36m"
YELLOW="\033[33m"
RESET="\033[0m"

############################################
# TABLE HELPERS
############################################
print_header() {
  printf "%-19s %-8s %-32s %-12s %-10s\n" \
    "TIME" "EVENT" "DETAIL" "OBJECT" "UPTIME"
  printf '%.0s-' {1..95}
  echo
}

print_row() {
  local color="$1"; shift
  printf "${color}%-19s %-8s %-32s %-12s %-10s${RESET}\n" "$@"
}

log_row() {
  printf "%-19s %-8s %-32s %-12s %-10s\n" "$@" >> "$LOGFILE"
}

############################################
# INIT LOGFILE
############################################
{
  echo "DeadManTTY — Dirty Mode (classified + coalesced)"
  echo "Host: $(hostname)"
  echo "Started: $(date)"
  echo
  print_header
} > "$LOGFILE"

print_header

############################################
# STATE SNAPSHOT FUNCTIONS
############################################
snapshot_sessions() {
  loginctl list-sessions --no-legend 2>/dev/null | awk '{print $1}' | sort
}

############################################
# BASELINES
############################################
LAST_UPTIME="$(cut -d' ' -f1 /proc/uptime)"
LAST_SESSIONS="$(snapshot_sessions)"

LAST_EVENT_TYPE=""
LAST_EVENT_TIME=0

############################################
# MAIN WATCH LOOP
############################################
inotifywait -m \
  -e create -e delete -e modify -e moved_to -e moved_from \
  --format '%T %e %f' \
  --timefmt '%F %T' \
  "$WATCH_UTMP" "$WATCH_SESS" 2>/dev/null |

while read -r TIME EVENT FILE; do
  NOW_EPOCH="$(date +%s)"
  NOW_UPTIME="$(cut -d' ' -f1 /proc/uptime)"
  UPTIME_DELTA="$(awk -v n="$NOW_UPTIME" -v l="$LAST_UPTIME" 'BEGIN{print n-l}')"

  CURRENT_SESSIONS="$(snapshot_sessions)"

  ##########################################
  # CLASSIFICATION
  ##########################################
  EVENT_TYPE=""
  DETAIL=""
  COLOR=""

  # WAKE: uptime jump + session rewrite
  if awk "BEGIN{exit !($UPTIME_DELTA > 5)}"; then
    EVENT_TYPE="WAKE"
    DETAIL="System resumed (session reattach)"
    COLOR="$RED"

  # LOGIN: session count increased
  elif comm -13 <(echo "$LAST_SESSIONS") <(echo "$CURRENT_SESSIONS") | grep -q .; then
    EVENT_TYPE="LOGIN"
    DETAIL="New session created"
    COLOR="$CYAN"

  # LOGOUT: session count decreased
  elif comm -23 <(echo "$LAST_SESSIONS") <(echo "$CURRENT_SESSIONS") | grep -q .; then
    EVENT_TYPE="LOGOUT"
    DETAIL="Session removed"
    COLOR="$YELLOW"

  # UNLOCK: sessions unchanged but rewritten
  else
    EVENT_TYPE="UNLOCK"
    DETAIL="Session refreshed (unlock)"
    COLOR="$GREEN"
  fi

  ##########################################
  # COALESCING (SUPPRESS BURSTS)
  ##########################################
  if [[ "$EVENT_TYPE" == "$LAST_EVENT_TYPE" ]] && \
     (( NOW_EPOCH - LAST_EVENT_TIME < EVENT_COOLDOWN )); then
    continue
  fi

  LAST_EVENT_TYPE="$EVENT_TYPE"
  LAST_EVENT_TIME="$NOW_EPOCH"

  ##########################################
  # OUTPUT
  ##########################################
  print_row "$COLOR" "$TIME" "$EVENT_TYPE" "$DETAIL" "$FILE" "$NOW_UPTIME"
  log_row  "$TIME" "$EVENT_TYPE" "$DETAIL" "$FILE" "$NOW_UPTIME"

  ##########################################
  # UPDATE BASELINES
  ##########################################
  LAST_UPTIME="$NOW_UPTIME"
  LAST_SESSIONS="$CURRENT_SESSIONS"

done
