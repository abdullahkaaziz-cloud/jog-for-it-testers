#!/bin/bash
# Build 126 (K37): the app itself in the simulator, a reciter's audio in place of the microphone (rehearsal.swift).
bash Tools/tilawa/fetch.sh --no-full; QR_SIMULATOR="iPhone 17e" bash Tools/design/screens.sh none
ROOT=$1; B=com.abdullahaziz.QuranPhoneLab; OUT=.build-screens; mkdir -p $OUT
APP=.build-sim/Build/Products/Debug-iphonesimulator/QuranPhoneLab.app
EXTRA=0; [ "$(uname -m)" = x86_64 ] && EXTRA=9
udid() { xcrun simctl list devices available | grep -F "    $1 (" | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/'; }
U=$(udid "iPhone 17e"); xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b > /dev/null
xcrun simctl status_bar "$U" override --time 9:41 --dataNetwork wifi --wifiBars 3 --cellularBars 4 --batteryState charged --batteryLevel 100
shoot() { xcrun simctl launch --terminate-running-process "$U" $B "${@:3}" > /dev/null; sleep $(($2 + 3 + EXTRA)); xcrun simctl io "$U" screenshot "$OUT/$1.png" > /dev/null 2>&1; }
shoot warm 5 -designScreen components
shoot free 5 -designScreen reader -designState free; for l in ar ur fr; do shoot free-$l 5 -designScreen reader -designState free -AppleLanguages "($l)" -AppleLocale $l; done
echo "run"; mkdir -p .pcm
get() { for i in $(seq 1 $2); do f=$(printf "%03d%03d" $1 $i); curl -sf --retry 3 -m 60 -o .pcm/$f.mp3 https://raw.githubusercontent.com/semarketir/quranjson/master/source/audio/$(printf "%03d/%03d" $1 $i).mp3; afconvert -f WAVE -d LEI16@16000 -c 1 .pcm/$f.mp3 .pcm/$f.wav; done; }
get 1 7; get 2 5; get 78 30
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
for _ in $(seq 1 1500); do
  sleep 1; L="$D/rehearsal/log.txt"; [ -f "$L" ] || continue
  S=$(grep -c "SHOT" "$L"); if [ "$S" -gt "$DONE" ]; then DONE=$S; N=$(grep "SHOT" "$L" | tail -1 | sed 's/.*SHOT //'); sleep 1; xcrun simctl io "$U" screenshot "$OUT/run-$N.png" > /dev/null 2>&1; fi
  grep -q "DONE" "$L" && break
done
xcrun simctl io "$U" screenshot "$OUT/run-last.png" > /dev/null 2>&1
cp "$D/rehearsal/log.txt" "$ROOT/out/run.txt"; cp "$D/khatm-reader-results.json" "$ROOT/out/run-export.json" 2>/dev/null
xcrun simctl spawn "$U" log show --start "$START" --style compact --predicate 'process == "QuranPhoneLab" AND (messageType == error OR messageType == fault)' 2>/dev/null | tail -60 > "$ROOT/out/run-log.txt"
rm -f $OUT/warm.png; xcrun simctl shutdown "$U"
grep -q "DONE PASSED" "$ROOT/out/run.txt"
