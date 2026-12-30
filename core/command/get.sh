#!/bin/sh
# Fetches phyzome, checks that every byte is the one that was published, and installs it into a folder of yours.
#   curl -fsSL @ADDRESS@/get.sh | sh                      into ~/.local
#   curl -fsSL @ADDRESS@/get.sh | sh -s -- FOLDER         into FOLDER
#   curl -fsSL @ADDRESS@/get.sh | sh -s -- --replace-old  where the PHYZOME command line 0.x is: that one stays beside it as phyzome-0.x
# No password is asked for, no setting of the Mac is changed, and nothing is written outside that folder. To take it away: sh FOLDER/share/phyzome/remove.sh
set -eu
# Also where nobody has said where the tools of the Mac are.
PATH=${PATH:+$PATH:}/usr/bin:/bin
# All of it stands in here, so that a script that arrives only in part does nothing.
get() {
    no() { printf 'no: %s\n' "$*" >&2; exit 1; }
    from=@ADDRESS@ name=@NAME@ sum=@SUM@
    old=
    if [ "${1:-}" = --replace-old ]; then old=$1; shift; fi
    [ $# -le 1 ] || no "say one folder, or none for ~/.local"
    if [ $# -eq 1 ]; then to=$1; else [ -n "${HOME:-}" ] || no "there is no home folder; say where to put it: ... | sh -s -- FOLDER"; to=$HOME/.local; fi
    [ "$(/usr/bin/uname -s)" = Darwin ] || no "phyzome is for the Mac only so far"
    room=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/phyzome.XXXXXX") || no "there is no room for the download"
    trap 'rm -rf "$room"' EXIT
    /usr/bin/curl -fsSL -o "$room/it.tar.gz" "$from/$name.tar.gz" || no "$from/$name.tar.gz could not be fetched; nothing was installed"
    [ "$(/usr/bin/shasum -a 256 "$room/it.tar.gz" | /usr/bin/cut -d ' ' -f 1)" = "$sum" ] || no "what arrived is not what was published, or only a part of it; nothing was installed. Try again later"
    /usr/bin/tar -xzf "$room/it.tar.gz" -C "$room"
    /bin/sh "$room/$name/install.sh" $old "$to"
}
get "$@"
