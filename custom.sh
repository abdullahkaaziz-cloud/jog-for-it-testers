#!/bin/bash
# The reader's states at the largest text size, in the longer languages.
bash Tools/tilawa/fetch.sh --no-full; QR_SIMULATOR="iPhone 17e" bash Tools/design/screens.sh none
B=com.abdullahaziz.QuranPhoneLab; OUT=.build-screens; mkdir -p $OUT
EXTRA=0; [ "$(uname -m)" = x86_64 ] && EXTRA=9
udid() { xcrun simctl list devices available | grep -F "    $1 (" | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/'; }
U=$(udid "iPhone 17e"); xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b > /dev/null
xcrun simctl status_bar "$U" override --time 9:41 --dataNetwork wifi --wifiBars 3 --cellularBars 4 --batteryState charged --batteryLevel 100
shoot() { xcrun simctl launch --terminate-running-process "$U" $B "${@:3}" > /dev/null; sleep $(($2 + 3 + EXTRA)); xcrun simctl io "$U" screenshot "$OUT/$1.png" > /dev/null 2>&1; }
shoot warm 5 -designScreen components
for t in hifdhStart hifdhPaused; do for l in id fr; do shoot "$l-$t" 4 -designScreen reader -designState $t -AppleLanguages "($l)" -AppleLocale $l; done; done
xcrun simctl ui "$U" content_size accessibility-extra-extra-extra-large; shoot warm 5 -designScreen components
for t in hifdhStart hifdhPaused; do for l in fr id ms tr; do shoot "largest-$l-$t" 4 -designScreen reader -designState $t -AppleLanguages "($l)" -AppleLocale $l; done; done
rm -f $OUT/warm.png; xcrun simctl shutdown "$U"
