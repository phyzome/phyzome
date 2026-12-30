#!/bin/sh
# Fetches phyzome, checks that every byte is the one that was published, and installs it into a folder of yours.
#   curl -fsSL @ADDRESS@/install | sh                 into ~/.local
#   curl -fsSL @ADDRESS@/install | sh -s -- FOLDER    into FOLDER
# On the web this file is called `install`. The program it fetches lies at an address with its number, and never changes there.
# No password is asked for, no setting of the Mac is changed, and nothing is written outside that folder. To take it away: sh FOLDER/share/phyzome/remove.sh
set -eu
# Also where nobody has said where the tools of the Mac are.
PATH=${PATH:+$PATH:}/usr/bin:/bin
# All of it stands in here, so that a script that arrives only in part does nothing.
get() {
    no() { printf 'no: %s\n' "$*" >&2; exit 1; }
    from=@FILES@ name=@NAME@ sum=@SUM@
    [ $# -le 1 ] || no "say one folder, or none for ~/.local"
    # The install line of the program before, 0.x, took a number here.
    case ${1:-} in
        -*) no "$1 is no folder; nothing was installed" ;;
        [0-9]*.[0-9]*) case $1 in *[!0-9.]*) ;; *) no "$1 is the number of a version, and this line only fetches the newest; nothing was installed. Leave it out, or, if a folder has that name, say ./$1" ;; esac ;;
    esac
    if [ $# -eq 1 ]; then to=$1; else [ -n "${HOME:-}" ] || no "there is no home folder; say where to put it: ... | sh -s -- FOLDER"; to=$HOME/.local; fi
    [ "$(/usr/bin/uname -s)" = Darwin ] || no "phyzome is for the Mac only so far; nothing was installed, and an older phyzome that is here stays as it is"
    room=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/phyzome.XXXXXX") || no "there is no room for the download"
    trap 'rm -rf "$room"' EXIT
    /usr/bin/curl -fsSL -o "$room/it.tar.gz" "$from/$name.tar.gz" || no "$from/$name.tar.gz could not be fetched; nothing was installed"
    [ "$(/usr/bin/shasum -a 256 "$room/it.tar.gz" | /usr/bin/cut -d ' ' -f 1)" = "$sum" ] || no "what arrived is not what was published, or only a part of it; nothing was installed. Try again later"
    /usr/bin/tar -xzf "$room/it.tar.gz" -C "$room"
    /bin/sh "$room/$name/install.sh" "$to"
}
get "$@"
