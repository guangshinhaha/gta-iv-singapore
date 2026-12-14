#!/bin/bash
# Builds "Bay Shift.app" into ./build using only the Swift toolchain.
set -e
cd "$(dirname "$0")"
APP="build/Bay Shift.app"
rm -rf "$APP" build/icon.iconset
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -target arm64-apple-macos12.0 -O -o "$APP/Contents/MacOS/BayShift" Sources/*.swift
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Bay Shift</string>
<key>CFBundleDisplayName</key><string>Bay Shift</string>
<key>CFBundleIdentifier</key><string>local.bayshift.singapore</string>
<key>CFBundleExecutable</key><string>BayShift</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>LSApplicationCategoryType</key><string>public.app-category.games</string>
</dict></plist>
PL
"$APP/Contents/MacOS/BayShift" --make-icon build/icon.iconset >/dev/null 2>&1 || true
[ -d build/icon.iconset ] && iconutil -c icns build/icon.iconset -o "$APP/Contents/Resources/AppIcon.icns" || true
codesign --force --deep -s - "$APP"
echo "Built: $APP"
