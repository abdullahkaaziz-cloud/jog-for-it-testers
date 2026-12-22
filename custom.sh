#!/bin/bash
# The printed pages' own test: its library has no build for Intel Macs, so it needs an Apple silicon one.
set -e
QR_TEST_DIR=$(mktemp -d); export QR_TEST_DIR
python3 -I - > "$QR_TEST_DIR/run.sh" <<'PY'
import pathlib
s = pathlib.Path("setup.command").read_text()
a = s.index('echo "Checking the printed pages'); b = s.index("\n", s.index('"$QR_TEST_DIR/printed-page-tests" Assets')) + 1
print("set -e"); print(s[a:b])
PY
bash "$QR_TEST_DIR/run.sh"
