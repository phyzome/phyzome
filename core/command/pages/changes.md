# All that `change` can do

`phyzome change SONG CHANGE...` makes them in their order, all or none, as one version. Each change is one JSON text in single quotation marks. For long lists write `[CHANGE, CHANGE, ...]` into a file and say `--from FILE`.

A change is one of four: `set` a place `to` a value, `add` something to a list, `drop` it, or `rename` a track. Places begin with the name of a track, as `phyzome show SONG` lists them; the names of its knobs come from `phyzome show SONG TRACK`.

| To | Change |
|---|---|
| turn a knob | `{"set":"bass.tone","to":900}` |
| louder or softer: 1 is as made, 0.5 is 6 dB softer, 4 is the most | `{"set":"bass.mix.gain","to":0.7}` |
| left or right, -1 to 1 | `{"set":"bass.mix.pan","to":-0.3}` |
| narrower or wider, 0 to 2, 1 is as made | `{"set":"bass.mix.width","to":1.4}` |
| bigger, 0 to 1: wider, with a room and more low end | `{"set":"bass.mix.bigger","to":0.3}` |
| silence it; bring it back | `{"set":"bass.mute","to":true}`, `{"drop":"bass.mute"}` |
| another name for a track; it keeps all it has, and tracks that name it follow | `{"rename":"bass","to":"low"}` |
| take the track out | `{"drop":"parts.bass"}` |
| one note more: beat, length, key, strength | `{"add":"bass","note":[8,1,40,100]}` |
| change a note: `beat`, `length`, `key` or `strength` | `{"set":"bass@8.key","to":43}` |
| take a note out; one of two on the same beat, by its key | `{"drop":"bass@8"}`, `{"drop":"keys@0:60"}` |
| all notes anew | `{"set":"bass.notes","to":[[0,1,40,100],[2,1,43,90]]}` |
| draw a knob over the song: beat, value, and `hold`, `even` or `smooth` to the next | `{"set":"bass.drawn.tone","to":[[0,300],[16,2000,"smooth"],[32,900]]}` |
| fade a track in; the drawn gain is times the gain that is set | `{"set":"keys.drawn.mix.gain","to":[[0,0],[8,1]]}` |
| give way: `bass` goes down by 6 dB while `kick` sounds | `{"set":"bass.duck","to":{"by":"kick","down":6}}` |
| add an effect | `{"add":"bass.after","item":{"as":"far","do":"room","add":0.3}}` |
| change an effect; take it out | `{"set":"bass.after.far.add","to":0.1}`, `{"drop":"bass.after.far"}` |
| the whole song softer | `{"set":"master.mix.gain","to":0.8}` |
| tempo in beats a minute; length in beats | `{"set":"bpm","to":120}`, `{"set":"beats","to":128}` |
| name some bars, first and last | `{"set":"sections.drop","to":[5,8]}` |
| title | `{"set":"title","to":"Night Drive"}` |
| lock a track against changes; unlock it | `{"set":"bass.locked","to":true}`, `{"drop":"bass.locked"}` |

A recording that `phyzome add` put in is a track too. It plays pieces of the file; `phyzome show SONG TRACK` lists them, and the first is called `at_1`:

| To | Change |
|---|---|
| move a piece to another beat | `{"set":"voice@at_1.at","to":8}` |
| cut it: from and to which second of the file it plays | `{"set":"voice@at_1.from","to":0.5}`, `{"set":"voice@at_1.to","to":1.5}` |
| one piece louder or softer, 0 to 4; the whole track with `mix.gain` | `{"set":"voice@at_1.gain","to":1.5}`, `{"set":"voice.mix.gain","to":0.7}` |
| fade it in and out, in ms | `{"set":"voice@at_1.fades","to":[20,200]}` |
| play a piece once more; `of` is the name of the recording | `{"add":"voice","item":{"as":"again","at":16,"of":"voice","from":0,"to":1}}` |
| take a piece out | `{"drop":"voice@at_1"}` |

```sh
phyzome add night voice.wav --track voice --at 0,12
phyzome change night '{"set":"voice@at_1.at","to":4}' '{"set":"voice@at_1.from","to":0.5}' '{"set":"voice@at_2.gain","to":0.6}'
```

- Notes stand in the order of their beats; `add` finds the place by itself.
- Two tracks may have one sound or play the same notes. Then a change of an effect or of a note is heard in both, and the answer says so.
- A new name is up to 24 small letters, digits and `_`, a letter first.
- A track plays at most 16 notes at once; a guitar 10, and of each real drum 8.
- The names of all effects and their numbers: `phyzome guide effects`.

```sh
phyzome change night '{"add":"bass","note":[7.5,0.5,41,90]}' '{"set":"bass@0.strength","to":110}'
phyzome change night '{"set":"bass.drawn.tone","to":[[0,300],[16,2000,"smooth"]]}' '{"set":"bass.duck","to":{"by":"kick","down":6}}'
phyzome undo night
```
