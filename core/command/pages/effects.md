# Effects and their numbers

An effect is added to a track with `{"add":"bass.after","item":{"as":"far","do":"room","add":0.3}}`: `as` is a name you choose, `do` is the effect, then its inputs. They work in their order, one after the other. What is left out takes its default. Which effect helps for which wish: `phyzome help "darker"`.

```sh
phyzome change night '{"add":"bass.after","item":{"as":"warmth","do":"color","amount":0.3}}'
phyzome change night '{"set":"bass.after.warmth.amount","to":0.2}'
```

In `after`, all notes of the track together. `room`, `echo`, `space`, `chorus`, `opening`, `hush`, `lows` and `blend` also take `hears`: `dry` or the name of an earlier effect.

| Effect | Every input: its ends (and default) |
|---|---|
| `worn_tape` | `wobble` 0 to 1 (0.4), `rate` 0 to 20 (0.8), `drive` 0 to 1 (0.3), `mix` 0 to 1 (1) |
| `echo` | `add` 0 to 1 (0.3), `beats` 0.01 to 8 (0.75), `again` 0 to 0.95 (0.35), `cutoff` 200 to 16000 (4000), `cross` 0 to 1 (0), `low` 20 to 16000 (20), `high` 20 to 20000 (20000) |
| `space` | `add` 0 to 1 (0.15) |
| `chorus` | `add` 0 to 1 (0.25) |
| `cut` | `from` 20 to 16000 (20), `to` 20 to 20000 (20000) |
| `center` | `below` 20 to 2000 (has to be given) |
| `bell_eq` | `hz` 20 to 16000 (has to be given), `db` -24 to 24 (has to be given), `q` 0.1 to 12 (0.7) |
| `press` | `mix` 0 to 1 (1), `over` -80 to 0 (-18), `ratio` 1 to 40 (4), `attack` 0.1 to 500 (10), `release` 1 to 5000 (100), `up` 0 to 36 (0) |
| `color` | `amount` 0 to 1 (has to be given) |
| `crush` | `amount` 0 to 1 (has to be given) |
| `fold` | `amount` 0 to 1 (has to be given) |
| `clip` | `amount` 0 to 1 (has to be given) |
| `ceiling` | `top` -24 to 0 (-1.3), `release` 5 to 1000 (100) |
| `tamer` | `over` -100 to 0 (has to be given), `amount` 0 to 1 (0.5) |
| `push` | `amount` 0 to 1 (has to be given), `hardness` 0 to 1 (0.2), `lean` 0 to 1 (0.2), `give` 0 to 1 (0), `mix` 0 to 1 (1) |
| `opening` | `usual` -100 to 0 (has to be given), `soft` 20 to 16000 (900), `hard` 20 to 16000 (9000), `peak` 0 to 1 (0.25) |
| `doubles` | `add` 0 to 1 (0.45), `low` 20 to 1000 (200) |
| `retune` | `to` 0 to 127 (has to be given), `amount` 0 to 1 (1) |
| `tone` | `low` -15 to 15 (0), `middle` -15 to 15 (0), `high` -15 to 15 (0), `at` 200 to 3000 (650) |
| `highs` | `hz` 40 to 4000 (has to be given) |
| `lows` | `hz` 40 to 4000 (has to be given), `add` 0 to 2 (1) |
| `squeeze` | `over` -60 to 0 (-24), `ratio` 1 to 20 (3), `attack` 0.1 to 200 (10), `release` 5 to 2000 (150), `knee` 0 to 24 (8), `up` 0 to 30 (0), `mix` 0 to 1 (1) |
| `lift` | `db` -60 to 24 (has to be given) |
| `touch` | `low` 80 to 4000 (350), `high` 80 to 8000 (2200), `sense` 0 to 1 (0.5), `peak` 0 to 1 (0.5), `mix` 0 to 1 (1) |
| `tremble` | `hz` 0 to 20 (5), `depth` 0 to 1 (0.5), `square` 0 to 1 (0) |
| `hush` | `below` -90 to -10 (has to be given), `by` 0 to 90 (90), `release` 5 to 2000 (120) |
| `worn_echo` | `add` 0 to 1 (0.3), `seconds` 0.02 to 2.5 (0.35), `again` 0 to 0.95 (0.35), `dark` 500 to 12000 (3500), `drive` 0 to 1 (0.3), `wobble` 0 to 1 (0.3) |
| `speaker` | `from` 30 to 400 (80), `to` 1000 to 16000 (5000), `body` -12 to 12 (3), `bite` -12 to 12 (4), `middle` -12 to 12 (-3) |
| `microphone` | `kind` `stage`, `clear`, `ribbon` or `kick` (`clear`), `distance` 3 to 200 (20), `pattern` `usual`, `front`, `round` or `both` (`usual`), `edge` 0 to 1 (0) |
| `place` | `across` -2.5 to 2.5 (0), `away` -1 to 3 (0), `up` 0 to 2.5 (0.65), `close` -60 to 6 (0), `above` -60 to 6 (-4), `walls` 0 to 1 (1) |
| `strike` | `hit` -12 to 12 (0), `tail` -24 to 12 (0) |
| `blend` | `db` -60 to 12 (0) |
| `room` | `add` 0 to 1 (0.2), `time` 0.1 to 12 (1.5), `damp` 0 to 1 (0.5), `low` 20 to 16000 (20), `high` 20 to 20000 (20000) |

## A chain of cards

An amp, a pedal, a voice chain or an effect of one's own is a **piece**: some blocks of `after` that stand together and are added, moved, switched and taken away as one.

```json
"pieces": {"drive": {"title": "Drive", "kind": "pedal", "main": ["drive_dirt"]}},
"after": [{"as": "drive_trim", "piece": "drive", "do": "cut", "from": 120}, {"as": "drive_bend", "piece": "drive", "do": "push", "amount": "drive_dirt"}]
```

- `kind` is `pedal`, `amp`, `voice` or `effect`; there is one amp at most. `main` names up to six knobs. `made_for` keeps how loud the piece was made for; that of the sound follows its pieces, the amp first, and is what the engine goes by. A piece without a block, or blocks of one that do not stand together, are refused.
- **The order of the blocks is the order of the cards.** A block without `piece` is a card of its own, so an old sound is a row of cards too.
- **In a piece `dry` is what comes into the piece,** and its blocks hear only each other. So it may stand anywhere. A single block may name a piece in `hears`: what comes out of it.
- `off` of a track may name a piece: all its blocks.
- **When a single block is moved,** `room`, `echo`, `space` and `chorus` hear what stands before them. `opening`, `hush`, `lows` and `blend` go on hearing the same: a gate that heard the drive before it would not close on noise. Where nothing was said, `hears` is written in as they move. Whoever names a card that is then behind it hears what stands before it; whoever names one that is taken away hears what stood before that one.
