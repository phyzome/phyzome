// Writes command/src/made_*.blood: the pages of the guide, what `phyzome help "far away"` finds, and the ready sounds.
// Their sources: command/pages/*.md, command/ways.json and ../sounds. With --check it only says whether they are true to these.
//   node command/tools/make-tables.mjs [--check]
import fs from 'node:fs';
import path from 'node:path';
const root = path.resolve(import.meta.dirname, '../..');
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');
const text = (s) => { if (s.includes('"#')) throw new Error(`cannot be quoted: ${s.slice(0, 60)}`); return `r#"${s}"#`; };

const ways = JSON.parse(read('command/ways.json'));
const howFile = `namespace command

// Made by command/tools/make-tables.mjs from command/ways.json. Do not edit.
struct How { id: str, title: str, words: str, about: str, effect: str, changes: str }
const HOW: [How; ${ways.length}] = [
${ways.map((r) => `    How { id: "${r.id}", title: ${text(r.title)}, words: ${text(r.words)}, about: ${text(r.about)}, effect: "${r.effect}", changes: ${text(r.changes.join('\n'))} },`).join('\n')}
]
`;

const list = JSON.parse(read('../sounds/list.json'));
const rules = /const RULES: u64 = (\d+)/.exec(read('one/src/rules.blood'))[1];
const readyFile = `namespace command

// Made by command/tools/make-tables.mjs from ../sounds. Do not edit.
struct Ready { id: str, title: str, words: str, low: f64, high: f64, one_note: bool, gain: f64, drums: str, knobs: str, preset: str }
const READY: [Ready; ${list.length}] = [
${list.map((s) => {
    const { set, sound, licence } = JSON.parse(read(`../sounds/${s.id}.json`));
    if (licence !== 'CC0-1.0') throw new Error(`${s.id}: a ready sound has to be CC0-1.0 and say so`);
    const { title, ...rest } = sound;
    const preset = JSON.stringify({ preset: 1, name: s.id, set, sound: { title, rules: Number(rules), ...rest } });
    return `    Ready { id: "${s.id}", title: ${text(s.title)}, words: ${text(s.words.join(', '))}, low: ${s.keys[0]}.0, high: ${s.keys[1]}.0, one_note: ${s.one_note_at_a_time}, gain: ${(s.gain ?? 1).toFixed(6)}, drums: ${text(Object.entries(s.drums ?? {}).map(([k, d]) => `${k} ${d}`).join(', '))}, knobs: ${text(Object.keys(s.knobs).join(', '))}, preset: ${text(preset)} },`;
  }).join('\n')}
]
`;

const ids = ['song', 'changes', 'sound', 'imitate', 'blocks', 'kit', 'effects', 'effects-each', 'microphones', 'strings', 'skill', 'licences'];
// How the program is called: package brand. The page of the licences says whose it is, and keeps the name it came with.
const NAME = /^pub const NAME: str = "(.*)"$/m.exec(read('brand/src/brand.blood'))[1];
const called = (id, s) => id === 'licences' ? s : s.replace(/\bPHYZOME\b/g, () => NAME);
const page = (id) => called(id, read(`command/pages/${id}.md`).replace('{{language}}', () => read('command/licences/language.txt').trim()).replace('{{song}}', () => read('command/pages/song.md')));
const pagesFile = `namespace command

// Made by command/tools/make-tables.mjs from command/pages. Do not edit.
struct Page { id: str, about: str, text: str }
const PAGES: [Page; ${ids.length}] = [
${ids.map((id) => [id, page(id)]).map(([id, t]) => `    Page { id: "${id}", about: ${text(id === 'skill' ? 'The file to give to an AI agent for good: the page song, with a head' : /^# (.*)$/m.exec(t)[1])}, text: ${text(t.trim() + '\n')} },`).join('\n')}
]
`;
let wrong = 0;
for (const [name, body] of [['made_how', howFile], ['made_ready', readyFile], ['made_pages', pagesFile]]) {
  const file = path.join(root, `command/src/${name}.blood`);
  if (process.argv.includes('--check')) { if (!fs.existsSync(file) || fs.readFileSync(file, 'utf8') !== body) { console.error(`${file} is not true to its source; run command/tools/make-tables.mjs`); wrong = 1; } }
  else { fs.writeFileSync(file, body); console.log(name, body.length); }
}
process.exit(wrong);
