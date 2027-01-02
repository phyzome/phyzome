# A sound of your own

Before you make one, look at `phyzome sounds`: turning the knobs of a ready sound is quicker, and often enough. A sound of your own is a description: blocks that play one note, a sum that leaves them, and effects. Put it into the song first, then a track that plays it, all in one `change`:

```sh
phyzome change night '{"set":"sounds.beep","to":{"title":"Beep","rules":2,"knobs":{"tone":{"name":"Tone","low":200,"high":8000,"start":1500,"unit":"Hz","scale":"log","ends":["dark","bright"]}},"main":["tone"],"voice":[{"as":"open","do":"gate","attack":3,"release":120},{"as":"wave","do":"saw","detune":6},{"as":"soft","do":"low","in":"wave","cutoff":"tone","resonance":0.2}],"out":"soft * open * vel * 0.12","ends":"open"}}' '{"set":"lines.beep_notes","to":[[0,1,69,90],[4,1,72,90]]}' '{"set":"parts.beep","to":{"sound":"beep","line":"beep_notes"}}'
phyzome measure night beep
phyzome save-sound night beep beep.json
```

More: `phyzome guide blocks` (what makes and shapes a tone, and movements), `phyzome guide kit` (drums), `phyzome guide strings` (guitars, a violin), `phyzome guide effects`, `phyzome guide microphones`. After a recording: `phyzome guide imitate`.

`measure` tells you whether it is what you meant: the right key (only if the notes come one at a time; of a chord or a recording it names none), the right place, how loud, how bright, how fast it begins.

## A sound

| Field | What it holds |
|---|---|
| `title` | A name for people |
| `rules` | The number of the sound rules it was written for: write the one under Limits. Left out, nobody can tell which curves of `drive`, `low`, `band` and `high` were meant: it is played by those of now. A mend that changes a curve gives the rules a new number |
| `knobs` | Every number that may move, by its short name; has to be there, `{}` if there is none |
| `made_for` | `{"peak": -12}`: the peak in dB, -60 to 0, that a sound without a voice was made for. A drive answers to the level |
| `main` | One to six of them, most important first |
| `words` | Movements with a name (below) |
| `voice` | Blocks that play one note, in order |
| `kit` | In place of `voice`: a drum for each key, see `phyzome guide kit` |
| `out` | The sum that leaves the voice |
| `ends` | The `gate` or `fall` whose end is the end of the note |
| `glide` | in ms, 0 to 2000, or a knob: the track plays one joined line, and a note that begins while the last is held slides |
| `after` | Effects on all notes of the track together, 32 at most |
| `pieces` | Which of them belong together as a card: `phyzome guide effects` |

**A knob** has `low`, `high`, `start`, and may have `name`, `unit`, `scale` (`even` or `log`), `ends` (a word for each end) and `by`: who may move it, `hand`, `words` (any line, also a drawn one) or both (both if left out). A value outside its range is refused, never bent.

**A block** has `as` (its name), `do` (which block) and its inputs. An input is a number or a small sum of numbers, knobs, earlier blocks and these words, with `+ - * / ( )`, `min(a, b)` and `max(a, b)`. What comes from a wave, a filter or a drive is worked out for every frame. Everything else (knobs, `gate`, `fall`, `swing`, the note's own numbers) is worked out every 16 frames, a third of a millisecond, and goes straight on in between; `gate`, `fall`, `swing` and `value` take no wave, noise or filter as an input. An input left out takes its default.

| Word | Means |
|---|---|
| `key`, `vel` | the note's key, and its strength from 0 to 1 |
| `hz` | the note's key in Hz |
| `seconds` | since the note began |
| `side` | -1 on the left, 1 on the right: for width and place |
| `chance` | a number from 0 to 1, another for each note, the same every time |
| `beat`, `tempo` | the beat of the song where the note began; beats a second |

**Limits and taken names**

- **`"rules": 2`** belongs into every new sound.
- At most 24 blocks in `voice` and 32 in `after`; 16 notes of a track at once; with `pluck` 10, with `drum` 8.
- At most 40 knobs, and 48 with the movements.
- Names are up to 24 small letters, digits and `_`, a letter first.
- The blocks of a voice may remember 40 numbers together (last column of the list; with `glide` each `gate` counts 2). More is refused: "remembers too much; use fewer blocks".
- No knob, block or movement may be called `key`, `hz`, `vel`, `seconds`, `side`, `tempo`, `beat`, `chance`, `voice`, `min`, `max`; no knob or movement `line`, `sound`, `drawn`, `set` either; no effect `dry`.
- No track may be called `one`, `title`, `bpm`, `beats`, `sections`, `sounds`, `recordings`, `sessions`, `takes`, `lines`, `parts`, nor like a line.
- A song has 1 to 256 tracks, `bpm` 20 to 400, and `beats` up to 4096.

**What goes wrong most often**

- **No block or effect may have the name of a knob** of the same sound. With a knob `room`, call the effect `hall` or `room_fx`.
- **A sum holds at most 48 numbers and names** (a minus in front of a number counts as one more), four brackets inside each other, and fewer if much waits for its end. Longer or deeper: give a piece of it a name in a block of its own and add those up: slow ones in a `value`; waves only in a filter, `drive` or `warm`.
- **Write `0.1`, not `.1`.**
- **`detune` already makes one wave wide:** `"detune": 10` is 10 cents down on the left and 10 up on the right. To shift both sides alike, write it into `pitch`: `"key + 0.1"` is 10 cents up.
- **Where `push` begins to bend** (5 percent overtones on a sine, `hardness` as it is), by its top in front of it: `amount` 0.2: -6 dB, 0.3: -11, 0.5: -21, 0.8: -35, 1: -45. 10 dB under that it is nearly clean. For an amp about to break up, let soft notes lie under it and hard ones over it.
- **A room alone, without the sound itself:** turn the sound down and let the room hear what was before that. `{"as": "away", "do": "lift", "db": -60}, {"as": "far", "do": "room", "hears": "dry", "add": 0.5}`. The same with `echo`, `space` and `chorus`.

## How loud it will be

Measured with the engine. One held note (key 60, strength 100), the block straight into `out` as `x * amp`, the track at `mix.gain` 1:

| `x` | LUFS | top, dB |
| --- | --- | --- |
| `sine` | -0.9 | 0 |
| `saw` | -2.1 | 0.8 |
| `pulse` | -1.3 | -2.8 |
| `noise` | 1.3 | about 6 |

- **One block at 1 is already as loud as a whole song may be.** Half as much is 6 dB less, a tenth 20 dB less. Two different sounds equally loud together are 3 dB louder, four 6, ten 10. The notes of a chord add up the same way, and their tops may add up fully.
- So let a track come out at about -20 to -25 LUFS (`out` around 0.1), drums with their tops at -10 to -6 dB. Then ten tracks fit, and the Master makes the song as loud as it should be.
- **Effects that make a soft sound much louder** (a saw at 0.1): `clip` 0.5 by 15 dB, `fold` 0.5 by 10, `worn_tape` as it is by 10, `push` 0.5 by 4. The louder it comes in, the less. Take the gain back behind them. `doubles`, `speaker`, `echo` and `chorus` lift the tops by 2 to 5 dB. `squeeze` takes 1.5 dB away, `tremble` 2; `touch`, `room`, `crush` and `worn_echo` lift the tops by 1 to 2; the rest changes less than 1 dB.
- **`render` says it in words** if samples were cut off: how many, by how much, and the first beat. `phyzome measure` shows the top of every track, so one sees which it was.
