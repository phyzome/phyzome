#!/bin/zsh
# Runs a test command and reads its own numbers beside how it ended, so that a run that did nothing can never pass for a good one.
#   scripts/tests-ran.sh COMMAND...      ends with an error unless tests ran, or came from the store, none was refused, and it was the code of this checkout
set -u
(( $# )) || { sed -n '2,3s/^# //p' "$0" >&2; exit 2 }
said=$(mktemp); trap 'rm -f "$said"' EXIT
"$@" 2>&1 | tee "$said"; ended=${pipestatus[1]}
last=$(grep -E '(^| )picked=[0-9]+ .*passed=[0-9]+ .*refused=[0-9]+' "$said" | tail -n 1)
number() { local n=${last##*$1=}; [[ $last == *$1=* ]] && print -r -- "${n%%[^0-9]*}" || print 0 }
grep -q 'belongs to workspace' "$said" && { print -u2 "WRONG CODE: what ran is another checkout, see the warning about --db; use a folder of its own"; exit 1 }
(( ended == 0 )) || exit $ended
[[ -n $last ]] || { print -u2 "NO TEST RAN: the command says no numbers"; exit 1 }
(( $(number refused) == 0 )) || { print -u2 "NOT RUN: $(number refused) refused, $(number passed) passed"; exit 1 }
(( $(number passed) > 0 )) || { print -u2 "NO TEST RAN: nothing has this name"; exit 1 }
