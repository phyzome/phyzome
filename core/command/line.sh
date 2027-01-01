#!/bin/sh
# Writes what the install line fetches, WEB/install, made of get.sh, and the sums beside the archives, for all archives that lie in
# WEB/releases/NUMBER. lay.sh calls it for the one system it lays. For a release, put the archives of all systems into one such folder and call it once more:
#   ADDRESS=https://... command/line.sh WEB     ADDRESS: https://phyzome.com when left out
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
[ $# -eq 1 ] && [ -d "$1/releases" ] || { echo "command/line.sh WEB, a folder with releases/NUMBER in it" >&2; exit 1; }
web=$(cd "$1" && pwd) address=${ADDRESS:-https://phyzome.com}
number=$(ls "$web/releases")
case $number in *[!0-9.]*|'') echo "$web/releases has to hold one folder, with a number for its name" >&2; exit 1 ;; esac
files=$web/releases/$number sums='' mac='' linux=''
sum() { if command -v sha256sum > /dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d ' ' -f 1; }
: > "$files/SHA256SUMS"
for system in macos-arm64 linux-x86_64 linux-arm64; do
    f=phyzome-$number-$system.tar.gz
    [ -f "$files/$f" ] || continue
    s=$(sum "$files/$f")
    echo "$s  $f" >> "$files/SHA256SUMS"
    sums="$sums${sums:+\\
}$system $s"
    case $system in macos-*) mac='Macs with Apple silicon' ;; *) linux="${linux:+$linux and }${system#linux-}" ;; esac
done
[ -n "$sums" ] || { echo "no archive of phyzome $number is in $files" >&2; exit 1; }
systems=$mac${mac:+${linux:+, and }}${linux:+Linux on $linux}
sed -e "s|@ADDRESS@|$address|" -e "s|@FILES@|$address/releases/$number|" -e "s|@PROGRAM@|phyzome-$number|" -e "s|@SYSTEMS@|$systems|" -e "s|@SUMS@|$sums|" "$root/command/get.sh" > "$web/install"
chmod 644 "$web/install" "$files/SHA256SUMS"
