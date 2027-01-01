# PHYZOME Studio

Studio is a beta: it works, and every version of your song is kept, but some things are still rough. Please tell us what is wrong.

The window of PHYZOME for macOS: tracks, notes, sounds with their knobs and pictures, effects, takes from a microphone or an instrument, and a finished file. A song is a folder with a text file and its recordings. Another program, such as the command line in `core` or an AI agent, can change the same song while it is open: you hear the change and keep or refuse it.

The finished app is at <https://phyzome.com/studio/>, with what to do when the Mac stops it the first time. How to use it stands in its menu Help, and here: [a first song](manual/first-song.md), [all menus](manual/menus.md). The rest of this page is for building it yourself.

## Build

You need

- a Mac with an Apple chip and macOS 15 or newer;
- Apple's Command Line Tools with clang 16 or newer: `xcode-select --install`;
- python3 (it comes with the Command Line Tools);
- the compiler Blood, **version 0.0.19 and no other**: <https://github.com/anomalyco/blood>, under Releases. Its installer takes the version: `sh install.sh --version 0.0.19`. Newer versions refuse this source or may sound different.

The first build fetches the language's package for windows, `ui`, from the same address; `package.lock` says which files, by their sums. After that no network is needed.

From the top of the repository. This makes the program, `build/studio`:

```sh
studio/scripts/build.sh
```

This puts "PHYZOME Studio (own build).app" with the manual into FOLDER, signed for this Mac only:

```sh
studio/scripts/make-app.sh FOLDER
```

The tests, and then the checks that work the finished program by a written hand, without a window:

```sh
studio/scripts/test.sh
studio/scripts/check.sh
```

`BLOOD=/path/to/blood` names the compiler if it is not in your PATH. Everything that is made lies in `build/`, or in the folder `PHYZOME_BUILD` names. That folder has to lie on a Mac disk (APFS): on one formatted as exFAT the Mac puts files of its own beside the packages, and the compiler refuses them.

The scripts set `BLOOD_QUERY_V2_COLD=1` for every build; set it too when you call `blood` yourself. Without it Blood 0.0.19 can put an older piece of the code into a new program and says nothing (its issue 2519, mended in 0.0.23).

An app you build yourself has another name for the Mac than a released one (`org.example.phyzome-studio`), so both have settings of their own. Songs begin in `Music/PHYZOME own build`.

To start it without a sound card and without a window, as the checks do:

```sh
build/studio SONG/song.json --no-device --size 1440x900 --picture picture.png
```

`--no-device` opens no output and no input. `--pretend-card` plays and records on a made-up card in memory.

## How it is laid out

| Folder | What it holds |
|---|---|
| `app` | The program: opening and saving, versions, menus, what works beside the window. `c` is its Objective-C for the Mac |
| `app_ui` | What is drawn, and what a hand does to it. It touches no file and no sound |
| `live` | Songs as the window sees them; names; the list of sounds |
| `player` | The song on its way to the sound card |
| `player/live` | Playing live: the input, hearing oneself through a chain, the card |
| `record` | A take: from the card into a file that grows, and from there into the song |
| `stage` | A made-up card in step with the clock, for tests of `record` and the engine under load |
| `visuals` | Curves and heights for pictures |
| `manual` | The manual, shown from the menu Help |
| `tests` | Songs and sounds for the tests. All are made up or calculated |

In comments a path such as `one/src/late.blood` is meant from `core`, one such as `app/src/main.blood` from here.

What is from others: [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
