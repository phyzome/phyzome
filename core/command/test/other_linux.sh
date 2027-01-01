#!/bin/bash
# Installs, tries and removes what command/pack.sh made on other Linux systems, each in a container of its own, by the install line. Needs docker and python3.
#   command/test/other_linux.sh PACKED_FOLDER
set -eu
laid=$(cd "$1" && pwd -P) here=$(cd "$(dirname "$0")" && pwd -P)
room=$(mktemp -d); trap 'kill $server 2> /dev/null || true; rm -rf "$room"' EXIT
cp -R "$laid/web" "$room/web"
ADDRESS=http://127.0.0.1:8765 "$here/../line.sh" "$room/web"
# The first song of README.md, and the sum its file has on a Mac.
python3 -I - "$here/../../README.md" > "$room/web/first.sh" <<'P'
import re, sys
print("set -eu\ncd /tmp\n" + re.search(r"## A first song\n\n```sh\n(.*?)```", open(sys.argv[1], encoding="utf-8").read(), re.S)[1])
P
sum=$(sed -n 's/  night.wav$//p' "$here/same_sound.txt")
[ -n "$sum" ]
python3 -I -m http.server 8765 --bind 127.0.0.1 --directory "$room/web" 2> /dev/null & server=$!
sleep 1
bad=0
# Small systems come without curl and wget: there the two files are laid beside it, and the folder's own install.sh runs.
inside='
    if command -v curl > /dev/null; then curl -fsSL http://127.0.0.1:8765/install | sh > /tmp/said 2>&1 || { cat /tmp/said; exit 9; }; how="by the install line"
    else for d in /laid/phyzome-*; do sh "$d/install.sh" "$HOME/.local" > /tmp/said 2>&1 || { cat /tmp/said; exit 9; }; done; how="by install.sh, as it has no curl"; fi
    export PATH="$HOME/.local/bin:$PATH"
    sh /web/first.sh > /tmp/said 2>&1 || { cat /tmp/said; exit 8; }
    echo "'"$sum"'  /tmp/night.wav" | sha256sum -c - > /dev/null || { echo "another file than on the Mac"; exit 7; }
    sh "$HOME/.local/share/phyzome/remove.sh" > /dev/null
    [ -z "$(find "$HOME/.local" -type f)" ] || exit 6
    echo "installed $how, the first song is the same file as on the Mac, removed"'
on() { # IMAGE, what has to be said where it is refused, and what to get first
    local image=$1 want=${2:-} first=${3:-true} said code=0
    said=$(docker run --rm --network host -v "$room/web:/web:ro" -v "$laid:/laid:ro" "$image" sh -c "{ $first; } > /dev/null 2>&1; $inside" 2>&1) || code=$?
    said=$(printf '%s\n' "$said" | grep -vE '^(Unable to find|[0-9a-f]+: |Digest|Status|docker\.io)' || true)
    if [[ -z $want && $code == 0 ]] || [[ -n $want && $code == 9 && $said == "no: "*"$want"* ]]; then echo "good  ${image%@*}: $said"; else echo "WRONG ${image%@*} ($code): $said"; bad=1; fi
}
on debian:10-slim@sha256:bb3dc79fddbca7e8903248ab916bb775c96ec61014b3d02b4f06043b604726dc
on debian:12-slim@sha256:8fc23199a66929a35c183c2592c022cd5a99f07fd512fc0e1b9cee4b7329fe2c "" "apt-get -qq update && apt-get -qq install -y curl"
on ubuntu:20.04@sha256:8feb4d8ca5354def3d8fce243717141ce31e2c428701f6682bd2fafe15388214 "" "apt-get -qq update && apt-get -qq install -y curl"
on fedora:43@sha256:f01112b9a1f1d0504ad962d9adfa401425033f8ab067e0a821904ebdde5b8ca5
on amazonlinux:2023@sha256:e07470f44106801bb05869f234fb902712e1aaf5dc6c55d57bfe0c098caab92c "tar is not on this system"
on amazonlinux:2023@sha256:e07470f44106801bb05869f234fb902712e1aaf5dc6c55d57bfe0c098caab92c "" "dnf -qy install tar gzip findutils"
on almalinux:8@sha256:768bedc30fe0a536adb0a65d2eddb7caad364e514fbddd0ae9e026975f590342
on ubuntu:18.04@sha256:152dc042452c496007f07ca9127571cb9c29697f42acbfad72324b2bb2e43c98 "has 2.27"
on alpine:3.22@sha256:49340b346798875b5592e5d420241f2f9cfba5f47e62ebb1446a1b34734e898f "as Alpine has"
exit $bad
