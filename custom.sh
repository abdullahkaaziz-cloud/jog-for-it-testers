#!/bin/bash
# The new screens, in English (both text sizes) and in each language. An Intel Mac draws slowly: longer waits there.
bash Tools/tilawa/fetch.sh --no-full; QR_SIMULATOR="iPhone 17e" bash Tools/design/screens.sh none
ROOT=$1; B=com.abdullahaziz.QuranPhoneLab; OUT=.build-screens; mkdir -p $OUT
EXTRA=0; [ "$(uname -m)" = x86_64 ] && EXTRA=11
udid() { xcrun simctl list devices available | grep -F "    $1 (" | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/'; }
U=$(udid "iPhone 17e"); xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b > /dev/null
xcrun simctl status_bar "$U" override --time 9:41 --dataNetwork wifi --wifiBars 3 --cellularBars 4 --batteryState charged --batteryLevel 100
shoot() { xcrun simctl launch --terminate-running-process "$U" $B "${@:3}" > /dev/null; sleep $(($2 + EXTRA)); xcrun simctl io "$U" screenshot "$OUT/$1.png" > /dev/null 2>&1; }
shoot warm 5 -designScreen components
for s in today:usual today:done reader:choice reader:free reader:ayah reader:opened reader:completed complete:usual shield:saved shield:ayah onboarding:blocking-minutes; do
  n=${s%%:*} t=${s#*:}; w=4; case $n in onboarding | complete | shield) w=8 ;; esac
  shoot "$n-$t" $w -designScreen $n -designState $t
done
for l in ar ur fr tr id ms; do
  for s in today:done reader:choice reader:free reader:opened onboarding:blocking-minutes; do
    n=${s%%:*} t=${s#*:}; w=4; case $n in onboarding) w=8 ;; esac
    shoot "$l-$n-$t" $w -designScreen $n -designState $t -AppleLanguages "($l)" -AppleLocale $l
  done
done
xcrun simctl ui "$U" content_size accessibility-extra-extra-extra-large; shoot warm 5 -designScreen components
for s in today:done reader:choice reader:free reader:opened onboarding:blocking-minutes; do
  n=${s%%:*} t=${s#*:}; w=4; case $n in onboarding) w=8 ;; esac
  shoot "$n-$t-largest" $w -designScreen $n -designState $t
done
rm -f $OUT/warm.png; xcrun simctl shutdown "$U"
