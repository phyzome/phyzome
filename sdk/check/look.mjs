// Pictures at rest, while it plays and after stopping.   node look.mjs PAGE NAME FOLDER [SECONDS ...]
import {chrome,serve,sleep} from './chrome.mjs';import {writeFileSync as W} from 'node:fs';
const [page,name,dir,...at]=process.argv.slice(2),s=await serve();
for(const[w,h,k]of[[1440,900,'desk'],[390,844,'phone']]){const c=await chrome({w,h,touch:w<800,scale:1,strict:true});c.listen('Runtime.consoleAPICalled',e=>console.log(k,e.type,e.args.map(a=>a.value||a.description).join(' ')));
 await c.go(s.url+page);await sleep(2500);const H=await c.js('document.documentElement.scrollHeight'),W0=await c.js('document.documentElement.scrollWidth');
 // the whole page in one tall window, so that everything is in view and dances
 const rest=await c.shot(true);W(`${dir}/${name}-${k}-rest.png`,rest);const p=await c.js("(()=>{const r=document.querySelector('[data-dance^=play]').getBoundingClientRect();return[r.left+r.width/2,r.top+r.height/2]})()");
 await c.send('Emulation.setDeviceMetricsOverride',{width:w,height:h,deviceScaleFactor:1,mobile:w<800});await c.click(...p);for(let i=0;i<300&&!await c.js('phyzome.playing');i++)await sleep(10);
 const n=Math.ceil(H/h);let i=0;for(const t of at){while((await c.js('phyzome.now()?.time??0'))<0)await sleep(20);await sleep(i?300:+t*1000);await c.js(`scrollTo(0,${Math.min(H-h,i*h)})`);await sleep(700);W(`${dir}/${name}-${k}-${i}.png`,await c.shot());console.log(k,i,JSON.stringify(await c.js('phyzome.now()')),'wide',await c.js('document.documentElement.scrollWidth'),'of',W0,'high',await c.js('document.documentElement.scrollHeight'),'of',H);if(++i>=n)break}
 await c.send('Input.dispatchMouseEvent',{type:'mouseMoved',x:2,y:2});await c.js('scrollTo(0,0);document.activeElement.blur();phyzome.stop()');await sleep(3000);const a=await c.shot(true);console.log(k,'same picture after',rest.equals(a),'errors',c.errors.length,c.errors[0]??'');if(!rest.equals(a))W(`${dir}/${name}-${k}-after.png`,a);await c.close()}
s.close();
