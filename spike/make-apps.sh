#!/bin/zsh
# Builds the helper binary and wraps it into three LSUIElement test apps under spike/apps/.
set -e
cd "${0:A:h}"
swift build -c release --product helper >/dev/null
for role in multi single manager; do
  app="apps/BeretSpike-$role.app"
  rm -rf "$app"; mkdir -p "$app/Contents/MacOS"
  cp .build/release/helper "$app/Contents/MacOS/BeretSpike-$role"
  cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.kafkade.beret.spike.$role</string>
<key>CFBundleName</key><string>BeretSpike-$role</string>
<key>CFBundleExecutable</key><string>BeretSpike-$role</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
  codesign -s - --force "$app" >/dev/null 2>&1
done
echo built
