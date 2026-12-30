# For build.sh and test.sh: which compiler, how, and where to.
blood=${BLOOD:-blood}
(( $+commands[$blood] )) || [[ -x $blood ]] || { print -u2 "no compiler: put blood 0.0.19 into your PATH, or name it with BLOOD=/path/to/blood"; exit 1 }
[[ "$("$blood" --version)" == "blood 0.0.19 "* ]] || { print -u2 "$("$blood" --version): this source is for blood 0.0.19; another version may refuse it or sound different"; exit 1 }
# Blood 0.0.19 can put an older piece of the code into a new program and says nothing (its issue 2519, mended in 0.0.23): this makes it look anew.
export BLOOD_QUERY_V2_COLD=1
build=${PHYZOME_BUILD:-build}; mkdir -p "$build"; build=${build:A}
