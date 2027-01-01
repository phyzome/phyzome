# For build.sh and test.sh, and for those of studio, plugin and sdk: which compiler, how, and where to. Read by bash and by zsh.
blood=${BLOOD:-blood}
command -v "$blood" > /dev/null || { echo "no compiler: put blood 0.0.29 into your PATH, or name it with BLOOD=/path/to/blood" >&2; exit 1; }
case "$("$blood" --version)" in "blood 0.0.29 "*) ;; *) echo "$("$blood" --version): this source is for blood 0.0.29; another version may refuse it or sound different" >&2; exit 1 ;; esac
# Blood 0.0.19 could put an older piece of the code into a new program and said nothing (its issue 2519, mended in 0.0.23): this makes it look anew.
export BLOOD_QUERY_V2_COLD=1
# On Linux for every 64-bit ARM chip, also the Raspberry Pi 4. Left to itself the compiler wants one of 2017 or later.
if [ "$(uname -s) $(uname -m)" = "Linux aarch64" ]; then export BLOOD_CPU=${BLOOD_CPU:-generic}; fi
build=${PHYZOME_BUILD:-build}; mkdir -p "$build"; build=$(cd "$build" && pwd -P)
