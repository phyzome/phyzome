// The real drums and the guitars are a file of their own: who fetches it, and what is said when it is not there. Muted, a minute.   node real.mjs
import {readFileSync as R} from 'node:fs';import {chrome,serve,sleep} from './chrome.mjs';let bad=0;const ok=(v,t)=>{if(!v)bad++;console.log((v?'ok    ':'FAIL  ')+t)};
const here=f=>new URL('../'+f,import.meta.url),FILE='phyzome-real.bin',s=await serve(),js=R(here('phyzome.js')),wasm=R(here('phyzome.wasm')),other=Buffer.from(R(here(FILE)));other[0]^=1;
for(const d of['bare','other']){s.put(`/${d}/phyzome.js`,js);s.put(`/${d}/phyzome.wasm`,wasm)}s.put(`/other/${FILE}`,other);
const old=Buffer.from(wasm);for(let i=0;(i=old.indexOf('phyzome-real',i))>=0;)old[i]=95;s.put('/old/phyzome.js',js);s.put('/old/phyzome.wasm',old);
for(const [name,from,song,fetched,plays,says] of [['a song without them fetches nothing more','/','/songs/corner-dust.json',0,true],['a song with them fetches the file once, and sounds','/','/check/real.json',1,true],['the file is missing','/bare/','/check/real.json',1,false,'was not found (404). This song needs it'],['the file is from another build','/other/','/check/real.json',1,false,'does not belong to this phyzome.wasm'],['phyzome.wasm is from before','/old/','/check/real.json',0,false,'phyzome.wasm is older than phyzome.js']]){
 const c=await chrome({w:800,h:600,strict:true}),said=[];c.listen('Runtime.consoleAPICalled',e=>said.push(e.args.map(a=>a.value||a.description).join(' ')));s.asked.length=0;
 await c.go(s.make(`<!doctype html><meta charset=utf-8><script src="${from}phyzome.js" data-song="${song}" defer></script><h1 data-dance="jump">Hello</h1><button data-dance=play>Play</button>`));await sleep(1000);
 await c.js("window.TOP=0;{const s=AudioBufferSourceNode.prototype.start;AudioBufferSourceNode.prototype.start=function(...a){for(const v of this.buffer.getChannelData(0))TOP=Math.max(TOP,Math.abs(v));return s.apply(this,a)}};1");
 await c.js("document.querySelector('button').focus()");await c.key('Enter');await sleep(3000);
 const r=await c.js("({plays:phyzome.playing,top:TOP})"),n=new Set(s.asked.filter(x=>x.endsWith(FILE))).size;
 ok(r.plays===plays&&(plays?r.top>.01:r.top===0)&&n===fetched&&(says?said.some(t=>t.includes(says)):!said.length),`${name}${said[0]?': '+said[0]:''}`);await c.close()}
// A file that comes late, or never: the song that plays plays on, a song without drums does not wait, and who waits for nothing is told so.
s.put('/late.bin',R(here(FILE)),4000);s.put('/never.bin','',Infinity);
{const c=await chrome({w:400,h:300});await c.go(s.url+'check/blank.html');
 const r=await c.js(`(async()=>{const text=async f=>(await fetch(f)).text(),plain=await text('/songs/corner-dust.json'),drums=await text('/check/real.json'),out={};
  for(const file of['late','never']){const w=new Worker('/phyzome.js'),on={},t={},wait=(k,ms)=>new Promise(r=>{on[k]=r;setTimeout(()=>r(null),ms)});let n=0,t0;
   w.onmessage=({data:d})=>{if(d.is==='piece'){if(n<40)w.postMessage({do:'piece',run:1,n:++n});t.pieces=n;if(t0&&performance.now()-t0<3000)t.meanwhile=(t.meanwhile||0)+1}else on[d.id]?.({...d,ms:performance.now()-t0})};
   const song=(id,text,real)=>w.postMessage({do:'song',id,text,engine:location.origin+'/phyzome.wasm',real:location.origin+'/'+real});
   song(1,plain,'none');await wait(1,9000);w.postMessage({do:'go',run:1,from:0,loop:true});w.postMessage({do:'piece',run:1,n:0});
   t0=performance.now();song(2,drums,file+'.bin');
   if(file==='late')t.drums=await wait(2,9000);
   else{const told=wait(2,34000);await new Promise(r=>setTimeout(r,500));song(3,plain,'none');t.plain=await wait(3,5000);t.told=await told}
   w.terminate();out[file]=t}return out})()`);
 ok(r.late.meanwhile>4&&r.late.drums?.is==='song'&&r.late.drums.ms>3900,`the file takes 4 s: ${r.late.meanwhile} pieces of the other song meanwhile, ready after ${Math.round(r.late.drums?.ms)} ms`);
 ok(r.never.meanwhile>4&&r.never.plain?.is==='song'&&r.never.plain.ms<2000&&r.never.told?.text.includes('did not come within 30 seconds'),`the file never comes: a song without drums is ready after ${Math.round(r.never.plain?.ms)} ms, and: ${r.never.told?.text}`);await c.close()}
s.close();
// Whoever uses the instrument without phyzome.js and forgets the file gets an answer, not silence.
const x=new WebAssembly.Instance(new WebAssembly.Module(wasm)).exports,t=R(here('check/real.json')),p=x.sound_alloc(t.length,16)>>>0,o=x.sound_alloc(4096,16)>>>0;new Uint8Array(x.memory.buffer,p,t.length).set(t);
const h=x.web_open(p,t.length,o,4096),why=Buffer.from(x.memory.buffer,o,300).toString().split('\0')[0];ok(!h&&why.includes(FILE),'the instrument alone refuses: '+why);
console.log(bad?bad+' FAILED':'all good');process.exit(bad?1:0)
