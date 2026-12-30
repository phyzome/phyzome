#!/bin/zsh
# Lays phyzome ready to be handed over: a new folder with the program, install.sh, the page for agents and all licence texts, the same as one
# archive with its sum, and `install`, which fetches and installs it. See command/lay.sh.
# ADDRESS is where it will lie on the web, phyzome.com when left out.
#   [ADDRESS=...] command/pack.sh NEW_FOLDER          after scripts/build.sh
set -eu
root=${0:A:h:h}; program=${PHYZOME_BUILD:-$root/build}/phyzome
(( $# == 1 )) || { print -u2 "command/pack.sh NEW_FOLDER"; exit 1 }
[[ -x $program ]] || { print -u2 "scripts/build.sh first"; exit 1 }
TERMS_TEXTS="$root/.." "$root/command/lay.sh" "$program" "$1"
