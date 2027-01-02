# What is new

The newest version stands at the top. Your songs keep their sound from one version to the next: that is tested for every release, to the last bit.

## 1.2.0, January 2027

**New**

- **Real drums.** The block `drum` plays a kick, a snare, three toms, hi-hats, a ride, a crash and a bell as a drum kit in a room has them, worked out by code, without a recording. No two strokes are quite alike, and the same song still gives the same file every time. Each drum can be made larger or smaller, ring longer or shorter, and be struck with a softer or a harder stick.
- **Three kits that are ready to play:** `live_room_kit`, `dry_kit` and `old_soul_kit`, and its drums one by one: `real_kick`, `real_snare`, `real_toms`, `real_hats`, `real_cymbals`. In Studio the kits stand under Drum kits.
- **Hands for a kit.** `hands` lets a kit be played as a person plays it, a little late and uneven, and never the same twice in a row. At 0 every stroke is exactly where it is written.
- **Microphones.** The effect `microphone` stands in front of any sound, in four kinds and three patterns, near or far.
- **Places.** The effect `place` puts a drum or anything else somewhere in front of two microphones above it, and lets the walls answer.
- **Hit and tail.** The effect `strike` makes the beginning of each stroke harder or softer, and what rings behind it longer or shorter.
- The effect `blend` puts the sound of an earlier place in the chain beside the one that has been worked on.
- `phyzome guide microphones` shows how the three rooms are built.
- **Guitars.** The block `pluck` is a steel or a nylon guitar with six strings: it picks the string a hand would take, a string that is plucked again stops what rang on it, and no two strokes are alike. `steel_guitar`, `steel_strum` and `nylon_guitar` are ready to play. `open_strings` lets the strings that are not touched answer.
- **A violin.** The block `bow` plays a line as one player does: notes that touch go on one bow, the vibrato waits, and quick notes are quick for the hand too. `violin` is ready to play. `phyzome guide strings` shows it and the guitars.
- **On web pages** the numbers of the real drums and the guitars are a file of their own, `phyzome-real.bin`: put it beside `phyzome.wasm`. It is fetched only for a song that has one of them.
- In Studio the guitars and the violin stand under Strings, and the single real drums under Drums.

**Mended**

- **In Studio, in a song whose Master is not the last track in the file,** the tracks behind it showed the knobs and effects of their neighbour, and right after opening, a turned knob, volume, pan, Mute and Solo were heard on the neighbour. Such a song comes about when a track is added with `phyzome add` after `phyzome finish`. What was saved went to the right track; only an effect that was switched on or off by what was shown may stand the other way round. The files that were written sounded as the song says.

The way the drums and the strings are kept is learned from blood-sound by Anomaly (MIT); `share/phyzome/LICENCES.txt`, which comes with the program, has its notice, and names everybody whose recordings were measured.

Studio is 1.2.0 too, and stays a beta. The plugin is 0.3.0, a beta as well.

## 1.1.0, January 2027

If you have 1.0.0, please take this one: it mends two serious faults.

**Mended**

- **A mistyped path could make `phyzome` run on for ever,** without a word, until you stopped it. Now it says at once what is wrong. Studio could hang in the same way when you saved a sound for sharing, and when it brought back a recording after a crash.
- **A song with a missing recording could use up the memory of your computer.** PHYZOME looked for the lost one in all the others and read them whole, again and again. Now it takes a short look at each.
- **On a web page, a very large headline on a strong red could flash more than three times a second** when its movement was changed again and again while the music played. That can be dangerous for people with photosensitive epilepsy. Now it stays at two. If your page uses `phyzome.js`, please take the new file.
- Half copies of recordings, left behind when a program was stopped, are cleared away when the next recording comes in.
- A broken sound file, and a file that lies in the way of the versions of a song, are called by their name.

**New**

- **The command line runs on Linux,** on computers with an Intel, AMD or ARM chip. It makes the same sound as on a Mac, to the last bit. Studio and the plugin are still for the Mac only.
- **The command line runs on Windows 10 and 11, as a beta,** with the same sound. It is not signed, so Windows may warn you or refuse it, and nobody has tried it on a PC of their own yet: [what to know](core/docs/ON-WINDOWS.md).
- Before a song of half an hour or more is worked out, `phyzome` says how much memory and room that takes.

**Faster and smaller**

- All parts are built with a newer version of the language they are written in. In our measurements a song took 4 to 9 percent less work, and about half of the memory.
- The command line is an eighth smaller, and so is the part of the web SDK that makes the sound.

Studio is 1.1.0 too, and stays a beta. The plugin is 0.2.0, a beta as well.

## 1.0.0, December 2026

The first version.
