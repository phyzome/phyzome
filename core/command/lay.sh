#!/bin/sh
# Lays a built phyzome ready to be handed over, in a new folder:
#   phyzome-NUMBER-SYSTEM/               the program, install.sh, SKILL.md for agents, all licence texts; SYSTEM: macos-arm64, linux-x86_64 or linux-arm64
#   web/                                 just what goes onto the web, each file at its own path below ADDRESS:
#     install                            what the install line fetches, made of get.sh by line.sh: it knows the sum of the file below
#     releases/NUMBER/phyzome-NUMBER-SYSTEM.tar.gz    the folder above as one file; the same program gives the same bytes
#     releases/NUMBER/SHA256SUMS         shasum -a 256 -c SHA256SUMS
#   What once lay at releases/NUMBER is never changed: another program gets another number. So an old `install` and a new one both find their file.
#   ADDRESS=https://... command/lay.sh PROGRAM NEW_FOLDER     ADDRESS: https://phyzome.com when left out
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
[ $# -eq 2 ] && [ -f "$1" ] || { echo "command/lay.sh PROGRAM NEW_FOLDER" >&2; exit 1; }
[ ! -e "$2" ] || { echo "$2 is there already" >&2; exit 1; }
texts="LICENSE NOTICE TRADEMARKS.md" says='under the Apache License 2.0'
said=$("$1" guide licences)
case $said in *"$says"*) ;; *) echo "$1 does not name these terms: phyzome guide licences says something else; nothing was laid" >&2; exit 1 ;; esac
# TERMS_TEXTS: the folder with these texts, if they do not lie at the top.
texts_in=${TERMS_TEXTS:-$root}
for t in $texts; do [ -f "$texts_in/$t" ] || { echo "$texts_in/$t is missing; nothing was laid" >&2; exit 1; }; done
mkdir "$2"; out=$(cd "$2" && pwd)
number=$("$1" --version | sed -n 's/^number: //p')
[ -n "$number" ] || { echo "$1 does not say its number" >&2; exit 1; }
# The program has just answered here, so it is for this system.
case "$(uname -s) $(uname -m)" in
    Darwin\ *) system=macos-arm64 ;;
    Linux\ x86_64) system=linux-x86_64 ;;
    Linux\ aarch64) system=linux-arm64 ;;
    *) echo "there is no package for this system" >&2; exit 1 ;;
esac
name=phyzome-$number-$system in=$out/$name
files=$out/web/releases/$number
mkdir -p "$in" "$files"
cat "$1" > "$in/phyzome"; chmod 755 "$in/phyzome"
cmp "$1" "$in/phyzome"
cp "$root/command/install.sh" "$in/install.sh"; chmod 755 "$in/install.sh"
"$in/phyzome" guide skill > "$in/SKILL.md"
line='----------------------------------------------------------------'
{ "$in/phyzome" guide licences
  for f in $texts; do printf '\n\n%s\n\n' "$line"; cat "$texts_in/$f"; done
  for f in language-third-party.md unicode.txt drums.txt strings.txt; do printf '\n\n%s\n\n' "$line"; cat "$root/command/licences/$f"; done; } > "$in/LICENCES.txt"
inside=
for t in $texts; do cat "$texts_in/$t" > "$in/$t"; chmod 644 "$in/$t"; inside="$inside $name/$t"; done
chmod 644 "$in/SKILL.md" "$in/LICENCES.txt"
# No names of whoever packs it, no time, nothing macOS hangs onto files.
find "$in" -exec touch -h -t 202601010000 {} +
if [ $system = macos-arm64 ]; then how='--no-xattrs --no-mac-metadata --no-acls --no-fflags --format ustar --uid 0 --gid 0 --uname root --gname wheel -n'
else how='--format=ustar --owner=root:0 --group=root:0 --no-recursion'; fi
(cd "$out" && COPYFILE_DISABLE=1 TZ=UTC tar $how -cf - \
    "$name" "$name/LICENCES.txt"$inside "$name/SKILL.md" "$name/install.sh" "$name/phyzome" | gzip -9 -n > "$files/$name.tar.gz")
chmod 644 "$files"/*
ADDRESS=${ADDRESS:-} "$root/command/line.sh" "$out/web"
echo "$out is ready; what goes onto the web is in $out/web; to try it: sh '$in/install.sh' FOLDER"
