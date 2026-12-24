#!/bin/bash
# The new states, in English (both text sizes, and a small iPhone) and in each language; then a run through the page.
bash Tools/tilawa/fetch.sh --no-full; QR_SIMULATOR="iPhone 17e" bash Tools/design/screens.sh none
ROOT=$1; B=com.abdullahaziz.QuranPhoneLab; OUT=.build-screens; mkdir -p $OUT
APP=.build-sim/Build/Products/Debug-iphonesimulator/QuranPhoneLab.app
EXTRA=0; [ "$(uname -m)" = x86_64 ] && EXTRA=9
udid() { xcrun simctl list devices available | grep -F "    $1 (" | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/'; }
U=$(udid "iPhone 17e"); xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b > /dev/null
xcrun simctl status_bar "$U" override --time 9:41 --dataNetwork wifi --wifiBars 3 --cellularBars 4 --batteryState charged --batteryLevel 100
shoot() { xcrun simctl launch --terminate-running-process "$U" $B "${@:3}" > /dev/null; sleep $(($2 + 3 + EXTRA)); xcrun simctl io "$U" screenshot "$OUT/$1.png" > /dev/null 2>&1; }
shoot warm 5 -designScreen components
for t in hifdhStart hifdhPaused hifdhListening hifdhReread; do shoot "en-$t" 4 -designScreen reader -designState $t; done
for l in ar ur fr tr id ms; do
  for t in hifdhStart hifdhPaused hifdhListening hifdhReread; do shoot "$l-$t" 4 -designScreen reader -designState $t -AppleLanguages "($l)" -AppleLocale $l; done
done
xcrun simctl ui "$U" content_size accessibility-extra-extra-extra-large; shoot warm 5 -designScreen components
for t in hifdhStart hifdhPaused hifdhListening hifdhReread; do
  shoot "largest-en-$t" 4 -designScreen reader -designState $t
  for l in ar ur fr tr id ms; do shoot "largest-$l-$t" 4 -designScreen reader -designState $t -AppleLanguages "($l)" -AppleLocale $l; done
done
xcrun simctl ui "$U" content_size large
# The run: recitation played in place of the microphone.
echo "run"
for i in $(seq 1 30); do
  f=$(printf "%03d" $i); mkdir -p .pcm
  curl -sf --retry 3 -m 60 -o .pcm/$f.mp3 https://raw.githubusercontent.com/semarketir/quranjson/master/source/audio/078/$f.mp3
  afconvert -f WAVE -d LEI16@16000 -c 1 .pcm/$f.mp3 .pcm/$f.wav
done
python3 - <<'EOF2'
import wave, pathlib
for p in sorted(pathlib.Path(".pcm").glob("*.wav")):
    w = wave.open(str(p)); assert (w.getframerate(), w.getnchannels(), w.getsampwidth()) == (16000, 1, 2), p
    p.with_suffix(".raw").write_bytes(w.readframes(w.getnframes()))
print(len(list(pathlib.Path(".pcm").glob("*.raw"))), "files")
p = pathlib.Path("Sources/App/AppTabs.swift"); s = p.read_text()
for a, b in [("                reader.chooseRevision(true)\n", "                reader.setRevisionAmount(2)\n                reader.chooseRevision(true)\n"),
             ("                    reader.showNextWord()\n", "                    await Rehearsal.run(reader)\n")]:
    assert s.count(a) == 1, a; s = s.replace(a, b)
p.write_text(s)
EOF2
cp "$ROOT/rehearsal.swift" Sources/LiveAudio.swift
QR_ENABLE_BLOCKING=1 python3 Tools/make_project.py > /dev/null
xcodebuild -project QuranPhoneLab.xcodeproj -scheme QuranPhoneLab -configuration Debug -destination "id=$U" -derivedDataPath .build-sim build > "$ROOT/out/run-build.log" 2>&1; echo "built $?"
grep -E "error:" "$ROOT/out/run-build.log" | sort -u | head -20
xcrun simctl terminate "$U" $B 2>/dev/null; xcrun simctl uninstall "$U" $B; xcrun simctl install "$U" $APP; xcrun simctl privacy "$U" grant microphone $B
D="$(xcrun simctl get_app_container "$U" $B data)/Documents"; mkdir -p "$D/rehearsal"; cp .pcm/*.raw "$D/rehearsal/"
START=$(date "+%Y-%m-%d %H:%M:%S")
xcrun simctl launch --terminate-running-process "$U" $B -designHifdh 30 -designOpen listen -designShowNext 1
DONE=0
for _ in $(seq 1 900); do
  sleep 1; L="$D/rehearsal/log.txt"; [ -f "$L" ] || continue
  S=$(grep -c "SHOT" "$L"); if [ "$S" -gt "$DONE" ]; then DONE=$S; N=$(grep "SHOT" "$L" | tail -1 | sed 's/.*SHOT //'); sleep 1; xcrun simctl io "$U" screenshot "$OUT/run-$N.png" > /dev/null 2>&1; fi
  grep -q "DONE" "$L" && break
done
xcrun simctl io "$U" screenshot "$OUT/run-last.png" > /dev/null 2>&1
cp "$D/rehearsal/log.txt" "$ROOT/out/run.txt"; cp "$D/khatm-reader-results.json" "$ROOT/out/run-export.json" 2>/dev/null
xcrun simctl spawn "$U" log show --start "$START" --style compact --predicate 'process == "QuranPhoneLab" AND (messageType == error OR messageType == fault)' 2>/dev/null | tail -40 > "$ROOT/out/run-log.txt"
# A small iPhone.
SE=$(xcrun simctl create "small" "iPhone SE (3rd generation)" 2> /dev/null | tail -n 1); echo "small $SE"
if [ ${#SE} = 36 ]; then
  xcrun simctl shutdown "$U"; xcrun simctl boot "$SE"; xcrun simctl bootstatus "$SE" -b > /dev/null; xcrun simctl install "$SE" $APP; U=$SE
  shoot warm 6 -designScreen components
  for t in hifdhPaused hifdhListening hifdhReread; do
    shoot "small-en-$t" 4 -designScreen reader -designState $t
    for l in fr id ms; do shoot "small-$l-$t" 4 -designScreen reader -designState $t -AppleLanguages "($l)" -AppleLocale $l; done
  done
fi
rm -f $OUT/warm.png; xcrun simctl shutdown "$U"
grep -q "DONE PASSED" "$ROOT/out/run.txt"
