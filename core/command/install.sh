#!/bin/sh
# Puts phyzome into a folder you name, brings it up to date there, or takes it away again. Nothing is written anywhere else, no setting of the
# system is changed, and no song is touched.
#   sh install.sh FOLDER            FOLDER/bin/phyzome and FOLDER/share/phyzome
# Where the PHYZOME command line 0.x is, the new one takes its place, and the old one stays beside it as FOLDER/bin/phyzome-0.x.
#   sh install.sh --remove FOLDER   the same as FOLDER/share/phyzome/remove.sh
set -eu
# Also where nobody has said where the tools of the system are.
PATH=${PATH:+$PATH:}/usr/bin:/bin
say() { printf '%s\n' "$*"; }
no() { printf 'no: %s\n' "$*" >&2; exit 1; }
sum() { if command -v sha256sum > /dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d ' ' -f 1; }
# What kind of program a file is, by its first bytes.
kind() {
    case $(od -An -N20 -tx1 "$1" | tr -d ' \n') in
        cffaedfe*|cafebabe*) echo mac ;;
        7f454c46????????????????????????????3e00) echo linux-x86_64 ;;
        7f454c46????????????????????????????b700) echo linux-arm64 ;;
    esac
}
remove=false to=
for word in "$@"; do
    case $word in
        --remove) remove=true ;;
        -*) no "$word is no folder" ;;
        *) [ -n "$word" ] && [ -z "$to" ] || no "say one folder: sh install.sh FOLDER, or sh install.sh --remove FOLDER"
           case $word in /*) to=$word ;; *) to=$PWD/$word ;; esac ;;
    esac
done
[ -n "$to" ] || no "say one folder: sh install.sh FOLDER, or sh install.sh --remove FOLDER"
own=$to/share/phyzome list=$to/share/phyzome/files.txt

# Whether this file is still as it was put there.
ours() { [ -f "$list" ] && [ ! -L "$to/$1" ] && [ -f "$to/$1" ] && grep -qxF "$(sum "$to/$1")  $1" "$list"; }

# The number of the PHYZOME command line from before, 0.x, if this is it. Nothing unknown is started: it has to be a plain file of this
# person with that program's own words in it, a program and no script, and only then it is asked for its number.
old() {
    [ -f "$1" ] && [ ! -L "$1" ] && [ -O "$1" ] && [ -x "$1" ] && LC_ALL=C grep -aq 'PHYZOME is a headless music instrument' "$1" || return 0
    [ -n "$(kind "$1")" ] || return 0
    "$1" --version < /dev/null 2> /dev/null | sed -n '1s/^{"command":"version","ok":true,"version":"\(0\.[0-9][0-9.]*\)".*/\1/p'
}
# Nothing is written through a link, and nothing where a file of somebody else's lies.
for d in bin share share/phyzome; do
    [ ! -L "$to/$d" ] || no "$to/$d is a link to somewhere else; nothing was written. Take another folder, or the one it leads to"
    [ ! -e "$to/$d" ] || [ -d "$to/$d" ] || no "$to/$d is there and is no folder; nothing was written. Take another folder"
done
if [ -e "$list" ] || [ -L "$list" ]; then
    [ ! -L "$list" ] && [ -f "$list" ] && [ -s "$list" ] && ! grep -qvE '^[0-9a-f]{64}  (bin/phyzome|share/phyzome/(LICENCES\.txt|SKILL\.md|remove\.sh))$' "$list" \
        || no "$list is there and is not the list of a phyzome; nothing was written. Take another folder"
fi

if $remove; then
    [ -f "$list" ] || no "no phyzome of ours is in $to: $list is not there"
    left=false
    # Only these, whatever the list says.
    for f in bin/phyzome share/phyzome/LICENCES.txt share/phyzome/SKILL.md share/phyzome/remove.sh; do
        if ours "$f"; then rm "$to/$f"; elif [ -e "$to/$f" ] || [ -L "$to/$f" ]; then left=true; say "left alone, it was changed since: $to/$f"; fi
    done
    $left || rm "$list"
    # A folder goes only when nothing is in it.
    for d in share/phyzome share bin; do rmdir "$to/$d" 2>/dev/null || true; done
    say "ok: phyzome is out of $to. Your songs lie where you made them and are as they were"
    for f in "$to"/bin/phyzome-0.*; do [ ! -f "$f" ] || say "the PHYZOME from before lies there as it was: $f; to call it phyzome again: mv '$f' '$to/bin/phyzome'"; done
    exit 0
fi

from=$(cd "$(dirname "$0")" && pwd)
for f in phyzome LICENCES.txt SKILL.md install.sh; do [ -f "$from/$f" ] || no "$from/$f is missing: this folder is not whole"; done
before=
if ! ours bin/phyzome; then before=$(old "$to/bin/phyzome"); fi
if [ -n "$before" ]; then
    beside=$to/bin/phyzome-$before
    if [ -e "$beside" ] || [ -L "$beside" ]; then
        [ -f "$beside" ] && [ ! -L "$beside" ] && cmp -s "$to/bin/phyzome" "$beside" || no "$beside is there already and is another file, so the old phyzome has no place to stay; nothing was written. Give that file another name, or take another folder"
    fi
fi
for f in bin/phyzome share/phyzome/LICENCES.txt share/phyzome/SKILL.md share/phyzome/remove.sh; do
    [ "$f" != bin/phyzome ] || [ -z "$before" ] || continue
    if [ -e "$to/$f" ] || [ -L "$to/$f" ]; then ours "$f" || no "$to/$f is there already and is not ours, or was changed since; nothing was written. Take another folder"; fi
done
# Said before it is tried: the shell only says "bad CPU type" or "not found".
system=$(uname -s) chip=$(uname -m) for=$(kind "$from/phyzome")
case "$for $system" in
    "mac Darwin")
        # `arm64` is asked of the Mac, not of a shell that may itself be translated.
        [ "$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = 1 ] || no "phyzome needs a Mac with Apple silicon (M1 or later), and this one has an Intel chip; nothing was written"
        mac=$(/usr/bin/sw_vers -productVersion)
        [ "${mac%%.*}" -ge 15 ] || no "phyzome needs macOS 15 or later, and this Mac has $mac; nothing was written"
        if /usr/bin/xattr -p com.apple.quarantine "$from/phyzome" > /dev/null 2>&1; then
            no "macOS has marked this phyzome as downloaded by a browser, and stops programs with that mark that Apple has not looked at. Nothing was written. Either fetch it with curl, which leaves no mark, or, if you trust where it came from, take the mark off yourself: xattr -d com.apple.quarantine '$from/phyzome'"
        fi ;;
    linux-*" Linux")
        case "$for $chip" in "linux-x86_64 x86_64"|"linux-arm64 aarch64") ;; *) no "this is phyzome for ${for#linux-}, and this computer is $chip; nothing was written. The install line on phyzome.com takes the right one" ;; esac
        [ "$(getconf LONG_BIT 2>/dev/null || echo 64)" = 64 ] || no "phyzome needs a 64-bit Linux, and this one has 32 bits; nothing was written"
        c=$(getconf GNU_LIBC_VERSION 2>/dev/null) || c=
        case $c in glibc\ [0-9]*.[0-9]*) ;; *) no "phyzome needs a Linux with the GNU C library, such as Debian, Ubuntu or Fedora; this one has another, as Alpine has. Nothing was written" ;; esac
        c=${c#glibc } minor=${c#*.}; minor=${minor%%[!0-9]*}
        [ "${c%%.*}" -gt 2 ] || [ "$minor" -ge 28 ] || no "phyzome needs the GNU C library 2.28 or later (Debian 10, Ubuntu 20.04, RHEL 8 or newer), and this Linux has $c; nothing was written"
        # What the compiler makes for x86-64 needs these; without them the program only says "Illegal instruction".
        if [ "$for" = linux-x86_64 ]; then
            for word in avx2 fma bmi2; do grep -qw "$word" /proc/cpuinfo || no "phyzome needs an Intel or AMD chip with AVX2 (Intel since 2013, AMD since 2015), and this one does not have it; nothing was written. In a virtual machine, give it the processor of its host"; done
        fi ;;
    *) no "this phyzome is not for this system ($system, $chip); nothing was written" ;;
esac
now=$("$from/phyzome" --version 2>/dev/null | sed -n '1s/^ok: //p') || now=
[ -n "$now" ] || no "this phyzome does not run here; nothing was written"
was=new; [ -f "$list" ] && was=old
mkdir -p "$to/bin" "$own" 2>/dev/null && [ -w "$to/bin" ] && [ -w "$own" ] || no "$to may not be written; nothing of phyzome was. Take a folder of your own${HOME:+, such as $HOME/.local}"
# What an installing that was killed half way left behind.
rm -f "$to/bin/.phyzome-new-"* "$own/.phyzome-new-"*
part=.phyzome-new-$$
trap 'rm -f "$to/bin/$part" "$own/$part".*' EXIT
# Each file lies whole beside its place before it gets its name, so that there is a whole phyzome at every moment.
cp "$from/phyzome" "$to/bin/$part"; chmod 755 "$to/bin/$part"
cp "$from/LICENCES.txt" "$own/$part.l"; chmod 644 "$own/$part.l"
cp "$from/SKILL.md" "$own/$part.s"; chmod 644 "$own/$part.s"
printf '#!/bin/sh\n# Takes this phyzome away again; your songs are not touched.\nPATH=${PATH:+$PATH:}/usr/bin:/bin\nto=$(cd "$(dirname "$0")/../.." && pwd)\nt=$(mktemp) || exit 1\ntrap '\''rm -f "$t"'\'' EXIT\nsed "1,/^#### install.sh$/d" "$0" > "$t"\nsh "$t" --remove "$to"\nexit $?\n#### install.sh\n' > "$own/$part.r"
cat "$from/install.sh" >> "$own/$part.r"; chmod 755 "$own/$part.r"
{ say "$(sum "$to/bin/$part")  bin/phyzome"; say "$(sum "$own/$part.l")  share/phyzome/LICENCES.txt"; say "$(sum "$own/$part.s")  share/phyzome/SKILL.md"; say "$(sum "$own/$part.r")  share/phyzome/remove.sh"; } > "$own/$part.f"
# A second name for the same file: the old one has both until the new one takes its place, and never less than one.
if [ -n "$before" ] && [ ! -e "$beside" ]; then ln "$to/bin/phyzome" "$beside" 2> /dev/null || no "the old phyzome could not be kept as $beside; it is where it was, and nothing was installed"; fi
# Between two versions both lists count.
if [ $was = old ]; then cat "$list" "$own/$part.f" > "$own/$part.g"; else cat "$own/$part.f" > "$own/$part.g"; fi
mv -f "$own/$part.g" "$list"
mv -f "$own/$part.l" "$own/LICENCES.txt"
mv -f "$own/$part.s" "$own/SKILL.md"
mv -f "$own/$part.r" "$own/remove.sh"
mv -f "$to/bin/$part" "$to/bin/phyzome"
mv -f "$own/$part.f" "$list"
if [ $was = old ]; then say "ok: phyzome in $to is brought up to date: $now"; else say "ok: $now is in $to/bin"; fi
if [ -n "$before" ]; then
    say "the new phyzome has taken the place of the one from before, $before, which is still there: $beside"
    say "your songs were not touched. The new one does not read songs of the old one; for those call the old one by that name"
fi
# The program before gave agents a page about itself, with a line that says so. It would teach them commands this one does not have.
if [ -n "${HOME:-}" ]; then
    for page in .claude .agents .config/opencode; do
        page=$HOME/$page/skills/phyzome/SKILL.md
        [ -f "$page" ] && [ ! -L "$page" ] && LC_ALL=C grep -Eq '^<!-- phyzome-(skill|installer):' "$page" 2> /dev/null || continue
        say "an AI agent still reads the page of the old phyzome, $page. It was left as it is; to put the new page there: cp '$own/SKILL.md' '$page'"
    done
fi
say "try: $to/bin/phyzome help"
found=$(command -v phyzome 2> /dev/null) || found=
if [ -n "$found" ] && [ ! "$found" -ef "$to/bin/phyzome" ]; then
    which=$(old "$found")
    say "CAREFUL: whoever types phyzome does not get this one but $found${which:+, the PHYZOME from before, $which}. Call $to/bin/phyzome, or put $to/bin in front in the PATH of your shell"
elif [ -z "$found" ]; then say "to call it by its name alone, put $to/bin into the PATH of your shell"; fi
say "for an AI agent: give it $own/SKILL.md, or tell it to begin with: $to/bin/phyzome guide song"
say "to take it away: sh $own/remove.sh"
