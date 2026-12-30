#!/bin/sh
# Puts the built plugin where music programs look for it. For this one user, without a password; no service is stopped.
#   plugin/scripts/install.sh unit|vst3 [FOLDER] [BUILT]
# unit: the Audio Unit, for GarageBand and Logic. vst3: for programs that load VST3. FOLDER and BUILT are for trying this script.
set -eu
top="$(cd "$(dirname "$0")/.." && pwd)"
case "${1:-}" in
  unit) name=PHYZOME.component; ours=com.phyzome.unit; real="$HOME/Library/Audio/Plug-Ins/Components";;
  vst3) name=PHYZOME.vst3; ours=com.phyzome.vst3; real="$HOME/Library/Audio/Plug-Ins/VST3";;
  *) sed -n '2,4s/^# //p' "$0"; exit 2;;
esac
to="${2:-$real}"; from="${3:-${PHYZOME_BUILD:-$top/build}/$name}"
[ -d "$from" ] || { echo "$name is not built yet: plugin/scripts/build.sh $1. Nothing was changed."; exit 1; }
codesign --verify --strict --deep "$from" || { echo "The plugin is damaged. Nothing was changed."; exit 1; }
if [ -e "$to/$name" ]; then
  is="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$to/$name/Contents/Info.plist" 2>/dev/null || true)"
  [ "$is" = "$ours" ] || { echo "There is another $name in that folder, and it is not ours. Nothing was changed."; exit 1; }
fi
mkdir -p "$to"; new="$to/.$name.new"; rm -rf "$new"; ditto "$from" "$new"; codesign --verify --strict --deep "$new"
rm -rf "$to/$name"; mv "$new" "$to/$name"
touch "$to/$name" "$to" # so the Mac looks at it anew
echo "PHYZOME is in place. Close your music program if it is open, and open it again; some have to be told to look for new plugins."
