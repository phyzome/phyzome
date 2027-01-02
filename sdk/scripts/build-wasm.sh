#!/bin/zsh
# Builds phyzome.wasm from the engine in ../core and engine/web.blood, and says whether it is the file that lies here. The real
# drums and guitars go into a file of their own, phyzome-real.bin.
#   sdk/scripts/build-wasm.sh            writes sdk/build/phyzome.wasm and compares
#   sdk/scripts/build-wasm.sh --new      after a change to the engine: if both songs sound the same to the sample, the new file
#                                        becomes phyzome.wasm, and the sum of the source it is from goes into engine/SOURCE
# BLOOD names the compiler (version 0.0.29) if it is not in your PATH, WASM_LD a wasm-ld; else the one of your Rust is taken.
set -eu
here=${0:A:h:h} new=${1:-} blood=${BLOOD:-blood}; core=$here/../core
(( $# < 2 )) && [[ $new == (|--new) ]] || { sed -n '2,7s/^# //p' $0; exit 2 }
PHYZOME_BUILD=$here/build; source $core/scripts/compiler.sh
# Here the database is always new, so nothing old can come in, and without this switch the bytes are those of phyzome.wasm.
unset BLOOD_QUERY_V2_COLD
out=$here/build/phyzome.wasm real=$here/build/phyzome-real.bin
# The compiler brings no linker for the web; Rust does.
ld=${WASM_LD:-${commands[wasm-ld]:-$(print -l "$(rustc --print sysroot 2>/dev/null)"/lib/rustlib/*/bin/gcc-ld/wasm-ld(N[1]))}}
[[ -x $ld ]] || { print -u2 "no wasm-ld: install Rust or LLVM, or name one with WASM_LD=/path/to/wasm-ld"; exit 1 }

work=$(mktemp -d); trap 'rm -rf $work' EXIT
mkdir $work/tree; for d in amps drums lanes one space strings voice; do rsync -a --exclude build --exclude .blood $core/$d $work/tree/; done
cd $work/tree
# The commands go, and with them name and pictures (brand), files, clock and every other right. What stays can only calculate.
# sound_file.blood writes sound files for Studio and has no use on a page. The tests are no part of a program.
rm one/src/sound_file.blood; find . -name '*_tests.blood' -delete; cp $here/engine/web.blood one/src/
sed -i '' -e 's/^    caps: \[\.Fs, .*/    caps: [],\
    ffi: Ffi { symbols: ["web_*"] },/' one/package.blood
print 'Workspace { members: ["one", "drums", "strings", "one/tape", "one/takes", "one/folder", "one/versions", "amps", "amps/push", "voice/tamer", "voice/opening", "voice/sung", "voice/doubles", "voice/retune", "space", "lanes"] }' > workspace.blood
have=$(find . -type f -name '*.blood' -print0 | LC_ALL=C sort -z | xargs -0 shasum -a 256 | shasum -a 256 | cut -c1-16) want=$(sed -n 's/^source //p' $here/engine/SOURCE)
# Always from the source alone: a new database, nothing from the store of finished pieces.
BLOOD_OBJ_CACHE=0 BLOOD_JOBS=${BLOOD_JOBS:-4} BLOOD_WASM_LD=$ld "$blood" build one --db $work/db --release --emit cdylib --target wasm32-unknown-unknown -o $work/raw.wasm
mkdir -p ${out:h}; node $here/scripts/name-calls.mjs $work/raw.wasm $work/named.wasm
node $here/scripts/split-real.mjs $work/named.wasm $core $out $real
for f in $out $real; do print "$f: $(stat -f %z $f) bytes, sha256 $(shasum -a 256 $f | cut -c1-64)"; done
same=no; cmp -s $out $here/phyzome.wasm && cmp -s $real $here/phyzome-real.bin && same=yes
if [[ $same == yes ]]; then print "the same as phyzome.wasm and phyzome-real.bin, byte for byte"
elif [[ $new == --new ]]; then
    node $here/scripts/same-sound.mjs $here/phyzome.wasm $out || { print "phyzome.wasm stays as it is; the new one lies in $out"; exit 1 }
    cp $out $real $here/
else
    print "NOT the same as phyzome.wasm"
    [[ $have == $want ]] && print "the source is the one it was made from: another compiler or linker?" || print "the engine has changed since: source $have, and phyzome.wasm is from $want. See --new"
    exit 1
fi
if [[ $new == --new ]]; then sed -i '' "s/^source .*/source $have/" $here/engine/SOURCE; print "phyzome.wasm is from source $have now. Run the checks."; fi
