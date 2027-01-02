#!/bin/sh
# Puts the texts together that travel with phyzome.js, phyzome.wasm and phyzome-real.bin:  scripts/licences.sh
set -eu
cd "$(dirname "$0")/.."
line() { printf '\n\n%s\n%s\n\n' "================================================================================" "$1"; }
{
  echo "phyzome.js, phyzome.wasm and phyzome-real.bin are from PHYZOME: Apache License 2.0, the first text. The songs that come with them are CC0 1.0."
  echo "phyzome.wasm holds parts of the language it is written in, and of what that language took from others: the texts after it."
  line "PHYZOME"; cat ../NOTICE; echo; cat ../LICENSE; echo; cat ../TRADEMARKS.md
  line "The language of phyzome.wasm"; cat ../core/command/licences/language.txt
  line "What the language took from others"; cat ../core/command/licences/language-third-party.md
  line "Unicode"; cat ../core/command/licences/unicode.txt
  line "The real drums"; cat ../core/command/licences/drums.txt
  line "The guitars and the violin"; cat ../core/command/licences/strings.txt
} > phyzome-licences.txt
