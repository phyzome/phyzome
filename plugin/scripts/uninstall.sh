#!/bin/sh
# Takes the plugin away again. Your sounds in Music/PHYZOME Sounds stay, and so does every other plugin.
#   plugin/scripts/uninstall.sh unit|vst3 [FOLDER]
set -eu
case "${1:-}" in
  unit) name=PHYZOME.component; ours=com.phyzome.unit; real="$HOME/Library/Audio/Plug-Ins/Components";;
  vst3) name=PHYZOME.vst3; ours=com.phyzome.vst3; real="$HOME/Library/Audio/Plug-Ins/VST3";;
  *) sed -n '2,3s/^# //p' "$0"; exit 2;;
esac
to="${2:-$real}"
[ -e "$to/$name" ] || { echo "PHYZOME is not there. Nothing was changed."; exit 0; }
is="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$to/$name/Contents/Info.plist" 2>/dev/null || true)"
[ "$is" = "$ours" ] || { echo "The $name in that folder is not ours. Nothing was changed."; exit 1; }
rm -rf "$to/$name"
echo "PHYZOME is gone. Close your music program if it is open, and open it again."
