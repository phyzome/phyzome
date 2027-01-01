#!/bin/zsh
# Builds the plugin: build/PHYZOME.component, the Audio Unit, and build/PHYZOME.vst3. Installs nothing and fetches nothing.
#   plugin/scripts/build.sh [unit|vst3]      without a word both; without Steinberg's kit the Audio Unit alone, and it says so
# The VST3 needs Steinberg's kit: VST3_SDK names its folder. Without it this says how to get it.
# BLOOD names the compiler (version 0.0.29) if it is not in your PATH; PHYZOME_BUILD another folder than build/, not on an exFAT disk.
set -eu
source "${0:A:h}/common.sh"
which_ones build "$@"
(( ${what[(Ie)vst3]} == 0 )) || look_at_kit
# The engine, one for both.
[[ ! -e $build/engine ]] || rm -r "$build/engine"
python3 -I engine/lay.py "$build/engine"
(cd "$build/engine" && "$blood" build plug --db "$build/db" --release --emit cdylib -o "$build/engine.dylib")

common=(-O2 -Wall -Wextra -Wno-unused-parameter -Wno-missing-field-initializers -fobjc-arc -fvisibility=hidden -mmacosx-version-min=15.0 ${=SAN:-})
frames=(-framework Cocoa -framework AudioToolbox -framework CoreAudioKit -framework QuartzCore -framework Accelerate -framework UniformTypeIdentifiers)
for one in $what; do
    to=${(P)one} o=$build/objects-$one; [[ ! -e $to ]] || rm -r "$to"
    [[ ! -e $o ]] || rm -r "$o"
    mkdir -p "$to/Contents/MacOS" "$to/Contents/Resources" "$to/Contents/Frameworks" "$o"
    flags=($common); [[ $one == unit ]] || flags+=(-include src/names.h)
    for f in sound play flower window; do clang $flags -c src/$f.m -o "$o/$f.o"; done
    if [[ $one == unit ]]; then clang $flags -c src/unit.m -o "$o/unit.o"
    else clang++ $flags -std=c++17 -fvisibility-inlines-hidden -DRELEASE=1 -isystem "$VST3_SDK" -c src/vst.mm -o "$o/vst.o"; cp vst3/licences.txt "$to/Contents/Resources/"; printf 'BNDL????' > "$to/Contents/PkgInfo"; fi
    clang++ -mmacosx-version-min=15.0 ${=SAN:-} -bundle "$o"/*.o -o "$to/Contents/MacOS/PHYZOME" $frames
    [[ -n ${SAN:-} ]] || strip -x "$to/Contents/MacOS/PHYZOME"
    cp $one/Info.plist "$to/Contents/"; cp "$build/engine.dylib" "$to/Contents/Frameworks/"; cp "$build/engine/ready.json" "$to/Contents/Resources/"
    texts=$to/Contents/Resources/Licences; mkdir "$texts"; cp ../LICENSE ../NOTICE ../TRADEMARKS.md ../core/command/licences/* "$texts/"
    # Steinberg's logo goes with the notices of the VST3. The Audio Unit has nothing of theirs, so its notices do not show it.
    if [[ $one == vst3 ]]; then cp THIRD-PARTY-NOTICES.md "$texts/"; mkdir "$texts/pictures"; cp pictures/vst-compatible.png "$texts/pictures/"
    else grep -v vst-compatible.png THIRD-PARTY-NOTICES.md > "$texts/THIRD-PARTY-NOTICES.md"; fi
    # Signed for this Mac only. For others it needs a Developer ID and Apple's stamp.
    codesign -s - --force "$to/Contents/Frameworks/engine.dylib" 2> /dev/null; codesign -s - --force "$to" 2> /dev/null; codesign --verify --strict --deep "$to"; plutil -lint -s "$to/Contents/Info.plist"
    print "$to is ready"
done
[[ -z $left_out ]] || print "$left_out"
