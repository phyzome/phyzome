# How the web SDK is built and checked

## What is where

| | |
|---|---|
| `phyzome.js` | everything on the page. The file runs twice: in the page, and in a worker that works the song out ahead |
| `phyzome.wasm` | the instrument, built from the engine in [core](../core/README.md) and the web calls in `engine/`; `engine/SOURCE` says from which state of it |
| `phyzome-real.bin` | the numbers of the real drums and the guitars, cut out of the instrument by `scripts/split-real.mjs`, for songs that have one |
| `AGENT.md` | the guide. `check/guide.mjs` runs every example in it |
| `check/` | the checks |

`phyzome.js` is written by hand and shipped as it is: no build, no library.

## Check

Needs Node 22 or newer, `ffmpeg`, python3 and a Chrome without a window (`npx playwright install chromium-headless-shell`, or `CHROME=/path`). Everything is muted.

Every example opens, plays and stops without a complaint, in a minute:

```sh
node check/examples.mjs
```

Everything, about 40 minutes, on a Mac that does little else:

```sh
bash check/all.sh PICTURES_FOLDER
```

Time and flashing are measured from pictures: on a busy computer single values fail. Repeat those alone. A flash measurement that fails is never chance: `--tell` shows its worst second picture by picture, `--late=120` makes the pictures come late on purpose.

## Rules a change has to keep

- Before the press nothing on the page differs. After stop everything is as before, to the letter.
- Never more than three flashes a second. No layout shift. Who asked for less movement gets none.
- One file, no packages. Few words: a new one has to earn its place in AGENT.md.
- Only songs, sounds and pictures of your own.

## Build the instrument

A Mac with an Apple chip, the compiler Blood 0.0.29, as [core](../core/README.md#build) says, and a `wasm-ld` (Rust brings one).

```sh
scripts/build-wasm.sh
```

It says whether the result is `phyzome.wasm` and `phyzome-real.bin`, byte for byte. Another version of the compiler or the linker gives other bytes.

With `--new` it takes a changed engine, if both songs sound the same. `scripts/licences.sh` writes `phyzome-licences.txt` anew, after a change to the texts it is made of.

All commands here are typed in the folder `sdk`.
