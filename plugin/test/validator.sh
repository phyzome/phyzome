#!/bin/sh
# Builds Steinberg's own validator from the kit, with clang alone: the files are those its CMakeLists.txt names.   validator.sh KIT OBJECTS-FOLDER OUT
# Four at a time, politely.
set -eu
kit="$1"; o="$2"; out="$3"; mkdir -p "$o"; v=public.sdk/samples/vst-hosting/validator
{ sed -n 's/^ *${SDK_ROOT}\/\(.*\)$/\1/p' "$kit/$v/CMakeLists.txt" | grep -E '\.(cpp|mm)$' | grep -vE 'linux|win32'
  for f in main usediids validator; do echo "$v/source/$f.cpp"; done
  # what CMake calls sdk_hosting, sdk_common, base and pluginterfaces
  for f in source/common/commonstringconvert source/common/openurl source/common/readfile source/vst/hosting/connectionproxy source/vst/hosting/eventlist source/vst/hosting/hostclasses source/vst/hosting/module source/vst/hosting/parameterchanges source/vst/hosting/pluginterfacesupport source/vst/hosting/processdata source/vst/utility/stringconvert source/vst/vstinitiids source/vst/vstpresetfile source/common/commoniids; do echo "public.sdk/$f.cpp"; done; echo public.sdk/source/common/threadchecker_mac.mm
  for f in source/baseiids source/fbuffer source/fdebug source/fdynlib source/fobject source/fstreamer source/fstring source/timer source/updatehandler thread/source/fcondition thread/source/flock; do echo "base/$f.cpp"; done
  for f in coreiids conststringtable funknown ustring; do echo "pluginterfaces/base/$f.cpp"; done; } | sort -u > "$o/list"
one='f="$1"; o="$2"; kit="$3"; 
  t="$o/$(echo "$f" | tr / _).o"; [ "$t" -nt "$kit/$f" ] && exit 0; arc=""; case "$f" in *module_mac.mm) arc=-fobjc-arc;; esac
  nice -n 15 clang++ -std=c++17 -O1 -DRELEASE=1 -w $arc -mmacosx-version-min=15.0 -I"$kit" -c "$kit/$f" -o "$t" || { echo "BAD $f"; exit 1; }'
xargs -P 4 -I{} sh -c "$one" _ {} "$o" "$kit" < "$o/list"
nice -n 15 clang++ -mmacosx-version-min=15.0 $(while read -r f; do echo "$o/$(echo "$f" | tr / _).o"; done < "$o/list") -o "$out" -framework Cocoa -framework CoreFoundation
echo "built $out from $(wc -l < "$o/list" | tr -d ' ') files"
