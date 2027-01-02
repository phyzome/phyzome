# The blocks of a sound, and its movements

In `voice`, one note:

| Block | Every input: its ends (and default) | Remembers |
|---|---|---|
| `gate` | `attack` 0.01 to 60000 (1), `release` 0.01 to 60000 (10), `hold` 0 to 3600000 (3600000), `decay` 0.01 to 60000 (250), `sustain` 0 to 1 (1) | 0 |
| `fall` | `time` 0.1 to 60000 (has to be given) | 0 |
| `value` | `in` -1000000 to 1000000 (has to be given) | 0 |
| `sine` | `pitch` -300 to 300 (the note's), `times` 0 to 64 (1), `detune` -2400 to 2400 (0), `shift` -1000 to 1000 (0), `start` -100000 to 100000 (0) | 0 |
| `saw` | `pitch` -300 to 300 (the note's), `times` 0 to 64 (1), `detune` -2400 to 2400 (0), `start` -100000 to 100000 (0) | 0 |
| `pulse` | `pitch` -300 to 300 (the note's), `times` 0 to 64 (1), `detune` -2400 to 2400 (0), `width` 0.05 to 0.95 (0.5), `second` 0 to 1 (1), `start` -100000 to 100000 (0) | 0 |
| `swing` | `hz` 0 to 200 (has to be given), `start` -100000 to 100000 (0) | 1 |
| `noise` | none | 0 |
| `drum` | `size` 0.5 to 2 (1), `ring` 0.25 to 2 (1), `stick` -1 to 1 (0), `even` 0 to 1 (0), `mute` 5 to 5000 (70) | 0 |
| `pluck` | `place` 0.04 to 0.5 (0.17), `tone` -6 to 6 (0), `palm` 0 to 1 (0), `ring` 0.25 to 2 (1), `snap` 0 to 1 (1), `reach` 0 to 36 (24), `release` 5 to 5000 (200) | 0 |
| `bow` | `loud` -0.6 to 0.6 (0), `vibrato` 0 to 3 (1), `pace` 0.5 to 1.6 (1), `weight` 0 to 1 (0.5), `place` 0 to 1 (0.5), `dark` -0.2 to 0.5 (0), `hair` 0 to 3 (1) | 0 |
| `low` | `in` -100 to 100 (has to be given), `cutoff` 20 to 16000 (has to be given), `resonance` 0 to 1 (0) | 2 |
| `band` | `in` -100 to 100 (has to be given), `cutoff` 20 to 16000 (has to be given), `resonance` 0 to 1 (0) | 2 |
| `high` | `in` -100 to 100 (has to be given), `cutoff` 20 to 16000 (has to be given), `resonance` 0 to 1 (0) | 2 |
| `mild` | `in` -100 to 100 (has to be given), `cutoff` 5 to 16000 (has to be given) | 1 |
| `drive` | `in` -100 to 100 (has to be given), `amount` 0 to 1 (has to be given) | 5 |
| `warm` | `in` -100 to 100 (has to be given), `amount` 0 to 1 (has to be given) | 0 |

## What each block does

| Block | Inputs, their ends (and default) |
|---|---|
| `gate` | `attack` 0.01 to 60000 ms (1), `release` the same (10), `hold` 0 to 3600000 ms: closes after that long even if the note is still held (an hour). At 0 the note is silent; made longer while the note fades, the note opens again. `sustain` 0 to 1 (1) is where it sinks to while the note is held, `decay` 0.01 to 60000 ms (250) how long that takes; a note let go before that closes from where it is. `hold`, `decay` and `sustain` do not go with `glide` |
| `value` | `in`: a slow sum with a name, for use in several places |
| `fall` | `time` 0.1 to 60000 ms, down to a third; over at a millionth |
| `sine` | `pitch` in keys, -300 to 300 (the note's), `times` 0 to 64 (1), `detune` in cents, left down and right up, up to 2400 (0), `shift` in radians, up to 1000 (0), `start` in turns (0) |
| `saw`, `pulse` | the same without `shift`; `pulse` has `width` 0.05 to 0.95 (0.5) and `second` 0 to 1 (1): how loud its second edge is. A pulse is a saw less the same saw a `width` later; at 0 only the saw is left |
| `swing` | a slow sine: `hz` 0 to 200 (faster is a `sine`), `start` (0). In time with the song: `"hz": "tempo * 2", "start": "beat * 2"` |
| `noise` | none; every noise of every note and track is another one. **It is the same on the left and on the right,** so it stands in the middle; for a wide one, `chorus`, `room` or `bigger` behind it |
| `drum` | a real drum, struck once for each note, see `phyzome guide kit`. `drum` names it: `kick`, `snare`, `high_tom`, `mid_tom`, `low_tom`, `shut_hat`, `half_hat`, `open_hat`, `foot_hat`, `ride`, `crash`, `bell`. `size`: 2 is an octave lower and rings twice as long; `ring`: how long it rings at its size; `stick`: soft to hard; `even`: 1 makes every stroke equally loud, its tone still follows the strength; `mute`: how many ms it takes to be still when another stroke ends it |
| `pluck` | one string of a guitar, plucked once for each note, see `phyzome guide strings`. `string`: `steel` or `nylon`. `place`: where, from the bridge (0.04, thin) to the middle (0.5, round); `tone`: dB an octave, soft or hard finger (both change the colour, not the loudness); `palm`: damped by the hand; `ring`: how long it rings; `snap`: how sudden it begins, 0 for strums; `reach`: dB from the softest to the loudest; `release`: ms to silence once let go |
| `bow` | one joined line under a bow, needs `glide`, see `phyzome guide strings`. `string`: `violin`. `loud`: added to the strength, for swells; `vibrato`: 1 as played; `pace`: how fast it turns, 1 as played; `weight`: whispers or digs in; `place`: 0 over the neck, 1 at the bridge; `dark`: a duller string than its own; `hair`: how much the hair scrapes |
| `mild` | `in`, `cutoff` 5 to 16000 Hz: takes 6 dB an octave from above. `in` less `mild` takes it from below |
| `low`, `band`, `high` | `in`, `cutoff` 20 to 16000 Hz, `resonance` 0 to 1 (0): 0 is round, 1 whistles |
| `drive` | `in`, `amount` 0 to 1, a warm curve |
| `warm` | the same inputs and curve, worked out once a frame instead of twice: keeps the very top (`drive` takes about 3 dB from what lies above 10 kHz) and costs less. For noise and for a little drive; much of it on a high, bright wave gives tones that do not belong |

## Movements

    "words": {"growl": {
       "knobs": {"cutoff": {"o": 240, "a": 5200, "b": 3200}, "fm": {"o": 0.35, "a": 1.7, "b": 1.7}},
       "each": "o@0 *@0.42 o@1-0.012",
       "say": {"yes": "o@0 a@0.3 b@1"}, "less": 0.01}}

- A movement passes through **stops** (`o a b`). Each knob that follows it has its own value at each stop, so one movement moves several knobs, each in its range.
- `say` are whole words: stop, `@`, how far into the note (0 to 1), and `-` how many beats earlier. `less` ends every word a little before its note.
- `each` is one shape a letter: the note's word `abd` cuts the note in three and plays the shape three times; `*` is the letter, `.` is a rest.
- A note says its word as its fifth value. Several tracks that play one `line` follow the same words, each with its own values.
- The movement has a knob of its own, with its name: how far it goes (0 still, 1 as written, 2 twice as far).
- **A turned knob moves the whole line and keeps its shape.** Knobs are moved on their own scale: on `log`, half as much again everywhere. Nothing is rewritten. At the ends of its range a knob stops: a line pushed against an end is flat there.
- What is no pattern is drawn: `"drawn": {"wear": [[0, 0.1, "smooth"], [8, 0.6]]}` in the part. The word at a point says how it goes on from there: `hold`, `even` (the default) or `smooth`.
