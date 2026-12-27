#!/usr/bin/env bash
# Builds beret and runs it from ~/Applications. macOS ties the Accessibility grant to one
# copy of com.kafkade.beret; when several copies are registered (Xcode's build folders,
# /tmp), the permission prompt and the Settings entry can land on the wrong one. This keeps
# exactly one registered copy. Development only.
#
#   bash scripts/run-beret.sh            # build, install, open
#   bash scripts/run-beret.sh --reset    # also clear beret's Accessibility record first
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
BUILD="$ROOT/target/xcode"
APP="$HOME/Applications/beret.app"

xcodegen --spec apple/project.yml --quiet
for scheme in beret BeretTestItems beret-diagnostics; do
  xcodebuild build -project apple/beret.xcodeproj -scheme "$scheme" -destination 'platform=macOS' \
    -derivedDataPath "$BUILD" -quiet
done

osascript -e 'quit app "beret"' 2>/dev/null || true
for _ in 1 2 3 4 5; do pgrep -x beret >/dev/null || break; sleep 1; done

mkdir -p "$HOME/Applications"
rm -rf "$APP"
ditto "$BUILD/Build/Products/Debug/beret.app" "$APP"
# Unregister every other copy (Xcode's DerivedData from test runs, /tmp, the build folder),
# so macOS can't attach the permission request to the wrong one.
"$LSREGISTER" -dump 2>/dev/null | sed -n 's/^path: *\(.*\/beret\.app\) (0x[0-9a-f]*)$/\1/p' | sort -u |
  while IFS= read -r copy; do
    [[ "$copy" == "$APP" ]] || "$LSREGISTER" -u "$copy" 2>/dev/null || true
  done
"$LSREGISTER" -f "$APP"

if [[ "${1:-}" == --reset ]]; then
  tccutil reset Accessibility com.kafkade.beret
fi
open "$APP"
printf 'beret is running from %s\n' "$APP"
printf 'Test icons: open %s --args --items 6 --popover\n' "$BUILD/Build/Products/Debug/BeretTestItems.app"
printf 'Diagnostics: %s snapshot|pointer-trace|input-state\n' "$BUILD/Build/Products/Debug/beret-diagnostics"
