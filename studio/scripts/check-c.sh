#!/bin/zsh
# Checks the C of playing live, with every memory check on. Made-up sound only; no device is opened.
#   studio/scripts/check-c.sh [--long]      --long: also the three that take minutes
set -eu
cd "${0:A:h:h}"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
those=(check_ear check_way check_chain check_ears); [[ ${1:-} != --long ]] || those+=(check_pair check_speakers check_hours)
flags=(-std=gnu11 -O2 -g -Wall -Wextra -Wno-missing-field-initializers -fsanitize=address,undefined -fno-sanitize-recover=all)
for c in $those; do
    with=(player/live/live.c); [[ $c != check_ear ]] || with=()
    clang $flags -o "$work/$c" player/live/$c.c $with -framework CoreAudio -framework CoreFoundation -lm
    "$work/$c"
done
