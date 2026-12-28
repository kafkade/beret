#!/usr/bin/env bash
# Spike #31: one System & App Protection Override case, measured. Development only.
#
#   bash scripts/spike-31-case.sh <case-name>
#
# First set beret's scope by hand in System Settings › Privacy & Security › System & App
# Protection Override (macOS won't let a script change it), then run this and keep your
# hands off the keyboard and mouse for about 40 seconds. It relaunches beret from
# ~/Applications, records whether the self-check passes, whether beret notices a new
# test item, whether a press from the panel opens a test item's menu, and every change
# to the bar's indicators (the transparency indicator among them) with the phase it
# followed. Only beret's own test items are pressed, never another app's.
#
# The report goes to target/spike-31/ (ignored by Git). It names your bar's indicator
# elements but no items; still, keep it on this Mac and copy only the findings.
set -euo pipefail

CASE="${1:?usage: spike-31-case.sh <case-name>}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRODUCTS="$ROOT/target/xcode/Build/Products/Debug"
DIAG="$PRODUCTS/beret-diagnostics"
ITEMS="$PRODUCTS/BeretTestItems.app"
APP="$HOME/Applications/beret.app"
[[ -x "$DIAG" && -d "$ITEMS" && -d "$APP" ]] || {
  echo "Build and install first: bash scripts/run-beret.sh" >&2
  exit 1
}

# Synthetic keys go to whatever has focus: never run beside another UI test run.
# Simulator runs inject their own events and are ignored.
procs="$(ps -axo command=)"
if printf '%s\n' "$procs" | grep -E "UITests-Runner|XCTRunner|xcodebuild test" | grep -v CoreSimulator |
  grep -v "platform=iOS" | grep -qE "UITests-Runner|XCTRunner|platform=macOS"; then
  echo "Another Mac UI test run is active (pgrep -fl 'UITests-Runner|xcodebuild test'); wait for it to finish." >&2
  exit 1
fi

OUT_DIR="$ROOT/target/spike-31"
mkdir -p "$OUT_DIR"
STAMP="$(date +%Y%m%d-%H%M%S)"
REPORT="$OUT_DIR/$STAMP-$CASE.md"
WORK="$(mktemp -d)"
PIDS=()
TEST_ITEMS_PID=""

cleanup() {
  osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1 || true
  [[ -n "$TEST_ITEMS_PID" ]] && kill "$TEST_ITEMS_PID" 2>/dev/null || true
  for pid in "${PIDS[@]}"; do kill "$pid" 2>/dev/null || true; done
  rm -rf "$WORK"
}
trap cleanup EXIT

now() { python3 -c 'import datetime; print(datetime.datetime.now().strftime("%H:%M:%S.%f")[:12])'; }
PHASES="$WORK/phases"
phase() { printf '%s\t%s\n' "$(now)" "$1" >>"$PHASES"; }
beret_log() { grep "beret\[$BERET_PID" "$WORK/log" | grep -v "Read the bar" || true; }
key() { osascript -e "tell application \"System Events\" to key code $1 ${2:-}" >/dev/null; }
hands_off() {
  "$DIAG" input-state >/dev/null || { echo "A key or mouse button is held; stopping." >&2; exit 1; }
}

log stream --level debug --style compact \
  --predicate 'subsystem BEGINSWITH "com.kafkade.beret"' >"$WORK/log" 2>&1 &
PIDS+=($!)
"$DIAG" indicators --watch >"$WORK/indicators" 2>&1 &
PIDS+=($!)
phase "beret running from before"
osascript -e 'quit app "beret"' 2>/dev/null || true
for _ in 1 2 3 4 5; do pgrep -x beret >/dev/null || break; sleep 1; done
phase "baseline: beret quit"
sleep 5
phase "beret launched"
open "$APP"
BERET_PID=""
for _ in $(seq 1 20); do BERET_PID="$(pgrep -x beret || true)"; [[ -n "$BERET_PID" ]] && break; sleep 0.5; done

CHECK="no result within 15 s"
for _ in $(seq 1 30); do
  if line="$(beret_log | grep -E "Self-check (passed|failed)|Accessibility access is off" | tail -1)" && [[ -n "$line" ]]; then
    CHECK="$(printf '%s' "$line" | sed 's/.*menubar\] //')"
    [[ "$line" == *"Self-check failed"* ]] && sleep 1.5 && continue
    break
  fi
  sleep 0.5
done
phase "self-check settled"

# Development builds ask for the hotkey on every launch: take the suggestion.
sleep 1
if osascript -e 'tell application "System Events" to tell process "beret" to exists window "beret'"'"'s shortcut"' 2>/dev/null | grep -q true; then
  phase "scripted: confirm the suggested hotkey (System Events)"
  osascript -e 'tell application "System Events" to tell process "beret" to perform action "AXPress" of button 3 of group 1 of window "beret'"'"'s shortcut"' >/dev/null
fi

WATCH="not checked (beret isn't ready)"
PRESS="not checked (beret isn't ready)"
if [[ "$CHECK" == Self-check\ passed* ]]; then
  phase "test items launched (watching)"
  before="$(grep -c "beret\[$BERET_PID.*Read the bar" "$WORK/log" || true)"
  open -n "$ITEMS" --args --items 2
  sleep 1
  TEST_ITEMS_PID="$(pgrep -n BeretTestItems || true)"
  sleep 2
  after="$(grep -c "beret\[$BERET_PID.*Read the bar" "$WORK/log" || true)"
  if ((after > before)); then WATCH="yes: $((after - before)) reads after the test items appeared"; else WATCH="no reads after the test items appeared"; fi

  hands_off
  phase "scripted: hotkey ⌃⌘B (System Events)"
  key 11 "using {control down, command down}"
  rows=""
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    sleep 0.2
    rows="$("$DIAG" panel 2>/dev/null)" && break
  done
  if [[ -n "$rows" ]]; then
    index="$(printf '%s\n' "$rows" | awk -F'\t' '$3 ~ /^beret test items, / {print $1; exit}')"
    if [[ -z "$index" ]]; then
      PRESS="no test item in the panel (nothing pressed)"
      key 53
    else
      for ((i = 0; i < index; i++)); do hands_off; key 125; sleep 0.15; done
      label="$("$DIAG" panel | awk -F'\t' '$2 == "selected" {print $3}')"
      if [[ "$label" != beret\ test\ items,* ]]; then
        PRESS="selection wasn't a test item (nothing pressed)"
        key 53
      else
        hands_off
        phase "beret: press a test item from the panel (AXPress)"
        key 36
        sleep 1.5
        if grep -E "BeretTestItems.*(menu|popover) opened" "$WORK/log" | grep -q .; then
          PRESS="opened ($label)"
        elif beret_log | grep -qE "couldn't be opened|changed"; then
          PRESS="refused: $(beret_log | grep -E "couldn't be opened|changed" | tail -1 | sed 's/.*menubar\] //')"
        else
          PRESS="nothing opened ($label)"
        fi
        key 53
      fi
    fi
  else
    PRESS="the panel didn't open"
  fi
fi

phase "idle (10 s)"
sleep 10
phase "end"
sleep 0.5

{
  echo "# Spike #31 case: $CASE"
  echo
  echo "- When: $(date '+%Y-%m-%d %H:%M'), macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
  echo "- Self-check: $CHECK"
  echo "- Watching: $WATCH"
  echo "- Press from the panel: $PRESS"
  echo
  echo "## Phases"
  echo
  echo '```text'
  cat "$PHASES"
  echo '```'
  echo
  echo "## Indicator changes (beret-diagnostics indicators --watch)"
  echo
  echo '```text'
  grep -v "^watching" "$WORK/indicators" || true
  echo '```'
  echo
  echo "## beret's log (reads omitted)"
  echo
  echo '```text'
  beret_log | cut -c1-200
  echo '```'
} >"$REPORT"

cat "$REPORT"
echo
echo "Saved to $REPORT"
