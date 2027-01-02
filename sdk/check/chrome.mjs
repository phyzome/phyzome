// Chrome without a window and always muted, driven from Node with nothing installed.
import {spawn} from 'node:child_process';import {mkdtempSync,rmSync} from 'node:fs';import {tmpdir} from 'node:os';import {join,extname} from 'node:path';import {createServer} from 'node:http';import {readFile} from 'node:fs/promises';
import {homedir} from 'node:os';import {globSync} from 'node:fs';
const SHELL=globSync(join(homedir(),'Library/Caches/ms-playwright/chromium_headless_shell-*/*/chrome-headless-shell'))[0];
if(!process.env.CHROME&&!SHELL){console.error('No browser: npx playwright install chromium-headless-shell, or name one with CHROME=/path/to/chrome-headless-shell');process.exit(1)}
export const sleep=ms=>new Promise(r=>setTimeout(r,ms));
export async function chrome({strict=false,w,h,scale=1,reduced=false,touch=false}){
  const dir=mkdtempSync(join(tmpdir(),'sdk-'));
  const p=spawn(process.env.CHROME||SHELL,['--mute-audio','--remote-debugging-port=0','--no-first-run','--allow-file-access-from-files','--hide-scrollbars',strict?'--autoplay-policy=document-user-activation-required':'--autoplay-policy=no-user-gesture-required',`--user-data-dir=${dir}`,`--window-size=${w},${h}`,'about:blank'],{stdio:['ignore','ignore','pipe']});
  // whatever ends this check, also a failure or Ctrl-C, ends its browser too
  const end=()=>{if(p.exitCode===null)p.kill('SIGKILL');try{rmSync(dir,{recursive:true,force:true,maxRetries:5,retryDelay:100})}catch{}};process.on('exit',end);for(const k of['SIGINT','SIGTERM','SIGHUP','SIGALRM'])process.once(k,()=>process.exit(1));
  // and if this check is killed outright, a small watcher ends the browser: an open one holds the Mac's sound output
  spawn('/bin/sh',['-c',`while kill -0 ${process.pid} 2>/dev/null && kill -0 ${p.pid} 2>/dev/null; do sleep 1; done; kill -0 ${p.pid} 2>/dev/null && { kill -9 ${p.pid}; sleep 1; rm -rf '${dir}'; }`],{detached:true,stdio:'ignore'}).unref();
  const base=await new Promise((ok,no)=>{let s='';p.stderr.on('data',d=>{s+=d;const m=s.match(/ws:\/\/([^/]+)\//);if(m)ok(m[1])});setTimeout(()=>no(Error('Chrome did not start')),15000).unref()});
  const page=(await (await fetch(`http://${base}/json`)).json()).find(t=>t.type==='page');
  const ws=new WebSocket(page.webSocketDebuggerUrl);await new Promise(r=>ws.onopen=r);
  let id=0;const wait=new Map(),on={};
  ws.onmessage=m=>{const d=JSON.parse(m.data);if(d.id){const[ok,no]=wait.get(d.id);wait.delete(d.id);d.error?no(Error(d.error.message)):ok(d.result)}else (on[d.method]||[]).forEach(f=>f(d.params))};
  const send=(method,params={})=>new Promise((ok,no)=>{wait.set(++id,[ok,no]);ws.send(JSON.stringify({id,method,params}))});
  const errors=[];const listen=(m,f)=>(on[m]??=[]).push(f);
  listen('Runtime.exceptionThrown',e=>errors.push(e.exceptionDetails.exception?.description||e.exceptionDetails.text));
  listen('Runtime.consoleAPICalled',e=>e.type==='error'&&errors.push(e.args.map(a=>a.value||a.description).join(' ')));
  await send('Page.enable');await send('Runtime.enable');await send('Network.enable');
  await send('Emulation.setDeviceMetricsOverride',{width:w,height:h,deviceScaleFactor:scale,mobile:touch});
  if(touch)await send('Emulation.setTouchEmulationEnabled',{enabled:true});
  if(reduced)await send('Emulation.setEmulatedMedia',{features:[{name:'prefers-reduced-motion',value:'reduce'}]});
  const js=async x=>{const r=await send('Runtime.evaluate',{expression:x,awaitPromise:true,returnByValue:true,userGesture:!strict});if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description||'error in the page');return r.result.value};
  const go=async u=>{const l=new Promise(r=>listen('Page.loadEventFired',r));await send('Page.navigate',{url:u});await l;await js('document.fonts.ready.then(()=>1)')};
  const click=async(x,y)=>{for(const type of['mousePressed','mouseReleased'])await send('Input.dispatchMouseEvent',{type,x,y,button:'left',clickCount:1})};
  const key=async(k,code=k)=>{const v={Enter:13,Escape:27,Tab:9,' ':32}[k];for(const type of['keyDown','keyUp'])await send('Input.dispatchKeyEvent',{type,key:k,code,windowsVirtualKeyCode:v,...(type==='keyDown'&&(k==='Enter'||k===' ')?{text:k==='Enter'?'\r':' '}:{})})};
  const shot=async full=>Buffer.from((await send('Page.captureScreenshot',{format:'png',captureBeyondViewport:!!full})).data,'base64');
  const close=async()=>{const gone=new Promise(r=>p.once('exit',r));send('Browser.close').catch(()=>{});await Promise.race([gone,sleep(4000)]);ws.close();if(p.exitCode===null)p.kill();await sleep(300);rmSync(dir,{recursive:true,force:true,maxRetries:5})};
  return{send,listen,js,go,click,key,shot,errors,close};
}
// the page's own folder on a free port of this Mac, gone when the check ends
export async function serve(root=join(import.meta.dirname,'..')){const T={'.html':'text/html','.js':'text/javascript','.json':'application/json','.md':'text/plain','.woff2':'font/woff2','.m4a':'audio/mp4','.wasm':'application/wasm','.svg':'image/svg+xml','.png':'image/png','.webp':'image/webp','.mp4':'video/mp4'},asked=[],made=new Map,late=new Map;
  const s=createServer(async(q,r)=>{const p=new URL(q.url,'http://x').pathname;asked.push(p);if(made.has(p)){const ms=late.get(p)??0;if(ms===Infinity)return;if(ms)await sleep(ms);r.writeHead(200,{'content-type':T[extname(p)]||'application/octet-stream'});return r.end(made.get(p))}try{const b=await readFile(join(root,decodeURIComponent(p)));r.writeHead(200,{'content-type':T[extname(p)]||(p==='/'?'text/html':'application/octet-stream')});r.end(b)}catch{r.writeHead(404);r.end()}});
  const s_url=()=>`http://127.0.0.1:${s.address().port}/`;await new Promise(r=>s.listen(+(process.env.PORT||8882),'127.0.0.1',r));return{url:`http://127.0.0.1:${s.address().port}/`,asked,put:(p,b,ms=0)=>{made.set(p,b);late.set(p,ms)},make:html=>{const p=`/made-${made.size}.html`;made.set(p,html);return s_url()+p.slice(1)},close:()=>{s.closeAllConnections();s.close()}}}
