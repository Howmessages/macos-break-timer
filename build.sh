#!/bin/zsh
set -e
cd "$(dirname "$0")"
swift build -c release
APP="/Applications/Break Timer.app"
pkill -x BreakTimer || true
for i in {1..50}; do pgrep -x BreakTimer >/dev/null || break; sleep 0.1; done
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp .build/release/BreakTimer "$APP/Contents/MacOS/BreakTimer"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Break Timer</string>
<key>CFBundleIdentifier</key><string>local.breaktimer</string>
<key>CFBundleExecutable</key><string>BreakTimer</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
open "$APP"
echo "Installed and started $APP"
