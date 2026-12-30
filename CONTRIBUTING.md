# Contributing

**Issues** are welcome: something that is wrong, a page that is unclear, a refusal that did not say what to do. Say what you did, what you saw, and which Mac and system you have. If a song is needed to see it, add the smallest one that shows it.

**Changes** are read when they are small, do one thing and bring a test. Ask in an issue before you write something large. Nobody promises how soon there is an answer.

Before you send one, for what you touched:

```sh
core/scripts/build.sh && core/scripts/test.sh && core/scripts/test.sh --program
studio/scripts/build.sh && studio/scripts/test.sh && studio/scripts/check.sh
```

- `core/command/src/made_*.blood` are made from `core/command/pages`, `core/command/ways.json` and `sounds`. Change those, then run `node core/command/tools/make-tables.mjs` (Node 20.11 or newer).
- A song that exists must go on sounding the same. A block with another curve is a new block, or a new number in `core/one/src/rules.blood`.
- What runs while sound is made takes no memory and reads no file.
- Nothing in `core` may need something of `studio`.
- Tests play nothing aloud and open no input.
- No libraries from others, and no recordings.

What you send in comes under the Apache License 2.0, as PHYZOME itself (its section 5); a ready sound under CC0 1.0. It has to be your own. The name and the pictures are not part of the licence: [TRADEMARKS.md](TRADEMARKS.md).
