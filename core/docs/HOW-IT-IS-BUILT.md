# How it is built

A song is JSON text. `one` reads it into a plan, plays the plan in rows of up to 16 frames at 48 kHz, and the samples go into a WAV. `command` is everything a person or an agent types.

| Folder | What it holds |
|---|---|
| `command` | The program `phyzome`: its commands, its answers, help and guide. `pages`, `ways.json` and [`sounds`](../../sounds/README.md) beside this folder are the texts and sounds in it |
| `one` | The engine. `sound`, `song`, `words`: reading. `blocks`: the one table of all blocks and effects, with their inputs and limits. `play`, `rows`, `notes`: playing. `late*`, `take_over`: jumps and changes while it plays. `shapes`, `ceiling`, `chain`, `chains`: effects and what stands ready. `measure`, `loudness`, `cover`: what is said about sound without hearing it. `change`: changes to a song |
| `one/takes`, `one/folder` | Recordings in memory and in a song's folder |
| `one/versions` | Every version of a song, undo and redo, safe when the power goes |
| `one/tape` | A worn tape |
| `amps` | Pedals, speaker, and `push`, a drive |
| `voice` | For one voice: softer s sounds, a filter that opens, doubles, tuning |
| `brand` | The name, the sign and the icon: the one place for them |
| `space` | Rooms, echoes, width, gliding notes |
| `lanes` | Vector arithmetic; sine, cosine and powers that stay the same to the last digit whatever the compiler (`numbers.blood`): the engine asks these and never `std` |

A package says in `package.blood` what it may do. Those of single effects and instruments may do nothing but calculate: no files, no clock, no network.

The engine can also be played live and be shown in a window: keys by hand, strips, `sheet`, another rate for a sound card. The command line does not use that.

**A new block** is a row in the table of `one/src/blocks.blood`, a function, and a line in `rows.blood`. Reading, limits, changes and undo know it from the table.

**Tests** stand beside the code in `*_tests.blood`. Many ask for the same samples to the bit: with rows of any length, after a jump, on a second run.
