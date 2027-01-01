#!/bin/zsh
# Builds Studio: build/studio. Everything it makes lies in build/, or in the folder PHYZOME_BUILD names.
#   studio/scripts/build.sh
# BLOOD names the compiler if it is not called `blood` in your PATH. It has to be version 0.0.29.
set -eu
source "${0:A:h}/common.sh"
"$blood" pkg fetch > /dev/null
"$blood" build app.main --db "$build/db-studio" --release -o "$build/studio"
print "$build/studio is ready"
