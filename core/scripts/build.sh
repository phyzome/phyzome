#!/bin/zsh
# Builds the program: build/phyzome. Everything it makes lies in build/, or in the folder PHYZOME_BUILD names.
#   scripts/build.sh
# BLOOD names the compiler if it is not called `blood` in your PATH. It has to be version 0.0.19.
set -eu
cd "${0:A:h:h}"
source scripts/compiler.sh
"$blood" build command.main --db "$build/db" --release -o "$build/phyzome"
"$build/phyzome" help > /dev/null
print "$build/phyzome is ready"
