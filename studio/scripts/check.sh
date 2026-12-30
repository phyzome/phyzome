#!/bin/zsh
# Works the finished program by a written hand, without a window and without sound, on songs in folders of its own.
#   studio/scripts/check.sh      after studio/scripts/build.sh
set -eu
source "${0:A:h}/common.sh"
[[ -x $build/studio ]] || { print -u2 "studio/scripts/build.sh first"; exit 1 }
# A home of its own: the program keeps its settings there, and never in yours.
home=$(mktemp -d); trap 'rm -rf "$home"' EXIT; export HOME=$home CFFIXED_USER_HOME=$home
python3 -I studio/scripts/courses.py
for c in silent new saving names start; do print -- "-- $c"; python3 -I studio/scripts/check-$c.py "$build/studio"; done
studio/scripts/check-c.sh
