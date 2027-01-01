#!/bin/sh
# Fetches the compiler this source is for, Blood 0.0.29, from its own release, and looks at its sum. For machines that are made anew each time.
#   core/scripts/fetch-compiler.sh NEW_FOLDER      then: export BLOOD=NEW_FOLDER/blood
set -eu
[ $# -eq 1 ] && [ ! -e "$1" ] || { echo "core/scripts/fetch-compiler.sh NEW_FOLDER" >&2; exit 1; }
case "$(uname -s) $(uname -m)" in
    "Linux x86_64") name=linux-x86_64 sum=9b79537d6096747979ea1d63d92a14aacd4a041ab8e1b4c6e8e74329ab421083 ;;
    "Linux aarch64") name=linux-arm64 sum=7d89c373b932ae318c022644e7101fa9a2cd792ff293e76012c19abcc5b51025 ;;
    *) echo "this is for Linux on x86_64 and arm64; for a Mac see core/README.md" >&2; exit 1 ;;
esac
mkdir -p "$1"
curl -fsSL --retry 3 -o "$1/blood.tar.gz" "https://github.com/anomalyco/blood/releases/download/v0.0.29/blood-0.0.29-$name.tar.gz"
echo "$sum  $1/blood.tar.gz" | sha256sum -c -
tar -xzf "$1/blood.tar.gz" -C "$1"
rm "$1/blood.tar.gz"
"$1/blood" --version
