// Measures flashing in a real, muted run, from the pictures Chrome really shows.
//   node flash.mjs URL (or . for this page) WIDTH HEIGHT SECONDS SELECTOR-TO-PRESS [--reduced] [--scroll=PIXELS]
//   node flash.mjs . WIDTH HEIGHT 0 show --steps=FROM,TO   not a run: every one of the show's 60 pictures a second, drawn in turn, no gaps
// The web's rule (WCAG 2.3.1): no more than three flashes in any second over a quarter of a 10-degree field.
// The field is 341 x 256 page points, the usual reading of the rule. A flash is a pair of opposing changes:
//   light: relative luminance changes by 0.1 or more and the darker side is under 0.8
//   red:   (R-G-B)*320 changes by more than 20 and one side is saturated red (R/(R+G+B) at least 0.8)
// Counted in two ways, the worst place and the worst second of each:
//   same spot:  a quarter of the field where every point itself flashes that often
//   together:   a quarter of the field changing one way within 1/15 s (the way that most points go), then a quarter the other way;
//               it also counts different points in turn
import {spawn} from 'node:child_process';import {chrome,serve,sleep} from './chrome.mjs';
let [url,W,H,secs,sel]=process.argv.slice(2);const own=url[0]==='.'&&await serve();if(own)url=own.url+url.slice(2);const w=+W,h=+H,scroll=+(process.argv.find(a=>a.startsWith('--scroll='))||'=0').split('=')[1];
const CELL=4,gw=Math.floor(w/CELL),gh=Math.floor(h/CELL),n=gw*gh;
const c=await chrome({w,h,reduced:process.argv.includes('--reduced')});
await c.go(url);await sleep(700);if(scroll)await c.js(`scrollTo(0,${scroll})`);if(process.argv.includes('--center')){await c.js(`document.querySelector(${JSON.stringify(sel)}).scrollIntoView({block:'center'})`);await sleep(400)} // --center: what is pressed stands in the middle

const shots=[];let go=true;
c.listen('Page.screencastFrame',f=>{c.send('Page.screencastFrameAck',{sessionId:f.sessionId}).catch(()=>{});if(go)shots.push([f.metadata.timestamp,Buffer.from(f.data,'base64')])});
const steps=(process.argv.find(a=>a.startsWith('--steps='))||'').slice(8).split(',').map(Number);let plays=true,stall=0;
const lateBy=+(process.argv.find(a=>a.startsWith('--late='))||'=0').split('=')[1],tells=process.argv.includes('--tell');let track=null; // --late=MS: a busy device, the page stands still for up to MS again and again. --tell: the worst second, picture by picture
if(steps.length===2){await c.js("Promise.all([import('/show.js'),fetch('/sound/show.json').then(r=>r.json())]).then(([m,d])=>{window.S=m.make(d);S.draw(0);return 1})");
  for(let i=Math.round(steps[0]*60);i<=steps[1]*60;i++){await c.js(`S.draw(${i/60});new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>r(1))))`);shots.push([i/60,Buffer.from((await c.send('Page.captureScreenshot',{format:'jpeg',quality:92,clip:{x:0,y:0,width:w,height:h,scale:.5}})).data,'base64')])}}
else{await c.js('window.stall=0;{let l=0;(function f(t){if(l)stall=Math.max(stall,t-l);l=t||0;requestAnimationFrame(f)})()}1');
await c.send('Page.startScreencast',{format:'jpeg',quality:92,maxWidth:Math.ceil(w/2),maxHeight:Math.ceil(h/2),everyNthFrame:1});
await c.js(`document.querySelector(${JSON.stringify(sel)}).dispatchEvent(new MouseEvent('click',{bubbles:true}))`);
if(lateBy)await c.js(`(function f(){const e=performance.now()+${lateBy}*(.3+.7*Math.random());while(performance.now()<e);setTimeout(f,60+Math.random()*260)})();1`);
if(tells)await c.js(`window.track=[];(function f(s){track.push([(performance.timeOrigin+performance.now())/1000,phyzome.now()?.time??-1,...[...document.querySelectorAll('[data-dance]')].map(e=>e.style.translate+' '+e.style.rotate+' '+e.style.scale)]);requestAnimationFrame(f)})();1`);
const every=+(process.argv.find(a=>a.startsWith('--again='))||'=0').split('=')[1];if(every)await c.js(`setInterval(()=>document.querySelector(${JSON.stringify(sel)}).click(),${every});1`); // --again=MS: pressed over and over
if(process.argv.includes('--switch'))await c.js(`{const b=[...document.querySelectorAll('.cover[data-id]')];let i=0;setInterval(()=>b[i=(i+3)%b.length].click(),450)};1`); // another cover again and again
if(process.argv.includes('--keys'))await c.js(`{let i=0;setInterval(()=>{i++;if(i%8===0){const n=document.querySelectorAll('.kn')[i/8%6];n?.dispatchEvent(new KeyboardEvent('keydown',{key:i%16?'End':'Home'}))}},90)};1`); // knobs in haste
await sleep(secs*500);plays=await c.js("phyzome.state!=='rest'");await sleep(secs*500);go=false;await c.send('Page.stopScreencast');stall=await c.js('stall');if(tells)track=await c.js('track')}
const errs=c.errors;await c.close();own&&own.close();
const raw=await new Promise((ok,no)=>{const p=spawn('ffmpeg',['-v','error','-f','image2pipe','-c:v','mjpeg','-i','-','-vf',`scale=${gw}:${gh}:flags=area`,'-fps_mode','passthrough','-f','rawvideo','-pix_fmt','rgb24','-']),o=[];p.stdout.on('data',d=>o.push(d));p.stderr.on('data',d=>process.stderr.write(d));p.on('close',k=>k?no(Error('ffmpeg')):ok(Buffer.concat(o)));p.stdin.on('error',()=>{});for(const s of shots)p.stdin.write(s[1]);p.stdin.end()});
const F=Math.min(shots.length,Math.floor(raw.length/(n*3))),T=shots.map(s=>s[0]-shots[0][0]);
const LIN=Float32Array.from({length:256},(_,i)=>{const v=i/255;return v<=.04045?v/12.92:((v+.055)/1.055)**2.4});
// for every point: when it changed, and which way
function changes(kind){const ev=[],lo=new Float32Array(n),hi=new Float32Array(n),dir=new Int8Array(n),sl=new Uint8Array(n),sh=new Uint8Array(n);
  for(let f=0;f<F;f++){const up=[],down=[];for(let i=0,o=f*n*3;i<n;i++,o+=3){const R=LIN[raw[o]],G=LIN[raw[o+1]],B=LIN[raw[o+2]];let v,s=0;if(kind==='light')v=.2126*R+.7152*G+.0722*B;else{v=Math.max(0,R-G-B)*320;s=R/(R+G+B+1e-6)>=.8&&R>.02?1:0}
      if(!f){lo[i]=hi[i]=v;sl[i]=sh[i]=s;continue}
      if(v<lo[i]){lo[i]=v;sl[i]=s}if(v>hi[i]){hi[i]=v;sh[i]=s}
      const rise=kind==='light'?v-lo[i]>=.1&&lo[i]<.8:v-lo[i]>20&&(s||sl[i]),fall=kind==='light'?hi[i]-v>=.1&&v<.8:hi[i]-v>20&&(s||sh[i]);
      if(rise&&dir[i]!==1){up.push(i);dir[i]=1;hi[i]=v;sh[i]=s;lo[i]=v;sl[i]=s}else if(fall&&dir[i]!==-1){down.push(i);dir[i]=-1;lo[i]=v;sl[i]=s;hi[i]=v;sh[i]=s}
      else if(dir[i]===1&&v>=hi[i]){lo[i]=v;sl[i]=s}else if(dir[i]===-1&&v<=lo[i]){hi[i]=v;sh[i]=s}}
    ev.push([up,down])}return ev}
const fw=Math.min(gw,Math.round(341/CELL)),fh=Math.min(gh,Math.round(256/CELL)),QUARTER=Math.round(341/CELL)*Math.round(256/CELL)/4,I=new Int32Array((gw+1)*(gh+1));
const spots=[];for(let y=0;;y+=8){const Y=Math.min(y,gh-fh);for(let x=0;;x+=8){const X=Math.min(x,gw-fw);spots.push([X,Y]);if(X===gw-fw)break}if(Y===gh-fh)break}
function areas(mark){for(let y=0;y<gh;y++){let r=0;for(let x=0;x<gw;x++){r+=mark[y*gw+x];I[(y+1)*(gw+1)+x+1]=I[y*(gw+1)+x+1]+r}}return([x,y])=>I[(y+fh)*(gw+1)+x+fw]-I[y*(gw+1)+x+fw]-I[(y+fh)*(gw+1)+x]+I[y*(gw+1)+x]}
function judge(ev){
  let same={k:0,t:0,at:null},near={3:0,4:0};const cnt=new Uint16Array(n),m=new Uint8Array(n);let a=0;
  for(let f=0;f<F;f++){for(const l of ev[f])for(const i of l)cnt[i]++;while(T[f]-T[a]>1){for(const l of ev[a])for(const i of l)cnt[i]--;a++}
    for(const k of[3,4]){let any=0;for(let i=0;i<n;i++){m[i]=cnt[i]>=k*2?1:0;any+=m[i]}if(any>near[k]*QUARTER){const A=areas(m);for(const q of spots){const x=A(q)/QUARTER;if(x>near[k]){near[k]=x;near.t=T[f];near.at=q}}}}
    for(let k=same.k+1;;k++){let any=0;for(let i=0;i<n;i++){m[i]=cnt[i]>=k*2?1:0;any+=m[i]}if(any<QUARTER)break;const A=areas(m);const s=spots.find(q=>A(q)>=QUARTER);if(!s)break;same={k,t:T[f],at:s}}}
  let tog={k:0,t:0,at:null},most=0;const seq=spots.map(()=>[]);
  for(let f=0;f<F;f++){const v=[0,1].map(d=>{m.fill(0);for(let b=f;b>=0&&T[f]-T[b]<=1/15;b--)for(const i of ev[b][d])m[i]=1;const A=areas(m);return spots.map(A)});
    spots.forEach((s,j)=>{const last=seq[j].at(-1)?.[1],d=v[0][j]===v[1][j]?(last===0?1:0):v[0][j]>v[1][j]?0:1,x=v[d][j];most=Math.max(most,x/(QUARTER*4));if(x>=QUARTER){const q=seq[j];if(!q.length||q[q.length-1][1]!==d)q.push([T[f],d])}})}
  seq.forEach((q,j)=>{for(let i=0,b=0;i<q.length;i++){while(q[i][0]-q[b][0]>1)b++;const k=Math.floor((i-b+1)/2);if(k>tog.k)tog={k,t:q[i][0],at:spots[j]}}});
  return{same,near,tog,most}}
const say=(r)=>`same spot ${r.same.k}${r.same.k>2?` (at ${r.same.t.toFixed(1)} s, x ${r.same.at[0]*CELL} y ${r.same.at[1]*CELL})`:''}, together ${r.tog.k} flashes in the worst second`+(r.tog.k?` (at ${r.tog.t.toFixed(1)} s, x ${r.tog.at[0]*CELL} y ${r.tog.at[1]*CELL})`:'')+`; of the area that counts, ${(r.near[3]*100).toFixed(0)}% flashes 3 times and ${(r.near[4]*100).toFixed(0)}% 4 times; largest change at once ${(r.most*100).toFixed(0)}% of the field`;
const map=(process.argv.find(a=>a.startsWith('--map='))||'').slice(6);
// --map=PREFIX: a picture per kind, each point as bright as its worst second (white = 5 flashes or more)
if(map)for(const k of['light','red']){const ev=changes(k),c=new Uint16Array(n),top=Buffer.alloc(n);let a=0;for(let f=0;f<F;f++){for(const l of ev[f])for(const i of l){c[i]++;top[i]=Math.max(top[i],Math.min(255,Math.floor(c[i]/2)*51))}while(T[f]-T[a]>1){for(const l of ev[a])for(const i of l)c[i]--;a++}}spawn('ffmpeg',['-v','error','-y','-f','rawvideo','-pix_fmt','gray','-s',`${gw}x${gh}`,'-i','-','-vf','scale=iw*2:-1:flags=neighbor',`${map}-${k}.png`],{stdio:['pipe','inherit','inherit']}).stdin.end(top);await sleep(300)}
if(tells){for(const k of['light','red']){const ev=changes(k),{same,near}=judge(ev);if(!same.at&&!near.at)continue;if(near.at&&near[4]){same.at=near.at;same.t=near.t}const[X,Y]=same.at,inn=i=>i%gw>=X&&i%gw<X+fw&&(i/gw|0)>=Y&&(i/gw|0)<Y+fh;console.log(`${k}: ${same.k} in one spot, a quarter is ${QUARTER} points`);
  for(let f=0;f<F;f++)if(T[f]>same.t-1.15&&T[f]<=same.t+.05){const[u,d]=ev[f].map(l=>l.filter(inn).length);const q=track?.findLast(q=>q[0]<=shots[f][0]);if(u+d>40)console.log(`  ${T[f].toFixed(3)} s  song ${q?.[1].toFixed(3)}  brighter ${u}  darker ${d}   ${q?.slice(2).map((x,i)=>x.trim()&&i+': '+x).filter(Boolean).join(' | ')}`)}}}
const L=judge(changes('light')),R=judge(changes('red')),gaps=T.slice(1,F).map((t,i)=>[t-T[i],t]).filter(g=>g[1]>.6).sort((a,b)=>a[0]-b[0]),gap=gaps.at(-1)?.[0]??9; // Chrome sends no picture while nothing moves and now and then skips one; --steps has no gaps
console.log(`${w} x ${h}, ${F} pictures in ${T[F-1]?.toFixed(1)} s, ${(F/T[F-1]).toFixed(0)} a second, longest gap in the recording ${(gap*1000).toFixed(0)} ms, on the page itself ${stall.toFixed(0)} ms${errs.length?', ERRORS '+errs.join(' | '):''}`);
console.log('  light: '+say(L));console.log('  red:   '+say(R));
if(errs.length||!plays||F<8||stall>150){console.log('  NOT MEASURED: '+(errs.length?'errors':!plays?'it did not play':'too few pictures'));process.exit(2)}
const most=+(process.argv.find(a=>a.startsWith('--most='))||'=3').split('=')[1],bad=[L,R].some(r=>r.same.k>most||r.tog.k>most); // --most=2: stricter than the rule, for the page made to be the worst
console.log(bad?'  FAILS the rule':'  passes the rule');process.exit(bad?1:0);
