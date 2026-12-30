// The compiler names the calls that take and give back memory after itself; phyzome.js knows them as sound_alloc and sound_free.
//   node scripts/name-calls.mjs BUILT.wasm OUT.wasm
import { readFileSync, writeFileSync } from 'node:fs'
const [from, to] = process.argv.slice(2), b = readFileSync(from)
const names = () => WebAssembly.Module.exports(new WebAssembly.Module(b)).map(x => x.name)
const old = names().find(n => /^[a-z]+_alloc$/.test(n))?.split('_')[0]
if (old?.length !== 5) throw Error('no call for memory with a name of five letters before _alloc')
for (const n of names()) if (n.includes(old + '_')) {
  const entry = Buffer.concat([Buffer.from([n.length]), Buffer.from(n)]), at = b.indexOf(entry)
  if (at < 0 || b.indexOf(entry, at + 1) >= 0) throw Error(n + ' is not there exactly once')
  b.write('sound', at + 1 + n.indexOf(old), 'latin1')
}
const m = new WebAssembly.Module(b)
if (WebAssembly.Module.imports(m).length) throw Error('it asks the page for something')
writeFileSync(to, b)
