# Guitars and a violin

Real strings, worked out from measurements; no recording is in them. Two blocks for a `voice`: `pluck` and `bow`.

```sh
phyzome add night steel_guitar --track tune --notes '[[0,0.5,64,84],[0.5,0.5,67,76],[1,0.5,69,92],[1.5,1.5,71,100]]'
phyzome add night steel_strum --track chords --notes '[[0,1.9,40,88],[0.02,1.9,47,84],[0.04,1.9,52,86],[0.06,1.9,56,80],[0.08,1.9,59,82],[0.1,1.9,64,90]]'
phyzome add night violin --track violin --notes '[[0,1.05,69,84],[1,0.55,71,80],[1.5,2.4,74,104]]'
```

## Plucked

`steel_guitar` for single lines, `steel_strum` for chords (softer beginnings, strengths closer together), `nylon_guitar` for both. Keys 40 to 83.

- **Six strings.** Each note takes the thinnest string that is free and within reach; notes that begin within 35 ms are one grip on different strings. A new note on a string ends what still rings on it. More than six at once do not fit a hand.
- **Let notes ring.** The length is how long the finger stays: in a broken chord write each note as long as the whole chord. A note let go is damped.
- **A strum** is a chord whose notes begin 10 to 25 ms apart: from the lowest key up for a stroke down, from the highest down for a stroke up. Strokes up are softer and take the upper four strings.
- **Strength changes the tone.** 40 to 60 is the soft fingertip, 75 to 95 usual, 110 an accent. Never all alike.
- A song holds at most 64 guitars.
- **No slides and no bends.** For a bass, a harp or an electric guitar there is no such block.
- **Knobs:** `place`, `touch`, `palm` (the side of the hand on the strings), `ring`, `open` (the strings nobody plays ring along), `room`.

The block itself:

```json
"voice": [{"as": "string", "do": "pluck", "string": "steel", "place": "place", "palm": "palm"}], "out": "string", "ends": "string",
"after": [{"as": "others", "do": "open_strings", "add": 1}]
```

## Bowed

`violin` plays one line, keys 55 to 100. Write two tracks for two players: which player one is goes by its place among the bowed tracks, so put new ones behind. Its sound has `glide`, and must. Below 55 no violin goes: such notes are played, below 31 one or more octaves higher, but they are not good yet. There is no viola, cello or double bass.

- **Short notes change by themselves:** under about half a second the vibrato goes, and the bow is caught sooner. Nothing has to be set for that.
- **Joined or not is in the notes.** One that lasts a little into the next (0.02 to 0.05 beats) is joined to it: the bow goes on and only the finger moves. With a gap the bow begins anew. The same key twice always turns the bow.
- **The player knows what comes.** Long notes grow, get their vibrato late and give way before the next; quick ones have none. The bow turns by itself where it runs out. So write plain notes, no tremble and no vibrato of your own.
- **Strength is how far the bow travels:** 30 very soft, 80 usual, 115 full. To swell inside a note, draw `bow`: `"drawn": {"bow": [[0, -0.2, "smooth"], [3, 0.25]]}` in the part.
- **Played by hand** a note gets its vibrato after a moment, as if it were a long one.
- **Knobs:** `bow`, `vibrato`, `pace`, `weight`, `place`, `hair`, `slide`, `room`. Little is a lot: a `weight` of 0.7 already presses.

```json
"glide": 12, "voice": [{"as": "string", "do": "bow", "string": "violin", "loud": 0.1}], "out": "string", "ends": "string"
```

`glide` is how many ms a finger takes from key to key: 12 as played, 100 and more slides.

## More

Another microphone or a place in a room: `phyzome guide microphones`. All ends of the inputs: `phyzome guide blocks`. Fields of a sound: `phyzome guide sound`.
