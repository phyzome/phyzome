# Contributing

You do not have to write code. A clear report or a good sound helps as much.

**Questions** are welcome as an issue, in your own words. If a page was unclear, say which one.

**Something that is wrong:** open an issue. Say what you did, what you expected, what you saw, and which computer and system you have; for the command line, add its answer with `--json`; for the plugin, the music program and its version; for the web SDK, the browser, the device and the smallest page that shows it. If a song is needed to see it, add the smallest one that shows it. A song folder holds your recordings and all earlier versions: send only what everybody may see. What could harm somebody goes to us in private: [SECURITY.md](SECURITY.md).

**A sound of your own:** make one (`phyzome guide sound`), listen to it high and low, soft and loud, and keep it with `phyzome save-sound SONG TRACK my_sound.json`. Then open an issue with the file, a name for it, and three words to find it by. It has to be your own, without a recording, and free for everybody (CC0 1.0).

**Changes** are read when they are small, do one thing and bring a test. Ask in an issue before you write something large, so that you do not work in vain. Nobody promises how soon there is an answer.

While you work, one test is enough: `core/scripts/test.sh -k WORD` runs those with this word in their name. Before you send one, for what you touched:

```sh
core/scripts/build.sh && core/scripts/test.sh && core/scripts/test.sh --program
studio/scripts/build.sh && studio/scripts/test.sh && studio/scripts/check.sh
plugin/scripts/build.sh && plugin/scripts/test.sh
sdk/scripts/build-wasm.sh && node sdk/check/examples.mjs
```

`studio/scripts/test.sh` runs the tests of core as well, more than 1600 of them, and can take twenty minutes. The last part of `studio/scripts/check.sh` measures time: on a busy Mac a line of it can fail, so repeat it with `studio/scripts/check-c.sh`.

For pages, scripts and the tables `python3 -I .github/check.py` is enough: a few seconds and no compiler. When something in `core` or `sounds` has changed it also says which mark `core/command/src/number.blood` has to carry: write that last. It runs for every pull request as well; the tests above do not, they need a Mac; those of `core` run on Linux too.

The plugin and the web SDK need something more than the compiler; their READMEs say what. Without Steinberg's kit `plugin/scripts/build.sh` and `test.sh` take the Audio Unit alone, and say so. A change to the engine changes both: when `sdk/phyzome.wasm` no longer comes out the same, say so, and leave the new file to us.

If something fails and you do not know why, send it all the same and say so.

- `core/command/src/made_*.blood` are made from `core/command/pages`, `core/command/ways.json` and `sounds`. Change those, then run `node core/command/tools/make-tables.mjs` (Node 20.11 or newer).
- A song that exists must go on sounding the same. A block with another curve is a new block, or a new number in `core/one/src/rules.blood`. Sine, cosine and powers come from `core/lanes/src/numbers.blood`, as in `lanes.sin64(x)`, and not from `std`, which answers with another last digit when the compiler is a newer one; `core/scripts/own-numbers.sh` looks for that.
- What runs while sound is made takes no memory and reads no file. The plugin still breaks this in one place, when the music program changes the tempo: [plugin/README.md](plugin/README.md#known-and-to-be-done).
- Nothing in `core` may need something of `studio`, `plugin` or `sdk`.
- The plugin's ids and the numbers of its knobs never change: projects of others find it by them.
- What `sdk` puts on a page keeps the rules in [sdk/HOW-IT-IS-BUILT.md](sdk/HOW-IT-IS-BUILT.md); the first is never more than three flashes a second.
- Tests play nothing aloud and open no input.
- No libraries from others, and no recordings. Steinberg's kit for the plugin is the one exception, and stays outside of this repository.

What you send in comes under the Apache License 2.0, as PHYZOME itself (its section 5); a ready sound, and a song or picture for the web SDK, under CC0 1.0. It has to be your own. The name and the pictures are not part of the licence: [TRADEMARKS.md](TRADEMARKS.md).
