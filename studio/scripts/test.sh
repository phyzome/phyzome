#!/bin/zsh
# Runs the tests of all packages, core and Studio. Nothing is played aloud, no input is opened, no window appears.
#   studio/scripts/test.sh [-k WORDS ...]      more words go to `blood test`
# The tests run on a copy in build/bed: they want a scratch folder beside the source, and in the copy what runs while sound plays is marked,
# so that a test that takes memory there ends at once and names the line.
set -eu
source "${0:A:h}/common.sh"
bed=$build/bed; mkdir -p "$bed/source" "$bed/tmp"
rsync -a --delete --exclude=/build --exclude=/.git --exclude=/.blood "$top/" "$bed/source/"
mark() { local file=$1 f; shift; for f; do grep -q "^pub fn $f(" "$file" || { print -u2 "$file has no function $f"; exit 1 }; sed -i '' "s/^pub fn $f(/@budget(max_heap_allocs: 0) &/" "$file"; done }
cd "$bed/source"
mark core/one/src/play.blood fill_with
mark core/one/src/strip.blood strip_row
mark studio/player/src/one_side.blood pz_fill_one pz_where
mark studio/player/live/src/chain.blood pz_chain_play pz_chain_at pz_chain_after pz_chain_turn
"$blood" pkg fetch > /dev/null
# The tests of core read their files from inside core, as they do when core is tested alone.
ln -sfn core/one one
# All packages, those of core as well: the compiler takes at most 500 tests when packages are named, and then refuses one of `app_ui`.
exec core/scripts/tests-ran.sh "$blood" test --release --timeout=300 --db "$build/db-studio-test" "$@"
