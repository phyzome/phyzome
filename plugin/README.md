# PHYZOME as a plugin (beta)

PHYZOME's sounds inside other music programs, without Studio: as an Audio Unit, and as a VST® 3 plugin. Each track gets one sound. It plays the 41 ready sounds and any sound file made with PHYZOME; the project keeps the whole sound.

<img src="pictures/vst-compatible.png" width="170" alt="VST Compatible, Steinberg's logo">

VST is a registered trademark of Steinberg Media Technologies GmbH.

![The window with Sunrise pad, while it plays](pictures/sunrise-pad.png)

**Beta:** both forms pass our tests with hosts we wrote ourselves, and the VST3 passes Steinberg's validator. In everyday music programs they are hardly tried. If it does something odd in yours, please say so in an issue.

## Build it and try it

Both forms lie finished at <https://phyzome.com/plugin/>, with what to do when the Mac stops them the first time. To build them yourself you need a Mac with an Apple chip and macOS 15 or newer, Apple's Command Line Tools (`xcode-select --install`), and the compiler Blood, version 0.0.29 and no other, as [core](../core/README.md#build) says.

**The Audio Unit**, for GarageBand, Logic and others:

```sh
plugin/scripts/build.sh unit
plugin/scripts/install.sh unit
```

**The VST3**, for programs that load that form (GarageBand and Logic do not). It needs Steinberg's kit, VST 3 SDK 3.8.1, build 84, commit `3cdf9ca5d1f5b1b21e0a86832aa4abe55607bd96`. No script here fetches it: get it once, and say where it lies. Beside this repository is a good place. From the top of the repository:

```sh
git clone --depth 1 --branch v3.8.1_build_84 --no-recurse-submodules https://github.com/steinbergmedia/vst3sdk.git ../vst3sdk
git -C ../vst3sdk submodule update --init --depth 1 base pluginterfaces public.sdk
export VST3_SDK="$PWD/../vst3sdk"
```

```sh
plugin/scripts/build.sh vst3
plugin/scripts/install.sh vst3
```

`install.sh` puts it into your own `Library/Audio/Plug-Ins`, without a password. `plugin/scripts/uninstall.sh unit` or `vst3` takes it away again; your sounds stay. What you build is signed for this Mac only: on another one macOS will refuse it.

## Play it

- The menu has the ready sounds by kind. A file of your own opens by its button, by dropping it on the window, or from the folder `Music/PHYZOME Sounds`. It comes from Studio or from `phyzome save-sound`.
- A file from somebody else is held against the same limits as in Studio and played once unheard, a second or two. A loud one is turned down; one that cannot be played is refused in words.
- The flower is the sound's own. It follows the knobs, moves with what is heard, and plays a note while you press it.
- A knob: drag up or down anywhere in its field, with Shift for fine steps, double click for home.
- Another sound has other knobs. The number by which a music program knows a knob is made from the knob's name, so automation of one never moves another.

The guitars and the violin are played by hand here: a key does not say how long its note will be, so they do not do quite what they do for notes that are written in a song.

It takes one sound, not a song. The wheel goes two keys each way; the real drums, the guitars and the violin do not follow it. There is no aftertouch and no modulation wheel yet.

## Test

After `core/scripts/build.sh`, which makes the command line the plugin is compared with:

```sh
plugin/scripts/test.sh
```

With `unit` or `vst3` behind it only that form; without the kit the Audio Unit alone, and it says so. The tests open no sound card and no music program, and install nothing.

## How it is made

| Place | What |
|---|---|
| `src/sound.m` | opens sounds, knobs, projects |
| `src/play.m` | the sound thread: keys, wheel, pedal, the host's tempo and place, other rates |
| `src/flower.m`, `src/window.m` | the picture and the window |
| `src/unit.m`, `unit` | what a host calls, as an Audio Unit |
| `src/vst.mm`, `src/names.h`, `vst3` | what a host calls, as a VST3; the only place that knows Steinberg's kit. `names.h` gives the window's classes other names, so that both forms can be open in one program |
| `engine/plug.blood` | the engine's calls for a plugin |
| `engine/bend.blood`, `flower.blood`, `home_key.blood` | what only the plugin needs of the engine: the wheel, the picture, the key of a drum |
| `engine/lay.py` | puts the engine's source together: [core](../core/README.md), the files above, and Studio's check for a stranger's file, taken from `studio/app/src` word for word |

The engine works in rows of 16 frames at 48 kHz. What a key, a knob or the song does counts from the next row, counted from the start, so the size of the host's slices changes nothing. At other rates a filter lies between, 0.7 ms, which the host is told. Nothing leaves louder than -0.2 dB.

## Known, and to be done

- When the music program changes the tempo, the engine reads its sound anew on the sound thread and takes memory there: 0.2 to 0.5 ms, once 2.4. A sound is opened at 120 beats a minute, so a song at another tempo does it once, with its first slice; and it is done once more if the tempo changes while another sound is on its way. Nothing else on the sound thread takes memory: `test/unit/host_test.m` and `test/vst3/host_test.m` count it.
- An automation point that falls on the very moment another sound is brought may be missed.

## What never changes

Projects find the plugin and its knobs by these; a new version keeps them:

- the Audio Unit: `aumu`, `PzS1`, `Phyz` (`unit/Info.plist`);
- the VST3: `5D77A088-392A-42FF-B37B-4747958BCF91` (`src/vst.mm`);
- the numbers of the knobs, made from their names (`param_of` in `src/sound.m`), and 1 to 5 for wheel, pedal, all notes off, all sound off and reset;
- the form of the saved sound: in the VST3 `PHYZOME1`, the length, the text.

**A changed version that you give to others** needs ids of its own in these places, and a name of its own: [TRADEMARKS.md](../TRADEMARKS.md).

## Steinberg's name and logo

The kit is under the MIT licence; its text, `vst3/licences.txt`, lies in the plugin and has to stay there. The name and the logo have rules of their own, `VST3_Usage_Guidelines.pdf` in the kit. In short, for whoever passes the plugin on or writes about it:

- "for VST" and "compatible with VST" in plain letters are fine. No word plays such as "VSTi", and VST never inside our own logo or a company's name.
- Every web page, manual, advertisement or video that names it shows Steinberg's "VST Compatible" logo near the word. A page's footer alone is not enough.
- The first "VST" in a text has the ®, and the sentence at the top of this page goes along. In the window of the VST3 it stands at the foot, small; the Audio Unit's window has nothing of theirs.

`pictures/vst-compatible.png` is that logo, taken unchanged out of their guidelines. It is Steinberg's and not under our licence.

What is from others: [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
