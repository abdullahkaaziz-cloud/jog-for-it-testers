#!/bin/bash
# How long each screen takes to draw, three times over, and what the app is doing when one takes more than 20 seconds.
bash Tools/tilawa/fetch.sh --no-full; QR_SIMULATOR="iPhone 17e" bash Tools/design/screens.sh none
ROOT=$1; B=com.abdullahaziz.QuranPhoneLab; OUT=.build-screens; mkdir -p $OUT
udid() { xcrun simctl list devices available | grep -F "    $1 (" | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/'; }
U=$(udid "iPhone 17e"); xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b > /dev/null
xcrun simctl status_bar "$U" override --time 9:41 --dataNetwork wifi --wifiBars 3 --cellularBars 4 --batteryState charged --batteryLevel 100
draw() { # the picture's name, then the launch arguments
  local n=$1 pid t0=$SECONDS sampled= size=0; shift
  pid=$(xcrun simctl launch --terminate-running-process "$U" $B "$@" | awk '{print $NF}')
  while [ $((SECONDS - t0)) -lt 90 ]; do
    xcrun simctl io "$U" screenshot "$OUT/$n.png" > /dev/null 2>&1; size=$(stat -f %z "$OUT/$n.png" 2>/dev/null || echo 0)
    [ "$size" -gt 250000 ] && break
    if [ $((SECONDS - t0)) -ge 20 ] && [ -z "$sampled" ]; then sample "$pid" 3 -file "$ROOT/out/sample-$n.txt" > /dev/null 2>&1; sampled=1; fi
    sleep 1
  done
  echo "DREW $n after $((SECONDS - t0)) s, $size bytes, pid $pid alive: $(kill -0 "$pid" 2>/dev/null && echo yes || echo no)" | tee -a "$ROOT/out/draw.txt"
}
echo "$(uname -m) $(sysctl -n hw.ncpu) cores" >> "$ROOT/out/draw.txt"
draw warm -designScreen reader -designState choice
for i in 1 2 3; do
  draw "reader-choice-$i" -designScreen reader -designState choice
  draw "reader-opened-$i" -designScreen reader -designState opened
  draw "reader-completed-$i" -designScreen reader -designState completed
done
draw id-reader-opened -designScreen reader -designState opened -AppleLanguages "(id)" -AppleLocale id
draw ar-reader-opened -designScreen reader -designState opened -AppleLanguages "(ar)" -AppleLocale ar
draw reader-opened-4 -designScreen reader -designState opened
# The same screens as an iPhone set to the UK shows them: the week from Monday.
for s in today:usual today:done complete:usual onboarding:blocking-minutes; do
  n=${s%%:*} t=${s#*:}
  xcrun simctl launch --terminate-running-process "$U" $B -designScreen "$n" -designState "$t" -AppleLocale en_GB > /dev/null
  sleep 25; xcrun simctl io "$U" screenshot "$OUT/gb-$n-$t.png" > /dev/null 2>&1
done
rm -f $OUT/warm.png $OUT/reader-choice-[23].png $OUT/reader-completed-[23].png; xcrun simctl shutdown "$U"
