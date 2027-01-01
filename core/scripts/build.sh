#!/bin/bash
# Builds the program: build/phyzome. Everything it makes lies in build/, or in the folder PHYZOME_BUILD names.
#   scripts/build.sh
# BLOOD names the compiler if it is not called `blood` in your PATH. It has to be version 0.0.29.
set -eu
cd "$(dirname "$0")/.."
source scripts/compiler.sh
"$blood" build command.main --db "$build/db" --release -o "$build/phyzome"
"$build/phyzome" help > /dev/null
echo "$build/phyzome is ready"
