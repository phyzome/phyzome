# For the scripts beside it: where everything is, which compiler, and where to.
plugin=${0:A:h:h}; cd "$plugin"
source ../core/scripts/compiler.sh
unit=$build/PHYZOME.component vst3=$build/PHYZOME.vst3
# The commits of Steinberg's VST 3 SDK 3.8.1 (build 84), the only ones this is built and tried with: the kit, base, pluginterfaces, public.sdk.
KIT_IS=(3cdf9ca5d1f5b1b21e0a86832aa4abe55607bd96 fcf9da0bd27a16f7f03773a3a39822f28f5c8477 4f547e8e102b47de4a8b8aaf343c73b700786372 586dc5e6c8012c3e4b01c79389375cbe96bdb1da)
# Which forms: the one named, or both. Nobody named one and there is no kit: then the Audio Unit, and $left_out says what is missing.
which_ones() {
    local script=$1; shift; what=(unit vst3) left_out=""
    case "${1:-}" in
        unit|vst3) what=($1);;
        "") [[ -n ${VST3_SDK:-} ]] || { what=(unit); left_out="The VST3 is left out: it needs Steinberg's kit, and VST3_SDK does not name it. plugin/scripts/build.sh vst3 says how to get it." };;
        *) print -u2 "plugin/scripts/$script.sh [unit|vst3]"; exit 2;;
    esac
}
look_at_kit() {
    local kit=${VST3_SDK:-} f
    if [[ -z $kit || ! -f $kit/pluginterfaces/base/funknown.h ]]; then
        print -u2 "The VST3 needs Steinberg's kit. This script fetches nothing. Fetch it once, for example beside this repository, and say where it lies:

  git clone --depth 1 --branch v3.8.1_build_84 --no-recurse-submodules https://github.com/steinbergmedia/vst3sdk.git vst3sdk
  git -C vst3sdk submodule update --init --depth 1 base pluginterfaces public.sdk
  export VST3_SDK=\$PWD/vst3sdk

It has to be commit ${KIT_IS[1]}."
        return 1
    fi
    [[ "$(git -C "$kit" rev-parse HEAD) $(for f in base pluginterfaces public.sdk; do git -C "$kit/$f" rev-parse HEAD; done | tr '\n' ' ')" == "$KIT_IS[*] " ]] || { print -u2 "$kit is not the kit at the commits named in plugin/scripts/common.sh"; return 1 }
    for f in LICENSE.txt {base,pluginterfaces,public.sdk}/LICENSE.txt; do [[ "$(head -1 "$kit/$f")" == "MIT License"* ]] || { print -u2 "$kit/$f is not the MIT licence"; return 1 }; done
}
