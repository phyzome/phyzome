#!/bin/bash
# Turns an entry into objects for Windows on a machine that runs Blood, here Linux: Blood writes LLVM's text, clang makes the objects.
# No file of Windows is needed for that; it is linked on Windows by link-windows.ps1.
#   scripts/for-windows.sh ENTRY NEW_FOLDER [MORE FOR blood build]     in the folder with the workspace
# BLOOD names the compiler, 0.0.29; CLANG the clang, 16 or newer.
set -eu -o pipefail
entry=$1 to=$2; shift 2
blood=${BLOOD:-blood} clang=${CLANG:-clang}
case "$("$blood" --version | head -n 1)" in "blood 0.0.29 "*) ;; *) echo "this source is for blood 0.0.29" >&2; exit 1 ;; esac
export BLOOD_QUERY_V2_COLD=1
mkdir -p "$to/o"
room=$(mktemp -d); trap 'rm -rf "$room"' EXIT
"$blood" build "$entry" --db "$room/db" --release --emit ir --target x86_64-pc-windows-msvc "$@" -o "$room/ir"
grep -qx 'target: x86_64-pc-windows-msvc' "$room/ir/MANIFEST.txt"
if grep -q '^native-src: ' "$room/ir/MANIFEST.txt"; then echo "there is C in it, which this does not know" >&2; exit 1; fi
flags=$(sed -n 's/^cflags: //p' "$room/ir/MANIFEST.txt")
export clang flags room to
grep -oE '^[0-9]{4}-[^ ]+\.ll' "$room/ir/MANIFEST.txt" | xargs -P "$(nproc 2>/dev/null || sysctl -n hw.ncpu)" -I {} bash -c '"$clang" -c $flags "$room/ir/{}" -o "$to/o/{}.obj"'
find "$room/ir" -maxdepth 1 -name '*.res' -exec cp {} "$to/o/" ';'
echo "$to: $(find "$to/o" -name '*.obj' | wc -l) objects"
