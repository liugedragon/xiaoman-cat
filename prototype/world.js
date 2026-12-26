"use strict";
const T=THREE, V=(x=0,y=0,z=0)=>new T.Vector3(x,y,z),PI=Math.PI,TAU=2*PI,
 clamp=(v,a=0,b=1)=>Math.max(a,Math.min(v,b)),lerp=(a,b,f)=>a+(b-a)*f,
 smooth=(a,b,x)=>{let f=clamp((x-a)/(b-a));return f*f*(3-2*f)},
 $=id=>document.getElementById(id),canvas=$('scene');
let rs=12383;function rand(){rs=(1664525*rs+1013904223)>>>0;return rs/4294967296}
const scene=new T.Scene(),cam=new T.PerspectiveCamera(35,1,.04,55);
const renderer=new T.WebGLRenderer({canvas,antialias:true,alpha:false,powerPreference:'high-performance'});
renderer.outputColorSpace=T.SRGBColorSpace;
renderer.shadowMap.enabled=true;
renderer.shadowMap.type=T.PCFSoftShadowMap;
scene.background=new T.Color(0xffe8c5);
scene.fog=new T.FogExp2(0xffefd6,.038);
const group=(parent,x=0,y=0,z=0)=>{const o=new T.Group();parent.add(o);o.position.set(x,y,z);return o};
const mat=(color,roughness=.85)=>new T.MeshStandardMaterial({color,roughness});
const matte=new Map();
function mesh(parent,geo,m,x=0,y=0,z=0,shadow=true){
 if(!m?.isMaterial){if(!matte.has(m))matte.set(m,mat(m));m=matte.get(m)}
 const o=new T.Mesh(geo,m);o.position.set(x,y,z);o.castShadow=shadow;o.receiveShadow=true;parent.add(o);return o
}
const unitBall=new T.SphereGeometry(1,24,16),unitBox=new T.BoxGeometry(1,1,1);
function egg(parent,m,x,y,z,w,h,d,shadow=true){let o=mesh(parent,unitBall,m,x,y,z,shadow);o.scale.set(w,h,d);return o}
function box(parent,m,x,y,z,w,h,d,shadow=true){let o=mesh(parent,unitBox,m,x,y,z,shadow);o.scale.set(w,h,d);return o}
function cyl(parent,m,x,y,z,r1,r2,h,n=36){return mesh(parent,new T.CylinderGeometry(r1,r2,h,n),m,x,y,z)}
function ring(parent,m,x,y,z,r,th){const o=mesh(parent,new T.TorusGeometry(r,th,10,64),m,x,y,z);o.rotation.x=PI/2;return o}
function stroke(parent,m,r,p,segments=20,cast=false){return mesh(parent,new T.TubeGeometry(new T.CatmullRomCurve3(p.map(a=>V(...a))),segments,r,6,false),m,0,0,0,cast)}
function canvasTex(n,draw){
 const c=document.createElement('canvas');c.width=c.height=n;
 draw(c.getContext('2d'),n);const tx=new T.CanvasTexture(c);tx.colorSpace=T.SRGBColorSpace;tx.anisotropy=4;return tx
}
const blobTex=canvasTex(128,(g,n)=>{let grad=g.createRadialGradient(64,64,6,64,64,64);grad.addColorStop(0,'#ffffff');grad.addColorStop(.45,'#ffffff99');grad.addColorStop(1,'#ffffff00');g.fillStyle=grad;g.fillRect(0,0,n,n)});
function shade(parent,x,z,sx,sz,opacity=.31,y=.015){
 const o=mesh(parent,new T.PlaneGeometry(sx,sz),new T.MeshBasicMaterial({map:blobTex,color:0x55331f,transparent:true,opacity,depthWrite:false}),x,y,z,false);o.rotation.x=-PI/2;o.receiveShadow=false;return o
}
const sun=new T.DirectionalLight(0xffefdb,1.84);sun.position.set(-4.4,7,2.6);sun.castShadow=true;
sun.shadow.mapSize.set(1536,1536);Object.assign(sun.shadow.camera,{left:-5,right:5,bottom:-4,top:4,near:.5,far:18});
sun.shadow.bias=-.00035;sun.shadow.normalBias=.013;sun.shadow.radius=3;scene.add(sun);
const sky=new T.HemisphereLight(0xfff6ed,0xffdfc6,1.39);scene.add(sky);
const rim=new T.DirectionalLight(0xfff8e3,1.23);rim.position.set(2,3,-4);scene.add(rim);
const fill=new T.DirectionalLight(0xe7f2ff,.39);fill.position.set(3,1,4);scene.add(fill);
const room=group(scene),items=[],targets=[];
function mark(obj,tag){obj.userData.action=tag;items.push(obj);return obj}
const wood=canvasTex(1024,(g,n)=>{
 g.fillStyle='#b7855b';g.fillRect(0,0,n,n);
 for(let r=0;r<18;r++){
  let y=r*n/18;
  for(let c=-1;c<4;c++){
   const x=c*n/3+(r%3)*110;
   g.fillStyle=['#dca97a','#e6b98b','#eabd8e','#e5b07f','#deb081'][(rand()*5)|0];g.fillRect(x,y,340,56);
   for(let i=0;i<75;i++){g.fillStyle=rand()>.45?'#6432060b':'#fffce01a';g.fillRect(x+rand()*247,y+rand()*55,rand()*95,.2+rand()*1.1)}
  }
 }
});
const plank=mat(0xffffff);plank.map=wood;
const floor=mesh(room,new T.PlaneGeometry(12,10),plank,0,-.024,0,false);floor.rotation.x=-PI/2;
const linen=canvasTex(512,(g,n)=>{
 g.fillStyle='#f6eddc';g.fillRect(0,0,n,n);
 for(let i=0;i<28000;i++){g.fillStyle=rand()>.5?'#efe5d7':'#fbf3e5';g.fillRect(rand()*n,rand()*n,rand()*4,1+rand())}
 for(let i=0;i<3;i++){g.strokeStyle=['#c08759','#efc99c','#e1bf97'][i];g.lineWidth=i===0?2:1.5;g.setLineDash(i===2?[5,5]:[]);g.beginPath();g.arc(256,256,248-i*6,0,TAU);g.stroke()}
});
const rugMat=mat(0xf3ebd9);rugMat.map=linen;
const rug=mesh(room,new T.CircleGeometry(1,128),rugMat,0,0,.02,false);rug.rotation.x=-PI/2;rug.scale.set(2.56,1.85,1);
const trim=0xf6d9a3,wall=0xc2d9cd,oak=0xaf7044,oak2=0xcf925a;
box(room,wall,0,2.4,-3.62,12,5,.15);box(room,0xffe5bd,0,.14,-3.5,12,.29,.09);
for(const s of [-1,1]){box(room,wall,s*5.85,2.4,0,.15,5,10);box(room,trim,s*5.74,.14,0,.12,.29,10)}
box(room,0xf3dcba,0,2.4,4.8,12,5,.15);
const windowFrame=group(room,-1.35,2.15,-3.46);
const daylight=canvasTex(512,(g,n)=>{
 const bg=g.createLinearGradient(0,0,0,n);bg.addColorStop(0,'#addada');bg.addColorStop(.53,'#ffefc6');bg.addColorStop(1,'#b1c982');g.fillStyle=bg;g.fillRect(0,0,n,n);
 for(let j=0;j<160;j++){g.fillStyle=['#e7e7a5','#c5d889','#fff0bd','#93ba77','#b7cf87'][j%5]+'b0';g.beginPath();g.arc(rand()*n,275+rand()*270,rand()*46+10,0,TAU);g.fill()}
});
const outside=new T.MeshBasicMaterial({map:daylight});
box(windowFrame,outside,0,0,0,3.5,2.56,.048,false);
for(let x of [-1.76,0,1.76])box(windowFrame,0xfff2d2,x,0,.072,.085,2.72,.12);
for(let y of [-1.31,.18,1.31])box(windowFrame,0xfff2d2,0,y,.075,3.62,.088,.13);
box(windowFrame,oak2,0,-1.352,.148,3.94,.13,.48);
function plant(parent,x,y,z,size){
 const p=group(parent,x,y,z);p.scale.setScalar(size);
 cyl(p,0xc36945,0,.267,0,.356,.27,.53);ring(p,0xcf7a53,0,.524,0,.34,.045);cyl(p,0x5d4333,0,.535,0,.316,.3,.02);
 for(let j=0;j<13;j++){
  const a=j*2.4,rad=.2+rand()*.37,y2=.79+rand()*.81,pt=[Math.sin(a)*rad,y2,Math.cos(a)*rad];
  stroke(p,0x527349,.012,[[0,.5,0],[pt[0]*.3,y2-.17,pt[2]*.3],pt],8);
  const leaf=egg(p,[0x719b56,0x436e50,0x86aa5d,0x3d7655][j%4],...pt,.147,.325,.046);
  leaf.rotation.order='YXZ';leaf.rotation.y=a;leaf.rotation.x=.51+rad;
 }
 return p
}
plant(room,-3.38,0,-2.45,1.21);plant(room,-2.58,.85,-3.2,.51);
const shelf=group(room,2.25,0,-2.94);
for(const y of [.17,1.03,1.9])box(shelf,oak2,0,y,0,2.84,.103,.82);
for(const s of [-1,1])box(shelf,oak,s*1.34,.98,0,.09,1.96,.78);
for(let i=0;i<8;i++){
 const h=.4+rand()*.26,x=-1.16+i*.15;
 const book=box(shelf,[0xa5503f,0xe9c888,0x607d68,0xe8d4ae,0x44616b][i%5],x,1.08+h/2,0,.137,h,.54);
 box(shelf,0xf7dfba,x,1.21,.274,.13,.025,.01);
}
plant(shelf,.74,1.08,0,.5);
const frame=group(shelf,-.51,1.98,.08);
box(frame,oak,0,.4,0,.68,.82,.05);box(frame,0xfff5dc,0,.4,.03,.584,.72,.03);
egg(frame,0xcb704b,0,.47,.054,.175,.175,.01);
box(frame,0x739578,0,.2,.054,.584,.16,.012);
for(let x of [-.65,.65]){box(shelf,0xbc8350,x,.502,.01,1.12,.54,.626);box(shelf,0xf7dcaf,x,.578,.327,.34,.13,.026);box(shelf,0x775036,x,.6,.345,.18,.04,.01)}
const pad=mark(group(scene,1.95,0,-1.05),'rest');
egg(pad,0x668d7b,0,.107,0,.86,.15,.63);
const bolster=ring(pad,0x82ac94,0,.184,0,.693,.125);bolster.scale.y=.71;
shade(pad,0,0,2,1.6);
const tray=mark(group(scene,3.05,0,.36),'sand');tray.rotation.y=-.21;
box(tray,0xb4c9bd,0,.032,0,1.11,.113,1.24);
box(tray,0xe3c998,0,.097,0,1,.04,1.15);
for(const s of [-1,1]){box(tray,0x90afa1,s*.528,.143,0,.08,.25,1.24);box(tray,0xa2bbaf,0,.143,s*.58,1.07,.21,.082)}
const grains=new T.InstancedMesh(new T.IcosahedronGeometry(.024,0),mat(0xd3b782),172);
for(let i=0;i<172;i++)grains.setMatrixAt(i,new T.Matrix4().makeTranslation((rand()-.5)*.97,.117+rand()*.019,(rand()-.5)*1.05));tray.add(grains);shade(tray,0,0,1.65,1.63);
function dish(x,z,r,col,act){
 const o=mark(group(scene,x,0,z),act);
 cyl(o,col,0,.085,0,r*.94,r,.16);ring(o,col,0,.173,0,r*.905,.034);shade(o,0,0,r*3,r*2.8);
 return o
}
const dishFood=dish(-1.77,.74,.36,0xd47951,'feed'),food=group(dishFood);
for(let j=0;j<39;j++){let a=j*2.4,r=Math.sqrt(j/40)*.264;egg(food,j%2?0x9a552c:0x743719,Math.sin(a)*r,.206-r*.104,Math.cos(a)*r,.052,.033,.04)}
const water=dish(-2.09,-.51,.41,0x539ea5,'water');
cyl(water,mat(0x88d6e2,.16),0,.17,0,.338,.33,.025,48);
const cap=cyl(water,0xffb749,0,.2,0,.091,.096,.052);ring(cap,0xffdc81,0,.025,0,.088,.012);
const toy=mark(group(scene,1.245,.14,.71),'play');
egg(toy,0xdc6353,0,0,0,.142,.142,.142);
for(let i=0;i<7;i++){let w=ring(toy,0xffa385,0,0,0,.141,.005);w.rotation.set(i*.31,.5,i*.55)}
const toyShade=shade(scene,toy.position.x,toy.position.z,.43,.38,.4);
const crate=group(room,-2.47,0,-1.99);crate.rotation.y=.23;
box(crate,0xac754b,0,.12,0,1.3,.16,1);
for(let k of [-1,1]){box(crate,0xc69159,k*.63,.37,0,.06,.73,1.04);box(crate,0xd5a26e,0,.375,k*.5,1.26,.74,.058)}
box(crate,0xf6e6bf,0,.42,.537,.57,.245,.014);
for(let i=0;i<14;i++)box(crate,0x795634,-.205+i*.031,.425,.546,.008+rand()*.018,.127,.006);
shade(crate,0,0,2,1.6);
const motes=new T.BufferGeometry(),specks=[];
for(let i=0;i<70;i++)specks.push(rand()*8-4,rand()*3,rand()*4-3);
motes.setAttribute('position',new T.Float32BufferAttribute(specks,3));
const dust=new T.Points(motes,new T.PointsMaterial({color:0xfff9d8,size:.013,transparent:true,opacity:.62,depthWrite:false}));scene.add(dust);
