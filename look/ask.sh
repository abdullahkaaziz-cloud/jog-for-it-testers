#!/bin/bash
# Each answer is a notice (GitHub keeps ten a step), which its API gives back; nothing of the source is printed.
say() { echo "::notice title=$1::$2"; }
KIT="$(cd "$(dirname "$0")" && pwd)"; mkdir -p .variants
python3 - <<'PY'
import pathlib
s = pathlib.Path('Sources/Reader/ArabicPagePager.swift').read_text()
line = '        view.view.semanticContentAttribute = .forceLeftToRight\n'
assert s.count(line) == 1
trait = line + '        view.traitOverrides.layoutDirection = .leftToRight\n'
scroll = line + '        for case let scroll as UIScrollView in view.view.subviews { scroll.semanticContentAttribute = .forceLeftToRight }\n'
flip = '(UIApplication.shared.userInterfaceLayoutDirection == .rightToLeft ? -1 : 1)'
swap = s.replace('controller(page.number + 1)', f'controller(page.number + {flip})').replace('controller(page.number - 1)', f'controller(page.number - {flip})')
for name, text in {'now': s, 'trait': s.replace(line, trait), 'scroll': s.replace(line, scroll), 'swap': swap}.items():
    pathlib.Path(f'.variants/{name}.swift').write_text(text)
PY
curl -fsSL --retry 3 -o axe.tgz https://github.com/cameroncooke/AXe/releases/download/v2.2.0/AXe-macOS-homebrew-v2.2.0.tar.gz
echo "66a8696752fe14266a111a231510ac233ce113ba39585aecf945b1e93ee899c1  axe.tgz" | shasum -a 256 -c --quiet - && mkdir -p axe && tar xzf axe.tgz -C axe
AXE="$PWD/$(find axe -maxdepth 2 -type f -name axe | head -1)"; export AXE
codesign --force --sign - --timestamp=none "$(dirname "$AXE")"/Frameworks/FBControlCore.framework "$(dirname "$AXE")"/Frameworks/FBSimulatorControl.framework "$AXE" 2>/dev/null
for v in now trait scroll swap; do
  PAGER=.variants/$v.swift bash Tools/design/pager_check.sh > .variants/$v.txt 2> .variants/$v.err; code=$?
  if grep -q '^PAGER' .variants/$v.txt; then say "$v" "$(grep '^PAGER' .variants/$v.txt | sed 's/^PAGER //' | tr '\n' ';')"
  else say "$v" "no answer (exit $code): $(grep -aoE 'error: .{0,160}' .variants/$v.err | head -2 | tr '\n' ' ')"; fi
done
say sim "$(xcrun simctl list devices booted | grep -v == | head -2 | tr -s ' ' | sed -E 's/\([0-9A-F-]{36}\)//' | tr '\n' ' ')"
bash "$KIT/typeset.sh"
exit 0
