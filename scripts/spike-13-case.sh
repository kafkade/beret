#!/usr/bin/env bash
# Spike #13: recovery cases Phase 0 didn't measure. Development only.
#
#   bash scripts/spike-13-case.sh bundle-removed        # the app moved away while it runs
#   bash scripts/spike-13-case.sh revoke                # beret's permission reset (tccutil)
#   bash scripts/spike-13-case.sh menubaragent-restart --go-ahead
#   bash scripts/spike-13-case.sh logout-before         # then log out, log in, and run:
#   bash scripts/spike-13-case.sh logout-after
#
# Each case records, without listing your items: whether the bar's order and placement
# are the same before and after, a fingerprint of MenuBarAgent's
# TrailingItemPreferredPositions (never its contents), and beret's log. Reports go to
# target/spike-13/ (ignored by Git). `revoke` takes away beret's permission: you'll grant
# it again in System & App Protection Override afterwards. `menubaragent-restart`
# restarts the menu bar for everyone on this Mac, so it needs --go-ahead.
set -euo pipefail

CASE="${1:?usage: spike-13-case.sh bundle-removed | revoke | menubaragent-restart --go-ahead | logout-before | logout-after}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRODUCTS="$ROOT/target/xcode/Build/Products/Debug"
DIAG="$PRODUCTS/beret-diagnostics"
ITEMS="$PRODUCTS/BeretTestItems.app"
APP="$HOME/Applications/beret.app"
[[ -x "$DIAG" && -d "$ITEMS" && -d "$APP" ]] || {
  echo "Build and install first: bash scripts/run-beret.sh" >&2
  exit 1
}

OUT_DIR="$ROOT/target/spike-13"
mkdir -p "$OUT_DIR"
REPORT="$OUT_DIR/$(date +%Y%m%d-%H%M%S)-$CASE.md"
WORK="$(mktemp -d)"
LOG_PID=""
cleanup() {
  [[ -n "$LOG_PID" ]] && kill "$LOG_PID" 2>/dev/null || true
  # Never lose the app: put a moved bundle back before the work folder goes.
  if [[ -d "$WORK/beret.app" && ! -e "$APP" ]]; then mv "$WORK/beret.app" "$APP"; fi
  rm -rf "$WORK"
}
trap cleanup EXIT

now() { python3 -c 'import datetime; print(datetime.datetime.now().strftime("%H:%M:%S.%f")[:12])'; }
ms_since() { python3 -c "import time; print(round((time.time() - $1) * 1000))"; }
epoch() { python3 -c 'import time; print(time.time())'; }
NOTES="$WORK/notes"
note() { printf -- '- %s\n' "$*" | tee -a "$NOTES"; }

# The bar without beret's own items or the test items: what must never change.
bar() { "$DIAG" snapshot 2>/dev/null | grep -v '^overflow:' | grep -v kafkade | cut -f1-3; }
positions() { defaults read com.apple.MenuBarAgent TrailingItemPreferredPositions 2>/dev/null | shasum | cut -c1-12; }
compare_bar() {
  if diff -q "$1" "$2" >/dev/null; then note "$3: same items, order and placement"; else
    note "$3: **changed** ($(diff "$1" "$2" | grep -c '^[<>]') lines differ; compare with beret-diagnostics snapshot)"
  fi
}
compare_positions() {
  if [[ "$1" == "$(positions)" ]]; then note "TrailingItemPreferredPositions: unchanged"; else
    note "TrailingItemPreferredPositions: changed"
  fi
}
beret_ready() { "$DIAG" snapshot 2>/dev/null | grep -q "com.kafkade.beret.item"; }
# Whether beret can read the bar: a new test item must produce a read within 3 s.
beret_reading() {
  local before after pid
  before="$(grep -c "Read the bar" "$WORK/log" || true)"
  open -n "$ITEMS" --args --items 1
  sleep 3
  pid="$(pgrep -n BeretTestItems || true)"
  [[ -n "$pid" ]] && kill "$pid" 2>/dev/null
  sleep 1
  after="$(grep -c "Read the bar" "$WORK/log" || true)"
  ((after > before))
}
require_reading() {
  if beret_reading; then note "beret is reading the bar"; else
    note "**beret isn't reading the bar** (no permission?): its part of this case isn't valid"
  fi
}
wait_for_log() { # pattern, seconds
  local end=$((SECONDS + $2))
  while ((SECONDS < end)); do grep -qE "$1" "$WORK/log" && return 0; sleep 0.1; done
  return 1
}

log stream --level debug --style compact \
  --predicate 'subsystem BEGINSWITH "com.kafkade.beret"' >"$WORK/log" 2>&1 &
LOG_PID=$!
sleep 1

case "$CASE" in
bundle-removed)
  pgrep -x beret >/dev/null || { open "$APP"; sleep 4; }
  bar >"$WORK/before"; P_BEFORE="$(positions)"
  PID="$(pgrep -x beret)"
  note "beret running (pid $PID); moving its app bundle away"
  mv "$APP" "$WORK/beret.app"
  sleep 3
  if kill -0 "$PID" 2>/dev/null; then note "after 3 s without its bundle: still running"; else note "after 3 s without its bundle: **exited**"; fi
  open -n "$ITEMS" --args --items 1
  sleep 3
  if grep -q "beret\[$PID.*Read the bar" "$WORK/log"; then note "a new test item was still noticed"; else note "a new test item was **not** noticed"; fi
  pgrep -n BeretTestItems | xargs kill 2>/dev/null || true
  sleep 1
  start="$(epoch)"
  kill -TERM "$PID"
  for _ in $(seq 1 200); do beret_ready || break; sleep 0.05; done
  if beret_ready; then note "after SIGTERM, beret's items were **still in the bar after 10 s**"; else
    note "after SIGTERM, beret's items left the bar in $(ms_since "$start") ms"
  fi
  mv "$WORK/beret.app" "$APP"
  open "$APP"
  if wait_for_log "Self-check passed" 15; then note "bundle restored and relaunched: self-check passed"; else note "bundle restored and relaunched: **no self-check pass within 15 s**"; fi
  sleep 1
  bar >"$WORK/after"
  compare_bar "$WORK/before" "$WORK/after" "the rest of the bar"
  compare_positions "$P_BEFORE"
  ;;
revoke)
  pgrep -x beret >/dev/null || { open "$APP"; sleep 4; }
  require_reading
  bar >"$WORK/before"
  start="$(epoch)"
  tccutil reset Accessibility com.kafkade.beret >/dev/null
  note "$(now) permission reset with tccutil; waiting up to 60 s with the bar left alone"
  if wait_for_log "Accessibility access is off|The session ended|Waiting for the Accessibility" 60; then
    note "beret noticed in $(ms_since "$start") ms: $(grep -E "Accessibility access is off|The session ended|Waiting for the Accessibility" "$WORK/log" | head -1 | sed 's/.*\] //')"
    note "(\"Accessibility access is off\" comes from a refused read; a trust notification ends the session without it)"
  else
    note "beret **didn't notice within 60 s** with no bar change"
    start="$(epoch)"
    open -n "$ITEMS" --args --items 1
    if wait_for_log "Accessibility access is off|The session ended" 5; then
      note "after a bar change, beret noticed in $(ms_since "$start") ms (on its next read)"
    fi
    pid="$(pgrep -n BeretTestItems || true)"
    [[ -n "$pid" ]] && kill "$pid" 2>/dev/null
  fi
  sleep 1
  bar >"$WORK/after"
  compare_bar "$WORK/before" "$WORK/after" "the rest of the bar"
  if osascript -e 'tell application "System Events" to tell process "beret" to exists window "Welcome to beret"' 2>/dev/null | grep -q true; then
    note "the onboarding window is showing"
  else
    note "the onboarding window isn't showing"
  fi
  echo
  echo "Now grant beret again: System Settings › Privacy & Security › System & App Protection Override."
  echo "If beret isn't listed, macOS has put it on its \"recently denied\" list; from a terminal with Full"
  echo "Disk Access: defaults delete com.apple.universalaccess axAuthWarnRecentlyDeniedApplications,"
  echo "then quit and reopen beret (quickstart Scenario 1, troubleshooting)."
  ;;
menubaragent-restart)
  [[ "${2:-}" == --go-ahead ]] || { echo "This restarts the menu bar; rerun with --go-ahead." >&2; exit 1; }
  pgrep -x beret >/dev/null || { open "$APP"; sleep 4; }
  require_reading
  bar >"$WORK/before"; P_BEFORE="$(positions)"
  old_pid="$(pgrep -x -u "$(id -u)" MenuBarAgent | head -1)"
  mark="$(wc -l <"$WORK/log")"
  start="$(epoch)"
  killall -u "$USER" MenuBarAgent
  note "$(now) MenuBarAgent restarted (was pid $old_pid)"
  # Time it against the replacement process, not the one still exiting.
  new_pid=""
  readable_ms=""
  for _ in $(seq 1 100); do
    new_pid="$(pgrep -x -u "$(id -u)" MenuBarAgent | head -1 || true)"
    if [[ -n "$new_pid" && "$new_pid" != "$old_pid" ]] && "$DIAG" snapshot >/dev/null 2>&1; then
      readable_ms="$(ms_since "$start")"
      break
    fi
    sleep 0.1
  done
  if [[ -n "$readable_ms" ]]; then
    note "the bar could be read again after $readable_ms ms (new pid $new_pid)"
  elif [[ -n "$new_pid" && "$new_pid" != "$old_pid" ]]; then
    note "**a new MenuBarAgent (pid $new_pid) started, but the bar couldn't be read for 10 s**"
  else
    note "**no new MenuBarAgent within 10 s**"
  fi
  sleep 5
  if bar >"$WORK/after"; then
    compare_bar "$WORK/before" "$WORK/after" "the bar after the restart"
  else
    note "**couldn't read the bar after the restart** (no comparison)"
  fi
  compare_positions "$P_BEFORE"
  # Only what beret logged after the restart counts, in order: attached to the new
  # process, then checked.
  after_restart="$(tail -n "+$((mark + 1))" "$WORK/log")"
  if [[ -n "$new_pid" ]] && awk -v pid="pid $new_pid)" 'index($0, "Watching MenuBarAgent (" pid) {seen = 1} seen && /Self-check passed/ {ok = 1} END {exit !ok}' <<<"$after_restart"; then
    note "beret re-attached to the new MenuBarAgent and passed its self-check"
  else
    note "beret **didn't re-attach to the new MenuBarAgent and pass a self-check** within 5 s"
  fi
  if notice="$(osascript -e 'tell application "System Events" to tell process "beret" to exists window "beret"' 2>/dev/null)"; then
    if [[ "$notice" == true ]]; then note "**the safe-mode notice is showing**"; else note "no safe-mode notice"; fi
  else
    note "couldn't check for the safe-mode notice (System Events didn't answer)"
  fi
  ;;
logout-before)
  bar >"$OUT_DIR/logout-bar.txt"
  positions >"$OUT_DIR/logout-positions.txt"
  ps -o lstart= -p "$(pgrep -x loginwindow | head -1)" >"$OUT_DIR/logout-session.txt"
  note "saved the bar's order and the positions fingerprint in $OUT_DIR (they list your bar: local only)"
  echo "Now log out and back in, then run: bash scripts/spike-13-case.sh logout-after"
  ;;
logout-after)
  [[ -f "$OUT_DIR/logout-bar.txt" ]] || { echo "Run logout-before first." >&2; exit 1; }
  # A real logout ends every process of the session, beret's included.
  if [[ -f "$OUT_DIR/logout-session.txt" && "$(cat "$OUT_DIR/logout-session.txt")" == "$(ps -o lstart= -p "$(pgrep -x loginwindow | head -1)")" ]]; then
    echo "loginwindow hasn't restarted since logout-before: log out and back in first." >&2
    exit 1
  fi
  pgrep -x beret >/dev/null || { open "$APP"; sleep 4; }
  bar >"$WORK/after"
  compare_bar "$OUT_DIR/logout-bar.txt" "$WORK/after" "the bar after logout and login"
  compare_positions "$(cat "$OUT_DIR/logout-positions.txt")"
  rm -f "$OUT_DIR/logout-bar.txt" "$OUT_DIR/logout-positions.txt" "$OUT_DIR/logout-session.txt"
  ;;
*)
  echo "unknown case: $CASE" >&2
  exit 64
  ;;
esac

{
  echo "# Spike #13 case: $CASE"
  echo
  echo "- When: $(date '+%Y-%m-%d %H:%M'), macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
  cat "$NOTES"
  echo
  echo "## beret's log (reads omitted)"
  echo
  echo '```text'
  grep "beret\[" "$WORK/log" | grep -v "Read the bar" | cut -c1-200 || true
  echo '```'
} >"$REPORT"
echo
echo "Saved to $REPORT"
