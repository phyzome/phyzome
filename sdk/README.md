# PHYZOME for websites

One word on a section, and a web page dances to a song: colors grow over the ground, words hop, a flower moves with the sound. Nothing moves before somebody presses play, and after stop the page is as it was.

```html
<script src="phyzome.js" data-song="song.json" data-loop defer></script>
<section data-dance="show"><h1>We fix it while you wait.</h1> <button data-dance="play">Play</button></section>
```

![A shop's page at the drop](pictures/shop-desk.png)

**If you are an agent, or have one:** [AGENT.md](AGENT.md) is all you need to read. To an agent one says: "Read AGENT.md and make my page dance."

## Use it

Copy into your site, side by side: `phyzome.js`, `phyzome.wasm` (the instrument), `phyzome-licences.txt`, and a song from `songs/`. No package, no build, no account; nothing is fetched from anywhere else. TypeScript: `phyzome.d.ts`. React and Next.js: the last part of AGENT.md.

Look at the examples: `python3 -m http.server 8000` in this folder, then <http://localhost:8000/examples/shop.html>.

| Example | What it shows |
|---|---|
| `one-word.html` | the least there is: one word, one button |
| `shop.html` | a whole page, strong |
| `skate.html` | a shape of its own, here a skateboard, in place of the flower |
| `two-songs.html` | other movements and colors for each song |
| `react.jsx` | React and Next.js, with a movement of your own from code |

## Songs

A song is text, not a recording: the page plays the notes itself. That is why every movement meets its note. `floor-answers.json` (techno, 2:34) and `corner-dust.json` (slow, 21 seconds) are here. Songs of your own come from the [command line](../core/README.md): `song.json` in the song's folder. Songs with recordings in them do not play here.

## Good to know

- **Sizes**, packed with Brotli as most web servers can: `phyzome.js` 41 kB, `phyzome.wasm` 360 kB, a song 4 to 17 kB. With gzip it is about a third more.
- **Less movement:** who asked their system for it gets the sound and a still page. The movements are held to three flashes a second at most; measure a page of your own with `check/flash.mjs`.
- **Tried** only in Chrome, at desk and phone size, with a slowed processor. Not on a real phone, not in Safari or Firefox.
- **Slow phones:** a phone too slow for the song has rests in it, unless the page names a sound file with `data-sound`. `node check/record.mjs songs/X.json OUT.wav` makes it.

## Licence

[Apache License 2.0](../LICENSE), the examples too: use it, change it, build on it, also for money. The name PHYZOME and the flower with the smile are not part of that: [TRADEMARKS.md](../TRADEMARKS.md) says what is fine. The songs in `songs/` and the pictures in `pictures/` are ours and given to everybody under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/): use them, change them, sell what you make with them, name nobody. What is from others: [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md). Keep `phyzome-licences.txt` beside the files on your site, and the licences are kept.

How it is built and checked: [HOW-IT-IS-BUILT.md](HOW-IT-IS-BUILT.md). Before you send a change: [CONTRIBUTING.md](../CONTRIBUTING.md). Something that could harm a visitor: [SECURITY.md](../SECURITY.md).
