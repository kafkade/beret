#!/usr/bin/env bash
# Mac UI tests for the panel (apple/beretUITests). Development only, never in CI: they
# act on the live menu bar through beret's own test items and take the keyboard. Keep
# your hands off the keyboard and mouse while they run (about a minute), and allow beret
# in System & App Protection Override first, or the panel tests skip.
#
#   bash scripts/test-ui.sh
#   bash scripts/test-ui.sh --with-menubaragent-restart   # also restarts MenuBarAgent once
set -euo pipefail

RESTART=0
[[ "${1:-}" == --with-menubaragent-restart ]] && RESTART=1

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# UI test runs share testmanagerd and the keyboard: never run beside another one.
# Simulator runs inject their own events and are ignored.
procs="$(ps -axo command=)"
if printf '%s\n' "$procs" | grep -E "UITests-Runner|XCTRunner|xcodebuild test" | grep -v CoreSimulator |
  grep -v "platform=iOS" | grep -qE "UITests-Runner|XCTRunner|platform=macOS"; then
  echo "Another Mac UI test run is active (pgrep -fl 'UITests-Runner|xcodebuild test'); wait for it to finish." >&2
  exit 1
fi

osascript -e 'quit app "beret"' 2>/dev/null || true
# Test items left from earlier runs would answer for this run's presses.
pgrep -x BeretTestItems | xargs kill 2>/dev/null || true
sleep 1
xcodegen --spec apple/project.yml --quiet
# TEST_RUNNER_-prefixed variables reach the test runner without the prefix.
TEST_RUNNER_BERET_UI_RESTART_MENUBARAGENT="$RESTART" \
  xcodebuild test -project apple/beret.xcodeproj -scheme beret-ui -destination 'platform=macOS' \
  -derivedDataPath "$ROOT/target/xcode-ui" -quiet
