"use strict";
let saved={};try{saved=JSON.parse(localStorage.getItem("catgoesabout.v1")||'{}')||{}}catch{}
const state={name:'小满',trait:'curious',coat:0,fun:true,likes:0,clears:0,play:65,hunger:39,sleep:18,toilet:19,...saved};
function save(){try{localStorage.setItem("catgoesabout.v1",JSON.stringify(state))}catch{}}
const titles={hiss:'给我一点空间',watch:'窗边值班',idle:'坐着发呆',roam:'巡一圈地盘',rest:'眯一小会儿',turn:'听见你了',pet:'蹭蹭你的手',feed:'低头干饭',drink:'舔两口水',play:'扑毛线球',water:'捞小盖子',wet:'舔湿爪',clean:'认真洗脸',reach:'摘额头的纸片',lick:'等等，先舔爪',wipe:'这回摘到了',back:'贴地潜行',look:'回头看看',sand:'刨猫砂',sniff:'检查一下',point:'去看看',stretch:'伸个懒腰',nose:'闻闻这里',sit:'看着你'};
let t=0,paused=false,now='watch',age=0,duration=9,plan=null,talk=[],sticker='',tries=0,wet=0,wetSide=0,swipes=0,steps=0,walk=0,prone=0,slouch=0,nap=0,lift=0,pawHigh=0,earFocus=0,blink=0,nextBlink=2.45,lookX=0,lookY=0,lookRoll=0,previous='',cool=0,restMode=false;
let activeButton='',touchedAt=-1,nextAuto=0,loopLimit=2;
let toyVel=V(),toyBounce=0,lidMotion=0,foodBucket=39,foodEaten=0,sandMoved=0;
const sandBits=Array.from({length:20},()=>{const b=egg(scene,0xcca675,0,0,0,.025,.018,.023,false);b.visible=false;return b});
function logLine(event){talk.unshift(event);talk=talk.slice(0,4);if(typeof redraw==='function')redraw()}
let hideNote=0;
function notify(s,seconds=2.7){$('note').textContent=s;$('note').classList.add('show');hideNote=t+seconds}
function sound(name){if(typeof playSound==='function')playSound(name)}
function setAction(name,len,why){
 previous=now;now=name;age=0;duration=len;plan=null;
 if(why)logLine(why);$('status').textContent=titles[name]||'观察中';
}
function dir(angle=cat.rotation.y){return V(Math.sin(angle),0,Math.cos(angle))}
function turnTo(angle,dt){
 const dif=Math.atan2(Math.sin(angle-cat.rotation.y),Math.cos(angle-cat.rotation.y));
 cat.rotation.y+=clamp(dif,-dt*4.8,dt*4.8);return dif
}
function go(p,face,job,reason){
 const pos=p.clone();pos.y=0;
 setAction('roam',18,reason);plan={pos,face:face?.clone(),job,ttl:16};
 $('status').textContent=({water:'去水盘边',play:'盯住小球',feed:'去吃饭',sand:'去猫砂盆',rest:'找舒服的地方',turn:'转身找你',back:'准备俯身',point:'去看看'})[job]||'慢慢巡视';
}
function atObject(item,job,why){
 const obj=item.position.clone();obj.y=0;
 let aim=obj.clone().add(V(.894,0,-.24));
 if(job==='water'||job==='drink')aim=obj.clone().add(V(.885,0,-.286));
 if(job==='sand')aim=obj.clone().add(V(-.97,0,-.31));
 if(job==='rest'){aim=obj.clone().add(V(-.45,0,.69));obj.copy(aim).add(V(-.31,0,1))}
 go(aim,obj,job,why)
}
function onArrival(job){
 if(job==='water'){setAction('water',1.5,'看见小盖子，试着伸爪把它扒回来。');swipes=0}
 else if(job==='feed'){setAction('feed',3.8,'碗里有粮，先闻闻再吃。');foodEaten=0}
 else if(job==='sand'){setAction('sand',4.5,'前爪轮流向后拨砂。');sandMoved=0}
 else if(job==='play'){setAction('play',1.46,'看准球的位置，压低身体再扑。');swipes=0}
 else if(job==='rest')setAction('rest',9+Math.random()*8,'垫子旁边很安静，在这里打个盹。');
 else if(job==='turn')setAction('turn',2.85,'耳朵先转过来，然后才看你。');
 else if(job==='drink')setAction('drink',2.85,'水面就在鼻子下面。');
 else if(job==='point')setAction('nose',2.6,'低下头，检查刚才有动静的地方。');
 else setAction('idle',2+Math.random()*4,'停下来观察周围。')
}
function towardYou(){return Math.atan2(cam.position.x-cat.position.x,cam.position.z-cat.position.z)}
function projectTarget(x,z){return V(clamp(x,-1.22,2.22),0,clamp(z,-1.41,1.11))}
function command(k,p){
 if(paused)togglePause();
 touchedAt=t;activeButton=k;sticker='';tries=0;wet=0;swipes=0;
 if(k==='call'){
  sound('chirp');earFocus=1;
  if((now==='rest'||state.trait==='lazy')&&Math.random()<.46){
   setAction('idle',3.6,'听到了，但是暂时不想过去。');notify('耳朵动了一下，就算答应了。')
  }else{
   setAction('turn',3.8,'熟悉的呼唤声。先转耳朵，再抬头。');notify(state.name+'，看这边。')
  }
 }else if(k==='pet'){
  rapidTouches=t-lastPet<1.05?rapidTouches+1:1;lastPet=t;
  if(rapidTouches>=3){rapidTouches=0;setAction('hiss',2.4,'触碰太密集。收起耳朵，缓一会儿。');notify('现在想自己待一会儿。');sound('hiss');return}
  state.likes++;setAction('pet',3.6,'头靠向你的手，慢慢眯起眼睛。');sound('purr');notify('再摸一下下。');save()
 }else if(k==='play'){
  const a=towardYou()+(Math.random()>.5?.76:-.76);
  const point=projectTarget(cat.position.x+Math.sin(a)*1.36,cat.position.z+Math.cos(a)*1.57);
  if(point.distanceTo(cat.position)<1.14)point.set(cat.position.x>0?-1.16:1.54,0,-.65);
  toy.position.set(point.x,.15,point.z);toyVel.set(.34,0,-.37);toyBounce=2.7;
  notify('有东西在动。');sound('ball');setAction('watch',.97,'先盯住球，判断它往哪里滚。');nextAuto=1
 }else if(k==='feed'){
  food.children.forEach(o=>o.visible=true);foodBucket=39;atObject(dishFood,'feed','听见添粮的声音，向碗走去。');notify('开饭啦。');sound('ball')
 }else if(k==='water'){
  lastScoop=t;tries=0;wetSide=0;atObject(water,'water','小盖子在水面上漂。');notify('想捞盖子，又不喜欢爪子湿。')
 }else if(k==='sand'){
  atObject(tray,'sand','去砂盆检查一下。');notify('开始今日土木工程。')
 }else if(k==='head'){
  loopLimit=state.clears===0?2:(state.clears%3===1?1:state.clears%3===2?0:2);sticker='head';setAction('reach',1.87,'额头上好像多了张纸，抬爪试试。');notify('当前任务　摘掉小纸片')
 }else if(k==='back'){
  sticker='back';if(state.fun){setAction('back',5.6,'背部触感触发了整活模式里的低姿行走。');notify('前方没有山洞，猫已切到低姿。')}
  else{setAction('look',2.55,'背上有动静，回头确认。');notify('瞄一眼，没什么事。')}
 }else if(k==='point'){go(projectTarget(p.x,p.z),p,'point','地上有动静，去闻一闻。')}
 else if(k==='rest'){atObject(pad,'rest','去垫子边休息一下。')}
 if(k!=='play')nextAuto=0;
 flashButtons()
}
function chase(){
 const p=toy.position.clone();p.y=0;
 const delta=cat.position.clone().sub(p).setY(0);if(delta.length()<.12)delta.set(0,0,1);delta.normalize();
 const point=p.clone().addScaledVector(delta,.91);
 go(point,p,'play','球停在那边，悄悄靠近。')
}
let lastWant='',lastScoop=-60,lastPet=-50,rapidTouches=0;
function idleDecision(){
 activeButton='';flashButtons();
 const distanceTo=o=>cat.position.distanceTo(o.position);
 const playful=state.trait==='curious',clingy=state.trait==='gentle',quiet=state.trait==='lazy';
 const candidates=[
  ['睡觉',state.sleep/95+(quiet?.11:0)-distanceTo(pad)*.028,()=>atObject(pad,'rest','有点困，去垫子旁找个位置。')],
  ['吃饭',foodBucket>0?state.hunger/88-distanceTo(dishFood)*.025:-1,()=>atObject(dishFood,'feed','去碗边看看还有多少粮。')],
  ['刨砂',state.toilet/83-.05,()=>atObject(tray,'sand','想去砂盆看看。')],
  ['玩球',state.play/100+(playful?.08:0)-distanceTo(toy)*.052,()=>chase()],
  ['捞盖子',t-lastScoop>56&&playful?.15+state.play/310:-1,()=>{tries=0;wet=0;lastScoop=t;atObject(water,'water','水面上又有个东西在晃。')}],
  ['洗脸',.32,()=>setAction('clean',4.75,'前爪润湿一点，再擦擦脸。')],
  ['伸腰',.23,()=>setAction('stretch',3.55,'前爪伸远一点，舒展肩背。')],
  ['看你',.21+(clingy?.25:0)+Math.min(.12,state.likes*.012),()=>setAction('turn',4.32,'抬头找找你在哪里。')],
  ['观察',.24,()=>setAction('watch',4.8,'有光点在窗边动。')],
  ['喝水',.206,()=>atObject(water,'drink','去水盘边喝几口。')],
  ['巡视',.37,()=>go(projectTarget(Math.random()*1.85-.81,Math.random()*1.45-.82),null,'idle','换个地方，巡视一下房间。')]
 ];
 const order=candidates.map(([name,score,run])=>({name,run,value:score+Math.random()*.34-(lastWant===name?.42:0)})).sort((a,b)=>b.value-a.value);
 lastWant=order[0].name;
 logLine('先'+order[0].name+'，再考虑'+order[1].name+'。');order[0].run()
}
function advance(){
 if(now==='watch'&&nextAuto===1){nextAuto=0;chase();return}
 if(now==='reach'){
  if(state.fun&&tries<loopLimit){tries++;setAction('lick',2.32,'爪子经过嘴边，先把理毛这件事做完。');notify(tries===1?'刚才抬爪是要干嘛来着？':'爪子又路过了嘴。');sound('lick')}
  else setAction('wipe',1.8,'这次从脸侧绕过去，够到纸片。');
  return
 }
 if(now==='lick'){setAction('reach',1.35,'舔完抬头一看，纸片还在。');notify('哦对。摘纸。',1.5);return}
 if(now==='water'){
  if(wet>0&&tries<2){tries++;setAction('wet',2.1,'爪尖湿了，先舔干再继续捞。');sound('lick');notify(tries===1?'盖子没捞着，爪先湿了。':'同一只爪，又湿了。');return}
  wet=0;notify('算了，让它漂着吧。');setAction('turn',3,'第三次收爪，决定换件事做。');return
 }
 if(now==='wet'){wet=0;setAction('water',1.57,'爪干了，小盖子却还在水里。');swipes=0;return}
 if(now==='wipe'){state.clears++;save();sticker='';setAction('turn',2.6,'终于摘掉了。');notify('任务完成。脸也洗好了。');return}
 if(now==='back'||now==='look'){sticker='';setAction('turn',3.26,'背上轻了，重新站好。');return}
 if(now==='hiss'){setAction('look',2.5,'安静下来，转头看看。');return}
 if(now==='rest'){state.sleep=6;setAction('stretch',3.68,'睡醒，先抻抻腰。');return}
 if(now==='sand'){state.toilet=9;setAction('sniff',2.42,'低头闻一闻，检查有没有漏掉。');return}
 if(now==='feed'||now==='drink'){setAction('clean',4.3,'吃喝结束，顺便洗个脸。');return}
 if(now==='play'){state.play=Math.max(0,state.play-42);state.sleep+=9;setAction('turn',2.2,'看一眼球，又回头看你。');return}
 if(now==='roam'){setAction('turn',2,'重新看一眼四周。');return}
 if(now==='clean'||now==='pet'||now==='sniff'||now==='stretch'||now==='nose'){setAction('turn',3,'抬起头，看看你。');return}
 idleDecision()
}
function move(dt){
 let speed=0;
 if(plan){
  const goal=plan.pos.clone().sub(cat.position);goal.y=0;
  const dist=goal.length(),face=dist>.045?goal:plan.face&&plan.face.clone().sub(cat.position);
  let err=face?turnTo(Math.atan2(face.x,face.z),dt):0;
  if(dist>.045){
   speed=Math.min(1.58,dist*4)*clamp(1.5-Math.abs(err));
   cat.position.addScaledVector(goal.normalize(),Math.min(dist,speed*dt))
  }else if(Math.abs(err)<.08)onArrival(plan.job)
 }else if(now==='back'){
  if(age<1.07){const dst=V(cat.position.x>0?-1.16:1.16,0,-.07).sub(cat.position);turnTo(Math.atan2(dst.x,dst.z),dt)}
  speed=age>1.05&&age<4.93?.46:0;
  if(Math.abs(cat.position.x)>2.65||Math.abs(cat.position.z)>1.9)speed=0;
  cat.position.addScaledVector(dir(),speed*dt)
 }else if(['turn','pet','reach','wipe','lick','clean','stretch'].includes(now)&&age>.23)turnTo(towardYou(),dt);
 steps+=speed*dt*9.9;
 walk=lerp(walk,clamp(speed*1.96),1-Math.exp(-dt*12));
 toy.position.x+=toyVel.x*dt;toy.position.z+=toyVel.z*dt;toy.rotation.z-=toyVel.x*dt*7;toy.rotation.x+=toyVel.z*dt*7;toyVel.multiplyScalar(Math.exp(-dt*2.05));
 for(const axis of ['x','z']){let low=axis==='x'?-1.29:-1.48,high=axis==='x'?2.42:1.49;if(toy.position[axis]<low||toy.position[axis]>high){toy.position[axis]=clamp(toy.position[axis],low,high);toyVel[axis]*=-.65}}
 toyBounce-=dt*8.2;toy.position.y+=toyBounce*dt;
 if(toy.position.y<.143){toy.position.y=.143;toyBounce=toyBounce<-.5?-toyBounce*.32:0}
 toyShade.position.set(toy.position.x,.012,toy.position.z);
 lidMotion*=Math.exp(-dt*1.3);cap.position.set(Math.sin(t*1.47)*.052,.219+Math.sin(t*3)*.006,Math.cos(t)*.05+.1*lidMotion);cap.rotation.z=Math.cos(t*9)*.22*lidMotion;
 for(const b of sandBits)if(b.visible){b.position.addScaledVector(b.userData.v,dt);b.userData.v.y-=dt*5;if(b.position.y<.115)b.visible=false}
}
function posture(dt){
 const is=k=>now===k;
 const relax=(v,q,f=8)=>lerp(v,q,1-Math.exp(-dt*f));
 const sin=Math.sin,cos=Math.cos,f=smooth(0,.32,age)*smooth(duration,duration-.34,age);
 const hunt=is('play'),stretch=is('stretch'),eat=is('feed')||is('drink')||is('nose')||is('sniff');
 const clean=is('lick')||is('clean')||is('wet'),reaching=is('reach')||is('wipe'),scoop=is('water'),dig=is('sand');
 const low=is('back'),sleep=is('rest'),pet=is('pet'),sitting=!(plan||low||hunt||stretch||eat||scoop||dig);
 const pulse=sin(steps),breath=sin(t*(sleep?1.9:3.4));
 prone=relax(prone,sitting?1:0,5.9);slouch=relax(slouch,low?1:hunt?.7:0,6);nap=relax(nap,sleep?1:0,3.5);
 const bow=stretch?sin(PI*clamp(age/duration)):0;
 const down=eat?f:0;
 const sniff=sin(age*10)*down;
 const hipY=.654-.31*prone-.235*slouch-.026*nap+.023*walk*cos(steps*2);
 const rootZ=-.385+.093*prone;
 const chestY=.698+.18*prone-.272*slouch-.477*nap-.322*bow-.158*down;
 body.position.set(.024*walk*pulse,chestY-.111*prone+.009*breath,-.074+.01*prone);
 body.rotation.x=1.34-.963*prone+.314*bow+.21*down+.998*nap;
 body.scale.set(1+.08*nap+.009*breath,1.1-.115*prone+.10*nap,1-.21*slouch-.255*nap-.074*down);
 const swat=sin(PI*clamp((age-.39)/.73));
 const bob=sin(age*12.2);
 const wash=clean&&is('clean')?Math.pow(.5+.5*cos(age*3.6),4):0;
 let target=(clean||reaching||scoop)?1:0;
 if(is('reach'))target=smooth(0,.67,age);
 if(is('wipe'))target=1-smooth(.97,1.57,age);
 if(is('water'))target=smooth(.08,.47,age)*smooth(1.55,1.04,age);
 if(is('clean'))target=f;
 lift=relax(lift,target,10);
 pawHigh=relax(pawHigh,is('wipe')?.84+sin(PI*clamp(age))*.16:is('reach')?.11+.57*sin(PI*clamp(age/duration)):wash*.9,10);
 const raised=lift*(scoop?0:1);
 const washSide=wetSide===0?-1:1;
 const tilt=clean?.29+.044*bob:reaching?.10:pet?-.14:0;
 const nod=clean?.07:0;
 const headY=1.036+.292*prone-.363*slouch-.784*nap-.44*bow-.015*walk*cos(steps*2)-.38*down+.022*sniff;
 const headZ=.521-.202*prone+.238*nap+.223*bow+.137*down;
 let focus=0;
 if(is('watch')&&nextAuto===1){const d=toy.position.clone().sub(cat.position);focus=clamp(Math.atan2(d.x,d.z)-cat.rotation.y,-.84,.84)}
 const small=sin(t*.76)*.071+.032*sin(t*1.87);
 lookX=relax(lookX,is('look')?1.04*f:is('watch')&&nextAuto?focus:is('watch')?small+.23*sin(.85*t):pet?.25*sin(age*2.7):clean||reaching?washSide*.138:nap>.4?-.18:small*.62,5);
 lookY=relax(lookY,tilt+down*(.63+.08*sniff)+.016*breath+.095*nap+.116*slouch+(dig||scoop?.315:0)+(hunt?.103:0)+.05*bow-.066*prone+(is('turn')?-.088:0),8);
 lookRoll=relax(lookRoll,pet?.19*sin(age*2):is('turn')?.145*sin(age*1.55)*f:clean?-.086*washSide:sin(t*.7)*.025,5);
 head.position.set(small*.15+.028*walk*pulse+.085*washSide*raised,headY+.013*breath-.09*raised-nod+.022*(pet?sin(age*4):0),headZ+.1*raised);
 head.rotation.set(lookY,lookX,lookRoll,'YXZ');
 if(t>nextBlink+.24)nextBlink=t+2.5+Math.random()*3.9;
 blink=clamp(1-Math.abs((t-nextBlink)/.118));
 const closure=Math.max(blink,nap,pet?.95*f:clean?.95:0);
 earFocus*=Math.exp(-dt*2.7);
 eye.forEach((v,i)=>{
  const s=i?1:-1,tw=sin(2.17*t+i*2.1),a=ear[i];
  v.globe.scale.y=Math.max(.015,1-closure);v.globe.visible=closure<.91;v.lid.visible=!v.globe.visible;
  v.gaze.position.set(.013*sin(2.33*t)*cos(t*.53)-s*.005,eat||scoop||dig?-.023:.01,0);
  v.pupil.scale.x=.07+.011*(1+sin(t*.71))+.011*walk;
  a.rotation.set(.08+(is('hiss')?.52*f:0)+.235*nap+.08*f*tw,s*(.19-.38*earFocus+.16*sin(t*1.05+i)),-s*(.06+.34*pet*f+(is('hiss')?.69*f:0)+.16*nap+.42*earFocus+.21*Math.pow(Math.max(0,tw),20)),'YXZ')
 });
 tongue.visible=(clean&&bob>-.29&&lift>.4&&wash<.25)||(is('drink')&&sniff>0);
 tongue.scale.y=.049+.039*clamp(bob+.3);mouth.visible=is('turn')&&age<.42||is('hiss')&&age<1.42;mouth.position.z=.499;mouth.scale.y=is('hiss')?.06:.032;
 headNote.visible=sticker==='head'&&(!is('wipe')||age<.87);backNote.visible=sticker==='back';
 backNote.position.y=chestY+.46-.115*slouch;backNote.rotation.x=-1.25+.1*sin(t*3);
 const contact=V(.029*washSide,-.288,.534).applyQuaternion(head.quaternion).add(head.position);
 const face=V(.11*washSide,.261,.486).applyQuaternion(head.quaternion).add(head.position);
 for(let i=0;i<2;i++){
  const {s,paw,rear,thigh,arm,calf,shadow,hindShadow}=legs[i];
  const ph=steps+PI*i,foot=sin(ph)*walk,legUp=Math.max(0,cos(ph))*walk;
  const a=V((.246+.02*bow)*s,chestY+.074,.205+.044*foot);
  let wrist=V(s*(.22+.13*nap),.105+.113*legUp,.481+.178*foot+.4*bow+.301*nap);
  const hindPhase=ph-1.88;
  const back=V(s*(.27+.116*prone),.111+Math.max(0,cos(hindPhase))*.102*walk,-.435+.515*prone+.17*sin(hindPhase)*walk);
  if(dig){
   let v=age*5.55+i*PI;
   wrist.set(s*.143,.222+.112*Math.max(0,cos(v)),.728+.216*sin(v));
   if(i===0&&Math.floor(age*5.55/PI)>sandMoved){sandMoved++;sound('sand');const base=V(0,.17,.824).applyQuaternion(cat.quaternion).add(cat.position);
    sandBits.forEach(b=>{b.visible=true;b.position.copy(base);b.userData.v=V(rand()-.5,.4+rand(),-rand()*.61).applyQuaternion(cat.quaternion)})}
  }
  if(i===wetSide){
   let goal=contact.clone();goal.x+=washSide*(.105+.099*pawHigh);goal.y-=.059;goal.z+=.036;
   goal.lerp(face,pawHigh);
   if(scoop)goal.set(-.048,.249,.715+sin(age*PI/1.5)*.18);
   wrist.lerp(goal,lift);
   if(scoop&&age>.43&&!swipes){
    const q=wrist.clone().applyQuaternion(cat.quaternion).add(cat.position).sub(water.position);
    if(Math.hypot(q.x,q.z)<.322&&q.y<.28){swipes++;wet=1;lidMotion=1;sound('water')}
   }
   if(hunt){wrist.y+=.18*swat;wrist.z+=.506*swat;wrist.x*=1-.78*swat}
   paw.rotation.x=-.78*lift*(scoop?.13:1);paw.rotation.z=.34*lift
  }
  paw.position.copy(wrist);
  const elbow=a.clone().lerp(wrist,.51);
  elbow.z-=.103+.102*(i===wetSide?raised:0);elbow.x+=s*(.052+.131*(i===wetSide?raised:0));
  elbow.y-=.13*(i===wetSide?raised:0);
  const heel=wrist.clone().add(V(0,.055,-.037));
  arm([a,elbow,heel,wrist],[.147,.137,.099,.077]);
  const hip=V(s*(.227+.1*prone),hipY,rootZ);
  const knee=V(s*(.25+.111*prone),lerp(hip.y,back.y,.43),-.25+.284*prone+.08*sin(hindPhase)*walk);
  const ankle=V(s*(.239+.114*prone),.24+.036*walk,-.559+.425*prone+.123*sin(hindPhase)*walk);
  calf([hip,knee,ankle,back],[.16,.149,.089,.069]);
  thigh.position.copy(hip).lerp(knee,.38);thigh.position.y+=.025;thigh.scale.y=.91+prone*.1;
  rear.position.copy(back);
  shadow.position.set(wrist.x,.02,wrist.z);shadow.material.opacity=.41*clamp(1.18-wrist.y*2.7);
  hindShadow.position.set(back.x,.022,back.z);hindShadow.material.opacity=.37*clamp(1.25-back.y*3)
 }
 const sway=.21*sin(t*1.35)+.26*walk*sin(t*3.4);
 tail([V(0,hipY,-.61),V(.33,.18+.26*walk,-.83),V(.65+sway*.4,.115+.29*walk,-.73),
 V(.87+sway*.65,.108+.53*walk,-.34),V(.93+sway,.105+.76*walk,.055),V(.88+sway,.111+.84*walk,.34+sin(t*1.7)*.094),
 V(.738+sway,.122+.90*walk+.05*(1+sin(t*2.35)),.53+sway*.4),V(.67+sway,.138+.87*walk+.067*(1+sin(t*2.35)),.55+sway*.46)],
 [.103,.121,.122,.111,.103,.089,.07,.002]);
 if(hunt&&age>.65&&!swipes){swipes=1;toyVel.copy(dir()).multiplyScalar(3.55);toyVel.x-=.62;toyBounce=1.26;sound('ball')}
 if(is('feed')&&down>.6&&foodEaten<Math.floor(age*3.9)&&foodBucket>0){food.children[--foodBucket].visible=false;foodEaten++;state.hunger=Math.max(0,state.hunger-5)}
}
function update(dt){
 t+=dt;age+=dt;
 if(t>=hideNote)$('note').classList.remove('show');
 state.play=clamp(state.play+dt*(state.trait==='curious'?1.15:.65),0,100);state.hunger=clamp(state.hunger+dt*.39,0,100);
 state.sleep=clamp(state.sleep+dt*(state.trait==='lazy'?.79:.42),0,100);state.toilet=clamp(state.toilet+dt*.53,0,100);
 if(age>=duration)advance();
 move(dt);posture(dt);dust.position.y=.065*Math.sin(t*.44);dust.rotation.y=.016*Math.sin(t*.84)
}
