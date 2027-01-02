# Make a web page dance to a PHYZOME song

## A strong homepage in 12 lines

```html
<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Bike repair</title>
<script src="phyzome.js" data-song="song.json" data-loop defer></script>
<style>body { margin: 0; font: 22px/1.4 system-ui; background: #fff4dc; color: #1b2440 }  section { padding: 7vw 6vw; min-height: 84svh; box-sizing: border-box }
h1, h2 { font-size: clamp(56px, 9vw, 140px); line-height: 1; margin: 0 0 30px; max-width: 6em }  @media (max-width: 800px) { .show { padding-bottom: 90vw } }
button { font: 700 20px system-ui; padding: 16px 30px; border: 0; border-radius: 99px; background: #e2401b; color: #fff }  li { padding: 40px 30px; background: #ffc93c; color: #1b2440; border-radius: 20px }
ul { display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 40px 24px; padding: 0; list-style: none }</style>
<section class="show" data-dance="show #e2401b #1b2440">
  <h1>We fix it while you wait.</h1> <p>Bikes, prams and wheelchairs.</p>
  <button data-dance="play" data-playing="Stop">Play</button></section>
<section data-dance="ground #1b2440 #ffc93c"><h2 data-dance="apart">Ready today</h2>
  <ul><li data-dance="jump">Brakes</li><li data-dance="jump">Gears</li><li data-dance="jump">Lights</li></ul></section>
<section class="show" data-dance="show #1b2440 #e2401b"><h2>Bring it in</h2><p>Until six, every day.</p></section></html>
```

**`show` is the big word: put it on the first section.** It does by itself what the PHYZOME homepage does: at the drop another color grows over the whole section, a large flower stands free beside the headline and moves with the sound, rings run out from it, the headline's words hop, a line swings along the bottom. It adds the flower itself, in the largest free place, so give it room: a headline that leaves the right half empty, and on a phone empty space below (`padding-bottom: 90vw`). On a phone headline, text and button should take the upper half of the screen, so that the flower is seen without scrolling. Without room it stands softly behind the text. What makes a page strong: `show` first, big type (56 px and up), two or three strong colors that differ clearly from the page's own, a `ground` on the section after it, and `show` again at the end.

**The flower, or a shape of your own.** The flower finds its own colors; to choose them, name them after the word: `show #e2401b #1b2440 flower #ffffff #ffc93c` (the second is for loud moments; one that cannot be seen on the ground is passed over). In place of the flower your own picture: `data-shape="cup.svg"` on the same element (also on a `flower`). It stands in the middle and its outline runs out in rings that move with the sound. It needs a transparent ground (SVG or PNG), a simple silhouette is best.

## When what happens

Without `data-from` the press leads into the last two bars before the first strong section. `floor-answers.json` (techno, 2:34): **drop after 3.4 seconds**, the second color at 17, quiet with the page's own color at 31, the next drop at 65. `corner-dust.json` (slow and warm, 21 seconds, use `data-loop`): change after 5 seconds. Another song: `phyzome.sections` in the console, `strong: true` are the drops.

At a drop everything with `jump` leaps once, one after the other, and turns over in the air (large pictures and cards with a picture only tilt, or they would flicker). Every eight bars of a strong section the ground takes the next color, and `jump` and `words` move in another manner.

## How it works

Read this page only; you never need to open `phyzome.js`. (Working examples: `examples/`.) The page stands still until somebody presses a button. Then a song plays, the marked things move with its instruments, and when it stops everything is back exactly as it was.

**Four files:** `phyzome.js`, `phyzome.wasm` (the instrument) and `phyzome-real.bin` (its real drums and guitars), which must lie beside `phyzome.js` and are fetched when needed, and a song, a `.json` file that begins with `"one": 1` and may lie in any folder (`data-song="music/song.json"`, seen from the page). The page must come from a web server (`python3 -m http.server`), not from `file://`. On a public site put `phyzome-licences.txt` beside them.

**Songs:** two are in `songs/`, `floor-answers.json` and `corner-dust.json`; the examples here call theirs `song.json`. More come from the PHYZOME command line, if the person has it: `song.json` in the song's folder. Songs with recordings in them do not play here.

**The small flowers with a smile** that an empty `fill` draws are PHYZOME's logo: fine on the page as they are, not as the site's own logo or icon (`TRADEMARKS.md`). The large flower has no face and is free to use.

A quieter page, with more of the words:

```html
<!doctype html>
<html lang="en">
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Bike repair</title>
<script src="phyzome.js" data-song="song.json" data-loop defer></script>
<style>
  body { margin: 0; font: 20px/1.4 system-ui; background: #fff; color: #222 }
  section { padding: 60px 24px }  h1 { font-size: 64px; line-height: 1.05; margin: 0 0 30px }
  ul { display: flex; gap: 24px; padding: 0; list-style: none }  li { padding: 30px; background: #eee; border-radius: 12px }
</style>
<section data-dance="ground">
  <h1 data-dance="words">We fix it while you wait.</h1>
  <button data-dance="play" data-playing="Stop">Play</button>
</section>
<section>
  <ul><li data-dance="jump">Brakes</li><li data-dance="jump">Gears</li><li data-dance="jump">Lights</li></ul>
  <hr data-dance="string">
  <a href="/book" data-dance="glow">Book a time</a>
</section>
</html>
```

## The words: `data-dance="word"`

| Word | What one sees | Good on |
|---|---|---|
| `play` | not a movement: pressing it plays, pressing again (or Escape) stops | a button; `data-playing="Stop"` is its text meanwhile (a longer one is made smaller, the button keeps its size) |
| `show` | the whole treatment described above | the first `<section>`, perhaps the last |
| `jump` | hops on each hit | cards, pictures, short headlines |
| `words` | the words hop one after another, one per note | a headline of three or more words |
| `apart` | on a note the letters fly apart, then stand exactly together again | one short headline |
| `string` | a line swings like a plucked string; on text the row of letters swings | `<hr>`, anything with a top or bottom border |
| `grow` | swells softly with the loudness | headlines, buttons |
| `glow` | light around a box, or color in a text, with the loudness | links, buttons, pictures |
| `turn` | round things turn a step per note, others tip from side to side | logos, icons, dials |
| `sway` | rocks slowly with the bar | pictures |
| `ground` | at the drop another color grows over the whole ground, a new one every eight bars; text, and buttons that would drown, take a readable color | `<section>`, `<footer>`, `<body>` |
| `flower` | draws the picture of a sound, which moves with it | an **empty** element with a width; it is as high as wide |
| `fill` | the things inside are gone when the song begins and come one after another; text only turns pale; if empty, small smiling flowers do | a row of icons, or an empty element at least 60 px high |

**That is enough.** Each word finds an instrument that suits it, and three `jump`s in a row take three different ones. To say more, in any order after the word:

- **who it listens to**: `jump snare`. These are roles, not names of parts, and every song has them: `kick snare hats voice bass pad melody` (`hat`, `clap`, `drum` and the like also work), and `all beat bar drop`. If nobody plays that role in a section, or hardly ever, a similar instrument steps in. A part's own name (`phyzome.parts` in the browser's console lists them) means only that part.
  **Without a name** a word never stands still for much more than a bar: while its instrument rests it follows another one, and goes back when its own returns. **With a name** it waits for that one, also for many bars. So name an instrument only when the waiting is wanted.
- **how much**: `jump big`; `jump little` for a calm page.
- **colors**, as `#` codes; without them the page's own are used. `glow #ff5500`: the light. `ground` and `show`: the colors it changes **to** at the drop, one or two; not the color it already has. `flower`: first the flower, second what it turns while it is loud, third (if you want one) a box behind it. With no third it stands free on the page.
- **rings**: `ground rings` adds the big rings; `show` has them. Nothing else draws any.
- **two movements**: a comma between them. `data-dance="jump kick, glow voice"`.

A large flower beside or behind a headline of your own: an empty `<div data-dance="flower">` with `position: absolute; width: 50vw; right: -8vw; top: 0; z-index: -1`, in a section with `position: relative; isolation: isolate`.

## Another word for each song

`data-dance` is for every song. **`data-dance-NAME` is for one song alone**: for `music/calm.json` it is `data-dance-calm`. No code is needed:

```html
<section data-dance="ground #e2401b" data-dance-calm="ground #1b2440">
  <h1 data-dance="jump kick" data-dance-calm="sway">We fix it while you wait.</h1>
  <button data-dance="play" data-song="song.json" data-playing="Stop">Fast</button>
  <button data-dance="play" data-song="calm.json" data-playing="Stop">Calm</button>
</section>
```

- **The name** is the song's file name without folder and ending, in small letters; whatever is neither letter nor digit becomes one hyphen (none at the ends). `My Song 2.0.json` is `data-dance-my-song-2-0`. A song started with `phyzome.play({ song })` counts in the same way.
- While that song plays, its value holds **instead of** `data-dance`, whole: word, instrument, size, colors, two movements. Nothing is added from `data-dance`.
- `none` (or empty): stands still in this song. Only `data-dance-calm` and no `data-dance`: stands still in all others. A play button stays a play button in any case.
- `data-shape-calm="cup.svg"` in the same way. A `flower` that belongs to one song only is seen in the others too, but stands still: its place must not close.
- From one song to the other while it plays: press the other button. The first goes on until the second is ready, then everything glides over.

## On the script or on the play button

- `data-from`: where to begin. Without it: two bars before the first strong section, so that something big happens after a few seconds. `"start"`: the whole song. `"chorus"`: a section's name. `"9"`: a bar, counted from 1. `data-loop`: again from the beginning at the end.
- `data-song="other.json"` on a button: this button plays another song. Several play buttons are fine: with the same song they all show and stop it, with different songs one ends the other.
- `data-sound="song.m4a"`: the same song as a ready sound file, whole, from its first bar. Only for phones that are too slow to play the song themselves; others never fetch it. It must be the very song of `data-song` (`floor-answers.m4a` belongs to `floor-answers.json`), or sound and movement part. All movements stay. Worth having for a public page.
- `data-hidden="stop"`: stop when the tab is hidden; otherwise the sound goes on.

## How to choose

`show` first. Then few things, clearly different: one word for the headline, one for a row of cards, one line, one or two grounds. Leave paragraphs, forms, prices and menus still. Put `ground` on whole sections and `jump` on what is in them. Let the big thing be slow (`grow`, `sway`) and the small things quick (`jump`, `turn`).

## Mistakes to avoid

- No button with `play`: nothing can start. Sound is only allowed after a press; never try to start it on load.
- `jump glow` without the comma. Misspelled words and parts are named in the console: look there first.
- `ground #ffffff` on a white section: that is no change (the console says so).
- `flower` on an element that has something in it, or without a width. `show` needs no `flower` inside; if there is one, that one is used.
- Changing the word while music plays is fine (`el.setAttribute('data-dance', 'words')`): it answers at once, and `data-shape` too. More than two changes a second in one place, or songs changed faster than about once a second, wait and are put together, so that nothing flickers. The colors of a `show` or `ground` not more than once a second: each time a large area changes.
- A name in `data-dance-...` that fits no song: the element stands still or keeps its other word. The console names it after the press (on a page with code of its own only when it is nearly right, since the code may start more songs).
- Two songs: a `play` button with `data-song` starts and stops that song; one without stops whatever plays.
- Text on a picture or a drawn shape keeps its color while the ground changes, and so does the shape. Give it colors that go with each other.
- Cards that vanish: a card keeps its own color while the ground changes. Give it one that differs from every color of the ground, or a border.
- Little space around what jumps or swings: it moves only as far as there is room. 40 px between rows is good.
- Your own CSS animation or `translate`, `rotate`, `scale` on the same element: put the word on a wrapper. (`transform` is fine.)
- `apart` or `words` on text filled with a gradient: it stays whole.
- Do not add protection of your own: visitors who asked for less movement get the sound without it, nothing flashes more than three times a second, the layout never shifts, text stays selectable, what is out of view rests. Elements added or removed later are noticed.
- A strict Content-Security-Policy needs `worker-src 'self' blob:` and `script-src 'wasm-unsafe-eval'`.

## From code: `phyzome`

```js
await phyzome.play({ song: 'song.json', from: 'chorus', loop: true }) // all optional; only inside a click. Also stop(), toggle(), playing
phyzome.now()                 // { time, beat, bar, section, progress } or null
phyzome.level('voice')        // how loud, softly, 0 to 1. 0 at rest
phyzome.hit('kick')           // 1 right at a hit, then falls to 0
phyzome.on('note', 'snare', n => {})  // n.strength 0 to 1, n.beat; n.flash is false when a flash now would be one too many
phyzome.on('section', s => {})        // s.name, s.strong
phyzome.on('frame', w => {})          // every picture; w.on runs down to 0 at the end, so multiply your movement by it
```

`on` gives back a function that ends it. Also `'state'`, `'end'`, `'error'`, and `phyzome.parts`, `phyzome.sections`. `script defer` runs in order: put your code in a `defer` script after it, or in `DOMContentLoaded`. For your own movement:

```html
<div id="bar" style="height:8px;background:#e33;transform-origin:left"></div>
<script>addEventListener('DOMContentLoaded', () => phyzome.on('frame', () => bar.style.transform = `scaleX(${1 - .5 * phyzome.level('bass')})`))</script>
```

## React and Next.js

There is no package. Put `phyzome.js`, `phyzome.wasm`, `phyzome-real.bin` and the song into `public/`, write the words as attributes, and begin every address with `/`. Do not `import` phyzome.js. Attributes work in server components too, `data-dance-calm="sway"` as well; a song that is `import`ed gets another file name from the bundler, so keep songs in `public/`. Texts, lists, classes and styles may change while it plays; if the visitor goes to another page of the app, the song goes on there if that page has a `play` button and stops if not. So put the button into the layout, or on every page.

Vite: the script tag from above goes into the head of `index.html`, with `/` in front. Next.js:

```jsx
// app/layout.jsx
import Script from 'next/script'

export default function Layout({ children }) {
  return <html lang="en"><body>
    {children}
    <Script src="/phyzome.js" data-song="/song.json" data-loop="" />
  </body></html>
}
```

```jsx
// app/page.jsx
import Meter from './Meter'

export default function Page() {
  return <section data-dance="show #e2401b #1b2440">
    <h1>We fix it while you wait.</h1>
    <button data-dance="play" data-playing="Stop">Play</button>
    <Meter />
  </section>
}
```

Only for movements of your own you need an effect. The script may arrive after it, so wait for the event `phyzome`:

```jsx
// app/Meter.jsx
'use client'
import { useEffect, useRef } from 'react'

export default function Meter() {
  const box = useRef(null)
  useEffect(() => {
    const el = box.current
    let end
    const start = () => { end = window.phyzome.on('frame', () => { el.style.scale = 1 + window.phyzome.level('bass') * .3 }) }
    if (window.phyzome) start(); else window.addEventListener('phyzome', start, { once: true })
    return () => { window.removeEventListener('phyzome', start); end?.() }
  }, [])
  return <div ref={box} style={{ width: 40, height: 40, background: '#ffc93c' }} />
}
```

Do not put `flower` on an `<li>` or `<figure>` in React; a `<div>` inside it is right. TypeScript: `phyzome.d.ts` describes `window.phyzome`; the attributes need no types.

**Check your page:** press the button and look at the console (no lines from PHYZOME), scroll through while it plays, press again: everything must be as before.
