#!/bin/bash
# The new screens, in English (both text sizes) and in each language. An Intel Mac draws slowly: longer waits there.
bash Tools/tilawa/fetch.sh --no-full; QR_SIMULATOR="iPhone 17e" bash Tools/design/screens.sh none
ROOT=$1; B=com.abdullahaziz.QuranPhoneLab; OUT=.build-screens; mkdir -p $OUT
EXTRA=0; [ "$(uname -m)" = x86_64 ] && EXTRA=11
udid() { xcrun simctl list devices available | grep -F "    $1 (" | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/'; }
U=$(udid "iPhone 17e"); xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b > /dev/null
xcrun simctl status_bar "$U" override --time 9:41 --dataNetwork wifi --wifiBars 3 --cellularBars 4 --batteryState charged --batteryLevel 100
shoot() { xcrun simctl launch --terminate-running-process "$U" $B "${@:3}" > /dev/null; sleep $(($2 + EXTRA)); xcrun simctl io "$U" screenshot "$OUT/$1.png" > /dev/null 2>&1; }
shoot warm 20 -designScreen reader -designState choice
for s in reader:ayah reader:free reader:opened reader:choice; do
  n=${s%%:*} t=${s#*:}; shoot "$n-$t" 20 -designScreen $n -designState $t
done
for s in reader:ayah; do for l in ar tr; do shoot "$l-reader-ayah" 20 -designScreen reader -designState ayah -AppleLanguages "($l)" -AppleLocale $l; done; done
# The app itself, first run done, on the Read page and Home.
shoot live-read 20 -designOpen read
rm -f $OUT/warm.png; xcrun simctl shutdown "$U"
