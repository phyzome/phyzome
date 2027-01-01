#!/bin/bash
# Refuses a sine, a cosine or a power of the compiler's own library where sound is made: another compiler answers with another last digit, and songs that
# exist would sound different. They are in lanes/src/numbers.blood, and are asked for as lanes.sin64(x), cos64, exp64, exp2_64, expm1_64, sin32 and cos32.
#   scripts/own-numbers.sh [FOLDER]      test.sh calls it. Tests may use the others, and so may brand, which draws.
set -u
cd "${1:-$(dirname "$0")/..}" || exit 1
found=$(grep -rnE 'f64\.(sin|cos|sin_cos|exp|exp2|expm1)\b|f32\.(sin|cos|sin_cos)\b|[])A-Za-z0-9_]\.(sin|cos|sin_cos|expm1)\(' --include='*.blood' . | grep -vE '^\./(lanes/src/numbers|brand/[^:]*|build/[^:]*|command/src/made_[^:/]*|[^:]*_tests)\.blood:')
case $? in 0) ;; 1) exit 0 ;; *) echo "scripts/own-numbers.sh: could not look" >&2; exit 1 ;; esac
echo "$found" >&2; echo "THESE CHANGE SONGS: take the function of lanes/src/numbers.blood, as in lanes.sin64(x)" >&2; exit 1
