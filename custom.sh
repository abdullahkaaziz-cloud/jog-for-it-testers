#!/bin/bash
# After `screens` (its debug build is installed): the new screens in other languages, and the smallest iPhone in English.
[ -d .build-sim/Build/Products/Debug-iphonesimulator/QuranPhoneLab.app ] || { bash Tools/tilawa/fetch.sh --no-full; QR_SIMULATOR="iPhone 17e" bash Tools/design/screens.sh none; }
ROOT=$1; B=com.abdullahaziz.QuranPhoneLab; OUT=.build-screens; APP=.build-sim/Build/Products/Debug-iphonesimulator/QuranPhoneLab.app
udid() { xcrun simctl list devices available | grep -F "    $1 (" | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/'; }
U=$(udid "iPhone 17e"); xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b > /dev/null
shoot() { xcrun simctl launch --terminate-running-process "$U" $B "${@:3}" > /dev/null; sleep "$2"; xcrun simctl io "$U" screenshot "$OUT/$1.png" > /dev/null 2>&1; }
shoot onboarding-blocking-chosen 9 -designScreen onboarding -designState blocking-chosen
shoot onboarding-how 9 -designScreen onboarding -designState how
for l in ar ur fr tr id ms; do
  L="-AppleLanguages ($l) -AppleLocale $l"
  xcrun simctl launch --terminate-running-process "$U" $B -designScreen components -AppleLanguages "($l)" -AppleLocale $l > /dev/null; sleep 3
  for s in today:done today:usual reader:choice reader:free reader:ayah reader:opened reader:completed shield:saved shield:ayah onboarding:blocking-chosen; do
    n=${s%%:*} t=${s#*:}; w=4; case $n in onboarding) w=9 ;; shield) w=5 ;; esac
    shoot "$l-$n-$t" $w -designScreen $n -designState $t -AppleLanguages "($l)" -AppleLocale $l
  done
done
xcrun simctl shutdown "$U"
xcrun simctl list devicetypes | grep -i "iPhone" > "$ROOT/out/devicetypes.txt"; xcrun simctl list devices available > "$ROOT/out/devices.txt"
