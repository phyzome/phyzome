/* PHYZOME for websites. One file; it fetches phyzome.wasm (the instrument) from beside itself.
 * Copyright The PHYZOME Authors. Apache License 2.0; the name and the flower with the smile are not part of it: TRADEMARKS.md.
 *
 *   <script src="phyzome.js" data-song="song.json" defer></script>
 *   <button data-dance="play">Play</button>
 *   <h1 data-dance="jump">Hello</h1>
 *
 * A song with a real drum or a guitar makes it fetch phyzome-real.bin too, from the same place.
 * Everything a person needs to know is in AGENT.md. This file runs twice: once in the page (page) and once
 * in a worker (instrument), where the song is worked out ahead of time, away from the page.
 */
(() => {
'use strict';
const RATE = 48000, FPS = 60, PIECE = .5; // the worker makes the song in pieces of half a second, and 60 times a second it notes how each part moves
if (typeof document === 'undefined') return instrument();
if (window.phyzome) return; // included twice
page();

/* ============================================================ in the worker: the instrument */
function instrument() {
  const SIZE = 2048, EDGE = [60, 130, 240, 420, 700, 1150, 1900, 3200, 6500];
  let program, real, e, song, at, l, r, asked, handle = 0, parts = [], pos = 0, total = 0, loop = false, tail = 0, done = false, run = 0, wanted = 0, tape = false, score = null;
  const TEXT = 1 << 19, room = (x, n) => x.sound_alloc(n, 16) >>> 0;
  const fresh = () => { const x = new WebAssembly.Instance(program, {}).exports; x.__wasm_call_ctors?.(); if (real) lay(x); return x; };
  // The real drums and the guitars are a file of their own, fetched with the first song that has one. The section says where in the memory they belong.
  const placed = () => new DataView(WebAssembly.Module.customSections(program, 'phyzome-real')[0]);
  const lay = x => { const p = placed(); for (let i = 8, from = 8; i < p.byteLength; i += 8) { const n = p.getUint32(i + 4, true); new Uint8Array(x.memory.buffer, p.getUint32(i, true), n).set(real.subarray(from, from + n)); from += n; } };
  const once = f => { let p; return url => p ??= f(url).catch(x => { p = null; throw x; }); };
  const fetchProgram = once(async url => { const a = await fetch(url); if (!a.ok) throw Error(`${url} was not found (${a.status})`); program = await WebAssembly.compile(await a.arrayBuffer()); });
  const fetchReal = once(async url => {
    const why = w => Error(`${url} ${w}. This song needs it: it has a real drum or a guitar`), lost = x => { throw why(x.name === 'TimeoutError' ? 'did not come within 30 seconds' : 'could not be fetched'); };
    if (!WebAssembly.Module.customSections(program, 'phyzome-real').length) throw Error('phyzome.wasm is older than phyzome.js and has no real drums or guitars: copy all the files from the same version');
    const a = await fetch(url, { signal: AbortSignal.timeout(30000) }).catch(lost); if (!a.ok) throw why(`was not found (${a.status})`);
    const b = new Uint8Array(await a.arrayBuffer().catch(lost)), p = placed(); let n = 8; for (let i = 12; i < p.byteLength; i += 8) n += p.getUint32(i, true);
    if (b.length !== n || b.subarray(0, 8).some((v, i) => v !== p.getUint8(i))) throw why('does not belong to this phyzome.wasm: copy both from the same version'); real = b;
  });
  const read = (x, p, n) => new TextDecoder().decode(new Uint8Array(x.memory.buffer, p, n));
  function open(x, text, out) {
    const b = new TextEncoder().encode(text), p = room(x, b.length); new Uint8Array(x.memory.buffer, p, b.length).set(b);
    const h = x.web_open(p, b.length, out, TEXT); x.sound_free?.(p, b.length, 16);
    if (h) return h;
    const why = read(x, out, 400).split('\0')[0]; let said = why; try { const w = JSON.parse(why); said = `"${w.at}" ${w.why}`; } catch {}
    throw Error('the instrument cannot play this song: ' + said);
  }
  async function bring(d) { await fetchProgram(d.engine); if (/"do"\s*:\s*"(drum|pluck)"/.test(d.text)) await fetchReal(d.real); }
  function start(d) {
    score = null;
    e = fresh(); at = room(e, TEXT); l = room(e, 512); r = room(e, 512); asked = room(e, 1 << 16);
    song = JSON.parse(d.text); handle = open(e, d.text, at);
    const n = e.web_list(handle, at, TEXT); parts = JSON.parse(read(e, at, n)).parts.map(p => ({ id: p.id, at: p.at }));
    total = Math.round(song.beats * 60 / song.bpm * RATE);
    postMessage({ is: 'song', id: d.id, parts: parts.map(p => p.id) });
  }

  // how each part moves: its loudness against its own loudest, then softened, then set against what it did in the last second
  let memo;
  const forget = () => memo = { peak: new Float32Array(parts.length).fill(.004), soft: new Float32Array(parts.length), life: new Float32Array(parts.length), past: parts.map(() => new Float32Array(70)), n: 0,
    red: new Uint8Array(parts.length), held: new Float32Array(parts.length).fill(9), bp: new Float32Array(8).fill(1e-4), bs: new Float32Array(8), wave: new Float32Array(SIZE) };
  const glide = (from, to, up, down) => from + (to - from) * (1 - Math.exp(-1 / FPS / (to > from ? up : down)));
  function note(loud, f, out) {
    const m = memo, P = parts.length, k = m.n++ % 70;
    for (let i = 0; i < P; i++) {
      m.peak[i] = Math.max(m.peak[i] * .9992, loud[i]); const s = m.soft[i] = glide(m.soft[i], loud[i] / m.peak[i], .02, .16);
      m.past[i][k] = s; let lo = 1, hi = 0; for (const v of m.past[i]) { if (v < lo) lo = v; if (v > hi) hi = v; }
      const x = .4 * s + .6 * hi * Math.min(1, (s - lo) / Math.max(.12, hi - lo)); m.life[i] = glide(m.life[i], x, .025, .05);
      m.held[i] += 1 / FPS; const want = m.life[i] > (m.red[i] ? .45 : .7) ? 1 : 0; if (want !== m.red[i] && m.held[i] >= 1.2) { m.red[i] = want; m.held[i] = 0; }
      out.soft[f * P + i] = m.life[i]; out.red[f * P + i] = m.red[i];
    }
    re.fill(0); im.fill(0); for (let i = 0; i < SIZE; i++) re[i] = m.wave[i] * WIN[i]; fft(re, im, SIZE);
    for (let b = 0; b < 8; b++) { let q = 0; const a = Math.round(EDGE[b] * SIZE / RATE), z = Math.max(a + 1, Math.round(EDGE[b + 1] * SIZE / RATE)); for (let i = a; i < z; i++) q += re[i] ** 2 + im[i] ** 2;
      q = Math.sqrt(q); m.bp[b] = Math.max(m.bp[b] * .9992, q); out.band[f * 8 + b] = m.bs[b] = glide(m.bs[b], q / m.bp[b], .07, .35); }
  }
  const re = new Float32Array(4096), im = new Float32Array(4096), WIN = Float32Array.from({ length: SIZE }, (_, i) => .5 - .5 * Math.cos(2 * Math.PI * i / SIZE));
  const COS = Float32Array.from({ length: 2048 }, (_, i) => Math.cos(2 * Math.PI * i / 4096)), SIN = Float32Array.from({ length: 2048 }, (_, i) => -Math.sin(2 * Math.PI * i / 4096));
  function fft(a, b, N) {
    for (let i = 1, j = 0; i < N; i++) { let q = N >> 1; for (; j & q; q >>= 1) j ^= q; j ^= q; if (i < j) { let t = a[i]; a[i] = a[j]; a[j] = t; t = b[i]; b[i] = b[j]; b[j] = t; } }
    for (let n = 2; n <= N; n *= 2) { const q = 4096 / n; for (let k = 0; k < n / 2; k++) { const c = COS[k * q], s = SIN[k * q]; for (let i = k; i < N; i += n) { const m = i + n / 2, u = a[m] * c - b[m] * s, v = a[m] * s + b[m] * c; a[m] = a[i] - u; b[m] = b[i] - v; a[i] += u; b[i] += v; } } }
  }
  function go(d) {
    run = d.run; loop = d.loop; done = false; tail = 0; tape = !!d.tape; pos = Math.round(d.from * 60 / song.bpm * RATE) + (d.at ?? 0) * RATE * PIECE; if (loop) pos %= total; forget();
    if (!tape) { e.web_let_go?.(handle); e.web_seek(handle, pos / RATE * song.bpm / 60); } else score ??= read_score();
  }
  // With a ready sound file nothing is played here. The notes are read from the song, and how loud a part is follows from its notes: a drum falls fast, a held tone stays.
  function read_score() {
    const per = 60 / song.bpm, S = parts.map(p => { const l = song.lines?.[song.parts[p.id]?.line], n = (Array.isArray(l) ? l : []).map(x => [x[0] * per, (x[1] || .1) * per, ((x[3] ?? 100) / 127) ** 1.4]).sort((a, b) => a[0] - b[0]), k = new Set((Array.isArray(l) ? l : []).map(x => x[2])); return { n, drum: k.size <= 1 && n.every(x => x[1] < 1), of: [] }; });
    parts.forEach((p, i) => { const g = parts.findIndex(q => q.id === song.parts[p.id]?.into); if (g >= 0) S[g].of.push(i); }); return S;
  }
  function played(i, t) { const q = score[i]; let v = 0; for (let k = 0; k < q.n.length && q.n[k][0] <= t; k++) { const [a, len, x] = q.n[k], s = t - a; if (s > len + 1) continue; v = Math.max(v, x * (q.drum ? Math.exp(-s / .13) : Math.exp(-Math.min(s, len) / 1.6) * Math.exp(-Math.max(0, s - len) / .09))); } for (const c of q.of) v = Math.max(v, played(c, t)); return v; }
  function piece(n, pcm, more) {
    const born = performance.now(), len = RATE * PIECE, F = FPS * PIECE, P = parts.length, step = RATE / FPS;
    const o = { is: 'piece', run, n, L: new Float32Array(len), R: new Float32Array(len), soft: new Float32Array(F * P), red: new Uint8Array(F * P), band: new Float32Array(F * 8), hits: [], end: false };
    const loud = new Float32Array(P); let f = 0, top = 0;
    if (tape) {
      const from = pos / RATE, to = from + PIECE, song_s = total / RATE; score.forEach((q, i) => { for (const [a] of q.n) for (const b of loop ? [a, a + song_s] : [a]) if (b >= from - 1e-6 && b < to - 1e-6) o.hits.push(i, Math.max(0, b - from)); });
      for (; f < F; f++) { const t = from + f / FPS, u = loop && t >= song_s ? t - song_s : t; for (let i = 0; i < P; i++) loud[i] = parts[i].id === 'master' ? 0 : played(i, u); const m = parts.findIndex(p => p.id === 'master'); if (m >= 0) loud[m] = Math.max(...loud); memo.wave.copyWithin(0, step); memo.wave.set(pcm.subarray(f * step, (f + 1) * step), SIZE - step); note(loud, f, o); }
      pos += len; if (loop) pos %= total; else if (!more) o.end = done = true; delete o.L; delete o.R; return postMessage(o, [o.soft.buffer, o.red.buffer, o.band.buffer]);
    }
    for (let a = 0; a < len;) {
      let m = Math.min(128, len - a, Math.ceil((f + 1) * step) - a); if (loop) m = Math.min(m, total - pos);
      e.web_play(handle, l, m, r, m); const c = e.web_ask(handle, asked, 1 << 14), M = e.memory.buffer, v = new Float32Array(M, asked, c), A = new Float32Array(M, l, m), B = new Float32Array(M, r, m);
      o.L.set(A, a); o.R.set(B, a);
      parts.forEach((p, i) => { if (v[p.at] > loud[i]) loud[i] = v[p.at]; if (v[p.at + 1] > 0) o.hits.push(i, a / RATE); });
      const w = memo.wave; w.copyWithin(0, m); for (let i = 0; i < m; i++) { const x = (A[i] + B[i]) / 2; w[SIZE - m + i] = x; if (Math.abs(x) > top) top = Math.abs(x); }
      a += m; pos += m; if (loop && pos >= total) { pos = 0; e.web_seek(handle, 0); }
      if (a >= Math.ceil((f + 1) * step)) { note(loud, f++, o); loud.fill(0); }
    }
    if (!loop && pos >= total && (top < .002 || ++tail > 6)) { o.end = done = true; } // the last note may ring out
    o.took = performance.now() - born;
    postMessage(o, [o.L.buffer, o.R.buffer, o.soft.buffer, o.red.buffer, o.band.buffer]);
  }

  // The flower of a part: the instrument plays one note of it, and eleven moments of that note become eleven rings, the first in the middle.
  function flower(d) {
    const p = song.parts[d.part], sound = song.sounds[p?.sound]; if (!sound) throw Error('no sound');
    const x = fresh(), out = room(x, TEXT), a = room(x, 512), b = room(x, 512), S = 4096;
    const h = open(x, JSON.stringify({ one: 1, title: 'x', bpm: 120, beats: 8, sounds: { one: sound }, lines: { note: [[0, 3.8, d.key, 104]] }, parts: { hand: { sound: 'one', line: 'note', set: p.set ?? {} } } }), out);
    const N = RATE * 2, y = new Float32Array(N); for (let i = 0; i < N; i += 128) { x.web_play(h, a, 128, b, 128); const A = new Float32Array(x.memory.buffer, a, 128), B = new Float32Array(x.memory.buffer, b, 128); for (let j = 0; j < 128 && i + j < N; j++) y[i + j] = (A[j] + B[j]) / 2; }
    const env = []; for (let i = 0; i < N; i += 240) { let q = 0; for (let j = i; j < i + 240; j++) q += (y[j] || 0) ** 2; env.push(Math.sqrt(q / 240)); }
    const loud = Math.max(...env) || 1; let end = env.length - 1; while (end > 0 && env[end] < loud * .03) end--; const span = Math.max(.12, Math.min(1.9, end * 240 / RATE));
    const f0 = 440 * 2 ** ((d.key - 69) / 12), M = Math.round(RATE / f0 * Math.max(2, Math.min(8, Math.round(f0 * .03)))), rings = []; let low = 0, every = 0;
    const energy = (from, to) => { let q = 0; for (let k = Math.max(1, Math.round(from * S / RATE)); k < Math.min(S / 2, to * S / RATE); k++) q += re[k] ** 2 + im[k] ** 2; return Math.sqrt(q); };
    for (let i = 0; i < 11; i++) {
      const t = Math.trunc((.004 + (span - .004) * i / 10 * .97) * RATE), co = [];
      for (let k = 1; k <= 8; k++) { let c = 0, s = 0; const w = 2 * Math.PI * k * f0 / RATE; for (let n = 0; n < M; n++) { const v = (y[t + n] || 0) * (1 - Math.cos(2 * Math.PI * n / M)); c += v * Math.cos(w * n); s += v * Math.sin(w * n); } co.push([c, s]); }
      const ph = Math.atan2(co[0][1], co[0][0]), from = Math.max(0, t - S / 4); for (let j = 0; j < S; j++) { re[j] = (y[from + j] || 0) * (.5 - .5 * Math.cos(2 * Math.PI * j / S)); im[j] = 0; } fft(re, im, S);
      const all = energy(20, 16000) || 1e-9, lo = energy(20, Math.max(130, f0 * .75)); low += lo * lo; every += all * all;
      rings.push({ h: co.map(([c, s], k) => [Math.hypot(c, s), Math.atan2(s, c) - (k + 1) * ph]), m: energy(1000, 16000) / all });
    }
    const top = Math.max(...rings.map(q => Math.hypot(...q.h.map(z => z[0])))) || 1; for (const q of rings) for (const z of q.h) z[0] /= top;
    postMessage({ is: 'flower', song: d.song, part: d.part, rings, weight: Math.sqrt(low / every), arms: Math.max(3, Math.min(9, (sound.voice ?? []).filter(v => ['sine', 'saw', 'pulse', 'noise'].includes(v.do)).length)) });
  }
  let queue = Promise.resolve(), newest = 0;
  const turn = new MessageChannel, failed = (d, x) => postMessage({ is: 'error', of: d.do, id: d.id, song: d.song, part: d.part, run: d.run, text: String(x.message ?? x) });
  const join = d => { queue = queue.then(async () => {
    await new Promise(r => { turn.port1.onmessage = r; turn.port2.postMessage(0); }); // lets a newer message in between two pieces: whoever stops or starts anew need not wait for what nobody wants any more
    try { if (d.do === 'song') { if (d.id === newest) start(d); } else if (d.do === 'go') go(d); else if (d.do === 'piece') { if (d.run === run && run === wanted && !done) piece(d.n, d.pcm, d.more); } else if (d.do === 'flower') flower(d); }
    catch (x) { failed(d, x); }
  }); };
  // What a song needs is fetched before it joins the queue: however long that takes, the song that plays plays on.
  onmessage = ({ data: d }) => { if (d.do === 'go') wanted = d.run; if (d.do !== 'song') return join(d); newest = d.id; bring(d).then(() => join(d), x => failed(d, x)); };
}

/* ============================================================ in the page */
function page() {
const ME = document.currentScript ?? [...document.scripts].find(e => /phyzome[^/]*\.js(\?|$)/.test(e.src)) ?? null, SRC = ME?.src || '', HOME = SRC ? new URL('.', SRC).href : new URL('.', document.baseURI).href;
const calm = matchMedia('(prefers-reduced-motion: reduce)'), root = document.documentElement;
const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x)), ease = x => (x = clamp(x), x * x * (3 - 2 * x)), rnd = i => { const v = Math.sin(i * 91.7 + 3.1) * 43758.5; return v - Math.floor(v); };
const NS = 'http://www.w3.org/2000/svg', svg = (n, a, p) => { const e = document.createElementNS(NS, n); for (const k in a) e.setAttribute(k, a[k]); p?.append(e); return e; };
const said = new Set, tell = t => { if (!said.has(t)) { said.add(t); console.warn('PHYZOME: ' + t); } };

/* ---------------------------------------- the words, and who each one listens to when nobody is named: the first one on the page takes the first, the next the second */
const WORDS = {
  jump: ['kick', 'snare', 'hats'], words: ['melody', 'voice', 'hats'], apart: ['voice', 'melody', 'bass'], string: ['bass', 'melody', 'snare'],
  grow: ['bass', 'voice', 'pad'], glow: ['pad', 'melody', 'voice'], turn: ['hats', 'snare', 'kick'], sway: ['pad', 'bass', 'melody'],
  flower: ['voice', 'bass', 'melody', 'pad'], fill: ['kick'], ground: ['drop'], show: ['drop'], play: ['all'],
};
// the seven kinds of player, how their names look in songs, and who steps in while a kind is silent
const KINDS = {
  kick: [/kick|(^|[^a-z])bd([^a-z]|$)|bass ?drum/, 'snare hats bass melody'], snare: [/snare|clap|crack|rim|ghost/, 'kick hats melody bass'], hats: [/hat|ride|shaker|perc|open|cymbal|tick|tamb/, 'snare melody kick'],
  voice: [/vox|voice|vocal|talk|throat|mouth|choir|hum|sing|wah/, 'melody bass pad'], bass: [/bass|sub|growl|wob|808|acid|beast|low/, 'kick pad melody'],
  pad: [/pad|swell|string|drone|chord|stab|organ/, 'melody voice bass'], melody: [/lead|melod|arp|bell|key|piano|pluck|whistle|horn|harp|flute|guitar|tune|brass|synth/, 'voice pad hats'],
};
const SAME = { drum: 'kick', kicks: 'kick', snares: 'snare', clap: 'snare', claps: 'snare', hat: 'hats', hihat: 'hats', 'hi-hat': 'hats', cymbals: 'hats', vocals: 'voice', vocal: 'voice', singer: 'voice', chords: 'pad', pads: 'pad', strings: 'pad', lead: 'melody', tune: 'melody', song: 'all', music: 'all', everything: 'all', beats: 'beat', bars: 'bar', section: 'drop', sections: 'drop', chorus: 'drop' };
const GRID = ['all', 'beat', 'bar', 'drop'];

/* ---------------------------------------- the song */
let song = null, songURL = null, loading = null, songId = 0, live = 0, pending = null, worker = null; // live: the song that everything on the page goes by. pending: the next one, understood already, while the last still moves
const shapes = new Map;
const facts = { title: null, bpm: 120, beats: 0, auto: 0, parts: [], sections: [] };
function hire() {
  if (worker) return worker;
  try { worker = new Worker(SRC || HOME + 'phyzome.js'); }
  catch { worker = new Worker(URL.createObjectURL(new Blob([`importScripts(${JSON.stringify(SRC)})`], { type: 'text/javascript' }))); } // the file lies on another server
  worker.onmessage = ({ data: d }) => {
    if (d.is === 'piece') return arrived(d);
    if (d.is === 'flower') { if (d.song === live) { shapes.set(d.part, petals(d)); for (const b of bodies.values()) for (const m of b.moves) m.shape?.(); } return; }
    if (d.is === 'song') return d.id === songId && loading?.ok(d.parts);
    if (d.of === 'song') return d.id === songId && loading?.no(Error(d.text));
    if (d.of === 'flower') return d.song === live && live === songId && tell(`no flower could be drawn for "${d.part}" (${d.text})`);
    failed(Error(d.text));
  };
  worker.onerror = x => { x.preventDefault?.(); const w = Error('the worker could not start' + (location.protocol === 'file:' ? '. Open the page through a web server (http://...), not as a file' : x.message ? ': ' + x.message : '')); worker = null; loading?.no(w); };
  return worker;
}
/** Fetches a song and gets the instrument ready. Gives the same promise for the same song. */
function load(from, playing = false) {
  if (from === undefined) from = songURL ?? ME?.dataset.song; if (!from) return Promise.reject(Error('no song. Name one: <script src="phyzome.js" data-song="song.json">'));
  const url = typeof from === 'string' ? new URL(from, document.baseURI).href : from; if (url === songURL && loading) return loading.done;
  if (songURL !== null && url !== songURL) { if (!playing) stop(true); }
  songURL = url; const id = ++songId; let ok, no; const list = new Promise((a, b) => { ok = a; no = b; });
  const mine = loading = { ok, no, done: null };
  mine.done = (async () => {
    let text; if (typeof url === 'string') { const a = await fetch(url).catch(() => { throw Error(`${url} could not be fetched` + (location.protocol === 'file:' ? '. Open the page through a web server (http://...), not as a file' : '')); }); if (!a.ok) throw Error(`the song ${url} was not found (${a.status})`); text = await a.text(); } else text = JSON.stringify(url);
    let s; try { s = JSON.parse(text); } catch { throw Error(`the song ${url} is not JSON`); } if (s.one !== 1) throw Error('this song is in an older form. A song for this file begins with "one": 1');
    if (id !== songId) throw Error('another song was chosen');
    hire().postMessage({ do: 'song', id, text, engine: HOME + 'phyzome.wasm', real: HOME + 'phyzome-real.bin' }); const ids = await list; if (id !== songId) throw Error('another song was chosen');
    sung.add(url); pending = { s, id, url, facts: learn(s, ids) }; if (!moving) { commit(); wind(); } return facts;
  })();
  mine.done.catch(() => { if (loading === mine) { loading = null; } });
  return mine.done;
}
/** From here on the page goes by the song that was fetched last. */
function commit() { const n = pending; pending = null; Object.assign(facts, n.facts); song = n.s; live = n.id; playing = nameOf(n.url); home = n.url === homeURL(); listeners.clear(); shapes.clear(); watch(playing); for (const e of all(root)) if (!bodies.has(e) && begun) adopt(e); for (const b of bodies.values()) for (const m of b.moves) { m.who = null; m.shape?.(); } }
/** What the page has to know about a song: its sections, which part is what kind, and who plays in which section. */
function learn(s, ids) {
  const per = 4, notes = id => { const p = s.parts[id], l = p && s.lines?.[p.line]; return Array.isArray(l) ? l : []; };
  const P = ids.map((id, i) => {
    const n = notes(id), name = (id + ' ' + (s.sounds[s.parts[id]?.sound]?.title ?? '')).toLowerCase(), keys = n.map(x => x[2]).filter(Number.isFinite).sort((a, b) => a - b), mid = keys[keys.length >> 1] ?? 48, len = n.reduce((a, x) => a + (x[1] || 0), 0) / (n.length || 1);
    let kind = Object.keys(KINDS).find(k => KINDS[k][0].test(id.toLowerCase())) ?? Object.keys(KINDS).find(k => KINDS[k][0].test(name));
    if (!kind) kind = keys.length && keys[0] === keys.at(-1) ? (mid < 42 ? 'kick' : 'hats') : mid < 48 ? 'bass' : len >= 2 ? 'pad' : 'melody';
    return { id, i, n, kind, mid, into: s.parts[id]?.into, of: [] };
  });
  for (const p of P) { const g = P.find(q => q.id === p.into); g?.of.push(p.i); }
  const beats = s.beats, S = [];
  for (const [name, r] of Object.entries(s.sections ?? {})) if (Array.isArray(r)) S.push({ name, from: (r[0] - 1) * per, to: Math.min(beats, r[1] * per) });
  S.sort((a, b) => a.from - b.from); if (!S.length || S[0].from > 0) S.unshift({ name: 'start', from: 0, to: S[0]?.from ?? beats });
  if (S.length === 1) { S.length = 0; const l = beats > 48 ? 32 : 16; for (let b = 0, i = 1; b < beats; b += l) S.push({ name: 'part ' + i++, from: b, to: Math.min(beats, b + l) }); } // a song without sections changes every eight bars, a short one every four
  for (const q of S) { q.heard = P.map(p => { let v = 0; for (const n of p.n) if (n[0] >= q.from - .1 && n[0] < q.to - .1) v += (n[3] ?? 100) / 100; return v; }); for (const p of P) if (p.of.length) q.heard[p.i] = p.of.reduce((a, i) => a + q.heard[i], 0);
    q.force = P.reduce((a, p) => a + (p.of.length || !q.heard[p.i] ? 0 : 1 + Math.min(4, q.heard[p.i] / (q.to - q.from))), 0); }
  const most = Math.max(...S.map(q => q.force)); for (const q of S) q.big = /drop|chorus|hook|refrain/i.test(q.name) || !S.some(x => /drop|chorus|hook|refrain/i.test(x.name)) && q.force >= most * .85;
  const first = S.find(q => q.big), lead = first && first.from >= 16 && !S.every(q => q.big) ? first.from - 8 : 0; // two bars before the first strong section, so that nobody waits half a minute for it
  return { parts: P, auto: lead, title: s.title ?? '', bpm: s.bpm, beats, sections: S };
}

/* ---------------------------------------- the sound: pieces of half a second, laid one behind the other. No timer is involved, so it also goes on in a hidden tab */
const AHEAD = 16; // pieces ready before they are heard: eight seconds
let pace = 9, timed = 0, dry = 0, tape = null, taped = false, tapes = new Map; // pace: how many seconds of sound this device works out in one second
let ac = null, out = null, run = 0, runs = 0, stage = null, turn = null, taking = false, state = 'rest', press = 0, wound = null, pieces = new Map, asked = 0, laid = 0, zero = 0, sources = new Set, lastPiece = Infinity, from = 0, loop = false, take = 0, stopped = Infinity, starting = null, button = null;
const settings = b => { const d = { ...ME?.dataset, ...b?.dataset }; return { sound: b?.dataset.song && b.dataset.song !== ME?.dataset.song ? b.dataset.sound : d.sound, from: d.from, loop: d.loop !== undefined && d.loop !== 'no', hidden: d.hidden }; };
const beatOf = (name, facts) => { if (name === undefined || name === '') return facts.auto; if (name === 'start') return 0; if (Number.isFinite(+name)) return clamp((+name - 1) * 4, 0, facts.beats - 1); const s = facts.sections.find(s => s.name.toLowerCase() === String(name).toLowerCase()); if (!s) tell(`this song has no section "${name}". It has: ${facts.sections.map(s => s.name).join(', ')}`); return s?.from ?? 0; };
/** Works out the first seconds before anybody presses, so that the press is answered at once. */
function wind(o = settings([button, ...[...bodies.values()].filter(b => b.plays).map(b => b.el)].find(e => e && (named(e) ?? homeURL()) === songURL))) { // a button of the song that is there: another one's data-from means nothing in it
  if (!song || live !== songId) return; const f = beatOf(o.from, facts); if (wound && wound.f === f && wound.loop === o.loop && wound.song === live && !wound.used) return;
  wipe(++runs, f, o.loop); wound.used = false;
  hire().postMessage({ do: 'go', run, from: f, loop }); ask(8);
}
function wipe(n, f, l) { run = n; from = f; loop = l; taped = false; dry = 0; wound = { f, loop, song: live, used: true }; pieces = new Map; asked = laid = 0; lastPiece = stopped = Infinity; reset(); }
const slow = () => timed > 1 && pace < 1.5;
/** A ready sound file, whole and as long as the song, for devices that are too slow to work the song out while it plays. */
function fetchTape(u) {
  u = new URL(u, document.baseURI).href; let p = tapes.get(u); if (p) return p;
  tapes.set(u, p = (async () => { const a = await fetch(u); if (!a.ok) throw Error(`the sound ${u} was not found (${a.status})`); return new OfflineAudioContext(2, 1, RATE).decodeAudioData(await a.arrayBuffer()); })());
  p.catch(x => { tapes.delete(u); tell(String(x.message ?? x)); }); return p;
}
/** From piece n on the sound comes from the file. What moves still comes from the song's notes. */
function useTape(buf, n) { cuts.clear(); while (n && moments.at(-1)?.at >= n * PIECE - 1e-6) moments.pop(); tape = [buf.getChannelData(0), buf.getChannelData(Math.min(1, buf.numberOfChannels - 1))]; taped = true; run = ++runs; asked = n; lastPiece = Infinity; for (const k of [...pieces.keys()]) if (k >= n) pieces.delete(k); worker.postMessage({ do: 'go', run, from, loop, tape: true, at: n }); }
function cutTape(n) { const len = RATE * PIECE, total = Math.round(facts.beats * 60 / facts.bpm * RATE), a = Math.round(from * 60 / facts.bpm * RATE) + n * len, out = tape.map(c => { const o = new Float32Array(len); if (!loop) { if (a < c.length) o.set(c.subarray(a, a + len)); } else { let p = a % total, i = 0; while (i < len) { const m = Math.min(len - i, total - p); o.set(c.subarray(p, p + m), i); i += m; p = (p + m) % total; } } return o; }); return { out, more: a + len < Math.max(total, tape[0].length) }; }
function ask(upto) {
  if (state === 'wait' && moving) return; // the instrument is busy with the next song; what is ready of this one lasts for eight seconds
  while (asked < upto && asked <= lastPiece) { const n = asked++; if (!taped) { worker.postMessage({ do: 'piece', run, n }); continue; }
    const { out, more } = cutTape(n), pcm = out[0].map((x, i) => (x + out[1][i]) / 2); cuts.set(n, out); worker.postMessage({ do: 'piece', run, n, pcm, more }, [pcm.buffer]); if (!more && !loop) lastPiece = n; }
}
const cuts = new Map;
function arrived(d) {
  if (stage && d.run === stage.run) { stage.held.push(d); return stage.check(); } if (d.run !== run) return; if (taped) { [d.L, d.R] = cuts.get(d.n); cuts.delete(d.n); }
  if (d.took) { if (d.n) { const x = PIECE * 1000 / d.took; pace = timed++ ? pace + (x - pace) * .3 : x; } if (slow() && !taped && !(state === 'wait' && moving)) hurry(); }
  if (d.end) lastPiece = d.n; const t = d.n * PIECE; pieces.set(d.n, d);
  const n1 = heard.length; for (let i = 0; i < d.hits.length; i += 2) heard.push([d.hits[i], t + d.hits[i + 1]]); // a part, and when
  const b0 = beat(t), b1 = b0 + PIECE * facts.bpm / 60, wrap = b => loop && b >= facts.beats ? b - facts.beats : b;
  for (let b = Math.ceil(b0 - 1e-6); b < b1 - 1e-6; b++) { const at = t + (b - b0) * 60 / facts.bpm, w = Math.round(wrap(b)); if (!loop && w >= facts.beats) break; heard.push([-1, at]); if (w % 4 === 0) heard.push([-2, at]); const s = facts.sections.find(s => s.from === w); if (!s && moments.length) { const q = sectionAt(w); if (q?.big && (w - q.from) % 32 === 0 && q.to - w >= 16) colourful(at, q); } if (s || !moments.length) { moment(at, s ?? sectionAt(w)); if (s) heard.push([-3, at]); } }
  heard.push(...heard.splice(n1).sort((a, b) => a[1] - b[1])); for (const l of listeners.values()) l.catchUp();
  if (state === 'play') { lay(); ask(Math.floor(clock.last / PIECE) + (slow() && !taped ? 40 : AHEAD)); } else if (state === 'wait' && moving) { if (!taking && out) lay(); } else if (n0()) starting?.();
}
/** This device is slow. With a ready sound file at hand it is fetched, and taken over as soon as it is there; without one everything is worked out as far ahead as there is time for. */
function hurry() {
  const u = settings(button).sound; if (!u) { if (state !== 'play') ask(40); return; } const mine = songId;
  fetchTape(u).then(b => { if (mine !== songId || taped || !slow()) return; if (state === 'rest') { if (wound && !wound.used) { useTape(b, 0); reset(); ask(8); } } else if (state === 'play') { if (laid * PIECE - clock.last < 6) { useTape(b, laid); ask(laid + AHEAD); } } else { useTape(b, 0); reset(); ask(8); } }, () => {});
}
const reset = () => { heard.length = moments.length = grounds.length = 0; for (const l of listeners.values()) l.clear(); };
const n0 = () => { let n = laid; while (pieces.get(n)?.L) n++; return n > lastPiece || taped || !slow() && timed > 1 ? n > laid : timed > 1 && n - laid >= 8; }; // a slow device begins with four seconds in hand
function lay() {
  if (laid && zero + laid * PIECE < ac.currentTime + .005) { let n = laid; while (pieces.get(n)?.L) n++; if (n - laid < Math.min(16, 4 << dry) && n <= lastPiece) return; dry++; } // it ran dry: one longer rest instead of many small holes; sound and picture wait together
  while (pieces.get(laid)?.L) {
    const d = pieces.get(laid), when = zero + laid * PIECE; if (when < ac.currentTime + .005) zero += ac.currentTime + .03 - when; // this device was too slow: a short silence, and everything after it still fits
    const b = ac.createBuffer(2, RATE * PIECE, RATE); b.copyToChannel(d.L, 0); b.copyToChannel(d.R, 1); d.L = d.R = null; const s = ac.createBufferSource(), n = laid, mine = take; s.buffer = b; s.connect(out); s.start(zero + laid * PIECE); sources.add(s);
    s.onended = () => { sources.delete(s); if (mine !== take || state !== 'play') return; if (n >= lastPiece) return finish(); for (const k of pieces.keys()) if (k < n - 4) pieces.delete(k); ask(n + 1 + AHEAD); };
    laid++;
  }
}
function context() {
  if (!ac || ac.state === 'closed') { const a = ac = new AudioContext({ sampleRate: RATE, latencyHint: 'playback' }); a.onstatechange = () => { if (a === ac && a.state !== 'running' && state === 'play') stop(true); }; } // a phone call, another app
  if (navigator.audioSession) navigator.audioSession.type = 'playback'; return ac.resume();
}
function show(s) { state = s; for (const b of bodies.values()) if (b.plays) label(b); say('state', s); }
/** Plays. Has to be called while a press is being answered, or the browser keeps it silent. */
async function play(o = {}) {
  const mine = ++press; stage = turn = null; const awake = context(); if (!moving) silence(); asking = performance.now(); show('wait'); // what sounds and moves goes on until the next song is ready
  const opts = { ...settings(button), ...o };
  try {
    await Promise.all([load(o.song ?? button?.dataset.song, true), awake]); if (mine !== press) return false;
    if (moving || pending) { // another song (or another place) while one plays: its beginning is worked out aside
      const f = (pending?.facts ?? facts), q = stage = { run: ++runs, f: beatOf(opts.from, f), loop: opts.loop, held: [], check() {} }, ready = new Promise(r => q.check = () => (q.held.length >= (slow() ? 8 : 1) || q.held.at(-1)?.end) && r());
      worker.postMessage({ do: 'go', run: q.run, from: q.f, loop: q.loop }); for (let n = 0; n < 8; n++) worker.postMessage({ do: 'piece', run: q.run, n }); await ready; if (mine !== press) return false;
      if (moving && !document.hidden) await new Promise(r => turn = () => { turn = null; takeOver(q); r(); }); else takeOver(q); return mine === press;
    }
    wind(opts); wound.used = true;
    if (!pieces.get(0)?.L || !n0()) await new Promise(r => starting = r); starting = null; if (mine !== press) return false;
    sound(); awakeMoves(); return true;
  } catch (x) { if (mine === press) failed(x); return false; }
}
function sound() { take++; zero = ac.currentTime + .06; if (out) silence(zero); out = ac.createGain(); out.connect(ac.destination); laid = 0; clock.begin(); shownT = 0; show('play'); lay(); ask(AHEAD); }
/** One song follows another without a hole: in the same moment the last one ends, everything has glided home, and the next one begins with its own words. Only the grounds are still in another colour; they change from there. */
let asking = -9999, turnedAt = -9999, turned = false; // this song followed another one without a stop. Changes in haste: the next one waits until this one is a second old, and begins small
function takeOver(q) {
  const T = shownT, seen = moving, hasty = seen && turned && T < 1.7, tints = new Map, spent = []; stage = null; turned = seen; if (seen) turnedAt = performance.now();
  if (seen) { for (const b of bodies.values()) for (const m of b.moves) if (m.word === 'ground' && m.v && m.now) tints.set(b.el, m.colour(m.now)); for (const [k, g] of gates) spent.push([k, g.at.filter(x => x <= T).map(x => x - T)]); flashes = flashes.map(x => x - T); const g = grounds.findLast(g => g.at <= T); quietUntil = g ? Math.max(0, 1.2 - T + g.at) : 0; undress(); }
  if (pending) commit(); wipe(q.run, q.f, q.loop); if (tints.size) grounds.push({ at: Math.max([...bodies.values()].some(b => performance.now() - (wished.get(b.el) ?? -999) < 900) ? .6 : .02, quietUntil), is: 0, turn: true }); asked = 8; taking = true; for (const d of q.held) arrived(d); taking = false; sound(); if (!seen) return awakeMoves();
  told = -1; taste = null; misnamed(); if (calm.matches) return; reword(); for (const [e, c] of tints) { const b = bodies.get(e); if (!b) continue; let g = b.moves.find(m => m.word === 'ground'); if (!g) b.moves.push(g = Object.assign({ word: 'ground', ghost: true, name: null, size: 1, dyes: [], who: null, nth: 0 }, MOVES.ground)); g.from = c; } dressAll();
  owed.clear(); for (const [k, at] of spent) if (k instanceof Listener) owed.set(k.name, at); else for (const [e, g] of gates) if (e instanceof Element && (e.contains(k) || k.contains(e))) g.at = [...g.at, ...at].sort((a, b) => a - b).slice(-9);
  if (hasty) for (const g of gates.values()) g.said = [0, 0, 0];
  // A word changed together with the song: the old one's answer and its way home were movements too. The new one answers at once, but begins small.
  const late = [...bodies.values()].filter(b => b.up && b.gate && (hasty || performance.now() - (wished.get(b.el) ?? -999) < 900)); if (!hasty) for (const g of new Set(late.map(b => b.gate))) { g.at = [...g.at, -.1, -.05].sort((a, b) => a - b).slice(-9); g.said = [0]; }
  for (const b of late) { b.born = .05; b.reply(); }
}
const owed = new Map; // what the page's own listeners have used of the last second
function failed(x) { stage = turn = null; press++; silence(); if (moving) settled(); show('error'); state = 'rest'; console.error('PHYZOME: ' + x.message); say('error', x); }
function silence(at = ac?.currentTime) { if (out) { const o = out; o.gain.setTargetAtTime(0, at, .015); for (const s of sources) { s.onended = null; s.stop(at + .1); } sources.clear(); setTimeout(() => o.disconnect(), 400); out = null; } }
/** Stops. The sound is gone at once, the page comes to rest within about a second. */
function stop(hard = false) {
  if (state === 'rest') return; const was = state; press++; starting = stage = turn = null; silence(); const going = stopped === Infinity; if (moving && going) stopped = clock.now(); show('rest');
  if (moving && !hard && !document.hidden) going ? rest() : homeward(); else if (moving) settled(); else wind();
  idle();
}
function finish() { silence(); stopped = clock.last; show('rest'); say('end'); if (moving && !document.hidden) rest(); else settled(); idle(); }
let sleepy = 0; const idle = () => { clearTimeout(sleepy); sleepy = setTimeout(() => state === 'rest' && ac?.state === 'running' && ac.suspend(), 1500); };

/* ---------------------------------------- the time that is heard now, in seconds since the press; smooth, although the sound card counts in steps */
const clock = {
  last: 0, at: 0, begin() { this.last = 0; this.at = performance.now(); this.first = true; },
  now(p = performance.now()) {
    if (stopped < Infinity) return this.last = Math.max(this.last, stopped + (p - this.rest) / 1000);
    // the sound card says which moment left the speaker when; where a browser cannot say it, its running time less the delay is close
    const here = performance.now(), plain = ac.currentTime - (ac.outputLatency || ac.baseLatency || 0) + (p - here) / 1000, o = ac.getOutputTimestamp?.(), told = o?.performanceTime > 0 ? o.contextTime + (p - o.performanceTime) / 1000 : plain;
    const raw = (Math.abs(told - plain) < .1 ? told : plain) - zero; let t = this.last + (p - this.at) / 1000; const off = raw - t;
    t = this.first || Math.abs(off) > .08 ? raw : t + off * .08; this.first = false; this.at = p; return this.last = clamp(t, 0, laid * PIECE);
  },
};
const beat = t => { const b = from + t * facts.bpm / 60; return loop ? b % facts.beats : b; }, sectionAt = b => { const S = facts.sections; let r = S[0]; for (const s of S) if (s.from <= b + .1) r = s; return r; };

/* ---------------------------------------- who listens to whom */
const heard = [], moments = [], grounds = [], listeners = new Map; // heard: [part, when]; part -1 is a beat, -2 a bar, -3 a new section
const LEAD = .012; // a movement may begin this much before its note, since a screen shows it only a moment later
const last = (l, t) => { let a = 0, b = l.length; while (a < b) { const m = a + b >> 1; if (l[m] <= t) a = m + 1; else b = m; } return a - 1; };
const newest = (l, t) => last(l, Math.min(t + LEAD, stopped));
function moment(at, s) { moments.push({ at, s }); colourful(at, s); }
function colourful(at, s) { // where the ground changes: a new colour in a strong section, and another every eight bars; its own colour in the quiet ones
  const g = grounds.at(-1), turned = grounds[0]?.turn, next = turned && grounds.length === 1, all = facts.sections.every(s => s.big); if (g && !next && at - g.at < 1.2) return; const open = Math.max(at, quietUntil, next && at > g.at + .1 ? g.at + 1.2 : 0);
  const strong = grounds.reduce((a, x) => a + (x.is > 0), 0), is = all ? (grounds.length + (turned && !grounds[0].is ? 0 : 1)) % 3 : s.big ? 1 + strong % 2 : 0; if (next && at <= g.at + .1) g.is = is; else if (is !== (g?.is ?? 0)) grounds.push({ at: open, is });
}
let quietUntil = 0;
class Listener {
  constructor(name) {
    this.name = name; this.grid = GRID.indexOf(name); const P = facts.parts, exact = P.find(p => p.id === name);
    // a part named by its own name is the only one heard; a kind ("bass") is whoever plays it in each section, and somebody close to it while nobody does
    this.by = facts.sections.map(s => { if (this.grid >= 0) return []; if (exact) return exact.of.length ? [exact.i, ...exact.of] : [exact.i];
      for (const least of [.2, 0]) for (const k of [name, ...KINDS[name][1].split(' ')]) { const c = P.filter(p => p.kind === k && !p.of.length && s.heard[p.i] > least * (s.to - s.from)).sort((a, b) => worth(b, s) - worth(a, s)); if (c.length) return [c[0].i]; } return []; });
    this.clear(); this.catchUp();
  }
  clear() { this.hits = []; this.calm = []; this.read = 0; }
  // hits: every note. calm: at most three in any one second, which is what may move or flash a thing
  catchUp() { for (; this.read < heard.length; this.read++) { const [p, t] = heard[this.read]; if (this.grid >= 0 ? p !== [-1, -1, -2, -3][this.grid] : !this.by[facts.sections.indexOf(sectionAt(beat(t)))]?.includes(p) && !this.stands?.(p, t)) continue;
    const h = this.hits, c = this.calm; if (t - (h.at(-1) ?? -9) < .03) continue; h.push(t); if (t - (c.at(-1) ?? -9) >= .24 && t - (c.at(-3) ?? -9) >= 1.02) c.push(t); } }
  level(t) { t = Math.min(t, stopped); const f = Math.floor(t * FPS), d = pieces.get(Math.floor(f / (FPS * PIECE))); if (!d || f < 0) return 0; const P = facts.parts.length, i = this.grid >= 0 ? facts.parts.findIndex(p => p.id === 'master') : this.by[facts.sections.indexOf(sectionAt(beat(t)))]?.[0]; if (i === undefined) return 0;
    if (i < 0) { let m = 0; for (let k = 0; k < P; k++) m = Math.max(m, d.soft[f % (FPS * PIECE) * P + k]); return m; } return d.soft[f % (FPS * PIECE) * P + i]; }
  red(t) { const f = Math.floor(Math.min(t, stopped) * FPS), d = pieces.get(Math.floor(f / (FPS * PIECE))), i = this.by[facts.sections.indexOf(sectionAt(beat(t)))]?.[0]; return d && f >= 0 && i !== undefined ? d.red[f % (FPS * PIECE) * facts.parts.length + i] : 0; }
  /** 1 shortly after a note, then falling. Rises within three pictures, so that nothing tears. */
  hit(t, fall = .2, list = this.calm) { const i = newest(list, t); let r = 0; for (let k = i; k > i - 3 && k >= 0; k--) { const s = t - list[k]; r = Math.max(r, (list[k] - (list[k - 1] ?? -9) < .4 ? .6 : 1) * ease((s + LEAD) / .055) * Math.exp(-Math.max(0, s - .045) / fall)); } return r; }
}
/** For a word that names nobody: its own instrument, and wherever that one rests for more than a bar somebody who plays there, bar by bar: the next ones of the word, else the busiest, else the beat. Known from the song's notes beforehand. */
class Follower extends Listener {
  constructor(roles) { super(roles[0]); this.roles = roles; this.plan(); this.clear(); this.catchUp(); }
  plan() {
    const P = facts.parts, own = [], Z = this.rests = []; facts.sections.forEach((s, i) => { const p = P[this.by[i]?.[0]]; if (p) for (const b of onsets(p)) if (b >= s.from - .1 && b < s.to - .1) own.push(b); }); own.sort((a, b) => a - b);
    const has = (p, a, b) => last(onsets(p), b - .01) - last(onsets(p), a - .01), alive = (p, a, b) => p && has(p, a, Math.min(a + 2, b)) && (b - a < 3 || has(p, a + 2, b));
    for (let i = 0; i <= own.length; i++) { const a = own[i - 1] ?? -2, z = own[i] ?? facts.beats, end = i < own.length ? z - .5 : z; if (z - Math.max(0, a) <= 4.1) continue;
      for (let c = a + 2; c < end - .4; c += 4) { const d = Math.min(c + 4, end), k = facts.sections.indexOf(sectionAt(c)), p = this.roles.slice(1).map(n => P[listen(n).by[k]?.[0]]).find(p => alive(p, c, d)) ?? P.filter(p => !p.of.length && alive(p, c, d)).sort((x, y) => Math.min(12, has(y, c, d)) - Math.min(12, has(x, c, d)))[0]; Z.push({ a: c, b: d, p: p?.i ?? -1 }); } }
    this.at = Z.map(z => z.a);
  }
  rest(b) { const z = this.rests?.[last(this.at, b + .002)]; return z && b < z.b - .002 ? z : null; }
  stands(p, t) { return this.rest(beat(t))?.p === p; }
  level(t) { const v = super.level(t), b = beat(Math.min(t, stopped)), z = this.rest(b); if (!z) return v; const w = (this.rest(z.a - .1) ? 1 : ease((b - z.a) / .4)) * (this.rest(z.b + .1) ? 1 : ease((z.b - b) / .4)); return v * (1 - w) + w * .8 * this.hit(t, .3); }
}
const onsets = p => p.on ??= p.n.filter(n => (n[3] ?? 100) > 0).map(n => n[0]).sort((a, b) => a - b);
const follow = roles => { if (GRID.includes(roles[0])) return listen(roles[0]); const n = '~' + roles; let l = listeners.get(n); if (!l) listeners.set(n, l = new Follower(roles)); return l; };
/* A word that is put on while music plays answers at once: its list of notes begins with this very moment. */
const since = (m, h) => { if (!m.born) return h; if (m.src !== h || m.got > h.length) { m.src = h; m.got = last(h, m.born + .24) + 1; m.mine = [m.born]; } for (; m.got < h.length && h[m.got] <= shownT + LEAD; m.got++) m.mine.push(h[m.got]); return m.mine; };
const pulse = (m, t) => m.born ? ease((t - m.born + LEAD) / .07) * Math.exp(-Math.max(0, t - m.born - .06) / .22) : 0, swell = (m, t, v) => m.born ? Math.max(v * ease((t - m.born) / .12), .8 * pulse(m, t)) : v;
/** What has really been on the screen counts, not what the song says: on a busy device pictures come late, and a late beginning stands nearer to the next one. More than `most` within a second are left out. */
let drawn = 0; // when the picture that is drawn now is shown, in milliseconds
function tooMany(m, h, most) { if (m.run === run && h <= m.upto) return false; m.run = run; m.upto = h; if (shownT - h > .4) return false; const S = m.saw ??= []; if (S.length >= most && drawn - S.at(-most) < 970) return true; S.push(drawn); while (S.length > most) S.shift(); return false; }
/** A quarter of what the eye sees at once (341 x 256 points) must never change in one moment, or a single hop would already be a flash. Where wide things stand close together their hops are smaller and they do not turn over, so that it stays below. */
function room() {
  const L = [], W = 341, H = 256, most = W * H / 4 * .9; for (const b of bodies.values()) if (b.up) { let a = 0; for (const m of b.moves) if (HITS.includes(m.word)) a += (m.word === 'words' ? MOVES.words.high.call(m, b) * .5 : m.word === 'jump' ? m.a * (m.tip ? 1 : .5) /* letters are half air */ : m.k ? b.box.width * Math.sin(m.k / 57.3) / 2 : b.box.height * .15) * b.gate.part; b.gate.room = 1; if (a) L.push({ g: b.gate, x: b.at0[0], y: b.at0[1], X: b.at0[0] + b.box.width, Y: b.at0[1] + b.box.height, a }); }
  if (L.length < 2000) for (const a of L) { const close = L.filter(b => b.y < a.Y + H && b.Y > a.y - H && b.x < a.X + W && b.X > a.x - W); for (const x of [a.x, a.X - W]) for (const y of [a.y - 20, a.Y - H]) { const inn = []; for (const b of close) { const w = Math.min(x + W, b.X) - Math.max(x, b.x), h = Math.min(y + H, b.Y) - Math.max(y, b.y); if (w > 0 && h > 0) inn.push([w, h, b]); }
    let r = 1; for (let i = 0; i < 12; i++) { const sum = inn.reduce((n, [w, h, b]) => n + w * Math.min(h, b.a * r), 0); if (sum <= most) break; r *= most / sum * .99; } for (const q of inn) q[2].g.room = Math.min(q[2].g.room, r); } }
}
/** Several movements on one thing, or on things inside each other, could flash more often together than each alone. So they share: two beginnings a second for all (one alone has three), together about the size of one hop, and what swells with the loudness swells a third as far. */
class Gate {
  constructor() { this.who = new Map; this.lists = new Map; this.at = []; this.read = new Map; this.said = []; this.turn = -1; this.part = this.room = 1; } // who: each listener, and how many movements use it
  join(l) { const n = this.who.get(l) ?? 0; this.who.set(l, n + 1); if (!n) { if (!this.lists.has(l)) this.lists.set(l, []); this.read.set(l, 0); this.anew(); } this.count(); }
  count() { this.crowded = this.who.size > 1; let n = 0; for (const x of this.who.values()) n += x; this.part = this.crowded ? Math.min(.7, 1.2 / n) : 1; } // part: how large each of them may be
  quit(l) { const n = this.who.get(l) ?? 0; if (n > 1) { this.who.set(l, n - 1); this.count(); return; } this.who.delete(l); this.count(); this.anew(); }
  get size() { return this.part * this.room * (this.hot ? .6 : 1); }
  /** Somebody came or left: what was decided ahead is decided again; what has been stays. */
  anew() { if (!this.at.length) return; const t = shownT; this.at = this.at.filter(x => x <= t); for (const l of this.who.keys()) { this.lists.set(l, this.lists.get(l).filter(x => x <= t)); this.read.set(l, last(l.calm, t) + 1); } }
  /** How many in one second, and how long a second is. Very large letters on a strong red flash soonest: each hop sweeps whole strokes past. So they hop less often, and not as far. */
  get hot() { return !!this.large && (this.red || [...bodies.values()].some(b => b.moves.some(m => m.word === 'ground' && m.look && [1, 2].some(i => redness(m.colour(i)) > 60)) && b.el.contains(this.large))); }
  get most() { return this.crowded || this.hot ? 2 : 3; }
  get span() { return this.hot ? 1.3 : 1.02; }
  /** A changed word, at once. It is two movements, the old word's way home and the new one's first, so the music's next one waits until the second is over. And a hop takes half a second to settle: what was changed up to a second and a half ago still counts. Gives how large it may be: small when there have been enough. */
  answer(t) { this.anew(); const n = this.at.filter(x => t - x < this.span).length + (count.ground >= 0 && grounds.some(g => Math.abs(g.at - t) < 1.02) ? 1 : 0); this.at.push(...Array(this.most).fill(t)); while (this.at.length > 9) this.at.shift(); this.said = this.said.filter(x => t - x < 1.5); const again = this.said.length, haste = this.said.filter(x => t - x < 1.05).length; this.said.push(t); this.turn++; return haste > 1 ? .1 : again || n + 2 > this.most ? .35 : 1; }
  list(l, t) { // decided about a second ahead, when it is known whether the ground changes too: it leaves room for one
    const now = [], { most, span, at } = this, changes = count.ground >= 0;
    for (const w of this.who.keys()) { let i = this.read.get(w); if (i > w.calm.length) i = 0; for (; i < w.calm.length && w.calm[i] < t + 1.1; i++) now.push([w.calm[i], w]); this.read.set(w, i); }
    now.sort((a, b) => a[0] - b[0]);
    for (const [h, w] of now) { const before = at.at(-1) ?? -9; if (h - before > .03) { if (at.filter(x => h - x < span).length + (changes && grounds.some(g => Math.abs(g.at - h) < 1.02) ? most - 1 : 0) >= most) continue; at.push(h); if (at.length > 9) at.shift(); } else if (h < before - .03) continue; this.lists.get(w).push(h); }
    for (const h of [...at]) if (h <= t + LEAD && tooMany(this, h, most)) { this.at = this.at.filter(x => x !== h); for (const [w, L] of this.lists) { const k = L.findIndex(x => x > h - .001 && x < h + .031); if (k >= 0) L.splice(k, 1); } }
    return this.lists.get(l) ?? l.calm;
  }
}
/** How many times the strong part has changed its colour by now: 0 before the first drop. */
const act = t => { let n = 0; for (const g of grounds) if (g.at <= t + LEAD && g.is) n++; return Math.max(0, n - 1); };
/** At a drop everything that jumps leaps and turns over once, one after the other; at the changes in between every second one does. */
function leap(t, nth) { const i = grounds.findLastIndex(g => g.at <= t); if (i < 0 || !grounds[i].is) return null; const g = grounds[i], first = !grounds[i - 1]?.is, u = (t - g.at - .06 - (nth % 6) * .07) / .75; return u > 0 && u < 1 && (first || (nth + i) % 2) ? { u } : null; }
/** Around such a leap the small hops rest: leap and hops in the same second would flash. */
function hush(t, nth) { const g = grounds.findLast(g => g.at <= t + .4), i = grounds.indexOf(g); return !g?.is || grounds[i - 1]?.is && !((nth + i) % 2) ? 1 : 1 - ease((t - g.at + .4) / .2) * (1 - ease((t - g.at - 1.5) / .3)); }
const HITS = ['jump', 'turn', 'words', 'string', 'apart'], gates = new Map;
/** For the page's own code: what one part tells, with the changes of the ground counted in. */
function ownGate(l) { let g = gates.get(l); if (!g) { gates.set(l, g = new Gate); g.join(l); g.at = owed.get(l.name) ?? []; owed.delete(l.name); } return g; }
function gateOf(el) { let top = el; for (let e = el; e; e = e.parentElement) if (bodies.get(e)?.moves.some(m => m.pose || m.letters)) top = e; let g = gates.get(top); if (!g) gates.set(top, g = new Gate); return g; }
const worth = (p, s) => { const d = s.heard[p.i] / (s.to - s.from); return Math.min(d, 3) - Math.max(0, d - 3) * .3; }; // busy, but not a rattle
const listen = name => { let l = listeners.get(name); if (!l) listeners.set(name, l = new Listener(name)); return l; };
function known(name) { const n = String(name), p = facts.parts.find(p => p.id === n) ?? facts.parts.find(p => p.id.toLowerCase() === n.toLowerCase()); if (p) return p.id; const k = SAME[n.toLowerCase()] ?? n.toLowerCase(); return KINDS[k] || GRID.includes(k) ? k : null; }

/* ---------------------------------------- colours */
const dot = document.createElement('canvas').getContext('2d', { willReadFrequently: true }), dyes = new Map; dot.canvas.width = dot.canvas.height = 1;
function rgba(c) { let v = dyes.get(c); if (!v) { dot.clearRect(0, 0, 1, 1); dot.fillStyle = '#000'; dot.fillStyle = c; dot.fillRect(0, 0, 1, 1); const d = dot.getImageData(0, 0, 1, 1).data; v = [d[0], d[1], d[2], d[3] / 255]; if (dyes.size > 500) dyes.clear(); dyes.set(c, v); } return v; }
const css = v => `rgb(${v[0] | 0} ${v[1] | 0} ${v[2] | 0})`, lin = v => (v /= 255) <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4, light = v => .2126 * lin(v[0]) + .7152 * lin(v[1]) + .0722 * lin(v[2]);
const over = (a, b) => [0, 1, 2].map(i => a[i] * a[3] + b[i] * (1 - a[3])).concat(1), contrast = (a, b) => { const x = light(over(a, b)), y = light(b); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); }, mix = (a, b, k) => [0, 1, 2].map(i => a[i] + (b[i] - a[i]) * k).concat(1);
const far = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);
const WHITE = [255, 255, 255, 1], BLACK = [0, 0, 0, 1];
function readable(c, on, need) { if (contrast(c, on) >= need) return c; const to = contrast(WHITE, on) > contrast(BLACK, on) ? WHITE : BLACK; for (let k = .15; k < 1; k += .15) { const m = mix(c, to, k); if (contrast(m, on) >= need) return m; } return to; }
const ground = el => { for (let e = el; e; e = e.parentElement) { const c = rgba(getComputedStyle(e).backgroundColor); if (c[3] > .5) return over(c, WHITE); } return WHITE; };
let taste = null; // the page's own colours: its ground, its strongest colour, its ink
function colours() {
  if (taste) return taste; const paper = ground(document.body), count = new Map, ink = over(rgba(getComputedStyle(document.body).color), paper);
  const vote = (c, w) => { const v = rgba(c); if (v[3] < .9) return; const hi = Math.max(v[0], v[1], v[2]), lo = Math.min(v[0], v[1], v[2]); if (hi < 60 || (hi - lo) / hi < .35 || contrast(v, paper) < 1.8) return; const k = css(v); count.set(k, (count.get(k) ?? 0) + w); };
  let n = 0; for (const e of document.body.querySelectorAll('*')) { if (++n > 1500) break; const s = getComputedStyle(e); vote(s.backgroundColor, 3); if (e.matches('a,button,h1,h2,h3,strong,em,svg')) vote(s.color, 1); }
  const strong = [...count].sort((a, b) => b[1] - a[1])[0]; return taste = { paper, ink: contrast(ink, paper) > 4 ? ink : [25, 25, 32, 1], strong: strong ? rgba(strong[0]) : [184, 20, 42, 1] };
}

/* ---------------------------------------- borrowing styles: every value is given back exactly as it was */
const lent = new Map, POSE = { translate: 1, rotate: 1, scale: 1 };
function set(el, prop, value) {
  let r = lent.get(el); if (!r) lent.set(el, r = { attr: el.getAttribute('style'), was: {}, now: {}, seen: {} });
  if (!(prop in r.was)) r.was[prop] = [el.style.getPropertyValue(prop), el.style.getPropertyPriority(prop)];
  if (r.now[prop] === value) return; if (prop in r.seen && theirs(el, r, prop)) r.was[prop] = [el.style.getPropertyValue(prop), el.style.getPropertyPriority(prop)];
  el.style.setProperty(prop, r.now[prop] = value, 'important'); if (!POSE[prop]) r.seen[prop] = el.style.getPropertyValue(prop);
}
/** A framework has written this style while we had it: then that is the value to give back. */
const theirs = (el, r, p) => p in r.seen && (el.style.getPropertyValue(p) !== r.seen[p] || !el.style.getPropertyPriority(p));
function give(el, ...props) {
  const r = lent.get(el); if (!r) return; for (const p of props.length ? props : Object.keys(r.was)) if (r.was[p]) { if (!theirs(el, r, p)) { const [v, i] = r.was[p]; if (v) el.style.setProperty(p, v, i); else el.style.removeProperty(p); } delete r.was[p]; delete r.now[p]; delete r.seen[p]; }
  if (Object.keys(r.was).length) return; lent.delete(el); if (r.attr === null) { if (!el.getAttribute('style')) el.removeAttribute('style'); } else { const t = document.createElement('i'); t.setAttribute('style', r.attr); if (t.style.cssText === el.style.cssText) el.setAttribute('style', r.attr); }
}
/** Gives everything back but what a button needs while it shows its other text. */
const HELD = ['box-sizing', 'width', 'height', 'text-align', 'white-space', 'justify-content', 'font-size'];
function bring(el) { const keep = bodies.get(el)?.said ? HELD : bodies.get(el.parentElement)?.said ? ['display'] : null, p = Object.keys(lent.get(el)?.was ?? {}).filter(p => !keep?.includes(p)); if (p.length) give(el, ...p); }
/** Puts a layer of ours into an element, over its content or behind it, unless that would move anything. */
function layer(el, behind = false) {
  const v = document.createElement('phyzome-layer'); v.setAttribute('data-phyzome-layer', ''); v.setAttribute('aria-hidden', 'true');
  v.style.cssText = `position:absolute;display:block;pointer-events:none;user-select:none;-webkit-user-select:none;margin:0;padding:0;border:0;background:none;transform:none;transition:none;animation:none;opacity:1;max-width:none;float:none;text-transform:none;text-indent:0;text-align:left;${behind ? 'z-index:-1;inset:0;overflow:clip;border-radius:inherit' : 'z-index:1;left:0;top:0;width:0;height:0'}`;
  const s = getComputedStyle(el); if (s.position === 'static') set(el, 'position', 'relative'); if (behind) set(el, 'isolation', 'isolate');
  const h = el.offsetHeight, end = el.lastElementChild, y = end?.getBoundingClientRect().bottom, same = () => el.offsetHeight === h && (!end || Math.abs(end.getBoundingClientRect().bottom - y) < .5);
  v.attachShadow({ mode: 'open' }); el.append(v); if (same()) return v; el.prepend(v); if (same()) return v; v.remove(); tell(`<${el.localName}> has styles for its first or last child that a layer would disturb, so a part of its movement is left out`); return null;
}

/* ---------------------------------------- the words on an element: data-dance for every song, data-dance-NAME for the song NAME.json alone */
let playing = null, home = true; const sung = new Set; // playing: the name of the song that plays. home: it is the page's own
const plain = n => n.normalize('NFC').toLowerCase().replace(/[^\p{L}\p{N}]+/gu, '-').replace(/^-|-$/g, ''); // the one rule for names: small letters, and whatever is neither letter nor digit is a hyphen
const nameOf = u => { if (typeof u !== 'string') return null; let p = new URL(u, document.baseURI).pathname.split('/').pop(); try { p = decodeURIComponent(p); } catch {} return plain(p.replace(/\.[^.]*$/, '')) || null; };
const songs = () => [ME, ...document.querySelectorAll('[data-song]')].map(e => e?.dataset.song).filter(Boolean), homeURL = () => { const u = ME?.dataset.song ?? all(root).find(e => e.dataset.song && playsIn(e))?.dataset.song; return u ? new URL(u, document.baseURI).href : null; };
/** All words (or shapes) of an element: [the song's name or null for every song, the value, the attribute]. */
const wordsOn = (e, kind = 'dance') => { const o = []; for (const a of e.attributes) { const n = a.name.toLowerCase(), k = 'data-' + kind; if (n === k) o.push([null, a.value, a.name]); else if (n.startsWith(k + '-') && plain(n.slice(k.length + 1))) o.push([plain(n.slice(k.length + 1)), a.value, a.name]); } return o; };
const marked = e => wordsOn(e).length > 0, has = (v, w) => v.split(',').some(x => x.trim().split(/\s+/)[0].toLowerCase() === w), playsIn = e => wordsOn(e).some(w => has(w[1], 'play')), still = v => /^(none|false)?$/i.test(v.trim());
/** What holds now: the word of the song that plays (at rest: of the page's own song), else the one for every song. */
const inForce = (e, kind) => { const W = wordsOn(e, kind); if (!W.length) return null; if (W.length === 1 && W[0][0] === null) return W[0]; const n = moving ? playing : nameOf(homeURL()); return W.find(w => w[0] && w[0] === n) ?? W.find(w => w[0] === null) ?? [null, 'none', W[0][2]]; };
const wordFor = e => { const w = inForce(e, 'dance'); return w && { at: w[2], word: w[1] === 'true' ? (w[0] ? 'none' : '') : still(w[1]) && (w[0] || w[1].trim()) ? 'none' : w[1] }; }, shapeFor = e => { const w = inForce(e, 'shape'); return w && !still(w[1]) ? w[1] : null; };
const sign = e => { const w = wordFor(e); return JSON.stringify([w?.word, shapeFor(e), playsIn(e), wordsOn(e).find(w => has(w[1], 'flower'))?.[1]]); };
/** A name that fits no song is said, but only where it is a mistake for sure: a page whose own code may start more songs hears only of names that are nearly right. */
function misnamed() {
  const N = new Set([...songs(), ...sung].map(nameOf).filter(Boolean)); if (!N.size) return; const own = [...document.scripts].some(s => s !== ME && !/phyzome[^/]*\.js/.test(s.src) && (s.src || s.type === 'module' || s.text.includes('phyzome'))) || document.evaluate('boolean(//@*[starts-with(name(),"on") and contains(.,"phyzome")])', document, null, 3, null).booleanValue;
  const bare = n => n.replace(/(^|-)[^-]{1,2}(?=-|$)/g, '').replace(/\d+/g, ''), off = (a, b) => { const D = [[...Array(b.length + 1).keys()]]; for (let i = 1; i <= a.length; i++) { D[i] = [i]; for (let j = 1; j <= b.length; j++) { D[i][j] = Math.min(D[i - 1][j] + 1, D[i][j - 1] + 1, D[i - 1][j - 1] + (a[i - 1] !== b[j - 1])); if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) D[i][j] = Math.min(D[i][j], D[i - 2][j - 2] + 1); } } return D[a.length][b.length]; };
  for (const e of all(root)) for (const kind of ['dance', 'shape']) for (const [n, , a] of wordsOn(e, kind)) { if (!n || N.has(n)) continue; const near = [...N].find(x => n === x + '-json' || n.endsWith('-' + x) && [...songs(), ...sung].some(u => typeof u === 'string' && plain(new URL(u, document.baseURI).pathname.replace(/\.[^./]*$/, '')).endsWith(n)) || bare(n) !== bare(x) && off(n, x) <= Math.min(2, x.length / 3)); if (near || !own) tell(`${a}: no song on this page has this name. ${near ? `Do you mean data-${kind}-${near}` : `There is ${[...N].map(x => `data-${kind}-${x}`).join(', ')}`}?`); }
}

/* ---------------------------------------- one element that dances */
const bodies = new Map, given = new Map; let count = {}; // given: words that `show` gives to what is in it
class Body {
  constructor(el) { this.el = el; this.moves = []; this.plays = false; this.seen = false; this.up = false; for (const [, v] of wordsOn(el, 'shape')) if (!still(v)) form(v); this.wear(); }
  /** Reads what holds for it now. */
  wear() { const el = this.el, w = wordFor(el); this.sign = sign(el); this.word = w?.word ?? null; this.at = w?.at ?? 'data-dance'; this.shaped = shapeFor(el); this.plays = playsIn(el); this.show = false; this.read(this.word ?? given.get(el)); }
  read(words) {
    const lie = !has(words, 'flower') && wordsOn(this.el).flatMap(w => w[1].split(',')).find(x => has(x, 'flower')); // a flower that belongs to another song stands still in this one, for its place on the page must not close
    if (words !== 'none') for (const bit of (words.trim() || 'jump').split(',')) {
      const w = bit.trim().split(/\s+/).filter(Boolean); if (!w.length) continue; let word = w[0].toLowerCase(), rest = w.slice(1);
      if (!WORDS[word]) { if (/^(jumps?|hop|bounce)$/.test(word)) word = 'jump'; else if (word in KINDS || word in SAME) { rest = w; word = 'jump'; } else { tell(`${this.at}="${this.word}": there is no word "${w[0]}". The words are: ${Object.keys(WORDS).join(', ')}`); continue; } }
      if (word === 'play') { this.plays = true; if (!rest.length) continue; tell(`"play" takes no other words; put a comma between two words: data-dance="play, ${rest.join(' ')}"`); continue; }
      const m = { word, name: null, size: 1, dyes: [], who: null, nth: this.turn(word === 'show' ? 'ground' : word) };
      let dyes = m.dyes; const petal = []; for (const r of rest) { const q = r.toLowerCase(); if (word === 'show' && q === 'flower') dyes = petal; else if (q === 'rings') m.ringed = true; else if (q === 'big') m.size = 1.7; else if (q === 'little' || q === 'small') m.size = .5; else if (/^#[0-9a-f]{3,8}$/i.test(r)) dyes.push(rgba(r)); else if (WORDS[q] && !KINDS[q]) tell(`${this.at}="${this.word}": put a comma between two movements`); else m.name = r; }
      const grown = word === 'flower' && this.moves.find(x => x.bloom); if (grown) { grown.dyes = m.dyes; if (m.name) grown.name = m.name; continue; }
      if (word === 'show') { m.word = 'ground'; m.ringed = this.show = true; this.moves.push(Object.assign(m, MOVES.ground), Object.assign({ word: 'flower', name: m.name, size: m.size, dyes: petal, bloom: true, who: null, nth: this.turn('flower') }, MOVES.bloom)); m.name = null; continue; }
      this.moves.push(Object.assign(m, MOVES[word]));
    }
    if (lie) { const m = Object.assign({ word: 'flower', idle: true, name: null, size: 1, dyes: [], who: null, nth: this.turn('flower') }, MOVES.flower); for (const r of lie.trim().split(/\s+/).slice(1)) if (/^#[0-9a-f]{3,8}$/i.test(r)) m.dyes.push(rgba(r)); else if (known(r)) m.name = r; this.moves.push(m); }
    for (const m of this.moves) m.adopt?.(this);
  }
  /** The first free place among those with the same word: so a page that is left and opened again listens as before. */
  turn(word) { count[word] = 0; const used = new Set; for (const b of [...bodies.values(), this]) for (const m of b.moves) if (m.word === word) used.add(m.nth); let n = 0; while (used.has(n)) n++; return n; }
  hears(m) { if (m.who) return m.who; let n = m.name && known(m.name); if (m.name && !n) tell(`"${m.name}" is no part of this song. Its parts: ${facts.parts.map(p => p.id).join(', ')}. Always there: ${Object.keys(KINDS).join(', ')}, all, beat, bar, drop`); const W = WORDS[m.word], k = m.nth % W.length; return m.who = n ? listen(n) : follow([...W.slice(k), ...W.slice(0, k)]); }
  pose() { return this.p ??= { x: 0, y: 0, r: 0, sx: 1, sy: 1 }; }
  // up: before anything moves everything is measured, then everything is changed
  measure() { const e = this.el, s = getComputedStyle(e); this.inline = s.display === 'inline' && !(e instanceof SVGElement) && !/^(img|video|canvas|iframe|input|button|object)$/.test(e.localName); this.fs = parseFloat(s.fontSize) || 16; this.box = e.getBoundingClientRect(); this.at0 = [this.box.left + scrollX, this.box.top + scrollY]; this.size = [e.offsetWidth ?? this.box.width, e.offsetHeight ?? this.box.height]; this.smooth = s.transitionDuration.split(',').some(x => parseFloat(x) > 0); this.bare = s.transform === 'none'; this.align = s.textAlign; this.gaps = gaps(e, this.box); this.gate = gateOf(e); if (this.fs >= 150 && e.textContent.trim()) { this.gate.large = e; this.gate.red = redness(ground(e)) > 60; } else if (this.gate.large === e) this.gate.large = null; for (const m of this.moves) { this.hears(m); if (HITS.includes(m.word)) this.gate.join(m.who); m.measure?.(this, s); }
    this.reply();
    const c = this.past; if (this.inline && this.moves.some(m => m.pose) || this.moves.some(m => m.letters) || c?.L) this.spell(s); if (c?.L && this.text) for (const l of this.text) { const x = l.left - this.box.left, y = l.top - this.box.top, m = x + l.width / 2; l.o = c.L.find(o => Math.abs(o.top - y) < l.height / 2 && (m >= o.left && m <= o.left + o.width || o.left + o.width / 2 >= x && o.left + o.width / 2 <= x + l.width)); } }
  /** A word that is new while music plays answers now, once. */
  reply() { if (this.born && this.soft === undefined) { this.soft = this.moves.some(m => m.pose || m.letters || m.word === 'glow') ? this.gate.answer(this.born) : 1; this.first = this.gate.turn; for (const m of this.moves) m.born = this.born; } }
  /** The letters were only needed to lead a movement back: the real text shows again. */
  whole() { this.ink?.remove(); this.ink = this.text = null; twins.delete(this); give(this.el, '-webkit-text-fill-color', 'text-shadow'); for (const h of this.hid ?? []) give(h, '-webkit-text-fill-color'); this.hid = null; }
  /** What the word before has moved, so that the next one can lead it back instead of letting it jump. */
  parting() { const b = this.box, L = this.text?.some(l => Math.abs(l.x) + Math.abs(l.y) + Math.abs(l.r) > .3) ? this.text.map(l => ({ left: l.left - b.left, top: l.top - b.top, width: l.width, x: l.x, y: l.y, r: l.r })) : null; return { at: shownT, seen: this.seen, L, each: this.moves.some(m => m.letters === 'each' || m.letters === 'string') || this.past?.each, q: this.p && !this.inline ? { ...this.p } : null }; }
  change() { this.up = true; this.p = null; if (this.smooth) set(this.el, 'transition', 'none'); if (this.text) this.cut(); for (const m of this.moves) m.change?.(this); }
  draw(t, lit) {
    const p = this.p; if (p) { p.x = p.y = p.r = 0; p.sx = p.sy = 1; } if (this.text) for (const l of this.text) { l.x = l.y = l.r = 0; l.sx = l.sy = 1; }
    const low = this.born && this.soft < 1 ? this.soft + (1 - this.soft) * ease((t - this.born - .7) / .4) : 1; for (const m of this.moves) m.draw?.(this, t, lit * low); if (this.moves.at(-1)?.ghost && grounds[0] && t > grounds[0].at + .8) { this.moves.pop().down(this); stale = true; } const c = this.past;
    if (c) { const w = 1 - ease((t - c.at) / .2), q = c.q; if (w <= 0) { this.past = null; if (this.text && !this.moves.some(m => m.letters || m.pose && this.inline)) this.whole(); } else { if (q) { const p = this.pose(); p.x += q.x * w; p.y += q.y * w; p.r += q.r * w; p.sx *= 1 + (q.sx - 1) * w; p.sy *= 1 + (q.sy - 1) * w; } if (this.text) for (const l of this.text) if (l.o) { l.x += l.o.x * w; l.y += l.o.y * w; l.r += l.o.r * w; } } }
    const q = this.p;
    if (q && this.inline && this.text) { for (const l of this.text) { l.x += q.x; l.y += q.y; l.r += q.r; l.sx *= q.sx; l.sy *= q.sy; } } else if (q) pose(this.el, q);
    if (this.text) this.place();
  }
  down() { if (!this.up) return; this.up = false; for (const m of this.moves) { m.down?.(this); if (HITS.includes(m.word)) this.gate.quit(m.who); } this.ink?.remove(); this.ink = this.text = null; for (const p of ['translate', 'rotate', 'scale']) give(this.el, p); bring(this.el); this.p = null; if (moving) for (const b of bodies.values()) if (b.up && b.el.contains(this.el)) for (const m of b.moves) for (const p of m.pieces ?? []) if (p.c && this.el.contains(p.e)) { p.c = -1; p.L = null; } }
  /** `show` on a section: its headline and its picture move too, unless they have a word of their own. */
  company() { const E = this.el, free = e => { if (!e || e.closest('[data-phyzome-layer]') || all(e).length || bodies.has(e)) return false; let p = e.parentElement; while (p && !marked(p)) p = p.parentElement; return p === E; }; this.with = (this.with ?? []).filter(e => e.isConnected && given.has(e)); const has = q => this.with.some(e => e.matches(q)), inn = [];
    const h = !has('h1,h2') && [...E.querySelectorAll('h1,h2')].find(free), pic = !has('img,svg,picture,video') && [...E.querySelectorAll('img,svg,picture,video')].find(e => free(e) && !e.closest('a,button') && e.getBoundingClientRect().width > 140); if (h) { given.set(h, 'words beat big'); inn.push(h); } if (pic) { given.set(pic, 'sway'); inn.push(pic); } this.with.push(...inn); inn.forEach(adopt); }
  leave() { for (const e of this.with ?? []) { given.delete(e); release(e); } this.down(); for (const m of this.moves) m.leave?.(this); if (this.plays) { uncover(this); for (const [k, v] of Object.entries(this.had ?? {})) v === null ? this.el.removeAttribute(k) : this.el.setAttribute(k, v); this.had = null; if (button === this.el) button = null; } sight.unobserve(this.el); sizes.unobserve(this.el); }

  /* letters. The real text stays where it is, untouched, selectable and readable, only without colour; over it lie letters of ours, each measured to be exactly where its twin is */
  spell(s) {
    this.text = null; if (s.webkitBackgroundClip === 'text' || s.backgroundClip === 'text') { tell('text filled with a picture or gradient cannot come apart; it stays whole'); return; }
    const walk = document.createTreeWalker(this.el, NodeFilter.SHOW_TEXT), r = document.createRange(), L = []; let w = -1, open = false, row = -1, y = -1e9, host = null, hs; const whole = this.el.textContent.length > 420 || !this.moves.some(m => m.letters && m.letters !== 'words') && !this.past?.each;
    for (let n; n = walk.nextNode();) {
      const h = n.parentElement; if (h.closest('[data-phyzome-layer],script,style')) continue; if (h !== host) { host = h; hs = getComputedStyle(h); } if (hs.visibility !== 'visible') continue; const joined = /[\u0590-\u08ff\u0900-\u0dff\u0e00-\u0fff\u1000-\u109f\u1780-\u17ff]/.test(n.data);
      const bits = whole || joined ? (n.data.match(/\s+|\S+/g) ?? []) : [...(window.Intl?.Segmenter ? Array.from(new Intl.Segmenter().segment(n.data), x => x.segment) : n.data)]; let i = 0;
      for (const c of bits) { r.setStart(n, i); r.setEnd(n, i += c.length); if (!c.trim()) { open = false; continue; } const all = r.getClientRects(), b = all[all.length - 1]; if (!b || !b.width) continue; if (all.length > 1 && whole) { /* a word broken over two lines keeps its last place */ }
        if (!open) { w++; } if (b.top - y > this.fs * .5 || b.top < y - this.fs * 2) { row++; y = b.top; } let t = c; if (hs.textTransform === 'uppercase') t = c.toUpperCase(); else if (hs.textTransform === 'lowercase') t = c.toLowerCase(); else if (hs.textTransform === 'capitalize' && !open) t = c[0].toUpperCase() + c.slice(1); open = true;
        L.push({ c: t, h, left: b.left, top: b.top, width: b.width, height: b.height, w, n: L.length, row, x: 0, y: 0, r: 0, sx: 1, sy: 1, own: h === this.el ? null : { 'font-family': hs.fontFamily, 'font-size': hs.fontSize, 'font-weight': hs.fontWeight, 'font-style': hs.fontStyle, 'letter-spacing': hs.letterSpacing, color: hs.color } }); }
    }
    if (L.length) { this.text = L; L.words = w + 1; L.rows = []; for (const l of L) { const q = L.rows[l.row] ??= [1e9, -1e9]; q[0] = Math.min(q[0], l.left); q[1] = Math.max(q[1], l.left + l.width); } }
  }
  cut() {
    const v = this.ink = layer(this.el); if (!v) { this.text = null; return; } const o = v.getBoundingClientRect();
    for (const l of this.text) { const s = l.e = document.createElement('span'); s.textContent = l.c; s.style.cssText = `position:absolute;display:block;white-space:pre;-webkit-text-fill-color:currentcolor;left:${(l.left - o.left).toFixed(3)}px;top:${(l.top - o.top).toFixed(3)}px;line-height:${l.height}px;transform-origin:${(l.width / 2).toFixed(2)}px 80%;`; if (l.own) for (const k in l.own) s.style.setProperty(k, l.own[k]); v.shadowRoot.append(s); }
    if (getComputedStyle(this.el).textShadow !== 'none') { v.style.textShadow = getComputedStyle(this.el).textShadow; set(this.el, 'text-shadow', 'none'); }
    set(this.el, '-webkit-text-fill-color', 'transparent'); for (const h of new Set(this.text.map(l => l.h))) if (h !== this.el && getComputedStyle(h).webkitTextFillColor !== 'rgba(0, 0, 0, 0)') { set(h, '-webkit-text-fill-color', 'transparent'); (this.hid ??= []).push(h); }
    twins.set(this, this.text);
  }
  place() { for (const l of this.text) { const s = `translate(${l.x.toFixed(2)}px,${l.y.toFixed(2)}px) rotate(${l.r.toFixed(2)}deg) scale(${l.sx.toFixed(3)},${l.sy.toFixed(3)})`; if (l.s !== s) l.e.style.transform = l.s = s; } }
}
const twins = new Map;
/** Colours an element's text, and the letters of ours that stand for it. */
function dye(el, c) { if (c === null) give(el, 'color'); else set(el, 'color', c); for (const [b, L] of twins) if (b.text === L && b.el.contains(el)) for (const l of L) if (l.own && el.contains(l.h)) l.e.style.color = c === null || l.h !== el ? getComputedStyle(l.h).color : c; }
function pose(el, q) { set(el, 'translate', `${q.x.toFixed(2)}px ${q.y.toFixed(2)}px`); if (q.r || lent.get(el)?.now.rotate) set(el, 'rotate', `${q.r.toFixed(2)}deg`); if (q.sx !== 1 || q.sy !== 1 || lent.get(el)?.now.scale) set(el, 'scale', `${q.sx.toFixed(4)} ${q.sy.toFixed(4)}`); }
/** How far it is to the next thing on each side. Nothing moves further than half of that sideways, or into its neighbour. */
function gaps(el, r) {
  const g = { u: 999, d: 999, l: Math.max(0, r.left), r: Math.max(0, root.clientWidth - r.right) }; let e = el;
  for (let k = 0; k < 4 && e && e !== document.body; k++, e = e.parentElement) { const all = e.parentElement?.children ?? []; if (all.length > 60) continue; for (const s of all) { if (s === e || s.hasAttribute('data-phyzome-layer')) continue; const q = s.getBoundingClientRect(); if (!q.width || !q.height) continue; const side = q.left < r.right - 1 && q.right > r.left + 1, level = q.top < r.bottom - 1 && q.bottom > r.top + 1;
    if (side && !level) { const wide = q.width > root.clientWidth * .6 && getComputedStyle(s), rim = x => wide ? Math.min(80, parseFloat(wide['padding' + x]) || 0) : 0; if (q.bottom <= r.top + 1) g.u = Math.min(g.u, Math.max(0, r.top - q.bottom + rim('Bottom'))); else g.d = Math.min(g.d, Math.max(0, q.top - r.bottom + rim('Top'))); } if (level && !side) { if (q.right <= r.left + 1) g.l = Math.min(g.l, Math.max(0, r.left - q.right) / 2); else g.r = Math.min(g.r, Math.max(0, q.left - r.right) / 2); } } }
  return g;
}

/* ---------------------------------------- the movements. t: seconds since the press; lit: 1 while it plays, 0 at rest. The same moment always gives the same picture */
const MOVES = {
  jump: { pose: true,
    measure(b, s) { const h = b.box.height, type = b.el.textContent.trim() && rgba(s.backgroundColor)[3] < .1 && s.backgroundImage === 'none' && !parseFloat(s.borderTopWidth) && !b.el.querySelector('img,svg,picture,video'), a = (type ? clamp(Math.max(h * .13, b.fs * .3), 6, Math.max(24, b.fs * .17)) : clamp(Math.max(h * .16, b.fs * .4), 8, 40)) * this.size; /* large type hops lower than a card: its strokes would flash */ this.a = Math.min(a, Math.max(6, b.gaps.u * .62 + b.fs * .08)); this.leaps = !type && this.size >= 1; this.flat = b.box.width > 110 && (/^(img|svg|picture|video|canvas)$/.test(b.el.localName) || !!b.el.querySelector('img,svg,picture,video') || b.el.textContent.trim() && Math.min(b.box.width, 341) * Math.min(h, 256) > 21824); /* a large picture or a large card with text does not turn over, it tilts: all its lines would sweep past twice */ this.high = Math.min(70, Math.max(12, b.gaps.u * .85)); this.w = Math.min(this.a * .5, b.gaps.l, b.gaps.r); this.tip = type ? 0 : Math.min(3, 57.3 * 7 / Math.max(b.box.width / 2, 20)) * this.size; },
    draw(b, t, lit) { const p = b.pose(), c = since(this, b.gate.list(this.who, t)), j = newest(c, t), side = (j + this.nth) % 2 ? 1 : -1, up = this.leaps ? leap(t, this.nth) : null, k = this.who.hit(t, .2, c) * lit * b.gate.size * (this.leaps ? hush(t, this.nth) : 1), way = this.tip && j >= 0 ? act(c[j]) % 3 : 0; // every eight bars another manner: up, thrown sideways, stretched
      p.y -= this.a * k * (way === 1 ? .7 : 1); p.r += this.tip * k * side * (way === 1 ? 2 : 1); if (way === 1) p.x += this.w * k * side; if (way === 2) { p.sx *= 1 - .05 * k; p.sy *= 1 + .06 * k; }
      if (up) { p.y -= this.high * b.gate.room * 4 * up.u * (1 - up.u) * lit; if (this.flat || b.gate.room < 1) p.r += this.tip * 3 * (act(t) % 2 ? 1 : -1) * Math.sin(Math.PI * up.u) * lit; else { p.sx *= 1 - (1 - Math.max(.05, Math.abs(Math.cos(Math.PI * ease(up.u))))) * lit; p.r += this.tip * 2 * Math.sin(2 * Math.PI * up.u) * lit; } } } },
  grow: { pose: true,
    measure(b, s) { const w = b.box.width || 1, h = b.box.height || 1, text = b.el.textContent.trim() && b.align !== 'center' && b.bare && !/^(flex|grid|inline)/.test(s.display) && rgba(s.backgroundColor)[3] < .1; this.left = text ? (b.align === 'right' || b.align === 'end' ? '100% 60%' : '0% 60%') : null; let right = b.gaps.r, wide = w; if (text) { const r = document.createRange(); r.selectNodeContents(b.el); wide = r.getBoundingClientRect().width || w; right = root.clientWidth - 8 - (b.box.left + wide); if (b.inline) right = Math.min(right, b.gaps.r * 1.4); }
      this.k = Math.max(.012, Math.min(.18 * this.size, text ? right / wide : 2 * Math.min(b.gaps.l, right) / w, 2 * (Math.min(b.gaps.u, b.gaps.d) + 5) / h, 64 * this.size / Math.max(w, h)));
      if (b.el.textContent.trim() && rgba(s.backgroundColor)[3] < .1 && Math.min(wide, 341) * Math.min(h, 256) > 40000) this.k = Math.min(this.k, b.fs * .2 / wide); }, // very large letters grow less: at the far end whole strokes would sweep past
    change(b) { if (this.left && !b.inline) set(b.el, 'transform-origin', this.left); },
    draw(b, t, lit) { const p = b.pose(), k = 1 + this.k * swell(this, t, this.who.level(Math.max(0, t - .004))) * lit * (b.gate.crowded ? .3 : 1); p.sx *= k; p.sy *= k; } },
  sway: { pose: true,
    measure(b) { const w = b.box.width || 1, h = b.box.height || 1; this.a = Math.min(8 * this.size, 57.3 * (Math.min(b.gaps.u, b.gaps.d, 40) + 6) / (w / 2), 57.3 * (Math.min(b.gaps.l, b.gaps.r, 40) + 6) / (h / 2)); },
    draw(b, t, lit) { const turn = Math.sin((from + t * facts.bpm / 60) * Math.PI / 4 + this.nth * 1.3); b.pose().r += turn * this.a * (.65 + .35 * this.who.level(t)) * lit * ease((t - (this.born ?? 0)) / 1.2) + (turn < 0 ? -.7 : .7) * this.a * pulse(this, t) * lit; } },
  turn: { pose: true,
    measure(b, s) { const q = b.box.width / (b.box.height || 1); this.round = q > .8 && q < 1.25 && !/\S{3}/.test(b.el.textContent); this.k = this.round ? 0 : Math.min(10, 57.3 * (Math.min(b.gaps.u, b.gaps.d, 30) + 5) / (b.box.width / 2 || 1)) * this.size; },
    change(b) { if (b.el instanceof SVGElement && b.el.ownerSVGElement && b.bare && !b.el.hasAttribute('transform')) { set(b.el, 'transform-box', 'fill-box'); set(b.el, 'transform-origin', 'center'); } },
    draw(b, t, lit) { const c = since(this, b.gate.list(this.who, t)), i = newest(c, t); if (i < 0) return; const e = ease((t - c[i] + LEAD) / .16); if (this.round) { let a = (i + e) * 30 * (this.size < 1 ? .5 : this.size > 1 ? 1.5 : 1); a = ((a + 180) % 360 + 360) % 360 - 180; if (stopped < Infinity) a *= lit; b.pose().r += a; } else { const s = i % 2 ? 1 : -1; b.pose().r += this.k * b.gate.size * s * (2 * e - 1) * lit * (i ? 1 : e); } } },
  glow: {
    measure(b, s) { const bg = rgba(s.backgroundColor), on = ground(b.el), T = colours(); this.boxed = bg[3] > .1 || /^(img|video|canvas|button|input|iframe)$/.test(b.el.localName) || parseFloat(s.borderTopWidth) > 0 && b.el.localName !== 'hr'; const around = b.el.parentElement ? ground(b.el.parentElement) : on;
      this.c = this.dyes[0] ?? (far(T.strong, this.boxed ? around : on) > 60 ? T.strong : T.ink); this.on = on; this.own = over(rgba(s.color), on); if (!this.boxed) { this.c = readable(this.c, on, b.fs >= 24 ? 3 : 4.5); if (far(this.c, this.own) < 60) this.c = readable(mix(this.own, T.paper, .5), on, b.fs >= 24 ? 3 : 4.5); } this.shadow = s.boxShadow === 'none' ? '' : s.boxShadow + ', '; this.last = -1; },
    draw(b, t, lit) { const k = Math.round(swell(this, t, this.who.level(t)) * lit * (b.gate.crowded ? .3 : 1) * 40) / 40; if (k === this.last) return; this.last = k; const r = Math.min(46, 12 + Math.min(b.box.width, b.box.height) * .3) * this.size; if (this.boxed) set(b.el, 'box-shadow', `${this.shadow}0 0 ${r.toFixed(0)}px ${(r * .22).toFixed(0)}px rgb(${this.c[0] | 0} ${this.c[1] | 0} ${this.c[2] | 0} / ${(k * .85).toFixed(3)})`); else if (!inGround(b.el)) { if (this.lamp) { give(b.el, 'text-shadow'); this.lamp = false; } dye(b.el, css(mix(this.own, this.c, k))); } else { this.lamp = true; set(b.el, 'text-shadow', `0 0 min(.45em, 20px) color-mix(in srgb, currentColor ${(k * 80).toFixed(0)}%, transparent)`); } } }, // on a changed ground the text keeps the colour that can be read there, and shines in it
  words: { letters: 'words', high(b) { return Math.min(b.fs * .26 * this.size, 36, Math.max(10, b.gaps.u + b.fs * .12)); },
    draw(b, t, lit) { const L = b.text; if (!L) return; const h = since(this, b.gate.crowded ? b.gate.list(this.who, t) : this.who.hits), n = L.words; // each note hands the jump on to the next word; a fast rattle hands it on at most eight times a second
      const i = newest(this.go(h, n), t); const up = []; for (let k = i, w; k >= 0 && t - this.turns[k] < 1; k--) up[w = act(this.turns[k]) % 2 ? n - 1 - (k + (b.first ?? 0)) % n : (k + (b.first ?? 0)) % n] = Math.max(up[w] ?? 0, ease((t - this.turns[k] + LEAD) / .06) * Math.exp(-Math.max(0, t - this.turns[k] - .05) / .2)); const a = this.high(b); const g = grounds.findLast(x => x.at <= t + .3), still = g && count.ground >= 0 ? .3 + .7 * ease((t - g.at - .7) / .3) : 1; for (const l of L) { const k = (up[l.w] ?? 0) * lit * still * b.gate.size; /* while the ground changes the words nearly rest: both at once would flash */ l.y -= k * a * (l.row ? .55 : 1) * Math.min(1, l.height / b.fs); l.r += k * (l.w % 2 ? 3 : -3); } },
    go(h, n) { if (this.of !== h) { this.of = h; this.turns = []; this.n = 0; } for (; this.n < h.length && h[this.n] <= shownT + LEAD; this.n++) if (h[this.n] - (this.turns.at(-1) ?? -9) >= Math.max(.12, .34 / n, this.born && h[this.n] < this.born + 1.1 ? .55 / n : 0) && !tooMany(this, h[this.n], 3 * n)) this.turns.push(h[this.n]); return this.turns; } },
  apart: { letters: 'each', // clearly apart on a note, then clearly together again
    draw(b, t, lit) { const L = b.text; if (!L) return; const h = this.opens(since(this, b.gate.list(this.who, t))), i = newest(h, t); if (i < 0) return; const s = t - h[i] + LEAD, e = ease(s / .1) * (1 - ease((s - .36) / .4)) * lit; if (e <= 0) return; const one = L.rows.length < 2;
      for (const l of L) { const q = L.rows[l.row], mid = (q[0] + q[1]) / 2, f = Math.min(b.fs, l.height), up = (l.n % 2 ? 1 : -1) * (.6 + .4 * rnd(l.n + 7)), room = l.left < mid ? Math.min(q[0] - 6, b.gaps.l + 30) : Math.min(root.clientWidth - 6 - q[1], b.gaps.r + b.box.right - q[1]), half = (q[1] - q[0]) / 2 || 1, side = (l.left + l.width / 2 - mid) / half;
        l.x += side * clamp(half * .13 * this.size, 0, Math.max(0, room)) * e; l.y += up * f * (one ? .3 : .16) * Math.min(1.4, this.size) * e; l.r += (rnd(l.n + 40) - .5) * 48 * Math.min(1.4, this.size) * e; } },
    opens(h) { if (this.of !== h || this.n > h.length) { this.of = h; this.turns = []; this.n = 0; } const every = Math.max(1.6, 236 / facts.bpm); for (; this.n < h.length; this.n++) if (h[this.n] - (this.turns.at(-1) ?? -9) >= (this.born && this.turns.length === 1 ? every * .6 : every)) this.turns.push(h[this.n]); return this.turns; } },
  string: { letters: 'string',
    measure(b, s) { this.gate = b.gate; this.m = 1 + this.nth % 3; const line = x => parseFloat(s['border' + x + 'Width']) > 0 && s['border' + x + 'Style'] !== 'none' && rgba(s['border' + x + 'Color'])[3] > .05; const hr = b.el.localName === 'hr' || !b.el.textContent.trim() && b.box.height <= 8; this.edge = line('Top') ? 'Top' : line('Bottom') ? 'Bottom' : hr ? 'fill' : null; this.letters = this.edge ? null : 'string'; const e = this.edge;
      if (e) { this.thick = e === 'fill' ? b.box.height || 1 : parseFloat(s['border' + e + 'Width']); this.c = e === 'fill' ? s.backgroundColor : s['border' + e + 'Color']; const pad = e === 'Bottom' ? parseFloat(s.paddingBottom) : hr ? 40 : parseFloat(s.paddingTop); this.a = clamp(b.box.width * .04, 12, 34) * this.size; /* a long line that swings higher fills a quarter of what the eye sees */ this.a = Math.min(this.a, Math.max(6, (e === 'Bottom' ? b.gaps.d : b.gaps.u) * .7), Math.max(6, (hr ? b.gaps.d : pad) * .7)); this.fine = [parseFloat(s.borderLeftWidth) || 0, parseFloat(s.borderTopWidth) || 0]; } else this.a = Math.min(b.fs * .24, Math.max(12, b.fs * .11)) * this.size; },
    change(b) { if (!this.edge) return; const v = this.v = layer(b.el); if (!v) return; const o = v.getBoundingClientRect(), y = this.edge === 'Bottom' ? b.box.bottom - this.thick / 2 : b.box.top + this.thick / 2; v.style.color = this.c; const q = svg('svg', { width: 1, height: 1 }); q.style.cssText = `position:absolute;left:${b.box.left - o.left}px;top:${y - o.top}px;overflow:visible`; this.path = svg('path', { fill: 'none', stroke: 'currentColor', 'stroke-width': this.thick }, q); v.shadowRoot.append(q); lines.set(b.el, this); if (b.el.localName === 'hr') set(b.el, 'overflow', 'visible'); if (this.edge === 'fill') set(b.el, 'background-color', 'transparent'); else for (const e of hrs(b.el, this.edge)) set(b.el, `border-${e.toLowerCase()}-color`, 'transparent'); },
    // the swing of a plucked string, slow enough to be seen; a new stroke takes over from the last without a jump
    bend(u, t, lit) { const h = since(this, this.edge ? this.who.calm : this.gate.list(this.who, t)), i = newest(h, t); if (i < 0) return 0; const w = k => { const s = k < 0 ? 9 : t - h[k] + LEAD; return Math.sin(6.283 * (this.edge ? 1.3 + this.m * .25 : 1.5) * s + .8) * Math.exp(-s / (this.edge ? .6 : .4)); }, n = ease((t - h[i] + LEAD) / .05); return this.a * 1.3 * lit * Math.sin(this.m * Math.PI * u) * (w(i) * n + w(i - 1) * (1 - n)); },
    draw(b, t, lit) { if (this.path) { let d = ''; const W = b.box.width, e = this.who.hit(t, .6) * lit; for (let i = 0; i <= 48; i++) d += (i ? 'L' : 'M') + (W * i / 48).toFixed(1) + ' ' + this.bend(i / 48, t, lit).toFixed(2); this.path.setAttribute('d', d); this.path.setAttribute('stroke-width', (this.thick + e * 2).toFixed(2)); } else if (b.text && !this.edge) for (const l of b.text) { const q = b.text.rows[l.row]; l.y += this.bend(clamp((l.left + l.width / 2 - q[0]) / (q[1] - q[0] || 1)), t, lit) * Math.min(1, l.height / b.fs); } },
    down(b) { this.v?.remove(); this.v = this.path = null; lines.delete(b.el); } },
  fill: {
    measure(b) { const kids = [...b.el.children].filter(c => !c.hasAttribute('data-phyzome-layer')); this.kids = kids.length ? kids.map(e => ({ e, text: /[\p{L}\d]/u.test(e.textContent) })) : null; this.y = Math.min(16, Math.max(6, b.gaps.u * .6)); if (!kids.length && b.box.height < 16) tell('an empty element with data-dance="fill" needs a height, or things inside it'); this.c = getComputedStyle(b.el).color; },
    change(b) { if (this.kids) { for (const k of this.kids) set(k.e, 'transition', 'none'); return; } const v = this.v = layer(b.el, true); if (!v) return; const w = b.box.width, h = b.box.height, r = Math.min(40, h / 2.5), n = h < 4 ? 0 : clamp(Math.floor(w / (r * 2.1)), 1, 80), q = svg('svg', { width: '100%', height: '100%' }); q.style.cssText = 'position:absolute;inset:0;overflow:hidden'; v.shadowRoot.append(q); this.all = Array.from({ length: n }, (_, i) => smile(q, w * (i + .5) / n, h, r * (.78 + .22 * rnd(i)), i)); },
    // one after another over the whole song, the first ones soon; from the second round on it is full
    when(i, n) { return this.when2(order(i, n), n); },
    draw(b, t, lit) { const h = this.who, sn = listen('snare'); if (this.kids) { const n = this.kids.length; this.kids.forEach((k, i) => { const s = t - this.when2(i, n), up = ease(s / .3), o = up * (1 + .3 * Math.sin(Math.PI * clamp(s / .5))), hop = (i % 2 ? sn : h).hit(t, .15) * up; const lo = k.text ? .8 : .1, z = 1 - (1 - (lo + (1 - lo) * o)) * lit; pose(k.e, { x: 0, y: -hop * lit * this.y, r: hop * lit * (i % 2 ? 7 : -7), sx: z, sy: z }); set(k.e, 'opacity', (1 - (1 - (k.text ? .45 + .55 * up : up)) * lit).toFixed(3)); }); return; }
      this.all?.forEach((g, i) => sing(g, t, t - this.when(i, this.all.length), lit, i % 2 ? h : sn, sn)); },
    when2(i, n) { const len = facts.beats - from; return Math.round(2 + (i / n) ** 1.7 * len * .92) * 60 / facts.bpm; },
    down() { this.v?.remove(); this.v = this.all = null; for (const k of this.kids ?? []) give(k.e); } },
  flower: {
    adopt(b) { const el = b.el; this.own = el.localName === 'canvas' ? el : null; this.form = form(b.shaped); const k = b.hand; if (k?.cv) { this.cv = k.cv; this.own = k.own; this.home = k.home; this.last = k.last; this.swap = true; this.body = b; b.flower = this; return; } if (!this.own) { for (const c of el.querySelectorAll(':scope>canvas[data-phyzome-layer]')) c.remove(); if ([...el.children].some(c => !c.hasAttribute('data-phyzome-layer')) || el.textContent.trim()) return tell('data-dance="flower" goes on an empty element, which it fills');
        const c = this.cv = document.createElement('canvas'); c.setAttribute('aria-hidden', 'true'); c.style.cssText = `display:block;width:100%;${el.clientHeight > 4 ? 'height:100%' : 'aspect-ratio:1'};border-radius:inherit`;
        let home = el.shadowRoot; try { home ??= el.attachShadow({ mode: 'open' }); } catch {} if (home) home.replaceChildren(c, document.createElement('slot')); else { c.setAttribute('data-phyzome-layer', ''); el.append(c); } this.home = home; } else this.cv = el; this.body = b; b.flower = this; },
    shape() { if (!song || !this.cv || live !== songId) return; const w = this.body.hears(this), s = facts.sections.map((x, i) => w.by[i]?.[0]).filter(i => i !== undefined), i = s[0] ?? facts.parts.find(p => p.n.length)?.i; let p = facts.parts[i]; if (p?.of.length) p = facts.parts[p.of[0]]; if (!p) return; this.part = p.id; if (this.form || shapes.has(p.id)) { this.paint(0, 0); return; } if (!wanted.has(live + p.id)) { wanted.add(live + p.id); worker.postMessage({ do: 'flower', song: live, part: p.id, key: p.mid }); } },
    // first colour: the flower. second: what it turns when it is loud. third, if there is one: a box behind it
    paint(t, on) { const b = this.body, got = shapes.get(this.part), s = this.form ?? (moving && !this.idle ? got : b.still ?? got), c = this.cv; if (!s || !c || s.wait) return; if (!moving && home && s === got) b.still = s; /* at rest the picture always comes from the page's own song */ const w = Math.min(1100, Math.round(c.clientWidth * Math.min(2, devicePixelRatio))); if (!w) return; if (this.last && (this.swap || this.last !== s) && !calm.matches && c.width) { const o = this.over = document.createElement('canvas'); o.width = o.height = c.width; o.getContext('2d').drawImage(c, 0, 0); this.since = performance.now(); } this.swap = false; this.last = s; if (c.width !== w || c.height !== w) c.width = c.height = w; if (!on || !this.inks) this.tint(null); const P = this.who; (this.form ? echo : blossom)(c, s, on, on ? ago => bandsAt(Math.max(0, t - ago), P) : () => null, ...this.inks);
      if (this.over) { const k = ease((performance.now() - this.since) / 300), g = c.getContext('2d'); if (k >= 1) this.over = null; else { if (!moving && !dimming) { dimming = true; requestAnimationFrame(dim); } g.save(); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = k; g.globalCompositeOperation = 'destination-in'; g.fillRect(0, 0, w, w); g.globalAlpha = 1 - k; g.globalCompositeOperation = 'lighter'; g.drawImage(this.over, 0, 0, w, w); g.restore(); } } }, // one picture passes into the other
    tint(G) { const [a, z, box] = this.dyes, own = box ?? ground(this.body.el), on = G && !box ? G : own, I = a && contrast(a, on) > 1.3 ? a : readableInk(over(rgba(getComputedStyle(this.body.el).color), on), on, 3); this.inks = [box ? css(box) : null, css(I), css(z ?? accent(on, I))]; },
    draw(b, t, lit) { if (this.idle) { if (this.over || this.swap) this.paint(0, 0); return; } if (this.part || this.form) this.paint(t, lit * ease((t - (this.born ?? 0)) / .9)); }, down() { this.paint(0, 0); }, leave() { if (!this.own) this.cv?.remove(); this.cv = null; } },
  // the flower that `show` lets grow: as large as there is free room for, standing free; where a page has no room it stands behind the text, so close to the ground's colour that the text stays readable
  bloom: {
    shape() { MOVES.flower.shape.call(this); }, paint() {}, adopt(b) { this.body = b; this.cv = {}; this.form = form(b.shaped); },
    measure(b) { this.c = null; const E = b.el; if (all(E).some(e => e !== E && bodies.get(e)?.flower)) { this.off = true; return; } this.off = false; const o = b.box, W = o.width, H = Math.min(o.height, innerHeight * 1.05), R = [], add = r => r.width > 2 && r.height > 2 && r.top - o.top < H && R.push([r.left - o.left - 14, r.top - o.top - 14, r.right - o.left + 14, r.bottom - o.top + 14]);
      const walk = document.createTreeWalker(E, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT), g = document.createRange(); for (let n, k = 0; (n = walk.nextNode()) && k++ < 1500;) { if (n.nodeType === 3) { if (n.data.trim() && n.parentElement.getClientRects().length) { g.selectNodeContents(n); [...g.getClientRects()].forEach(add); } } else if (/^(img|svg|video|canvas|iframe|input|select|textarea|button|hr)$/.test(n.localName) || rgba(getComputedStyle(n).backgroundColor)[3] > .3) add(n.getBoundingClientRect()); }
      const S = Math.min(W, H), F = this.form?.half, hw = F?.[0] ?? 1, hh = F?.[1] ?? 1; let best = null; for (let r = F ? Math.min(W * .4 / hw, H * .46 / hh) : Math.min(Math.max(W * .34, S * .48), H * .56); r > Math.max(80, S * .2) && !best; r *= .92) for (let j = 0; j <= 16; j++) for (let i = 0; i <= 28; i++) { const x = W * i / 28, y = H * j / 16, a = r * hw, z = r * hh, out = Math.max(0, a - x) + Math.max(0, x + a - W) + Math.max(0, z - y) + Math.max(0, y + z - H); if (out > (F ? 0 : r * .7)) continue; if (R.some(q => F ? q[0] < x + a && q[2] > x - a && q[1] < y + z && q[3] > y - z : Math.hypot(x - clamp(x, q[0], q[2]), y - clamp(y, q[1], q[3])) < r)) continue; const w = out - x * .2; if (!best || w < best.w) best = { x, y, r, w }; }
      this.behind = !best; this.c = best ?? { x: W * .72, y: H * .55, r: Math.max(S * .62, 150) }; if (this.size > 1 && best) best.r *= 1.12; if (this.size < 1) this.c.r *= .7; const line = Math.min(26, H * .05); this.foot = o.height - line - 5; this.a = R.some(q => q[3] - 14 > this.foot - line) || this.c.y + this.c.r * .85 > this.foot ? 0 : line; this.W = W; },
    change(b) { const v = b.moves[b.moves.indexOf(this) - 1].v; if (!v || !this.c) return; const { x, y, r } = this.c, k = r / .91; const c = this.cv = document.createElement('canvas'); c.style.cssText = `position:absolute;left:${(x - k).toFixed(1)}px;top:${(y - k).toFixed(1)}px;width:${(2 * k).toFixed(1)}px;height:${(2 * k).toFixed(1)}px;opacity:0;will-change:transform,opacity`; c.width = c.height = Math.min(this.form ? 640 : 1100, Math.round(2 * k * Math.min(2, devicePixelRatio)));
      const q = svg('svg', { width: '100%', height: '100%' }); q.style.cssText = 'position:absolute;inset:0;overflow:visible'; this.line = svg('path', { fill: 'none', 'stroke-width': innerWidth < 800 ? 4 : 6 }, q); v.shadowRoot.append(c, q); this.on = undefined; },
    tint(G) { const mine = this.dyes.filter(c => contrast(c, G) > 1.6), ink = mine[0] && !this.behind ? mine[0] : readableInk(colours().ink, G, this.behind ? 4.5 : 3), own = b => b.moves[b.moves.indexOf(this) - 1], second = mine[1] ?? accent(G, ink, [1, 2].map(i => own(this.body).colour(i))); this.line.setAttribute('stroke', css(ink)); this.cool = Math.max(redness(G), redness(second)) > 60 ? .5 : 1; /* red flashes soonest */ if (!this.behind) { this.inks = [null, css(ink), css(second)]; return; } const soft = c => { let k = .34; while (k > .08 && contrast(ink, mix(G, c, k)) < 4.6) k -= .02; return css(mix(G, c, k)); }; this.inks = [null, soft(light(G) > .4 ? BLACK : WHITE), soft(second)]; },
    draw(b, t, lit) { const s = this.form ?? shapes.get(this.part), g = b.moves[b.moves.indexOf(this) - 1]; if (!this.c || !this.cv.getContext || !g.v) return; if (this.on !== g.now) { this.on = g.now; this.tint(g.colour(g.now)); } const P = this.who, kick = listen('kick'), hits = b.gate.crowded ? [] : kick.calm, beats = from + t * facts.bpm / 60, turn = this.form ? 7 * Math.sin(beats * Math.PI / 8) : beats * 4, // slow and even, and hardly a pulse: a ring this large that jumps by its own width is a flash
      k = grounds.findLast(x => x.at <= t), near = grounds.findLast(x => x.at <= t + .3), quiet = near ? 1 - .7 * ease((t - near.at + .3) / .3) * (1 - ease((t - near.at - .9) / .5)) : 1, /* its rings calm down while the ground changes: both at once would flash */ pop = k?.is ? Math.exp(-(t - k.at) / .5) * ease((t - k.at) / .08) : 0;
      if (s && !s.wait) { if (this.take !== take) { this.take = take; this.came = t < 1 ? 0 : t; } const T = t - this.came; (this.form ? echo : blossom)(this.cv, s, lit * ease(T / .9), ago => { const L = [-.12, 0, .12].map(d => bandsAt(Math.max(0, t - ago + d), P)).filter(Boolean); return L.length ? L[0].map((x, i) => i < 9 ? L.reduce((a, v) => a + v[i], 0) / L.length * quiet * this.cool : x) : null; }, ...this.inks); this.cv.style.opacity = (ease(T / .7) * lit).toFixed(3); this.cv.style.transform = `rotate(${(turn % 360).toFixed(2)}deg) scale(${((.8 + .2 * ease(T / .9) * lit) * (.9 + .012 * kick.hit(t, .2, hits) + (this.cool < 1 ? .1 : .2) * pop)).toFixed(4)})`; }
      if (this.a) { const h = listen('bass').calm, i = newest(h, t), w = j => { const u = j < 0 ? 9 : t - h[j] + LEAD; return Math.sin(6.283 * 1.9 * u + .8) * Math.exp(-u / .6); }, n = i < 0 ? 0 : ease((t - h[i] + LEAD) / .05), y = this.a * lit * (w(i) * n + w(i - 1) * (1 - n)); let d = ''; const half = this.W * clamp(t / .6) * lit / 2; for (let j = 0; j <= 48; j++) d += (j ? 'L' : 'M') + (this.W / 2 - half + 2 * half * j / 48).toFixed(1) + ' ' + (this.foot + y * Math.sin(Math.PI * j / 48)).toFixed(2); this.line.setAttribute('d', d); } },
    down() { this.cv = {}; this.line = null; } },
  ground: {
    measure(b, s) { this.rcs = []; const T = colours(), own = this.own = ground(b.el), i = this.nth, mine = this.dyes.filter(c => far(c, own) > 24), c = mine.length ? mine : [T.strong, T.ink, T.paper].filter(c => far(c, own) > 70); if (c.length > 1 && i % 2 && !mine.length) c.push(c.shift()); this.look = this.ghost ? [null, own, own] : [null, c[0], c[1] ?? (mine.length ? c[0] : contrast(WHITE, own) > 4 ? WHITE : [25, 25, 32, 1])]; this.look[3] = this.from; /* the colour in which the song before has left it */ this.whole = b.el === document.body; this.pieces = null; this.s = 0; this.at = null; if (this.dyes.length && !mine.length) tell(`${b.at}="${b.word}": the ground has (almost) this colour already, so another one was chosen. Name the colours it should change to`); const f = all(b.el).find(e => e !== b.el && (bodies.get(e)?.plays || bodies.get(e)?.flower)), q = (f ?? b.el).getBoundingClientRect(), o = b.box; this.x = q.left + q.width / 2 - o.left; this.y = q.top + (f ? q.height / 2 : Math.min(q.height / 2, innerHeight / 2)) - o.top; if (this.whole) this.y += o.top; this.r0 = f ? q.width * .42 : 40; this.b = b; this.now = 0; const W = o.width, H = this.whole ? innerHeight : o.height; this.far = Math.max(...[[0, 0], [W, 0], [0, H], [W, H]].map(([a, z]) => Math.hypot(a - this.x, z - this.y))) * 1.4; this.scan(b); },
    fresh(e) { this.pieces = this.pieces?.filter(p => { if (!e.contains(p.e)) return true; if (p.box) { give(p.e, 'background-color', 'color', 'transition'); for (const [e] of p.kin) dye(e, null); } else if (p.text && !bodies.get(p.e)?.flower) dye(p.e, null); for (const [n] of p.line) give(p.e, n); return false; }) ?? null; },
    /** Everything in it that has to stay readable. What has a ground of its own (a card, a button, a field) keeps its colours. */
    scan(b) { const old = new Map((this.pieces ?? []).map(p => [p.e, p])), L = [], base = b.el.getBoundingClientRect(), own = this.own; const walk = (e, top) => { if (e.hasAttribute?.('data-phyzome-layer') || L.length > 900) return; const s = getComputedStyle(e); if (!top && (rgba(s.backgroundColor)[3] > .3 || s.backgroundImage !== 'none' && s.backgroundClip !== 'text' && s.webkitBackgroundClip !== 'text' || MOVEDGROUND(e))) { const bg = rgba(s.backgroundColor), r = e.getBoundingClientRect(); if (bg[3] > .6 && r.height < 130 && r.width && s.backgroundImage === 'none' && !MOVEDGROUND(e)) L.push(old.get(e) ?? { e, box: bg, own: rgba(s.color), kin: kin(e, s.color), line: [], d: away(r.left + r.width / 2 - base.left - this.x, r.top + r.height / 2 - (this.whole ? 0 : base.top) - this.y), c: 0 }); return; } const text = [...e.childNodes].some(n => n.nodeType === 3 && n.data.trim()), pic = e.localName === 'svg' || bodies.get(e)?.moves.some(m => m.word === 'fill' && !m.kids || m.tint && !m.dyes[2] && m.word === 'flower' && e !== b.el); const line = (e.localName === 'hr' ? ['Top', 'Bottom'] : ['Top', 'Right', 'Bottom', 'Left']).filter(x => parseFloat(s['border' + x + 'Width']) > 0 && s['border' + x + 'Style'] !== 'none');
        if (!top && (text || pic) || top && text || lines.has(e) || line.length && !top) { const r = e.getBoundingClientRect(); if (r.width || r.height) L.push(old.get(e) ?? { e, own: lent.get(e)?.was.color ? null : rgba(s.color), text: text || pic, line: line.map(x => [`border-${x.toLowerCase()}-color`, rgba(s['border' + x + 'Color'])]), big: parseFloat(s.fontSize) >= 24, d: away(clamp(r.left + Math.min(r.width, 500) / 2 - base.left, 0, 1e5) - this.x, r.top + r.height / 2 - (this.whole ? 0 : base.top) - this.y), c: 0 }); } if (!pic) for (const c of e.children) walk(c, false); }; walk(b.el, true); this.pieces = L; onShapes(b.el, L); },
    change(b) { const v = this.v = layer(b.el, true); if (!v) return; const bloom = b.moves.find(m => m.foot !== undefined && m.c); if (bloom) { this.x = bloom.c.x; this.y = bloom.c.y; this.r0 = bloom.c.r * .8; const o = b.box; this.far = Math.max(...[[0, 0], [o.width, 0], [0, o.height], [o.width, o.height]].map(([a, z]) => Math.hypot(a - this.x, z - this.y))) * 1.4; for (const p of this.pieces) { const r = p.e.getBoundingClientRect(); p.d = away(clamp(r.left + Math.min(r.width, 500) / 2 - o.left, 0, 1e5) - this.x, r.top + r.height / 2 - o.top - this.y); } } if (this.whole) { v.style.position = 'fixed'; v.style.borderRadius = '0'; } const q = svg('svg', { width: '100%', height: '100%' }); q.style.cssText = 'position:absolute;inset:0'; this.old = svg('rect', { width: '100%', height: '100%', fill: 'none' }, q); this.wipe = svg('path', { d: OUT, fill: 'none' }, q); this.g = svg('g', { fill: 'none', 'stroke-linejoin': 'round' }, q); this.rings = Array.from({ length: this.ringed ? 5 : 0 }, () => svg('path', { d: OUT, 'vector-effect': 'non-scaling-stroke' }, this.g)); v.shadowRoot.append(q); },
    colour(i) { return this.look[i] ?? this.own; },
    draw(b, t, lit) { if (!this.v) return; let k = -1; for (let i = 0; i < grounds.length && grounds[i].at <= t; i++) k = i; const first = this.look[3] ? 3 : 0, is = k < 0 ? first : grounds[k].is, was = k < 1 ? first : grounds[k - 1].is, q = k < 0 ? 1 : clamp((t - grounds[k].at) / .7), fill = (e, i) => { const c = i ? css(this.colour(i)) : q < 1 && is !== was ? css(this.own) : 'none'; if (e.f !== c) e.setAttribute('fill', e.f = c); }; fill(this.old, q < 1 ? was : is); fill(this.wipe, is); this.active = is || q < 1; this.now = q > .06 ? is : was; const R = ease(q) * this.far; const tr = `translate(${this.x.toFixed(1)} ${this.y.toFixed(1)}) scale(${q < 1 ? R.toFixed(1) : 0})`; if (this.tr !== tr) this.wipe.setAttribute('transform', this.tr = tr);
      if (q < 1 && this.wave !== k) { this.wave = k; const o = b.el.getBoundingClientRect(); for (const p of this.pieces) { for (const x of p.L ?? []) if (x.e !== x.l.e) x.l.e.textContent = x.l.c; p.L = null; if (!p.text || !p.own) continue; for (const [x, L] of twins) if (x.text === L && x.el.contains(p.e)) { const a = x.el.getBoundingClientRect(), dx = a.left - x.box.left - o.left - this.x, dy = a.top - x.box.top - (this.whole ? 0 : o.top) - this.y; p.L = L.filter(l => l.h === p.e).flatMap(l => { const y = l.top + l.height / 2 + dy, one = (e, x) => ({ e, l, d: away(l.left + x + dx, y), c: -1 }); if (l.c.length < 2 || L.length > 40) return [one(l.e, l.width / 2)]; // a word is taken into its letters for this moment, all in their places
            const S = [...l.c].map(c => { const i = document.createElement('i'); i.style.fontStyle = 'inherit'; i.textContent = c; return i; }); l.e.replaceChildren(...S); return S.map(i => one(i, i.offsetLeft + i.offsetWidth / 2)); }); p.far = Math.max(...p.L.map(l => l.d)); } } }
      for (const p of this.pieces) { if (p.L?.length && q < 1) { const ink = i => css(i && !p.keep ? readableInk(p.own, this.colour(i), p.big ? 3 : 4.5) : p.own); for (const l of p.L) { const i = R > l.d ? is : was; if (l.c !== i) { l.c = i; l.e.style.color = ink(i); } } }
        const i = q >= 1 || R > (p.L?.length ? p.far : p.d) ? is : was; if (q >= 1 && p.L) { for (const { e, l } of p.L) if (e !== l.e && e.parentNode) l.e.textContent = l.c; for (const l of new Set(p.L.map(x => x.l))) l.e.style.color = l.own ? (is && !p.keep ? css(readableInk(p.own, this.colour(is), p.big ? 3 : 4.5)) : l.own.color) : ''; p.L = null; } if (p.c !== i) { p.c = i; const G = this.colour(i), fl = bodies.get(p.e)?.flower; if (p.box) { if (i && contrast(p.box, G) < 1.45) { const n = readableInk(p.own, G, 3); set(p.e, 'transition', 'none'); set(p.e, 'background-color', css(n)); set(p.e, 'color', css(readableInk(p.box, n, 4.5))); for (const [e, c] of p.kin) dye(e, css(readableInk(c, n, 4.5))); } else { give(p.e, 'background-color', 'color', 'transition'); for (const [e] of p.kin) dye(e, null); } } else if (fl && p.e !== b.el) fl.tint(G); else if (p.text) dye(p.e, i ? css(p.keep ? p.own : readableInk(p.own ?? rgba(getComputedStyle(p.e).color), G, p.big ? 3 : 4.5)) : null); const S = lines.get(p.e); for (const [n, c] of p.line) if (S && n === `border-${S.edge?.toLowerCase()}-color`) S.v && (S.v.style.color = i ? css(readableInk(c, G, 1.6)) : S.c); else if (i && !p.keep) set(p.e, n, css(p.own && far(c, p.own) < 3 ? readableInk(c, G, p.big ? 3 : 4.5) : readableInk(c, G, 1.6))); else give(p.e, n); if (S?.edge === 'fill' && S.v) S.v.style.color = i ? css(readableInk(rgba(S.c), G, 1.6)) : S.c; } }
      if (!this.rings.length) return; // rings (only when asked for): one every two beats, all with the same way between them, as near to the ground's colour as it takes not to flash
      const G = this.colour(this.now), rc = this.rcs[this.now] ??= css(faint(G, contrast(WHITE, G) > contrast(BLACK, G) ? WHITE : BLACK)); if (this.rc !== rc) this.g.setAttribute('stroke', this.rc = rc); const calmAgain = k < 0 ? 1 : q < 1 ? 0 : ease((t - grounds[k].at - .7) / .5), B = from + t * facts.bpm / 60, wide = Math.min(this.far, 1700), z = innerWidth < 800 ? .55 : 1; this.rings.forEach((g, i) => { const n = Math.floor(B / 2) - i, age = B - n * 2, u = n * 2 >= from ? age / 10 : 0; g.setAttribute('transform', `translate(${this.x.toFixed(1)} ${this.y.toFixed(1)}) rotate(${(u * 60).toFixed(1)}) scale(${(u ? this.r0 + u * wide : 0).toFixed(1)})`); g.setAttribute('stroke-width', (u ? 46 * z * (1 - .6 * u) * lit * ease(u * 8) * calmAgain : 0).toFixed(1)); }); },
    down() { this.from = null; this.v?.remove(); this.v = null; this.tr = this.rc = this.wave = null; for (const p of this.pieces ?? []) { if (p.box) { give(p.e, 'background-color', 'color', 'transition'); for (const [e] of p.kin) dye(e, null); } else if (p.text && !bodies.get(p.e)?.flower) dye(p.e, null); for (const [n] of p.line) give(p.e, n); } this.pieces = null; } },
};
// a ring's colour: near the ground's, and on a strong red nearer still, because red counts as flashing much sooner
const redness = c => (lin(c[0]) - lin(c[1]) - lin(c[2])) * 320, faint = (g, to) => { let k = .22; while (k > .015 && (Math.abs(light(mix(g, to, k)) - light(g)) > .085 && Math.min(light(g), light(mix(g, to, k))) < .815 || Math.abs(Math.max(0, redness(mix(g, to, k))) - Math.max(0, redness(g))) > 13)) k -= .005; return mix(g, to, k); };
/** What has a colour of its own inside a small card or button; what has a ground of its own there stays. */
const kin = (el, c, out = []) => { for (const e of el.children) { if (out.length > 30 || e.hasAttribute('data-phyzome-layer') || e.localName === 'svg') continue; const s = getComputedStyle(e); if (rgba(s.backgroundColor)[3] > .3 || s.backgroundImage !== 'none') continue; if (s.color !== c) out.push([e, rgba(s.color)]); kin(e, s.color, out); } return out; };
/** Text on a picture or on a drawn shape does not lie on the ground: both stay as they are. */
function onShapes(el, L) {
  const S = [...el.querySelectorAll('svg,img,video,canvas')].filter(e => !e.closest('[data-phyzome-layer]') && !e.parentElement.closest('svg')).slice(0, 60).map(e => [e, e.getBoundingClientRect()]).filter(([, r]) => r.width > 24 && r.height > 16), under = new Set; if (!S.length) return; const range = document.createRange();
  const inside = (r, x, y) => x > r.left && x < r.right && y > r.top && y < r.bottom, on = (v, x, y) => [...v.querySelectorAll('path,rect,circle,ellipse,polygon,use,image')].some(g => { const s = getComputedStyle(g); if (s.fill === 'none' || rgba(s.fill)[3] < .4 || s.display === 'none' || g.closest('defs,mask,clipPath,symbol')) return false; if (!g.isPointInFill) return inside(g.getBoundingClientRect(), x, y); try { const m = g.getScreenCTM(); return !!m && g.isPointInFill(new DOMPoint(x, y).matrixTransform(m.inverse())); } catch { return false; } });
  for (const p of L) { if (!p.text || !p.own || p.e.localName === 'svg') continue; const n = [...p.e.childNodes].find(n => n.nodeType === 3 && n.data.trim()); if (!n) continue; range.selectNodeContents(n); const r = range.getBoundingClientRect(), x = r.left + r.width / 2, y = r.top + r.height / 2; const under1 = S.find(([e, q]) => inside(q, x, y) && (e.localName !== 'svg' || on(e, x, y))); p.keep = !!under1; if (under1) under.add(under1[0]); }
  for (const p of L) if (under.has(p.e)) p.keep = true;
}
/** A second colour that can be told from the ground and from the first one. */
const accent = (on, ink, more = []) => { const T = colours(); return [...more, T.strong, T.paper, T.ink].find(c => far(c, on) > 90 && far(c, ink) > 90 && contrast(c, on) > 1.5) ?? ink; }; // none? then rather one clear colour than a dull one
/** How far away a point is for the growing petals: they reach further in their middle than between them. */
const away = (x, y) => Math.hypot(x, y) / (.76 + .225 * Math.sqrt(Math.abs(Math.sin(6 * Math.atan2(x, -y)))));
const hrs = (e, edge) => e.localName === 'hr' ? ['Top', 'Right', 'Bottom', 'Left'] : [edge]; // a rule as browsers draw it has four thin borders
const lines = new Map, wanted = new Set, order = (i, n) => { const k = [...Array(n).keys()].sort((a, b) => rnd(a + 5) - rnd(b + 5)); return k.indexOf(i); };
const MOVEDGROUND = e => bodies.get(e)?.moves.some(m => m.word === 'ground'), inGround = el => { for (const b of bodies.values()) for (const m of b.moves) if (m.word === 'ground' && m.active && b.el.contains(el)) return true; return false; };
const readableInk = (own, on, need) => { if (contrast(own, on) >= need) return over(own, on); const T = colours(); for (const c of [T.ink, T.paper]) if (contrast(c, on) >= need) return c; return contrast(WHITE, on) > contrast(BLACK, on) ? WHITE : BLACK; };
let OUT = 'M0 -.76'; { const at = (r, a) => `${(r * Math.sin(a)).toFixed(4)} ${(-r * Math.cos(a)).toFixed(4)}`; for (let i = 0; i < 12; i++) { const a = i * Math.PI / 6; OUT += `C${at(1.06, a - .02)} ${at(1.06, a + Math.PI / 6 + .02)} ${at(.76, a + Math.PI / 6)}`; } OUT += 'Z'; }

let dimming = false; const dim = () => { dimming = false; if (!moving) for (const b of bodies.values()) if (b.flower?.over) b.flower.paint(0, 0); };

/* ---------------------------------------- the flower: eleven rings, at rest the picture of a sound, while it plays each ring a moment of it, the newest in the middle */
const TURN = 361, CO = Float32Array.from({ length: TURN }, (_, j) => Math.cos(j * Math.PI / 180)), SI = Float32Array.from({ length: TURN }, (_, j) => Math.sin(j * Math.PI / 180)), waves = {};
const wavesOf = arms => waves[arms] ??= Array.from({ length: Math.min(8, Math.floor(36 / arms)) }, (_, k) => [Float32Array.from({ length: TURN }, (_, j) => Math.cos((k + 1) * arms * j * Math.PI / 180)), Float32Array.from({ length: TURN }, (_, j) => Math.sin((k + 1) * arms * j * Math.PI / 180))]);
const petals = d => ({ arms: d.arms, weight: d.weight, rings: d.rings.map(r => ({ m: r.m, w: r.h.slice(0, wavesOf(d.arms).length).map(([a, p]) => [a * Math.cos(p), a * Math.sin(p)]) })) });
/** How the eight bands of a part stand, evened out over a quarter second around that moment (what comes is known), so that no ring trembles faster than an eye likes. */
function bandsAt(t, who) {
  if (t < 0) return null; const at = Math.round(t * FPS), kept = who.kept ??= [], old = kept[at & 127]; if (old && old.at === at && old.run === run && old.end === stopped) return old.v; // a ring shows what a ring further in has shown before: nothing is worked out twice
  const v = new Float32Array(10); let n = 0;
  for (let j = -3; j <= 3; j++) { const u = at / FPS + j * .04, f = Math.floor(Math.min(u, stopped) * FPS), d = u < 0 ? null : pieces.get(Math.floor(f / (FPS * PIECE))); if (!d) continue; const i = f % (FPS * PIECE) * 8, e = who.level(u), w = 4 - Math.abs(j); n += w; for (let k = 0; k < 8; k++) v[k] += w * d.band[i + k] * (.35 + .8 * e); v[8] += w * e; }
  if (!n) return null; for (let k = 0; k < 9; k++) v[k] /= n; v[9] = who.red(at / FPS); kept[at & 127] = { at, run, end: stopped, v }; return v;
}
function blossom(cv, s, on, then, G, I, R) {
  const W = wavesOf(s.arms), step = 168 / 11, heavy = .55 * Math.min(1, s.weight * 1.1) - .1, all = []; let below = new Float32Array(TURN), r = 20 - step * .6, n0 = null;
  for (let i = 0; i < 11; i++) {
    const own = step * (i % 2 ? 1 - heavy : 1 + heavy); r += own; const F = on ? then(i * .05) : null, e = F ? F[8] : 0; if (!i) n0 = F ? F[8] : null; const A = Math.min(1.5 * step + 6, r * .42), l = new Float32Array(TURN), q = s.rings[i], sum = new Float32Array(TURN);
    for (let k = 0; k < W.length; k++) { const [c, z] = q.w[k], a = Math.hypot(c, z), m = 1 - .62 * on, p = F ? on * .85 * F[k] * (k ? .95 / Math.sqrt(k) : .8) * (.15 + 1.2 * e) : 0, x = c * m + (a > 1e-6 ? c / a : 1) * p, y = z * m + (a > 1e-6 ? z / a : 0) * p, C = W[k][0], S = W[k][1]; for (let j = 0; j < TURN; j++) sum[j] += x * C[j] - y * S[j]; }
    for (let j = 0; j < TURN; j++) l[j] = Math.max(r + A * (on * 1.25 * Math.tanh(sum[j] / 1.25) + (1 - on) * sum[j]), below[j] + own * .42);
    all.push([l, on > .5 && F ? F[9] : q.m > .4]); below = l;
  }
  let top = 0; for (const v of below) if (v > top) top = v; const rest = 182 / top, f = rest * (1 - on) + Math.min(rest, 1) * (.96 + .04 * (n0 ?? 0)) * on, g = cv.getContext('2d'), z = cv.width / 400; g.setTransform(z, 0, 0, z, 0, 0); g.clearRect(0, 0, 400, 400); if (G) { g.fillStyle = G; g.fillRect(0, 0, 400, 400); }
  for (let i = 10; i >= 0; i--) { const [l, red] = all[i]; g.beginPath(); for (let j = 0; j < TURN; j += 2) g.lineTo(200 + l[j] * f * SI[j], 200 - l[j] * f * CO[j]); if (i % 2 && !G) g.globalCompositeOperation = 'destination-out'; g.fillStyle = i % 2 ? G ?? '#000' : red ? R : I; g.fill(); g.globalCompositeOperation = 'source-over'; }
}
// a shape of the page's own (data-shape="cup.svg") in place of the flower: the picture itself in the middle, and its outline around it seven times, each ring a moment of the sound
const forms = new Map;
function form(u) {
  if (!u) return null; u = new URL(u, document.baseURI).href; let f = forms.get(u); if (f) return f; forms.set(u, f = { wait: true, dyed: new Map }); const i = new Image; i.crossOrigin = 'anonymous';
  i.onload = () => { const w = i.naturalWidth || 300, h = i.naturalHeight || 300, k = 460 / Math.hypot(w, h), c = f.pic = document.createElement('canvas'); c.width = Math.ceil(w * k); c.height = Math.ceil(h * k); f.half = [w / Math.hypot(w, h) + .06, h / Math.hypot(w, h) + .02]; c.getContext('2d').drawImage(i, 0, 0, c.width, c.height); f.wait = false; for (const b of [...bodies.values()]) for (const m of b.moves) if (m.form === f) { if (m.bloom && b.up) again(b); else if (!moving) b.flower?.paint(0, 0); } }; // only now it is known how much room it needs
  i.onerror = () => tell(`the shape ${u} could not be fetched`); i.src = u; return f;
}
function dyed(f, c) { let d = f.dyed.get(c); if (!d) { if (f.dyed.size > 12) f.dyed.clear(); f.dyed.set(c, d = document.createElement('canvas')); d.width = f.pic.width; d.height = f.pic.height; const g = d.getContext('2d'); g.drawImage(f.pic, 0, 0); g.globalCompositeOperation = 'source-in'; g.fillStyle = c; g.fillRect(0, 0, d.width, d.height); } return d; }
function echo(cv, f, on, then, G, I, R) {
  const g = cv.getContext('2d'), z = cv.width / 400, all = []; let below = 0; g.setTransform(z, 0, 0, z, 0, 0); g.clearRect(0, 0, 400, 400); if (G) { g.fillStyle = G; g.fillRect(0, 0, 400, 400); }
  for (let i = 0; i < 7; i++) { const F = on ? then(i * .07) : null, e = F ? F[8] : 0, q = Math.max((.4 + .1 * i) * (1 - .1 * on + on * (.12 * e + .22 * (F ? F[i] : 0) * e)), below + .055); below = q; all.push([q, F && on > .5 && F[9], F ? on * .12 * (F[1] - F[4]) * e : 0]); }
  const k = Math.min(1, 1 / below); for (let i = 6; i >= 0; i--) { const [q, red, a] = all[i], w = 400 * q * k * f.pic.width / 512, h = 400 * q * k * f.pic.height / 512; g.save(); g.translate(200, 200); g.rotate(a); if (i % 2 && !G) g.globalCompositeOperation = 'destination-out'; g.drawImage(dyed(f, i % 2 ? G ?? '#000' : red ? R : I), -w / 2, -h / 2, w, h); if (!i) { g.globalCompositeOperation = 'source-over'; g.drawImage(f.pic, -w * .42, -h * .42, w * .84, h * .84); } g.restore(); }
}
// the small smiling flowers of "fill"
let seed = ''; for (let i = 0; i < 12; i++) { const a = i * 30 * Math.PI / 180, c = Math.cos(a), n = Math.sin(a); seed += `M${(15 * n + 6.1 * c).toFixed(2)} ${(-15 * c + 6.1 * n).toFixed(2)}A6.1 10 ${i * 30} 1 1 ${(15 * n - 6.1 * c).toFixed(2)} ${(-15 * c - 6.1 * n).toFixed(2)}A6.1 10 ${i * 30} 1 1 ${(15 * n + 6.1 * c).toFixed(2)} ${(-15 * c + 6.1 * n).toFixed(2)}Z`; }
function smile(to, x, y, r, i) { const g = svg('g', { display: 'none' }, to); svg('path', { d: seed, fill: 'currentColor' }, g); svg('circle', { r: 13.8, fill: '#f3eee4' }, g); const eyes = [-4.2, 4.2].map(cx => svg('ellipse', { cx, cy: -2.9, rx: 1.45, ry: 3, fill: '#191920' }, g)), mouth = svg('path', { stroke: '#191920', 'stroke-width': 1.9, 'stroke-linecap': 'round', 'stroke-linejoin': 'round' }, g); return { g, x, y, r, i, eyes, mouth, shown: false }; }
function sing(o, t, age, lit, hop, snare) { if (age < 0 || lit <= 0) { if (o.shown) { o.g.setAttribute('display', 'none'); o.shown = false; } return; } if (!o.shown) { o.g.removeAttribute('display'); o.shown = true; } const up = ease(age / .45) * ease(lit * 1.5), c = hop.calm, j = newest(c, t), s = j < 0 ? 9 : t - c[j], w = clamp((s + LEAD) / .4), y = 4 * w * (1 - w) * .4, sq = s > .39 ? Math.exp(-(s - .39) / .08) * .12 * ease((s - .37) / .04) : 0, open = clamp(bandsAt(t, listen('voice'))?.[o.i % 8] * 1.2 - .25 || 0) * lit, eye = Math.max(.15, 1 - snare.hit(t, .12) * .85);
  o.g.setAttribute('transform', `translate(${o.x.toFixed(1)} ${(o.y - o.r * .96 + (1 - up) * o.r * 2.4 - y * o.r * lit + sq * o.r).toFixed(1)}) rotate(${(Math.sin(t * 1.7 + o.i * 1.7) * 9).toFixed(1)}) scale(${(o.r / 25 * (1 + sq)).toFixed(3)} ${(o.r / 25 * (1 - sq)).toFixed(3)})`); for (const e of o.eyes) e.setAttribute('ry', (3 * eye).toFixed(2)); o.mouth.setAttribute('fill', open > .05 ? '#191920' : 'none'); o.mouth.setAttribute('d', open > .05 ? `M-7 3Q0 ${(12 - open * 8.5).toFixed(2)} 7 3Q0 ${(12 + open * 7).toFixed(2)} -7 3Z` : 'M-7 3Q0 12 7 3'); }

/* ---------------------------------------- one picture after another, only while something moves */
let moving = false, raf = 0, step = 16.7, before = 0, told = 0, shownT = 0;
function dress(list) { list = list.filter(b => !b.up && b.moves.length && b.el.isConnected); for (const b of list) b.measure(); for (const b of list) b.change(); if (list.length) room(); }
function awakeMoves() { stopped = Infinity; told = -1; if (!moving) { moving = true; before = 0; taste = null; misnamed(); if (!calm.matches) { reword(); dressAll(); } } cancelAnimationFrame(raf); raf = requestAnimationFrame(frame); }
const dressAll = () => dress([...bodies.values()].sort((a, b) => (a.moves.some(m => m.word === 'ground') ? 1 : 0) - (b.moves.some(m => m.word === 'ground') ? 1 : 0)));
/** Another song holds: whoever has other words in it takes them, all in the order of the page. Only while nothing is dressed. */
function reword() {
  const L = [...bodies.values()].filter(b => b.word !== null && b.sign !== sign(b.el)); for (const b of L) { for (const e of b.with ?? []) { given.delete(e); release(e); } b.with = null; for (const m of b.moves) if (m !== b.flower) m.leave?.(b); b.moves = []; }
  for (const b of L) { const f = b.hand = b.flower; b.wear(); b.hand = null; if (f && b.flower === f) { f.leave(b); b.flower = null; } for (const m of b.moves) m.shape?.(); if (b.show) b.company(); }
}
const REST = .65, TURN_IN = .2; let glide = REST; // how long everything takes to come home: at the end, and before another song
function rest(how = REST) { glide = how; clock.rest = performance.now(); clock.last = stopped; while (grounds.at(-1)?.at > stopped) grounds.pop(); if (how === REST) homeward(); }
const homeward = () => { const g = grounds.at(-1); if (g?.is) grounds.push({ at: Math.max(shownT, stopped, g.at + 1.1), is: 0 }); };
function frame(stamp) {
  if (!moving) return; raf = requestAnimationFrame(frame); if (before && stamp > before && stamp - before < 50) step += (stamp - before - step) / 10; before = stamp;
  let t = clock.now(stamp + step * .75); if (turn && !(turned && stopped === Infinity && t < 1.1)) { const g = grounds.findLast(g => g.at <= t); if (!g || t - g.at > .72) { if (stopped === Infinity) { stopped = t; rest(TURN_IN); } else if (t - stopped > glide) { shownT = t; turn(); t = clock.now(stamp + step * .75); } } } shownT = t; drawn = stamp; // what is drawn now is seen at the next refresh of the screen
  const since = t - stopped, lit = since < 0 ? ease(t / .25 + .2) : 1 - ease(since / glide), end = state !== 'wait' && stopped < Infinity && since > Math.max(glide, (grounds.at(-1)?.at ?? 0) - stopped + .6);
  if (end) return settled();
  if (!calm.matches) { if (fresh.size) { const l = [...fresh]; fresh.clear(); dress(l); } if (stale) { stale = false; for (const b of bodies.values()) for (const m of b.moves) if (m.word === 'ground' && b.up) m.scan(b); } for (const b of bodies.values()) if (b.up && b.seen) b.draw(t, lit); }
  callers(t, lit);
}
function settled() { if (!moving) return; moving = false; cancelAnimationFrame(raf); const g = grounds.findLast(g => g.at <= clock.last); quietUntil = 0; if (g && clock.last - g.at < 1.2 && grounds.length) quietUntil = 1.2 - (clock.last - g.at); undress(); if (!calm.matches && song) say('frame', { ...where(clock.last), on: 0 }); if (pending) commit(); reword(); if (state === 'rest') wind(); }
function undress() { for (const b of bodies.values()) { b.down(); if (b.moves.at(-1)?.ghost) b.moves.pop(); for (const h of b.hid ?? []) give(h); b.hid = b.past = null; b.born = 0; b.soft = b.first = undefined; for (const m of b.moves) m.born = 0; } twins.clear(); gates.clear(); fresh.clear(); for (const el of [...lent.keys()]) bring(el); }
calm.addEventListener('change', () => { if (moving) { undress(); reword(); if (!calm.matches) dressAll(); } });

/* ---------------------------------------- the page's own code */
const calls = [], tell1 = (c, ...a) => { try { c.f(...a); } catch (x) { (window.reportError ?? console.error)(x); } }; // a mistake in one of them stops neither the others nor the movements
 const say = (kind, ...a) => { for (const c of [...calls]) if (c.kind === kind) tell1(c, ...a); };
const where = t => { const b = beat(t), s = sectionAt(b); return { time: b * 60 / facts.bpm, beat: b, bar: Math.floor(b / 4) + 1, section: s?.name ?? '', progress: facts.beats ? clamp(b / facts.beats) : 0 }; };
let flashes = [];
function callers(t, on) {
  if (!calls.length) { told = t; return; } if (stopped < Infinity) { if (!calm.matches) say('frame', { ...where(stopped), on }); return; } const a = told >= 0 && t - told > .3 ? t - .02 : told, still = calm.matches; told = t; // after a pause (a hidden tab) nothing is made up for
  for (const m of moments) if (m.at > a && m.at <= t) for (const c of calls) if (c.kind === 'section' && (!still || c.still)) tell1(c, { name: m.s.name, strong: m.s.big, ...where(m.at) });
  for (const c of calls) if (c.kind === 'note' && (!still || c.still)) { const l = listen(known(c.part) ?? 'kick'), h = l.hits; for (let i = last(h, a) + 1; i < h.length && h[i] <= t; i++) { flashes = flashes.filter(x => h[i] - x < 1 && x <= h[i]); const flash = flashes.length < 3 || flashes.some(x => Math.abs(x - h[i]) < .03); if (flash && !flashes.some(x => Math.abs(x - h[i]) < .03)) flashes.push(h[i]); tell1(c, { part: c.part, strength: clamp(l.level(h[i] + .05) + .1), flash, ...where(h[i]) }); } }
  if (!still || calls.some(c => c.kind === 'frame' && c.still)) { const w = { ...where(t), on }; for (const c of calls) if (c.kind === 'frame' && (!still || c.still)) tell1(c, w); }
}
window.phyzome = {
  load: from => load(from), play: (o = {}) => { byCode = true; key = typeof o.song === 'object' ? null : o.song ? new URL(o.song, document.baseURI).href : songOf(button); return play(o); }, stop: () => stop(), toggle: o => state === 'rest' ? phyzome.play(o) : (stop(), Promise.resolve(false)),
  get playing() { return state === 'play'; }, get state() { return state; }, get parts() { return facts.parts.map(p => p.id); }, get sections() { return facts.sections.map(s => ({ name: s.name, from: s.from, to: s.to, strong: s.big })); }, get still() { return calm.matches; },
  /** Where the song is: { time, beat, bar, section, progress }, or null at rest. */
  now: () => state === 'play' ? where(shownT) : null,
  /** How loud a part is, softly, 0 to 1. 0 when nothing plays or the visitor wants no movement. */
  level: (part = 'all') => { if (!moving || calm.matches || !song) return 0; const n = known(part); if (!n) { tell(`level("${part}"): no such part. Parts: ${facts.parts.map(p => p.id).join(', ')}`); return 0; } const since = shownT - stopped; return listen(n).level(shownT) * (since < 0 ? 1 : 1 - ease(since / glide)); },
  /** 1 right after a note of a part, then falling to 0. At most three times a second, a change of the ground counted in. */
  hit: (part = 'kick', fall = .2) => { if (!moving || calm.matches || !song) return 0; const n = known(part); if (!n) { tell(`hit("${part}"): no such part. Parts: ${facts.parts.map(p => p.id).join(', ')}`); return 0; } const since = shownT - stopped; const l = listen(n); return l.hit(shownT, fall, ownGate(l).list(l, shownT)) * (since < 0 ? 1 : 1 - ease(since / glide)); },
  /** on('frame', f), on('note', 'kick', f), on('section', f), on('state', f), on('end', f), on('error', f). Gives back a function that ends it. */
  on(kind, part, f, o) { if (typeof part === 'function') { o = f; f = part; part = kind === 'note' ? 'kick' : null; } if (!['frame', 'note', 'section', 'state', 'end', 'error'].includes(kind)) throw Error(`phyzome.on("${kind}"): there is frame, note, section, state, end, error`); const c = { kind, part, f, still: !!o?.still }; calls.push(c); return () => { const i = calls.indexOf(c); if (i >= 0) calls.splice(i, 1); }; },
};

/* ---------------------------------------- the button */
let key = null, byCode = false; // which song plays. A button that names a song is for that one, a button that names none for whatever plays
const named = e => e?.dataset.song ? new URL(e.dataset.song, document.baseURI).href : null, songOf = e => named(e) ?? (typeof songURL === 'string' ? songURL : ME?.dataset.song ? new URL(ME.dataset.song, document.baseURI).href : null);
function label(b) {
  const e = b.el, on = state === 'play' || state === 'wait', text = e.dataset.playing, mine = on && (key === null || !named(e) || key === named(e)); if (text && state !== 'error') { if (mine) cover(b, text); else uncover(b); }
  if (mine || state === 'error') { b.had ??= {}; for (const a of ['aria-pressed', 'data-state']) if (!(a in b.had)) b.had[a] = e.getAttribute(a); e.setAttribute('aria-pressed', String(mine)); e.setAttribute('data-state', state); }
  else for (const a of ['aria-pressed', 'data-state']) if (b.had && a in b.had) { b.had[a] === null ? e.removeAttribute(a) : e.setAttribute(a, b.had[a]); delete b.had[a]; }
}
/** Shows another text in a button. What was in it stays in it: texts are exchanged in place, all else is hidden. */
function cover(b, text) {
  const e = b.el, new_ = !b.said; if (new_) { const r = e.getBoundingClientRect(), s = getComputedStyle(e); b.said = new Map; if (s.display !== 'inline') { b.room = r.width - (parseFloat(s.paddingLeft) + parseFloat(s.paddingRight)) * .6 - 4; for (const [k, v] of [['box-sizing', 'border-box'], ['width', r.width + 'px'], ['height', r.height + 'px'], ['text-align', 'center'], ['white-space', 'nowrap']]) set(e, k, v); if (/flex|grid/.test(s.display)) set(e, 'justify-content', 'center'); } }
  for (const n of [...b.said.keys()]) if (n.parentNode !== e) b.said.delete(n); const T = []; for (const n of e.childNodes) { if (n.nodeType === 3) { const q = b.said.get(n); if (!q) b.said.set(n, { own: n.data, put: null }); else if (n.data !== q.put) q.own = n.data; T.push(n); } else if (n.nodeType === 1 && n !== b.tag) set(n, 'display', 'none'); }
  const first = T.find(n => b.said.get(n).own.trim()); if (first) { b.tag?.remove(); b.tag = null; } else if (!b.tag?.isConnected) { b.tag = document.createElement('span'); b.tag.setAttribute('data-phyzome-layer', ''); b.tag.textContent = text; e.append(b.tag); }
  for (const n of T) { const v = n === first ? text : ''; b.said.get(n).put = v; if (n.data !== v) n.data = v; }
  if (new_ && b.room > 0) { const r = document.createRange(); r.selectNodeContents(e); const w = r.getBoundingClientRect().width; if (w > b.room) set(e, 'font-size', (parseFloat(getComputedStyle(e).fontSize) * Math.max(.6, b.room / w)).toFixed(2) + 'px'); }
}
function uncover(b) { if (!b.said) return; for (const [n, q] of b.said) if (n.data === q.put) n.data = q.own; b.said = null; b.tag?.remove(); b.tag = null; for (const n of b.el.children) give(n, 'display'); give(b.el, 'box-sizing', 'width', 'height', 'text-align', 'white-space', 'justify-content', 'font-size'); }
/** What is no button by itself becomes one for the keyboard and for screen readers; a moment after the page stands, so that a framework finds its page as it left it. */
let ready2 = false; const makes = () => { ready2 = true; for (const b of bodies.values()) if (b.made && !b.done) { b.done = true; const el = b.el; b.had = { ...b.had, role: el.getAttribute('role'), tabindex: el.getAttribute('tabindex') }; if (!el.hasAttribute('role')) el.setAttribute('role', 'button'); if (!el.hasAttribute('tabindex')) el.setAttribute('tabindex', '0'); } };
document.addEventListener('keydown', e => { if (e.key === 'Tab') makes(); }, true);
function pressed(ev) {
  let b; for (let e = ev.target; e && !b?.plays; e = e.parentElement) b = bodies.get(e); if (!b?.plays || ev.defaultPrevented) return; if (b.el.localName === 'a' && b.el.getAttribute('href')?.startsWith('#')) ev.preventDefault();
  const mine = named(b.el), other = mine && key !== null && key !== mine; if (state !== 'rest' && !other) { stop(); return; } button = b.el; key = songOf(b.el); byCode = false; play();
}
document.addEventListener('click', pressed);
document.addEventListener('keydown', e => { if (e.key === 'Escape' && state !== 'rest') stop(); const b = bodies.get(e.target); if (b?.plays && b.made && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); if (!e.repeat) b.el.click(); } if (e.repeat && e.key === 'Enter' && b?.plays) e.preventDefault(); });
document.addEventListener('visibilitychange', () => { if (document.hidden && turn) turn(); if (document.hidden && state !== 'rest' && (settings(button).hidden === 'stop')) stop(true); else if (document.hidden && moving && stopped < Infinity) settled(); });
addEventListener('pagehide', () => { stop(true); settled(); });

/* ---------------------------------------- finding the elements, now and later */
const fresh = new Set; let stale = false;
const sight = new IntersectionObserver(l => { for (const e of l) { const b = bodies.get(e.target); if (b) { b.seen = e.isIntersecting; if (b.seen && !moving) b.flower?.paint(0, 0); } } }, { rootMargin: '90px' });
const sizes = new ResizeObserver(l => { for (const e of l) { const b = bodies.get(e.target); if (!b) continue; if (!moving) b.flower?.paint(0, 0); if (b.up && b.size && (Math.abs(b.size[0] - (b.el.offsetWidth ?? b.size[0])) > .6 || Math.abs(b.size[1] - (b.el.offsetHeight ?? b.size[1])) > .6)) { again(b); } } });
function again(b) { b.down(); for (const h of b.hid ?? []) give(h); b.hid = null; twins.delete(b); fresh.add(b); stale = true; }
function adopt(el) { if (bodies.has(el)) return; for (const k of ['dance', 'shape']) for (const w of wordsOn(el, k)) watch(null, w[2]); if (el.dataset.song) watch(nameOf(el.dataset.song)); const b = new Body(el); bodies.set(el, b); sight.observe(el); sizes.observe(el);
  if (b.plays) { if (!/^(button|a|input|summary)$/.test(el.localName)) { b.made = true; if (ready2) makes(); } if (state !== 'rest') label(b); if (begun) { if (!songURL) fetchSoon(); else if (state === 'rest' && song && !moving) wind(); } }
  const c = carried.get(el); carried.delete(el); if (moving) { if (c && shownT - c.at < .3) { b.past = c; b.seen = c.seen; } if (state === 'play' && (shownT > .3 || performance.now() - (wished.get(el) ?? -999) < 100)) b.born = shownT + .02; }
  for (const m of b.moves) m.shape?.(); if (moving) { fresh.add(b); } if (b.show) b.company(); }
const carried = new WeakMap, wished = new WeakMap; // wished: when the page last changed a word
function release(el) { const b = bodies.get(el); if (!b) return; if (moving && b.up) carried.set(el, b.parting()); b.leave(); for (const h of b.hid ?? []) give(h); twins.delete(b); fresh.delete(b); bodies.delete(el); given.delete(el);
  if (b.plays && state !== 'rest' && !byCode) setTimeout(() => { if (state !== 'rest' && ![...bodies.values()].some(b => b.plays)) stop(); }, 1000); } // another page of the same app, without a button: nobody could stop it any more
const all = n => { if (n.nodeType !== 1) return []; const r = document.evaluate('descendant-or-self::*[@*[starts-with(name(),"data-dance")]]', n, null, 7, null), o = []; for (let i = 0; i < r.snapshotLength; i++) if (marked(r.snapshotItem(i))) o.push(r.snapshotItem(i)); return o; };
const watched = new Set(['data-dance', 'data-shape', 'class']);
/** The names of the attributes to look after: they grow with the songs. */
function watch(name, attr) { const n = watched.size; if (attr) watched.add(attr); if (name) watched.add('data-dance-' + name).add('data-shape-' + name); if (watched.size > n) look(); }
/** The page has given an element another word. One place takes two changes a second, another song counts as one; what comes faster waits and is put together, or it would flash. */
const swaps = new WeakMap, waits = new Set;
function worded(el) {
  const b = bodies.get(el), on = marked(el); if (b ? b.sign === sign(el) : !on) return false;
  const later = ms => { if (!waits.has(el)) { waits.add(el); setTimeout(() => { waits.delete(el); if (el.isConnected && worded(el)) adopt(el); }, ms); } return false; };
  if (moving && b && state === 'wait' && performance.now() - asking < 450) { wished.set(el, performance.now()); return later(460 + asking - performance.now()); } // the other song is about to begin: both changes in one
  if (moving) { let top = el; for (let e = el.parentElement; e; e = e.parentElement) if (bodies.get(e)?.moves.some(m => m.pose || m.letters)) top = e; const now = performance.now(), L = (swaps.get(top) ?? []).filter(x => now - x < 1100), all = now - turnedAt < 1100 ? [...L, turnedAt].sort((a, b) => a - b) : L;
    if (now - (L.at(-1) ?? -99) > 60) { if (all.length > 1) return later(all.at(-2) + 1110 - now); L.push(now); swaps.set(top, L); } }
  release(el); if (!on) return false; if (moving) wished.set(el, performance.now()); for (const k of ['dance', 'shape']) for (const w of wordsOn(el, k)) watch(null, w[2]); return true;
}
const eyes = new MutationObserver(list => {
  const out = new Set, inn = new Set, worn = new Set, grown = new Set;
  for (const m of list) { if (m.target.nodeType === 1 && m.target.closest('[data-phyzome-layer]')) continue; const ours = n => n.nodeType === 1 && n.hasAttribute('data-phyzome-layer');
    if (m.attributeName === 'class') { if (moving) worn.add(m.target); continue; }
    if (m.type === 'attributes') { if (worded(m.target)) inn.add(m.target); continue; }
    const B = m.type === 'characterData' ? bodies.get(m.target.parentElement) : bodies.get(m.target); if (B?.said) cover(B, B.el.dataset.playing); if (m.type === 'childList') grown.add(m.target);
    if (m.type === 'characterData' || [...m.addedNodes, ...m.removedNodes].some(n => !ours(n))) { if (moving) { stale = true; for (let e = m.target.nodeType === 1 ? m.target : m.target.parentElement; e; e = e.parentElement) { const b = bodies.get(e); if (b?.text && b.up && !fresh.has(b)) again(b); } } }
    for (const n of m.removedNodes) for (const e of all(n)) out.add(e); for (const n of m.addedNodes) for (const e of all(n)) inn.add(e); }
  for (const e of out) if (!e.isConnected) release(e); for (const e of inn) if (e.isConnected && marked(e)) adopt(e);
  for (const e of grown) if (e.isConnected) for (const b of [...bodies.values()]) if (b.show && b.el.contains(e)) b.company();
  for (const e of worn) for (const b of bodies.values()) if (b.up) { const g = b.moves.find(m => m.scan); if (g && e === b.el || b.text && e.contains(b.el)) again(b); else if (g && b.el.contains(e)) { g.fresh(e); stale = true; } }
}), look = () => eyes.observe(root, { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: [...watched] });
if (ME?.dataset.song) watch(nameOf(ME.dataset.song)); look();

/** The instrument is fetched once the page stands, unless the visitor saves data; then the press fetches it. */
let begun = false;
function fetchSoon() {
  const first = [...bodies.values()].find(b => b.plays)?.el, u = ME?.dataset.song ?? first?.dataset.song; if (!u) return;
  const ready = () => { if (!navigator.connection?.saveData || [...bodies.values()].some(b => b.flower)) load(u).catch(x => console.error('PHYZOME: ' + x.message)); }, soon = () => (window.requestIdleCallback ?? setTimeout)(ready, { timeout: 1500 }); document.readyState === 'complete' ? soon() : addEventListener('load', soon);
}
function begin() { begun = true; for (const e of all(root)) adopt(e); fetchSoon(); const l = () => setTimeout(makes, 1200); document.readyState === 'complete' ? l() : addEventListener('load', l); }
document.readyState === 'loading' ? document.addEventListener('DOMContentLoaded', begin) : begin();
window.dispatchEvent(new Event('phyzome')); // for code that was there first
}
})();
