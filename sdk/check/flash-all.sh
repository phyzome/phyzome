#!/bin/bash
# Flashing of all examples at desk and phone size, at every height of the page, muted:  bash flash-all.sh
cd "$(dirname "$0")/.."; p=8886
run() { PORT=$1 node check/flash.mjs "./examples/$2" $3 $4 ${6:-32} '[data-dance^=play]' --scroll=$5 2>&1 | grep -v -i warning | tr '\n' ' ' | sed "s#^#$2 $3 at $5: #"; echo; }
while read -r a; do run $p $a & p=$((p+1)); [ $p = 8888 ] && { wait; p=8886; }; done <<L
shop.html 1440 900 0
shop.html 1440 900 900
shop.html 1440 900 1650
shop.html 1440 900 9000
shop.html 390 844 0
shop.html 390 844 800
shop.html 390 844 1700
shop.html 390 844 9000
one-word.html 1440 900 0
skate.html 1440 900 0
skate.html 1440 900 850
skate.html 1440 900 1750
skate.html 1440 900 9000
skate.html 390 844 0
skate.html 390 844 850
skate.html 390 844 9000
two-songs.html 1440 900 0
two-songs.html 1440 900 900
two-songs.html 390 844 0
two-songs.html 390 844 844
L
wait
