#!/bin/bash
# Does iOS break a line inside "Qur’an" on a Japanese iPhone, and does naming the language stop it?
say() { echo "::notice title=$1::$2"; }
KIT="$(cd "$(dirname "$0")" && pwd)"; ID=com.abdullahaziz.TypesetCheck; APP=.variants/Typeset.app; rm -rf $APP; mkdir -p $APP/en.lproj
U=$(xcrun simctl list devices booted | grep -F "iPhone" | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
[ -n "$U" ] || { U=$(xcrun simctl list devices available | grep -F "    iPhone " | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/'); xcrun simctl boot "$U"; xcrun simctl bootstatus "$U" -b > /dev/null; }
xcrun -sdk iphonesimulator swiftc -parse-as-library -swift-version 5 -target "$(uname -m)-apple-ios18.0-simulator" "$KIT/TypesetCheck.swift" -o $APP/TypesetCheck 2> .variants/typeset.err \
  || { say typeset "does not build: $(grep -aoE 'error: .{0,160}' .variants/typeset.err | head -2 | tr '\n' ' ')"; exit 0; }
echo '"CFBundleDisplayName" = "Typeset";' > $APP/en.lproj/InfoPlist.strings
cat > $APP/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$ID</string><key>CFBundleExecutable</key><string>TypesetCheck</string>
<key>CFBundleName</key><string>TypesetCheck</string><key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleDevelopmentRegion</key><string>en</string><key>MinimumOSVersion</key><string>18.0</string>
<key>CFBundleLocalizations</key><array><string>en</string></array>
<key>UIDeviceFamily</key><array><integer>1</integer></array><key>UILaunchScreen</key><dict/>
</dict></plist>
PLIST
codesign -f -s - $APP 2>/dev/null; xcrun simctl install "$U" $APP
for l in "(ja, en)" "(en)"; do
  xcrun simctl terminate "$U" $ID 2>/dev/null; xcrun simctl launch "$U" $ID -AppleLanguages "$l" -AppleLocale ja_JP > /dev/null 2>&1; sleep 9
  say typeset "$(cat "$(xcrun simctl get_app_container "$U" $ID data)/Documents/typeset.txt" 2>/dev/null || echo 'said nothing')"
done
exit 0
