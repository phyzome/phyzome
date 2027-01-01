#!/bin/bash
# Lays phyzome ready to be handed over: a new folder with the program, install.sh, the page for agents and all licence texts, the same as one
# archive with its sum, and `install`, which fetches and installs it. See command/lay.sh.
# ADDRESS is where it will lie on the web, phyzome.com when left out.
#   [ADDRESS=...] command/pack.sh NEW_FOLDER          after scripts/build.sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd -P); program=${PHYZOME_BUILD:-$root/build}/phyzome
(( $# == 1 )) || { echo "command/pack.sh NEW_FOLDER" >&2; exit 1; }
[[ -x $program ]] || { echo "scripts/build.sh first" >&2; exit 1; }
TERMS_TEXTS="$root/.." "$root/command/lay.sh" "$program" "$1"
