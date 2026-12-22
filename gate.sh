#!/bin/bash
# Runs what gate.json asks for, each part's log in out/, and carries on after a failure so every part is reported.
cd "$(dirname "$0")"; ROOT=$PWD; mkdir -p out
ask() { python3 -c 'import json,sys;v=json.load(open("gate.json")).get(sys.argv[1],"");print(v if isinstance(v,str) else " ".join(v))' "$1"; }
SCREENS=$(ask screens)
PARTS=$(python3 -c 'import json,os;v=json.load(open("gate.json"))["parts"];print(" ".join(v[os.environ["WHICH"]] if isinstance(v,dict) else v))')
open() { :; }; export -f open
cd src || exit 1
xcodebuild -version > "$ROOT/out/xcode.txt" 2>&1
for part in $PARTS; do
  started=$(date +%s)
  case $part in
    checks) bash Tools/tilawa/fetch.sh --no-full > /dev/null 2>&1; bash Tools/conductor/checks.sh > "$ROOT/out/checks.log" 2>&1 ;;
    gate)
      # The page renderer's library has no Mac Intel build: there its tests are left out, and the log says so.
      if [ "$(uname -m)" = x86_64 ]; then
        python3 -I - <<'EOF2'
import pathlib
p = pathlib.Path("setup.command"); s = p.read_text()
a = s.index('echo "Checking the printed pages'); b = s.index("\n", s.index('"$QR_TEST_DIR/printed-page-tests" Assets')) + 1
p.write_text(s[:a] + 'echo "SKIPPED on Intel: the printed pages"\n' + s[b:])
EOF2
      fi
      bash setup-blocking.command > "$ROOT/out/gate.log" 2>&1 ;;
    sync) python3 Tools/strings/catalog.py sync .build-check > "$ROOT/out/sync.log" 2>&1; git diff -- Resources > "$ROOT/out/sync.diff" ;;
    format) xcrun swift-format format -i -r Sources Extensions > "$ROOT/out/format.log" 2>&1; git diff > "$ROOT/out/format.diff" ;;
    screens)
      bash Tools/tilawa/fetch.sh --no-full > /dev/null 2>&1
      SIM="$(ask simulator)"
      xcrun simctl list devices available | grep -qF "    $SIM (" || xcrun simctl create "$SIM" "$SIM" > "$ROOT/out/simulator.txt" 2>&1
      QR_SIMULATOR="$(ask simulator)" bash Tools/design/screens.sh $SCREENS > "$ROOT/out/screens.log" 2>&1 ;;
    custom)
      xcrun simctl list devices available | grep -qF "    iPhone 17e (" || xcrun simctl create "iPhone 17e" "iPhone 17e" > "$ROOT/out/simulator.txt" 2>&1
      bash "$ROOT/custom.sh" "$ROOT" > "$ROOT/out/custom.log" 2>&1 ;;
  esac
  echo "$part exit $? $(( $(date +%s) - started )) s" >> "$ROOT/out/parts.txt"
done
[ -f build-check.log ] && grep -E "error:|warning:.*Sources|BUILD" build-check.log | sort -u | head -200 > "$ROOT/out/build-errors.txt"
[ -f .build-sim/build.log ] && grep -E "error:|BUILD" .build-sim/build.log | sort -u | head -200 > "$ROOT/out/sim-errors.txt"
if ls .build-screens/*.png > /dev/null 2>&1; then
  mkdir -p "$ROOT/out/screens"
  for f in .build-screens/*.png; do sips -Z 1300 -s format jpeg -s formatOptions 80 "$f" --out "$ROOT/out/screens/$(basename "${f%.png}").jpg" > /dev/null 2>&1; done
fi
cat "$ROOT/out/parts.txt"
! grep -qv "exit 0" "$ROOT/out/parts.txt"
