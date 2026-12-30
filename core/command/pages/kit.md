# A drum kit

## A kit

A sound with `kit` in place of `voice`, `out`, `ends` and `glide` is a whole drum kit in one track: one line, one mix, one row of knobs.

```json
"kit": {"36": {"title": "Low kick", "voice": [...], "out": "...", "ends": "amp", "after": [...]},
        "42": {"title": "Thin hat", "voice": [...], "out": "...", "ends": "life", "cuts": [46]},
        "46": {"title": "Open hat", "voice": [...], "out": "...", "ends": "life"}}
```

- **The name of a drum is its key**, 0 to 127, written as a text. A note on a key without a drum makes no sound. 1 to 24 drums.
- **A drum has** `title`, `voice`, `out`, `ends`, `after` and `cuts`, no knobs of its own: all drums read those of the sound. In its voice `key` is the key it stands on.
- **`cuts`** lists keys: a stroke on this drum ends what those still play, by their own release. A closed hat cuts the open one, not the other way round. **Both at the same moment: both sound**, whichever stands first in the line, and the next closed one cuts.
- **`after` of a drum** is for that drum alone and takes no effect that comes out late. `after` of the sound is for all drums together and takes every one.
- Each drum has its own 16 notes. A kit sounds, to the bit, as its drums do in tracks of their own that are called after the track and the key (`kit36`): that name is where the noise comes from.
- A track with a kit needs a line of notes; `always` is refused.

The ready kits `deep_kit`, `punch_kit` and `dusty_kit` are made so.

## More

The fields of a sound: `phyzome guide sound`. Ready drums: `phyzome sounds drum kit`.
