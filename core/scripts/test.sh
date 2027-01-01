#!/bin/bash
# Runs the tests.
#   scripts/test.sh                 those of all packages; more words go to `blood test`, as in: scripts/test.sh -k undo
#   scripts/test.sh --program       those that work the finished program, which scripts/build.sh has to have made
# Nothing is played aloud, and nothing is written outside of build/ and a folder in /tmp that goes away again.
set -eu
cd "$(dirname "$0")/.."
source scripts/compiler.sh
if [[ ${1:-} == --program ]]; then
    [[ -x $build/phyzome ]] || { echo "scripts/build.sh first" >&2; exit 1; }
    room=$(mktemp -d); trap 'rm -rf "$room"' EXIT
    if command -v node > /dev/null; then node command/tools/make-tables.mjs --check; else echo "no node: not looked whether command/src/made_*.blood are true to their sources"; fi
    python3 -I command/test/examples.py "$build/phyzome" "$room/examples"
    python3 -I command/test/hostile.py "$build/phyzome" "$room/hostile"
    python3 -I command/test/together.py "$build/phyzome" "$room/together"
    python3 -I command/test/killed.py "$build/phyzome" "$room/killed"
    python3 -I command/test/same_sound.py "$build/phyzome" "$room/same"
    command/pack.sh "$room/packed"
    python3 -I command/test/install.py "$room/packed" "$room/install"
else
    scripts/own-numbers.sh
    export BLOOD_TEST_TIMEOUT_MS=${BLOOD_TEST_TIMEOUT_MS:-120000}
    scripts/tests-ran.sh "$blood" test --release --db "$build/db" "$@"
fi
