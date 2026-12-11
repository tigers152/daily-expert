#!/bin/bash
# Builds the macOS app with Command Line Tools only (no Xcode). Brought over from the Mac mini build 0.32.
# Run it from anywhere: bash KnowItAll/build-cli.sh. It works in this folder (the Xcode project folder).
# Output: build-cli/KnowItAll.app. Compiler output: build-cli.log. Both are git-ignored.
cd "$(dirname "$0")"
LOG="$(pwd)/build-cli.log"
OUT=build-cli; APP="$OUT/KnowItAll.app"
{
echo "build start $(date)"
swiftc --version
rm -rf "$OUT" 2>/dev/null || mv "$OUT" "/tmp/kia-old-build-$$"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
SDK=$(xcrun --sdk macosx --show-sdk-path); echo "sdk $SDK"
# This CLT install ships two module maps that both define SwiftBridging.
# Hide the duplicate for this compile only through a VFS overlay (same fix as Jarvis). CLT is not edited.
CACHE="$(pwd)/.build-cache"; mkdir -p "$CACHE"
DUP=/Library/Developer/CommandLineTools/usr/include/swift/module.modulemap
OVERLAY_ARGS=()
if grep -q "module SwiftBridging" "$DUP" 2>/dev/null && grep -q "module SwiftBridging" "${DUP%/*}/bridging.modulemap" 2>/dev/null; then
  echo "// duplicate SwiftBridging suppressed for this build" > "$CACHE/empty.modulemap"
  printf '{"version":0,"roots":[{"type":"file","name":"%s","external-contents":"%s"}]}' "$DUP" "$CACHE/empty.modulemap" > "$CACHE/overlay.json"
  OVERLAY_ARGS=(-vfsoverlay "$CACHE/overlay.json" -Xcc -ivfsoverlay -Xcc "$CACHE/overlay.json")
  echo "SwiftBridging overlay on"
fi
swiftc -sdk "$SDK" -target arm64-apple-macos14.0 -swift-version 5 -O \
  -parse-as-library -module-name KnowItAll -module-cache-path "$CACHE/module-cache" "${OVERLAY_ARGS[@]}" \
  -o "$APP/Contents/MacOS/KnowItAll" $(find KnowItAll -name '*.swift' | sort)
RC=$?
echo "swiftc exit=$RC"
if [ $RC -eq 0 ]; then
  cp KnowItAll/Content/*.json "$APP/Contents/Resources/"
  cp KnowItAll/Sounds/*.wav "$APP/Contents/Resources/" 2>/dev/null
  IS=$(mktemp -d)/AppIcon.iconset; mkdir -p "$IS"; A=KnowItAll/Assets.xcassets/AppIcon.appiconset
  for s in 16 32 128 256 512; do cp "$A/mac_${s}@1x.png" "$IS/icon_${s}x${s}.png"; cp "$A/mac_${s}@2x.png" "$IS/icon_${s}x${s}@2x.png"; done
  iconutil -c icns "$IS" -o "$APP/Contents/Resources/AppIcon.icns" && echo "icon ok"
  cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.buckbaker.knowitall</string>
<key>CFBundleName</key><string>Know-It-All</string>
<key>CFBundleDisplayName</key><string>Know-It-All</string>
<key>CFBundleExecutable</key><string>KnowItAll</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$(cat VERSION)</string>
<key>CFBundleVersion</key><string>$(cut -d. -f2 VERSION)</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PL
  codesign --force --sign - "$APP" && codesign --verify "$APP" && echo "signed adhoc"
fi
# Headless content check with the app's own model (tools/content-check)
swiftc -sdk "$SDK" -target arm64-apple-macos14.0 -swift-version 5 -module-cache-path "$CACHE/module-cache" "${OVERLAY_ARGS[@]}" \
  -o "$OUT/content-check" KnowItAll/Models/Content.swift ../tools/content-check/main.swift && "$OUT/content-check" KnowItAll/Content
echo "content-check exit=$?"
echo "build end $(date)"
} > "$LOG" 2>&1
grep -c "error:" "$LOG" | sed 's/^/errors: /' >> "$LOG"
