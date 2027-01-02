// Do two builds of the instrument sound the same? Every sample of every song in songs/ and of check/real.json, to its end, and every answer about where the parts are.
//   node scripts/same-sound.mjs OLD.wasm NEW.wasm        Nothing is played. What a build keeps in phyzome-real.bin beside it is put in place.
import { readFileSync, readdirSync } from 'node:fs'
import { dirname, join } from 'node:path'
const songs = join(import.meta.dirname, '../songs'), N = 128
function player(file, text) {
  const m = new WebAssembly.Module(readFileSync(file)), [told] = WebAssembly.Module.customSections(m, 'phyzome-real'), x = new WebAssembly.Instance(m).exports
  if (told) { const real = readFileSync(join(dirname(file), 'phyzome-real.bin')), p = Buffer.from(told); for (let i = 8, from = 8; i < p.length; i += 8) { const n = p.readUInt32LE(i + 4); real.copy(new Uint8Array(x.memory.buffer), p.readUInt32LE(i), from, from + n); from += n } }
  const room = n => x.sound_alloc(n, 16) >>> 0, bytes = n => new Uint8Array(x.memory.buffer, n[0], n[1])
  const p = room(text.length), out = room(1 << 19), l = room(N * 4), r = room(N * 4), at = room(1 << 16); bytes([p, text.length]).set(text)
  const h = x.web_open(p, text.length, out, 1 << 19); if (!h) throw Error(file + ' refuses the song: ' + Buffer.from(bytes([out, 300])).toString().split('\0')[0])
  return { list: Buffer.from(bytes([out, x.web_list(h, out, 1 << 19)])).toString(), next() { x.web_play(h, l, N, r, N); const k = x.web_ask(h, at, 1 << 14); return [[l, N * 4], [r, N * 4], [at, k * 4]].map(q => Buffer.from(bytes(q))) }, loud: () => Math.max(...new Float32Array(x.memory.buffer, l, N).map(Math.abs)) }
}
let bad = 0
for (const f of [...readdirSync(songs).filter(f => f.endsWith('.json')), '../check/real.json']) {
  const text = readFileSync(join(songs, f)), s = JSON.parse(text), long = s.beats * 60 / s.bpm + 4, [a, b] = process.argv.slice(2, 4).map(w => player(w, text)); let first = a.list === b.list ? -1 : 0, peak = 0
  for (let t = 0; t < long && first < 0; t += N / 48000) { const x = a.next(), y = b.next(); peak = Math.max(peak, a.loud()); if (x.some((v, i) => !v.equals(y[i]))) first = t }
  const ok = first < 0 && peak > .01; if (!ok) bad++
  console.log(`${f}: ${ok ? `the same in all ${long.toFixed(0)} seconds, bit for bit` : first < 0 ? 'silent' : `another sound from second ${first.toFixed(2)} on`}`)
}
process.exit(bad ? 1 : 0)
