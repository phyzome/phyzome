#!/bin/sh
# Lays a built phyzome ready to be handed over, in a new folder:
#   phyzome-NUMBER-macos-arm64/          the program, install.sh, SKILL.md for agents, all licence texts
#   phyzome-NUMBER-macos-arm64.tar.gz    the same as one file; the same program gives the same bytes
#   get.sh                               what the install line fetches: it knows the sum of that file
#   SHA256SUMS                           shasum -a 256 -c SHA256SUMS
#   ADDRESS=https://... command/lay.sh PROGRAM NEW_FOLDER     ADDRESS: the folder on the web where these files will lie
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
name=phyzome-$number-macos-arm64 in=$out/$name
mkdir "$in"
cat "$1" > "$in/phyzome"; chmod 755 "$in/phyzome"
cmp "$1" "$in/phyzome"
cp "$root/command/install.sh" "$in/install.sh"; chmod 755 "$in/install.sh"
"$in/phyzome" guide skill > "$in/SKILL.md"
line='----------------------------------------------------------------'
{ "$in/phyzome" guide licences
  for f in $texts; do printf '\n\n%s\n\n' "$line"; cat "$texts_in/$f"; done
  for f in language-third-party.md unicode.txt; do printf '\n\n%s\n\n' "$line"; cat "$root/command/licences/$f"; done; } > "$in/LICENCES.txt"
inside=
for t in $texts; do cat "$texts_in/$t" > "$in/$t"; chmod 644 "$in/$t"; inside="$inside $name/$t"; done
chmod 644 "$in/SKILL.md" "$in/LICENCES.txt"
# No names of whoever packs it, no time, nothing macOS hangs onto files.
find "$in" -exec touch -h -t 202601010000 {} +
(cd "$out" && COPYFILE_DISABLE=1 TZ=UTC tar --no-xattrs --no-mac-metadata --no-acls --no-fflags --format ustar --uid 0 --gid 0 --uname root --gname wheel -n -cf - \
    "$name" "$name/LICENCES.txt"$inside "$name/SKILL.md" "$name/install.sh" "$name/phyzome" | gzip -9 -n > "$name.tar.gz")
sum=$(shasum -a 256 "$out/$name.tar.gz" | cut -d ' ' -f 1)
sed -e "s|@ADDRESS@|${ADDRESS:-https://ADDRESS}|" -e "s|@NAME@|$name|" -e "s|@SUM@|$sum|" "$root/command/get.sh" > "$out/get.sh"
(cd "$out" && shasum -a 256 "$name.tar.gz" get.sh > SHA256SUMS)
echo "$out is ready: $name.tar.gz, get.sh and SHA256SUMS; to try it: sh '$in/install.sh' FOLDER"
