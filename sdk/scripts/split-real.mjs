// Takes the numbers of the real drums and of the guitars out of the instrument, into a file that only a page with such a sound fetches.
//   node scripts/split-real.mjs BUILT.wasm CORE_FOLDER OUT.wasm OUT.bin
// The section "phyzome-real" of OUT.wasm says where they belong: a sum of 8 bytes, then place and length of each, 4 bytes each.
// OUT.bin begins with the same sum, so that one of another build is not taken; then the bytes, one table after the other.
import { createHash } from 'node:crypto'
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
const [from, core, to, real] = process.argv.slice(2), b = readFileSync(from)
const TABLES = [['drums/src/made_blows.blood', 'BLOWS'], ['strings/src/made_guitars.blood', 'LISTS']]

// A list of bytes as the source writes it: b"..." with \xNN and a few short words.
function table([file, name]) {
  const text = readFileSync(join(core, file), 'latin1'), m = text.match(new RegExp(` ${name}: \\[u8; (\\d+)\\] = b"`)), out = []
  for (let i = m.index + m[0].length; text[i] !== '"'; i++) {
    if (text[i] !== '\\') { out.push(text.charCodeAt(i)); continue }
    const c = text[++i]
    if (c === 'x') { out.push(parseInt(text.slice(i + 1, i + 3), 16)); i += 2 } else out.push({ n: 10, r: 13, t: 9, 0: 0, '\\': 92, '"': 34, "'": 39 }[c])
  }
  if (out.length !== +m[1] || out.includes(undefined)) throw Error(`${file} is not read`)
  return Buffer.from(out)
}
const number = at => { let n = 0, k = 0, c; do { c = b[at++]; n += (c & 127) * 2 ** k; k += 7 } while (c > 127); return [n, at] }
const signed = at => { let n = 0, k = 0, c; do { c = b[at++]; n |= (c & 127) << k; k += 7 } while (c > 127); return [k < 32 && c & 64 ? n | -1 << k : n, at] }
const packed = n => { const o = []; do { o.push(n & 127 | (n > 127 ? 128 : 0)); n = Math.floor(n / 128) } while (n); return Buffer.from(o) }
const packed_signed = n => { const o = []; for (;;) { const c = n & 127; n >>= 7; if (n === 0 && !(c & 64) || n === -1 && c & 64) { o.push(c); return Buffer.from(o) } o.push(c | 128) } }
const word = n => { const w = Buffer.alloc(4); w.writeUInt32LE(n); return w }
const section = (id, body) => Buffer.concat([Buffer.from([id]), packed(body.length), body])

const tables = TABLES.map(t => { const bytes = table(t), at = b.indexOf(bytes); if (at < 0 || b.indexOf(bytes, at + 1) >= 0) throw Error(t[1] + ' is not there exactly once'); return { bytes, at } })
const out = [b.subarray(0, 8)]
let pieces = []
for (let at = 8; at < b.length;) {
  const id = b[at], [size, start] = number(at + 1), end = start + size
  if (id === 12) { at = end; continue } // the number of pieces, which changes; only needed where code names a piece
  if (id !== 11) { out.push(b.subarray(at, end)); at = end; continue }
  let [n, p] = number(start)
  for (; n; n--) {
    if (b[p] !== 0 || b[p + 1] !== 0x41) throw Error('a piece of memory of another kind')
    let [place, q] = signed(p + 2), long; if (b[q++] !== 0x0b) throw Error('a place that is worked out')
    ;[long, q] = number(q)
    const inside = tables.filter(t => t.at >= q && t.at + t.bytes.length <= q + long).sort((x, y) => x.at - y.at)
    let done = q
    for (const t of inside) { t.place = (place + t.at - q) >>> 0; if (t.at > done) pieces.push([place + done - q, b.subarray(done, t.at)]); done = t.at + t.bytes.length }
    if (q + long > done) pieces.push([place + done - q, b.subarray(done, q + long)])
    p = q + long
  }
  out.push(section(11, Buffer.concat([packed(pieces.length), ...pieces.flatMap(([place, x]) => [Buffer.from([0, 0x41]), packed_signed(place | 0), Buffer.from([0x0b]), packed(x.length), x])])))
  at = end
}
if (tables.some(t => t.place === undefined)) throw Error('a table lies across two pieces')
const places = Buffer.concat(tables.flatMap(t => [word(t.place), word(t.bytes.length)])), sum = createHash('sha256').update(places).update(Buffer.concat(tables.map(t => t.bytes))).digest().subarray(0, 8)
const name = Buffer.from('phyzome-real')
const all = Buffer.concat([...out, section(0, Buffer.concat([packed(name.length), name, sum, places]))])
new WebAssembly.Module(all)
writeFileSync(to, all)
writeFileSync(real, Buffer.concat([sum, ...tables.map(t => t.bytes)]))
