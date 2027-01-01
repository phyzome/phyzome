#!/bin/bash
# Builds the program for a release on Linux, for the chip of this computer, inside AlmaLinux 8: so it needs no newer C library than 2.28 and runs on every
# usual Linux from 2019 on. Needs docker. Without it scripts/build.sh makes one for Linux systems as new as this one.
#   BLOOD=/path/to/blood core/scripts/build-for-linux.sh      makes core/build/phyzome
set -eu
cd "$(dirname "$0")/../.."
compiler=$(cd "$(dirname "$(command -v "${BLOOD:-blood}")")" && pwd -P)
# The compiler stands beside what it needs (std-store), so the whole folder is shown to the container, and nothing of it is written.
docker run --rm -v "$PWD:/source" -v "$compiler:/compiler:ro" -e OWNER="$(id -u):$(id -g)" -e BLOOD_CPU \
    almalinux@sha256:768bedc30fe0a536adb0a65d2eddb7caad364e514fbddd0ae9e026975f590342 bash -euc '
        # A mirror may hang for a quarter of an hour; another try takes another one.
        for try in 1 2 3 4; do timeout 150 dnf -qy install clang > /dev/null && break; echo "clang did not come, try $try" >&2; dnf -q clean all; done
        clang --version | head -1
        HOME=$(mktemp -d); export HOME
        # In this older library threads and dlsym lie in files of their own, and the compiler does not name them to the linker. And the clang of
        # this system does not by itself make a program that can lie anywhere in memory, as that of Debian and Ubuntu does.
        mkdir "$HOME/cc"
        printf "%s\n" "#!/bin/sh" "case \" \$* \" in *\" -c \"*|*\" -S \"*|*\" -E \"*|*\" --version \"*) exec /usr/bin/clang -fPIE \"\$@\" ;; esac" "exec /usr/bin/clang -pie \"\$@\" -Wl,-z,relro,-z,now -lpthread -ldl" > "$HOME/cc/clang"
        chmod 755 "$HOME/cc/clang"; export BLOOD_CC=$HOME/cc/clang
        BLOOD=/compiler/blood /source/core/scripts/build.sh
        chown -R "$OWNER" /source/core/build'
