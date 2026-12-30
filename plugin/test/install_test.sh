#!/bin/sh
# install.sh and uninstall.sh, only against a folder of our own.   install_test.sh unit|vst3 BUILT WORK
set -eu
s="$(cd "$(dirname "$0")/../scripts" && pwd)"; one="$1"; name="$(basename "$2")"; w="$3/install test $1"; rm -rf "$w"; mkdir -p "$w/from" "$w/to"; to="$w/to"; from="$w/from/$name"
say() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "BAD  $1: $2 / $3"; bad=1; fi; }; bad=0
put_in() { "$s/install.sh" "$one" "$to" "$from" >/dev/null 2>&1; }; take_out() { "$s/uninstall.sh" "$one" "$to" >/dev/null; }
for p in $(grep -oE 'pictures/[a-z-]+\.png' "$2/Contents/Resources/Licences/THIRD-PARTY-NOTICES.md"); do [ -f "$2/Contents/Resources/Licences/$p" ] || missing="${missing:-} $p"; done; say "every picture its notices name is in it" "${missing:-}" ""
put_in && r=0 || r=$?; say "without the plugin it does nothing" "$r $(ls "$to" | wc -l | tr -d ' ')" "1 0"
ditto "$2" "$from"; mkdir "$to/Another.plugin"
put_in; diff -r "$2" "$to/$name" && r=1 || r=0; say "installs, the same to the last byte" "$r" 1
touch "$to/$name/old"; put_in; say "a second time replaces it whole" "$(ls "$to/$name")" "Contents"
take_out; say "goes away and leaves the others" "$(ls "$to")" "Another.plugin"
take_out && r=0 || r=$?; say "twice does no harm" $r 0
mkdir -p "$to/$name/Contents"; cp "$2/Contents/Info.plist" "$to/$name/Contents/"; /usr/libexec/PlistBuddy -c 'Set CFBundleIdentifier somebody.else' "$to/$name/Contents/Info.plist"
put_in && r=0 || r=$?; take_out && q=0 || q=$?; say "somebody else's of that name is never touched" "$r $q $(ls "$to" | wc -l | tr -d ' ')" "1 1 2"
printf 'x' >> "$from/Contents/Resources/ready.json"; rm -rf "$to/$name"; put_in && r=0 || r=$?; say "a damaged one is not installed" "$r $(ls "$to")" "1 Another.plugin"
exit $bad
