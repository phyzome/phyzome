#!/bin/zsh
# The tests of the plugin, against the command line and against itself.
#   plugin/scripts/test.sh [unit|vst3]      after plugin/scripts/build.sh and core/scripts/build.sh; without a word both, and both against each other
# They load the plugin into programs of their own, draw its window without a screen, open no sound card, install nothing, and write only into build/test.
# With VST3_SDK the VST3 is also put through Steinberg's own validator, which is built from the kit the first time.
set -eu
source "${0:A:h}/common.sh"
what=(${1:-unit vst3}); what=(${=what}); [[ ${what[1]} == (unit|vst3) ]] || { print -u2 "plugin/scripts/test.sh [unit|vst3]"; exit 2 }
for one in $what; do [[ -d ${(P)one} ]] || { print -u2 "plugin/scripts/build.sh first"; exit 1 }; done
(( ${what[(Ie)vst3]} == 0 )) || look_at_kit
phyzome=${PHYZOME:-$plugin/../core/build/phyzome}; [[ -x $phyzome ]] || { print -u2 "core/scripts/build.sh first, or name the command line with PHYZOME=/path/to/phyzome"; exit 1 }
work=$build/test; mkdir -p "$work"; bad=0
print -- "-- the engine as it is laid"; (cd "$build/engine" && "$plugin/../core/scripts/tests-ran.sh" "$blood" test --release --db "$build/db") || bad=1
python3 -I test/references.py "$phyzome" "$build/engine/ready.json" "$work/references"
python3 -I test/strangers.py "$build/engine/ready.json" "$work/strangers"
flags=(-O2 -Wall -Wno-unused-function -Wno-missing-braces -fobjc-arc ${=SAN:-}) frames=(-framework Cocoa -framework AudioToolbox -framework CoreAudioKit)
for one in $what; do
    link=()
    if [[ $one == vst3 ]]; then clang++ $flags -std=c++17 -DRELEASE=1 -isystem "$VST3_SDK" -c test/vst3/host.mm -o "$work/host.o"; link=("$work/host.o"); fi
    for t in sound host window; do
        print -- "-- $one: $t"
        clang $flags -c "test/$one/${t}_test.m" -o "$work/$one-$t.o"; clang++ ${=SAN:-} $link "$work/$one-$t.o" -o "$work/$one-$t" $frames
        "$work/$one-$t" "${(P)one}" "$work/references" "$work" || bad=1
    done
done
if (( $#what == 2 )); then
    print -- "-- both in one program"
    clang $flags -c test/vst3/both_test.m -o "$work/both.o"; clang++ ${=SAN:-} "$work/host.o" "$work/both.o" -o "$work/both" $frames; "$work/both" "$unit" "$vst3" || bad=1
fi
for one in $what; do print -- "-- $one: install and remove, in a folder of the test"; test/install_test.sh "$one" "${(P)one}" "$work" || bad=1; done
if (( ${what[(Ie)vst3]} )); then
    print -- "-- Steinberg's validator"
    [[ -x $work/validator ]] || test/validator.sh "$VST3_SDK" "$work/validator-objects" "$work/validator"
    "$work/validator" -e "$vst3" > "$work/validator.txt" 2>&1 || bad=1
    grep -E "^Result:" "$work/validator.txt" || bad=1
fi
(( bad == 0 )) && print "all good" || { print "something is wrong, see above"; exit 1 }
