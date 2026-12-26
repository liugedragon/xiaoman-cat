"use strict";
const iconPath={
 cat:'M3 10 3 3 9 6Q12 5 15 6L21 3V10C25 25-1 25 3 10ZM7 12h1m8 0h1m-7 3q2 3 4 0M2 14h4m12 0h4',
 call:'M3 10v5h5l7 4V5l-7 5ZM18 9q3 3 0 6M20 5q6 7 0 14',
 pet:'M12 21 3 12C-3 5 7-1 12 6 17-1 27 5 21 12ZM8 7q-3-1-3 2',
 play:'M22 12A10 10 0 1 1 2 12a10 10 0 0 1 20 0ZM3 7q7 2 9 8M7 3q1 4 6 7M19 5Q9 10 7 20M21 10Q14 13 12 22M21 15q-3 2-4 5',
 feed:'M2 12h20l-3 8H5ZM5 11a3 3 0 0 1 3-4q3-6 7-1 5-1 5 6M10 9h.01m5-1h.01',
 water:'M12 2C10 6 4 10 4 15a8 8 0 0 0 16 0c0-5-6-9-8-13ZM8 14q-1 3 2 4',
 sand:'M2 11h20l-2 9H4ZM5 11q7-6 14 0M8 5h.01M14 3h.01M18 6h.01',
 head:'M4 3h16v12l-6 6H4ZM14 21v-6h6M8 8v1m7-1v1m-6 3q3 2 5 0',
 back:'M3 10V5h18v5M12 8v6m-3-3 3 3 3-3M3 20q1-5 6-3h7q4 0 5 3M4 19l-2-3',
 pause:'M8 5v14M16 5v14',run:'M6 4v16l14-8Z',
 lens:'M4 9a8 8 0 1 1 0 7M4 4v6h6M3 9l1 1',
 audio:'M3 9v6h4l5 4V5L7 9ZM16 9q3 3 0 6M19 5q6 7 0 14',
 mute:'M3 9v6h4l5 4V5L7 9ZM16 9l6 6m0-6-6 6',
 settings:'M3 6h5m4 0h9M3 12h10m4 0h4M3 18h3m4 0h11M12 6a2 2 0 1 1-4 0 2 2 0 1 1 4 0Zm5 6a2 2 0 1 1-4 0 2 2 0 1 1 4 0ZM10 18a2 2 0 1 1-4 0 2 2 0 1 1 4 0Z'
};
function icon(name){return '<svg aria-hidden="true" viewBox="0 0 24 24"><path d="'+iconPath[name]+'"/></svg>'}
$('faceIcon').innerHTML=icon('cat');
function addBtn(id,label,container,action,displayLabel){
 const b=document.createElement('button');b.type="button";b.innerHTML=icon(id)+(displayLabel?label:'');b.setAttribute('aria-label',label);b.title=label;b.dataset.act=id;b.onclick=action;
 $(container).appendChild(b);return b
}
const toolBtns=[];
for(const [k,label] of Object.entries({call:'叫它',pet:'摸摸',play:'丢球',feed:'加餐',water:'捞瓶盖',sand:'刨猫砂',head:'额头贴',back:'背上贴'}))
 toolBtns.push(addBtn(k,label,'tools',()=>command(k),true));
function flashButtons(){for(let b of toolBtns)b.classList.toggle('on',b.dataset.act===activeButton&&t-touchedAt<13)}
let audioOn=false,ctx=null;
function playSound(name){
 if(!audioOn||!ctx)return;
 const a=ctx.currentTime;const osc=ctx.createOscillator(),vol=ctx.createGain();osc.connect(vol);vol.connect(ctx.destination);
 if(name==='hiss'){
  const buf=ctx.createBuffer(1,Math.floor(ctx.sampleRate*.32),ctx.sampleRate),ch=buf.getChannelData(0);
  for(let i=0;i<ch.length;i++)ch[i]=(Math.random()*2-1)*Math.sin(PI*i/ch.length);
  const n=ctx.createBufferSource();n.buffer=buf;vol.gain.value=.033;n.connect(vol);n.start();return
 }
 const params=({chirp:[585,840,390,.42,.055],purr:[35,31,32,2.7,.074],lick:[170,390,170,.123,.016],ball:[350,165,95,.119,.055],water:[460,790,1100,.095,.034],sand:[146,222,110,.098,.016]})[name];
 if(!params)return;
 const [f1,f2,f3,seconds,v]=params;
 osc.type=name==='purr'||name==='sand'?'triangle':'sine';
 osc.frequency.setValueAtTime(f1,a);osc.frequency.linearRampToValueAtTime(f2,a+seconds*.32);osc.frequency.exponentialRampToValueAtTime(f3,a+seconds);
 vol.gain.setValueAtTime(.0001,a);vol.gain.linearRampToValueAtTime(v,a+.024);vol.gain.exponentialRampToValueAtTime(.0002,a+seconds);
 osc.start(a);osc.stop(a+seconds+.01)
}
let orbit=0,elev=.245,zoom=1;const watchPos=V(0,.91,0),cameraAim=V(0,.91,0);
function setView(){orbit=0;elev=.244;zoom=1}
function togglePause(){paused=!paused;pauseBtn.innerHTML=icon(paused?'run':'pause');pauseBtn.setAttribute('aria-label',paused?'继续':'暂停');pauseBtn.title=paused?'继续':'暂停';pauseBtn.classList.toggle('on',paused);notify(paused?'已暂停，镜头仍然可以转动。':'继续。',1)}
const pauseBtn=addBtn('pause','暂停','options',togglePause);
const speaker=addBtn('mute','声音开关','options',()=>{audioOn=!audioOn;if(audioOn){ctx??=new AudioContext();ctx.resume();playSound('water')}speaker.innerHTML=icon(audioOn?'audio':'mute');notify(audioOn?'声音已开启':'已静音',1.5)});
addBtn('lens','恢复视角','options',()=>{setView();notify('视角已恢复',1.2)});
function panel(){ $('panel').hidden=!$('panel').hidden;settings.classList.toggle('on',!$('panel').hidden);redraw()}
const settings=addBtn('settings','猫咪档案与行为记录','options',panel);$('tag').onclick=panel;$('close').onclick=panel;
function redraw(){
 if($('panel').hidden)return;
 $('stats').innerHTML=['想玩','饥饿','困意','如厕'].map((s,i)=>s+'<span><i style="width:'+clamp(Math.round(state[['play','hunger','sleep','toilet'][i]]),0,100)+'%"></i></span>').join('');
 $('trace').replaceChildren(...talk.map(msg=>{const e=document.createElement('div');e.textContent=msg;return e}))
}
function pickCoat(i){
 state.coat=i;paintCat(i);[...$('coats').children].forEach((v,k)=>v.setAttribute('aria-pressed',String(k===i)));save()
}
coats.forEach(([n,a,b,c],i)=>{const btn=document.createElement('button');btn.innerHTML='<i style="background:linear-gradient(112deg,'+a+' 47%,'+b+' 47% 76%,'+c+' 76%)"></i>'+n;btn.onclick=()=>pickCoat(i);$('coats').appendChild(btn)});
pickCoat(clamp(state.coat,0,5)|0);
$('nameInput').value=state.name;$('catName').textContent=state.name;
$('nameInput').onchange=()=>{state.name=$('nameInput').value.trim().slice(0,6)||'小满';$('catName').textContent=state.name;save()};
$('fun').checked=state.fun;$('fun').onchange=e=>{state.fun=e.target.checked;save()};
$('trait').value=state.trait;$('trait').onchange=e=>{state.trait=e.target.value;save()};
const clicks=new Map(),ray=new T.Raycaster(),mouse=new T.Vector2();
function hit(x,y){
 mouse.set(2*x/innerWidth-1,1-2*y/innerHeight);ray.setFromCamera(mouse,cam);
 const contacts=ray.intersectObjects([cat,...items,floor],true);
 for(let hit of contacts){
  if(hit.object.material.transparent)continue;
  let p=hit.object;while(p){if(p===cat){command('pet');return}if(p===floor){command('point',hit.point);return}if(p.userData.action){command(p.userData.action);return}p=p.parent}
 }
}
let fingerDist=0;
const gap=()=>{const a=[...clicks.values()];return Math.hypot(a[0].x-a[1].x,a[0].y-a[1].y)};
canvas.addEventListener('pointerdown',e=>{
 if(!$('panel').hidden){panel();return}
 canvas.setPointerCapture(e.pointerId);clicks.set(e.pointerId,{x:e.clientX,y:e.clientY,travel:0});
 if(clicks.size===2){fingerDist=gap();for(const p of clicks.values())p.travel=100}
});
canvas.addEventListener('pointermove',e=>{
 const p=clicks.get(e.pointerId);if(!p)return;
 let dx=e.clientX-p.x,dy=e.clientY-p.y;p.travel+=Math.hypot(dx,dy);p.x=e.clientX;p.y=e.clientY;
 if(clicks.size===2){const d=gap();zoom=clamp(zoom*fingerDist/Math.max(5,d),.61,1.5);fingerDist=d}
 else if(p.travel>4){orbit-=dx*.0072;elev=clamp(elev+dy*.004,.073,1.16)}
});
canvas.addEventListener('pointerup',e=>{const p=clicks.get(e.pointerId);clicks.delete(e.pointerId);if(p&&p.travel<6)hit(e.clientX,e.clientY)});
canvas.addEventListener('pointercancel',e=>clicks.delete(e.pointerId));
canvas.addEventListener('wheel',e=>{e.preventDefault();zoom=clamp(zoom*Math.exp(e.deltaY*.0011),.61,1.52)},{passive:false});
window.addEventListener('keydown',e=>{
 if(e.key==='Escape'&&!$('panel').hidden){panel();return}
 if(['INPUT','SELECT','BUTTON'].includes(e.target.tagName))return;
 if(e.key===' '){e.preventDefault();togglePause()}if(e.key==='0')setView();if(e.key>='1'&&e.key<='8')toolBtns[+e.key-1].click()
});
function resize(){cam.aspect=innerWidth/innerHeight;cam.updateProjectionMatrix();renderer.setPixelRatio(Math.min(devicePixelRatio,1.75));renderer.setSize(innerWidth,innerHeight,false)}
window.addEventListener('resize',resize);resize();
function cameraUpdate(dt){
 const mobile=innerWidth<=660&&innerHeight>540;
 const height=now==='rest'?.56:now==='back'||now==='sand'||now==='feed'||now==='drink'?.63:.796;
 cameraAim.set(cat.position.x,height,cat.position.z);
 const nearObj=plan?.face;
 if(nearObj){cameraAim.x=lerp(cameraAim.x,nearObj.x,.16);cameraAim.z=lerp(cameraAim.z,nearObj.z,.16)}
 watchPos.lerp(cameraAim,1-Math.exp(-dt*5.7));
 const r=(mobile?5.42:5.16)*zoom*Math.max(1,.59/cam.aspect);
 let u=V(Math.sin(orbit)*Math.cos(elev),Math.sin(elev),Math.cos(orbit)*Math.cos(elev));
 cam.position.copy(watchPos).addScaledVector(u,r);
 cam.near=.047;
 cam.lookAt(watchPos);
 cam.setViewOffset(innerWidth,innerHeight,0,mobile?18:0,innerWidth,innerHeight);
 room.children.forEach(o=>{
  if(o===floor||o===rug)return;
  const p=o.position;
  o.visible=!(p.z<-2.8&&u.z<-.34||p.z>4&&u.z>.45||Math.abs(p.x)>5&&u.x*p.x>2.5)
 })
}
let last=performance.now(),lastUI=-1,lastSave=0;
function animate(ts){
 const dt=clamp((ts-last)/1000,.0001,.075);last=ts;
 if(!paused){update(dt);if(t-lastUI>.45){lastUI=t;flashButtons();redraw()}if(t-lastSave>15){lastSave=t;save()}}
 cameraUpdate(dt);renderer.render(scene,cam);requestAnimationFrame(animate)
}
logLine('在窗边坐好，等一会儿自己去巡视。');notify('点小猫摸摸它　·　拖动转视角　·　点右上角换花色',6);
posture(1);cameraUpdate(1);requestAnimationFrame(animate);
document.addEventListener('visibilitychange',()=>{last=performance.now();if(document.hidden)save()});
window.addEventListener('pagehide',save);
