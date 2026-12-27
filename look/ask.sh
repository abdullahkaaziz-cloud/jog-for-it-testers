#!/bin/bash
# Each answer is a notice, which GitHub's API gives back; nothing of the source is printed.
say() { echo "::notice title=$1::$2"; }
KIT="$(cd "$(dirname "$0")" && pwd)"
P=Sources/Reader/ArabicPagePager.swift; mkdir -p .variants
python3 - <<'PY'
import pathlib
s = pathlib.Path('Sources/Reader/ArabicPagePager.swift').read_text()
line = '        view.view.semanticContentAttribute = .forceLeftToRight\n'
assert s.count(line) == 1
trait = line + '        view.traitOverrides.layoutDirection = .leftToRight\n'
scroll = line + '        for case let scroll as UIScrollView in view.view.subviews { scroll.semanticContentAttribute = .forceLeftToRight }\n'
flip = '(UIApplication.shared.userInterfaceLayoutDirection == .rightToLeft ? -1 : 1)'
swap = s.replace('controller(page.number + 1)', f'controller(page.number + {flip})').replace('controller(page.number - 1)', f'controller(page.number - {flip})')
out = {'now': s, 'trait': s.replace(line, trait), 'scroll': s.replace(line, scroll), 'swap': swap}
for name, text in out.items(): pathlib.Path(f'.variants/{name}.swift').write_text(text)
PY
U=$(xcrun simctl list devices available | grep -F "    iPhone " | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b > /dev/null
say sim "$(xcrun simctl list devices booted | grep -v == | head -2 | tr -s ' ' | sed -E 's/\([0-9A-F-]{36}\)//' | tr '\n' ' ') $(uname -m)"
# The tapping tool the testers use, pinned as they pin it.
curl -fsSL --retry 3 -o axe.tgz https://github.com/cameroncooke/AXe/releases/download/v2.2.0/AXe-macOS-homebrew-v2.2.0.tar.gz
echo "66a8696752fe14266a111a231510ac233ce113ba39585aecf945b1e93ee899c1  axe.tgz" | shasum -a 256 -c --quiet - && mkdir -p axe && tar xzf axe.tgz -C axe
AXE=$(find axe -maxdepth 2 -type f -name axe | head -1)
codesign --force --sign - --timestamp=none "$(dirname "$AXE")"/Frameworks/FBControlCore.framework "$(dirname "$AXE")"/Frameworks/FBSimulatorControl.framework "$AXE" 2>/dev/null
AXE="$PWD/$AXE"
say axe "$(lipo -archs "$AXE") | $("$AXE" --version 2>&1 | head -1)"
swipes() { # variant language
  local app=.variants/Swipe.app id=com.abdullahaziz.SwipeCheck data
  xcrun simctl terminate "$U" $id 2>/dev/null
  xcrun simctl launch "$U" $id -AppleLanguages "($2)" -AppleLocale "$2" > /dev/null 2>&1
  data=$(xcrun simctl get_app_container "$U" $id data)
  sleep 4
  "$AXE" swipe --start-x 60 --start-y 400 --end-x 330 --end-y 400 --duration 0.5 --udid "$U" > /dev/null 2>.variants/axe.err || { echo "swipe refused: $(head -c 120 .variants/axe.err)"; return; }
  sleep 3; local right; right=$(cat "$data/Documents/turned.txt" 2>/dev/null)
  "$AXE" swipe --start-x 330 --start-y 400 --end-x 60 --end-y 400 --duration 0.5 --udid "$U" > /dev/null 2>&1
  sleep 3; echo "finger moving right: page 10 to $right; then left: to $(cat "$data/Documents/turned.txt" 2>/dev/null)"
}
for v in now trait scroll swap; do
  PAGER=.variants/$v.swift bash Tools/design/pager_check.sh > .variants/$v.txt 2> .variants/$v.err; code=$?
  if grep -q '^PAGER' .variants/$v.txt; then while read -r l; do say "$v" "$l"; done < <(grep '^PAGER' .variants/$v.txt)
  else say "$v" "no answer (exit $code): $(grep -aoE 'error: [^/]{0,160}' .variants/$v.err | head -2 | tr '\n' ' ')"; fi
  # The same turner under a real swipe.
  APP=.variants/Swipe.app; rm -rf $APP; cp -R .build-pager/PagerCheck.app $APP 2>/dev/null; rm -rf $APP/_CodeSignature $APP/PagerCheck
  if xcrun -sdk iphonesimulator swiftc -parse-as-library -swift-version 5 -target "$(uname -m)-apple-ios18.0-simulator" \
    "$KIT/SwipeCheck.swift" .variants/$v.swift Sources/Reader/PageTurn.swift -o $APP/SwipeCheck 2> .variants/swipe.err; then
    plutil -replace CFBundleIdentifier -string com.abdullahaziz.SwipeCheck $APP/Info.plist
    plutil -replace CFBundleExecutable -string SwipeCheck $APP/Info.plist
    codesign -f -s - $APP 2>/dev/null; xcrun simctl install "$U" $APP
    for l in en ar; do say "$v swipe $l" "$(swipes "$v" $l)"; done
  else say "$v swipe" "does not build: $(grep -aoE 'error: [^/]{0,160}' .variants/swipe.err | head -2 | tr '\n' ' ')"; fi
done
exit 0
