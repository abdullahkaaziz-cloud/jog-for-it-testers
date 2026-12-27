#!/bin/bash
# Each answer is a notice, which GitHub's API gives back; nothing of the source is printed.
say() { echo "::notice title=$1::$2"; }
P=Sources/Reader/ArabicPagePager.swift; mkdir -p .variants
LINE='        view.view.semanticContentAttribute = .forceLeftToRight'
cp $P .variants/now.swift
python3 - <<'PY'
import pathlib
s = pathlib.Path('Sources/Reader/ArabicPagePager.swift').read_text()
line = '        view.view.semanticContentAttribute = .forceLeftToRight\n'
assert s.count(line) == 1
trait = line + '        view.traitOverrides.layoutDirection = .leftToRight\n'
scroll = line + '        for case let scroll as UIScrollView in view.view.subviews { scroll.semanticContentAttribute = .forceLeftToRight }\n'
pathlib.Path('.variants/trait.swift').write_text(s.replace(line, trait))
pathlib.Path('.variants/scroll.swift').write_text(s.replace(line, scroll))
pathlib.Path('.variants/both.swift').write_text(s.replace(line, trait + scroll[len(line):]))
PY
for v in now trait scroll both; do
  PAGER=.variants/$v.swift bash Tools/design/pager_check.sh > .variants/$v.txt 2> .variants/$v.err; code=$?
  if grep -q '^PAGER' .variants/$v.txt; then while read -r l; do say "$v" "$l"; done < <(grep '^PAGER' .variants/$v.txt)
  else say "$v" "no answer (exit $code): $(grep -aoE 'error: [^/]{0,160}' .variants/$v.err | head -2 | tr '\n' ' ')"; fi
done
exit 0
