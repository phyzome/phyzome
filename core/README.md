# PHYZOME

This folder holds the engine of PHYZOME and its command line. The engine, `one`, reads a song that is kept as text and plays it. The command line, `phyzome`, is a program made for AI agents and usable by hand. You give it notes, sounds and knobs; it plays the song silently into a WAV file and answers in numbers what came out: how loud, what is cut off, what hides what.

## Install

Type this into a terminal, on a Mac with an Apple chip and macOS 15 or newer, or on Linux with glibc 2.28 or newer (Debian 10, Ubuntu 20.04, Fedora and others from 2019 on; not Alpine), on arm64 or on an Intel or AMD chip with AVX2:

```sh
curl -fsSL https://phyzome.com/install | sh
```

It fetches the program, checks that it is the one that was published, and puts it into `.local` in your home folder: `bin/phyzome` and `share/phyzome`, nothing else. No password is asked for and no setting of the system is changed.

If the terminal then says `command not found: phyzome`, type `export PATH="$HOME/.local/bin:$PATH"` and try again. That counts for this window; to keep it, put the same line at the end of the file `.zshrc` in your home folder, on most Linux systems `.bashrc`.

On a Mac do not fetch it with a browser: macOS marks what a browser brings and stops programs with that mark that Apple has not looked at. `curl` leaves no mark.

On Windows 10 or 11, 64 bit, it is a beta and not signed. Type `irm https://phyzome.com/install.ps1 | iex` into PowerShell; what Windows says to it, and how to take it away, is in [On Windows](docs/ON-WINDOWS.md).

To put it into another folder, here `tools` in your home folder:

```sh
curl -fsSL https://phyzome.com/install | sh -s -- ~/tools
```

If the older phyzome, 0.x, is there, the new one takes its place. The old one stays beside it as `phyzome-0.x`, for its own songs: the new one does not read them.

To take it away again; your songs stay:

```sh
sh ~/.local/share/phyzome/remove.sh
```

## A first song

```sh
phyzome new night --tempo 96 --bars 4
phyzome add night round_bass --track bass --notes '[[0,1.5,33,100],[2,1,40,85],[4,1.5,29,100],[6,1,36,85]]'
phyzome add night wood_kick --track kick --notes '[[0,0.5,36,110],[1,0.5,36,100],[2,0.5,36,110],[3,0.5,36,100]]'
phyzome copy-bars night kick --bars 1 --to 2-4
phyzome copy-bars night bass --bars 1-2 --to 3-4
phyzome change night '{"set":"bass.tone","to":900}' --wish "Bass brighter"
phyzome finish night night.wav --loudness normal --fade 2
```

The last line writes `night.wav`, about ten seconds. PHYZOME itself plays nothing aloud; to hear the song, type `open night.wav`, on Linux `xdg-open night.wav`, on Windows `start night.wav`.

Keep the single quotation marks around notes and changes. A note is `[beat, length, key, strength]`; key 60 is middle C. `phyzome undo night` takes the last step back, and every version is kept.

**If you are an agent:** `phyzome version` has to say 1 or higher; an older program, 0.x, has the same name and other commands. Then run `phyzome guide song` and work from that page. `phyzome help "far away"` finds how to get what somebody wants to hear. `--json` after any command gives the answer in one line. You cannot hear, so do not say that something sounds good.

## What is in it

- 41 ready sounds, among them six drum kits, three of them real drums with microphones in a room, two guitars and a violin. All are calculated; there is no recording in the program.
- Sounds of your own, described in text: waves, filters, envelopes, knobs, and sums between them.
- Effects: rooms, echoes, drives, a speaker, a touch filter, tremolo, a compressor, and blocks for a voice.
- Your own WAV recordings as tracks.
- A finished file at a chosen length and loudness.

## What it is not

- Not for Macs with an Intel chip, and not for Linux systems without glibc, such as Alpine.
- The command line has no window and plays nothing aloud: it writes WAV files. The window is [Studio](../studio/README.md), for the Mac only.
- No MIDI files and no network, and it loads no plug-ins of others.
- It does not read songs of the PHYZOME command line 0.7 and earlier: this is a new program.

## Build

You need a Mac with an Apple chip, or Linux on arm64 or x86_64 with Clang 16 or newer, and the compiler Blood, version 0.0.29 and no other, from <https://github.com/anomalyco/blood>. Its installer takes the version; it puts the compiler into `.blood` in your home folder and says how to put it into your PATH:

```sh
curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version 0.0.29
```

Nothing else is fetched.

From the top of the repository. This makes the program, `build/phyzome`:

```sh
cd core
scripts/build.sh
```

The tests of all packages; with `-k` only those with a word in their name, which is quick while you work:

```sh
scripts/test.sh
scripts/test.sh -k undo
```

Every example of the help and the guide, with the finished program; this needs python3, node and cc:

```sh
scripts/test.sh --program
```

A folder to hand over, with `install.sh`; NEW_FOLDER is a name of your choice:

```sh
command/pack.sh NEW_FOLDER
```

On Linux the program then needs a system as new as the one it was built on. `scripts/build-for-linux.sh` builds it in a container, with docker, for all from glibc 2.28 on; released programs are made so.

`BLOOD=/path/to/blood` names the compiler if it is not in your PATH. The same source gives the same bytes when `build/` was empty before. How the source is laid out: [docs/HOW-IT-IS-BUILT.md](docs/HOW-IT-IS-BUILT.md).

The scripts set `BLOOD_QUERY_V2_COLD=1` for every build; set it too when you call `blood` yourself. Without it Blood 0.0.19 could put an older piece of the code into a new program and said nothing (its issue 2519, mended in 0.0.23).

## If something is wrong

Open an issue with the command you typed, its whole answer with `--json`, your computer and its system. If a song is needed to see it, add the smallest one that shows it. For anything that could harm somebody, see [SECURITY.md](../SECURITY.md).

## Licence

PHYZOME is under the [Apache License 2.0](../LICENSE). The name PHYZOME and the flower with the smile are not part of it: [TRADEMARKS.md](../TRADEMARKS.md). The [ready sounds](../sounds/README.md) are CC0 1.0. What you make with it is yours. What is from others: [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
