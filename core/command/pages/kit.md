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
- **`cuts`** lists keys: a stroke on this drum ends what those still play, by their own release, or within `mute` where it is a real drum. A real hat may name its own key too: struck again, it stops what it still rings. A closed hat cuts the open one, not the other way round. **Both at the same moment: both sound**, whichever stands first in the line, and the next closed one cuts.
- **`after` of a drum** is for that drum alone and takes no effect that comes out late. `after` of the sound is for all drums together and takes every one.
- Each drum has its own 16 notes. A kit sounds, to the bit, as its drums do in tracks of their own that are called after the track and the key (`kit36`): that name is where the noise comes from.
- A track with a kit needs a line of notes; `always` is refused.

The ready kits `deep_kit`, `punch_kit` and `dusty_kit` are made so.

## Real drums

`live_room_kit`, `dry_kit` and `old_soul_kit` are one real drum kit in three rooms, worked out from measurements; no recording is in them. Kick 36, snare 38, low, middle and high tom 41, 45 and 48, hat shut 42, by foot 44, open 46, half open 54, crash 49, ride 51, its bell 53. For a track of its own: `real_kick`, `real_snare`, `real_toms`, `real_hats`, `real_cymbals`, on the same keys.

```sh
phyzome add night live_room_kit --track drums --notes '[[0,0.1,36,110],[0,0.1,42,78],[0.5,0.1,42,52],[1,0.1,38,108],[1,0.1,42,78],[1.5,0.1,46,60],[1.75,0.1,38,26],[2,0.1,36,92]]'
phyzome change night '{"set":"drums.room","to":0.6}' '{"set":"drums.stick","to":0.3}'
```

- **Strength does the most.** The drum is another one at each strength, not only louder: 15 to 35 is a ghost note, 55 to 80 a hat, 100 to 115 a backbeat. Write the accents; do not give all notes the same number.
- **The length of a note does not matter.** A drum rings until it is still, or until a stroke that `cuts` it.
- **No two strokes are alike,** and the same song is the same each time.
- **`hands`** 0 to 1, beside `kit`: who plays. 0 is exactly as written; at 0.5 a good player: a few ms late, never early, drifting slowly, a little uneven, tired in fast rows. The ready ones have 0.5: `{"set":"sounds.live_room_kit.hands","to":0}`.
- **Knobs:** `size`, `ring`, `stick`, `even`, `above` (the pair of microphones above the kit against the close ones), `room`, and how loud kick, snare, toms, hats and cymbals are.
- **One drum alone** is changed in its own voice: `{"set":"sounds.live_room_kit.kit.36.voice.hit.size","to":"size * 1.19"}` is three keys lower, 1.06 one key.

Such a drum is one block. A kit of your own, with a place for each drum and one room for all:

```json
"hands": 0.5, "kit": {
  "36": {"title": "Kick", "voice": [{"as": "hit", "do": "drum", "drum": "kick", "size": 1.1}], "out": "hit * 0.8", "ends": "hit", "after": [{"as": "stands", "do": "place", "away": 0.6, "up": 0.35}]},
  "42": {"title": "Hat", "voice": [{"as": "hit", "do": "drum", "drum": "shut_hat"}], "out": "hit * 0.6", "ends": "hit", "cuts": [42], "after": [{"as": "stands", "do": "place", "across": -0.4, "up": 0.9, "close": -6}]}},
"after": [{"as": "hall", "do": "room", "add": 0.3, "time": 0.5, "damp": 0.25, "low": 130}]
```

- A voice strikes one drum, and `ends` names it. A drum rings at most eight strokes at once, and a song holds at most 64 drums, counted kit by kit.
- `place` is where it stands, `strike` shapes its hit and its tail, `microphone` changes which one listens, and how to build the three rooms: `phyzome guide microphones`.

## More

The fields of a sound: `phyzome guide sound`. Ready drums: `phyzome sounds drum kit`.
