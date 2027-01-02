# Microphones, places and rooms

How to add an effect: `phyzome guide effects`. Real drums: `phyzome guide kit`.

| Effect | What it does and what its inputs mean |
|---|---|
| `microphone` (only in `after`) | Another microphone before the sound: `kind` is `stage` (little deep bass, the upper middle comes forward: snare, guitar amp), `clear` (adds almost nothing), `ribbon` (full below, soft on top: takes the edge off cymbals, brass, a harsh amp) or `kick` (deep bass and the click of the beater, little between); `distance` 3 to 200 cm (20), from near to far: nearer has more bass, farther is thinner. It does not bring a room along, so for far away add `room` too. `pattern`: what it hears, `front`, `round` (all sides: near brings no bass) or `both` (front and back: near brings the most bass), or `usual` for its kind. `edge` 0 to 1 (0), for behind a `speaker`: from the middle of the speaker, bright, to its edge, dark. **A `speaker` has a microphone in it already:** `clear` at 20 leaves it as it is; before another one turn the `bite` of the speaker to 0 or 1, or the top is there twice. On a voice that is recorded it is a tone, the room and the distance of the recording stay |
| `place` (only in `after`) | Where a drum, or another sound, stands in front of its microphones: `across` -2.5 to 2.5 m, left to right, `away` -1 to 3 m from the player, `up` 0 to 2.5 m (0.65), all from the snare. `close` -60 to 6 dB (0) is its own close microphone, which hears the left side of the sound and nothing else; `above` -60 to 6 dB (-4) a pair a metre apart, 1.95 m up over the kit, that hears it from there: later, softer and more from one side, and the first reflections of the room with it, `walls` 0 to 1 (1: bare, 0: none). Give each drum its own, and the kit one `room` behind them |
| `strike` (only in `after`) | `hit` -12 to 12 dB (0): the beginning of each stroke louder or softer; `tail` -24 to 12 dB (0): what rings after it. It goes by how the loudness moves, so soft strokes are shaped like hard ones. For drums and plucked sounds |
| `blend` (only in `after`) | Adds what the block it `hears` gave, `db` -60 to 12 (0) louder or softer: so what stands between goes beside the sound instead of over it. Pressed hard and mixed under: `squeeze`, `lift` by -10, then `blend` with `"hears": "dry"`. It waits as long as the sound has become later since then, 10 ms at most |

## Three rooms for a kit

`live_room_kit`, `dry_kit` and `old_soul_kit` have these in them already. For drums of your own, each with its `place`, take one of these for all of them together, in `after` of the kit or of a group:

| Room | In `after` |
|---|---|
| Live room | `press` over -15, ratio 2, attack 30, release 100; then the room, 12 ms later, by itself pressed hard, as below |
| Dry | `press` over -13, ratio 1.8, attack 10, release 140; `room` add 0.15, time 0.25, damp 0.3, low 200; in each `place` `walls` 0.25 and `above` -9 |
| Old soul | `cut` from 90; `press` over -11, ratio 4, attack 5, release 150; `color` 0.5; `bell_eq` 80 Hz, 3 dB; `room` add 0.25, time 0.3, damp 0.6, low 150, high 6000; every `across` only a third as far |

The live room, pressed by itself and mixed under the kit by `room_level`:

```json
"after": [
  {"as": "glue", "do": "press", "over": -15, "ratio": 2, "attack": 30, "release": 100},
  {"as": "away", "do": "lift", "db": -60},
  {"as": "late", "do": "echo", "hears": "glue", "add": 1, "again": 0, "cutoff": 16000, "beats": "0.012 * tempo"},
  {"as": "gone", "do": "lift", "db": -60},
  {"as": "hall", "do": "room", "hears": "late", "add": 1, "time": 0.5, "damp": 0.25, "low": 130},
  {"as": "held", "do": "squeeze", "over": -16, "ratio": 8, "attack": 2, "release": 60},
  {"as": "room_level", "do": "lift", "db": -8},
  {"as": "kit", "do": "blend", "hears": "glue"}]
```

Two `lift` by -60 leave nothing of the kit but what `late` hears; `blend` brings it back, untouched. Other tracks sound in the same room when they run `into` the same group.
