"use strict";
const coats=[
 ['三花','#fff3dd','#372e30','#d97d30'],['橘虎斑','#eea450','#ac531e','#fff0ce'],['棕狸花','#ad8969','#432e26','#ffe7c5'],
 ['奶牛','#fff8e7','#302f35','#463438'],['蓝灰','#89909d','#596170','#d5d7d8'],['玳瑁','#382e2c','#c97736','#ebaa53']
];
const color=v=>new T.Color(v);
const cat=group(scene),body=group(cat),head=group(cat),ear=[],eye=[],skins=[];
const cream=mat(0xfff1dc),pink=mat(0xea968b),ink=mat(0x392620),whisk=mat(0xfff9ef);
const softBlack=mat(0x302733);
const catShadow=shade(cat,0,-.05,1.89,1.38,.32,.019);
const skin=new T.MeshStandardMaterial({vertexColors:true,roughness:.99});
let coat=0;
function shadeFur(part,x,y,z,k){
 let g=0,a=Math.abs(x),s=Math.sin,tab=coat===1||coat===2;
 const wave=s(x*12+y*9-z*7)*.012+s(x*23-y*18+z*16)*.009;
 const edge=(q,t=.04)=>smooth(-t,t,q+wave);
 if(part==='head'){
  if(coat===0){
   if(x<0)g=edge(-x*.49+y+.045+.115*s(x*7)-.38*Math.exp(-x*x*20));
   else g=2*edge(y+.36*x-.154*s(x*6)-.245*Math.exp(-x*x*19));
   if(x<-.35&&y<-.13&&z>0)g+=.83*edge(.11-(x+.72)**2-(y+.22)**2);
  }
  else if(tab){
   const stripe= a-.089-.072*s(y*3.2);
   const m=1-smooth(.03,.085,Math.abs(stripe));
   const n=1-smooth(.033,.079,Math.abs(a-.39-.19*y));
   const top=(.78*m+.86*n+.72*(1-smooth(.02,.09,Math.abs(x))))*smooth(.22,.65,y);
   const side=(1-smooth(.023,.068,Math.abs(y-.10+(a-.76)*-.36)) + 1-smooth(.023,.068,Math.abs(y+.146-(a-.77)*.36)))*smooth(.48,.91,a);
   g=clamp(top+side);
   if(y<-.15&&z>.05)g=-.82*edge(-y-a*.51-.25,.21);
  }else if(coat===3)g=edge(y+.88*a-.43-.25*Math.exp(-x*x*45));
  else if(coat===4)g=clamp(.08-y*.16);
  else g=edge(.15+s(7*x+2*y)*.62+s(11*y-2*z)*.48+s(19*x+10*y)*.28+s(20*z-9*y)*.3-.6,.21)
 }else if(part==='body'){
  const island=s(6*x+2*y+3*z)*.25+s(y*5-4*z)*.23;
  if(coat===0)g=edge(.27-z+.3*a+island)*(x+.5*y-.34*z<.05?1:2);
  if(coat===3)g=edge(.34-z+.3*a+island);
  if(tab){g=smooth(.35,.9,s(17*z+2*s(4*y)+2*x))*smooth(-.42,.2,y)*.89;if(z>.34)g=-(.82*smooth(.34,.74,z-.23*a))}
  if(coat===4)g=.08-.06*y;
  if(coat===5)g=edge(island+s(12*y-9*x)*.32+s(15*z+8*x)*.29-.27,.125)
 }else if(part==='tail'){
  g=(coat===0? (y>.76?1:2) :coat===3?1:tab?smooth(-.1,.5,s(y*36))*.86:coat===4?.14:edge(s(19*y)-.2,.36));
  if(tab&&y>.91)g=.96
 }else if(part.startsWith('ear')){
  g=coat===0?(part.endsWith('0')?1:2):coat===3?1:tab?.38:coat===4?.1:.11
 }else{
  if(tab)g=y>.27?smooth(.23,.79,s(y*24+z))*.6:-.74*smooth(.28,.12,y);
  if(coat===0&&part==='hip1')g=2*smooth(-.1,.36,y);
  if(coat===3&&part.startsWith('hip'))g=smooth(-.68,-.21,y);
  if(coat===4)g=.12;
  if(coat===5)g=edge(s(16*y-3*x)+s(7*z+3*y)-.94,.32)
 }
 return g
}
let cols;
function paint(rgb,index,part,x,y,z,noise=1){
 const g=shadeFur(part,x,y,z),b=cols[0],t=g>1||g<0?cols[2]:cols[1],a=clamp(g>1?g*.5:Math.abs(g));
 const dark=noise*(part==='head'?1-.1*clamp(-y):1);
 rgb.setXYZ(index,lerp(b.r,t.r,a)*dark,lerp(b.g,t.g,a)*dark,lerp(b.b,t.b,a)*dark)
}
function coatGeo(geo,part,coords){
 const p=geo.attributes.position,c=new T.BufferAttribute(new Float32Array(p.count*3),3);
 geo.setAttribute('color',c);
 const noise=Float32Array.from({length:p.count},()=>.96+rand()*.072);
 skins.push(()=>{for(let i=0;i<p.count;i++)paint(c,i,part,coords[i*3],coords[i*3+1],coords[i*3+2],noise[i]);c.needsUpdate=true})
}
function furOval(parent,part,x,y,z,w,h,d,count=0){
 const geo=new T.SphereGeometry(1,count?112:48,count?76:32),p=geo.attributes.position;
 const norm=p.array.slice();
 function shape(x,y,z){
  if(part==='head'){let r=1+.11*Math.exp(-((y+.28)**2)*7)-.09*Math.max(0,y);return V(x*r*w,y*h,z*d*(1+.06*Math.exp(-((y+.33)**2)*12)))}
  if(part==='body')return V(x*w*(1-.15*y),y*h,z*d);
  return V(x*w,y*h,z*d)
 }
 for(let i=0;i<p.count;i++){const v=shape(p.getX(i),p.getY(i),p.getZ(i));p.setXYZ(i,v.x,v.y,v.z)}
 geo.computeVertexNormals();coatGeo(geo,part,norm);
 const surface=mesh(parent,geo,skin,x,y,z);
 if(count){
  const hairs=[],uv=[],ns=[],fuzz=new T.BufferGeometry();
  for(let k=0;k<count;k++){
   const yc=2*rand()-1,ang=TAU*rand(),rr=Math.sqrt(1-yc*yc),xc=Math.sin(ang)*rr,zc=Math.cos(ang)*rr;
   const ctr=shape(xc,yc,zc),n=V(xc/w,yc/h,zc/d).normalize();
   let flow=part==='head'?V(xc*1.4,yc>.2?.45:-1,-.5):V(.08,-1,-.44);
   flow.addScaledVector(n,-flow.dot(n)).normalize();
   const side=flow.clone().cross(n).normalize().multiplyScalar(.0018+rand()*.0039);
   const tip=ctr.clone().addScaledVector(n,.006+rand()*.014).addScaledVector(flow,.01+rand()*.027);
   const base=ctr.clone().addScaledVector(n,-.0035);
   const a=base.clone().add(side),b=base.clone().sub(side);
   hairs.push(...a.toArray(),...b.toArray(),...tip.toArray());
   for(let j=0;j<3;j++){ns.push(n.x,n.y,n.z);uv.push(xc,yc,zc)}
  }
  fuzz.setAttribute('position',new T.Float32BufferAttribute(hairs,3));fuzz.setAttribute('normal',new T.Float32BufferAttribute(ns,3));coatGeo(fuzz,part,uv);
  const fm=skin.clone();fm.side=T.DoubleSide;fm.onBeforeCompile=sh=>{sh.fragmentShader=sh.fragmentShader.replace('#include <normal_fragment_begin>',T.ShaderChunk.normal_fragment_begin.replace('normal *= faceDirection;',''))};
  mesh(surface,fuzz,fm,0,0,0,false)
 }
 return surface
}
const chest=furOval(body,'body',0,0,0,.465,.66,.47,12300);
furOval(head,'head',0,0,0,.54,.464,.476,18200);
function makeEar(sign,i){
 const e=group(head,.34*sign,.268,-.044);
 const shape=new T.Shape();
 shape.moveTo(-.24,-.078);shape.quadraticCurveTo(-.22,.087,.092,.353);shape.quadraticCurveTo(.159,.416,.17,.335);shape.quadraticCurveTo(.216,.06,.177,-.11);shape.quadraticCurveTo(.02,-.015,-.24,-.078);
 const geo=new T.ExtrudeGeometry(shape,{depth:.084,bevelEnabled:true,bevelThickness:.037,bevelSize:.027,bevelSegments:4,curveSegments:16});
 coatGeo(geo,'ear'+i,geo.attributes.position.array);mesh(e,geo,skin,0,0,-.06);
 const inset=new T.Shape();inset.moveTo(-.148,.045);inset.quadraticCurveTo(.016,.194,.102,.285);inset.quadraticCurveTo(.133,.12,.114,-.018);inset.quadraticCurveTo(0,.056,-.148,.045);
 const inner=mesh(e,new T.ShapeGeometry(inset,20),pink,0,0,.065,false);inner.material.side=T.DoubleSide;
 for(let k=0;k<5;k++)stroke(e,cream,.005,[[-.041+k*.025,.011,.072],[-.039+k*.029,.04,.075],[-.057+k*.038,.05+rand()*.066,.075]],6);
 e.scale.x=sign;ear.push(e)
}
const iris=canvasTex(256,(g,n)=>{
 const bg=g.createRadialGradient(128,120,55,128,128,127);
 bg.addColorStop(0,'#e8c764');bg.addColorStop(.82,'#ae8337');bg.addColorStop(.96,'#765523');bg.addColorStop(1,'#251d1b');
 g.fillStyle=bg;g.fillRect(0,0,n,n);
 for(let k=0;k<210;k++){g.save();g.translate(128,128);g.rotate(rand()*TAU);g.fillStyle=rand()>.5?'#fff2af2e':'#57360821';g.fillRect(rand()*12,80,1+rand()*2,32+rand()*13);g.restore()}
 let shadow=g.createLinearGradient(0,0,0,255);shadow.addColorStop(0,'#130e14d0');shadow.addColorStop(.59,'#1b111100');g.fillStyle=shadow;g.fillRect(0,0,n,n)
});
const eyeMat=new T.MeshStandardMaterial({map:iris,roughness:.46});
const pupilMat=mat(0x171618,.41),glare=new T.MeshBasicMaterial({color:0xfffdf5});
const faceMat=mat(0xffefd7);
function makeEye(sign){
 const socket=group(head,.212*sign,-.004,.414);
 socket.rotation.y=sign*.401;socket.rotation.z=sign*.082;
 const globe=group(socket);
 egg(globe,ink,0,.003,-.005,.128,.129,.053,false);
 const geom=new T.SphereGeometry(1,48,32);
 const p=geom.attributes.position,uv=geom.attributes.uv;
 for(let j=0;j<p.count;j++)uv.setXY(j,.5+p.getX(j)*.5,.5+p.getY(j)*.5);
 const lens=mesh(globe,geom,eyeMat,0,-.003,.003,false);lens.scale.set(.118,.118,.057);
 const gaze=group(globe);
 const pupil=egg(gaze,pupilMat,0,.002,.041,.074,.106,.033,false);
 egg(gaze,glare,-.033,.059,.069,.024,.023,.012,false);
 egg(gaze,glare,.033,-.045,.073,.009,.009,.004,false);
 const lid=stroke(socket,ink,.009,[[-.11,.01,.039],[0,-.021,.036],[.11,.01,.02]],12);lid.visible=false;
 eye.push({socket,globe,gaze,pupil,lid})
}
for(const [i,s] of [-1,1].entries()){
 makeEar(s,i);makeEye(s);
 egg(head,faceMat,.081*s,-.16,.446,.126,.102,.076,false);
 for(let j=0;j<3;j++){
  const x=(.128+.018*(j%2))*s,y=-.171+.023*j;
  egg(head,0x8a624c,x,y,.517,.005,.005,.004,false);
  stroke(head,whisk,.0026,[[x,y,.516],[.31*s,y+.014*(j-1),.536],[.515*s,y+.071*(j-1),.47],[(.695-.02*j)*s,y-.056+.129*(j-1),.373]],12);
 }
 stroke(head,ink,.006,[[0,-.17,.511],[.037*s,-.196,.517],[.085*s,-.191,.517]],12);
}
egg(head,faceMat,0,-.235,.401,.112,.069,.068,false);
const noseShape=new T.Shape();noseShape.moveTo(-.058,.018);noseShape.quadraticCurveTo(0,.041,.058,.018);noseShape.quadraticCurveTo(.043,-.02,0,-.042);noseShape.quadraticCurveTo(-.046,-.026,-.058,.018);
const nose=mesh(head,new T.ExtrudeGeometry(noseShape,{depth:.008,bevelSize:.005,bevelThickness:.005,bevelSegments:3}),mat(0xc17b72,.58),0,-.112,.525,false);
stroke(head,ink,.006,[[0,-.132,.518],[0,-.15,.519],[0,-.174,.514]],6);
const tongue=egg(head,mat(0xe67f82,.5),0,-.232,.512,.048,.076,.016,false);
const mouth=egg(head,ink,0,-.225,.483,.055,.038,.015,false);
const papers=[];
function paper(parent,x,y,z,rotation){
 const note=group(parent,x,y,z);
 const plane=box(note,0xffdb58,0,0,0,.24,.189,.014,false);plane.rotation.z=.13;
 for(let s of [-1,1])egg(note,0x5c421f,s*.046,.022,.012,.01,.015,.004,false);
 stroke(note,0x5c421f,.005,[[-.041,-.023,.012],[0,-.04,.012],[.041,-.023,.012]],6);
 note.rotation.x=rotation;note.visible=false;papers.push(note);return note
}
const headNote=paper(head,0,.274,.389,-.56);
const backNote=paper(cat,.018,1.13,-.205,-1.24);
const feetMat=mat(0xffeee1),legs=[];
function pipe(part,n,sides){
 const geo=new T.BufferGeometry(),p=new T.BufferAttribute(new Float32Array((n+1)*sides*3),3),index=[],u=new Float32Array(p.array.length);
 geo.setAttribute('position',p);
 for(let i=0;i<=n;i++)for(let j=0;j<sides;j++){
  const a=i*sides+j,b=i*sides+(j+1)%sides;
  u[a*3]=Math.cos(j*TAU/sides);u[a*3+1]=part==='tail'?i/n:1-i/n;u[a*3+2]=Math.sin(j*TAU/sides);
  if(i<n)index.push(a,b,a+sides,b,b+sides,a+sides)
 }
 geo.setIndex(index);coatGeo(geo,part,u);
 const o=mesh(cat,geo,skin);o.frustumCulled=false;
 const curve=new T.CatmullRomCurve3([]),tangent=V(),normal=V(),bi=V(),cur=V(),after=V(),before=V();
 return function(points,radii){
  curve.points=points;
  normal.set(1,0,0);
  for(let i=0;i<=n;i++){
   let f=i/n,k=f*(radii.length-1),l=Math.min(radii.length-2,Math.floor(k)),r=lerp(radii[l],radii[l+1],k-l);
   curve.getPoint(f,cur);curve.getPoint(Math.min(1,f+.002),after);curve.getPoint(Math.max(0,f-.002),before);
   tangent.subVectors(after,before).normalize();
   bi.crossVectors(tangent,normal);if(bi.lengthSq()<.00001)bi.crossVectors(tangent,V(0,1,0));bi.normalize();
   normal.crossVectors(bi,tangent).normalize();
   for(let j=0;j<sides;j++){
    const a=j*TAU/sides,b=Math.cos(a)*r,c=Math.sin(a)*r;
    p.setXYZ(i*sides+j,cur.x+normal.x*b+bi.x*c,cur.y+normal.y*b+bi.y*c,cur.z+normal.z*b+bi.z*c)
   }
  }
  p.needsUpdate=true;geo.computeVertexNormals()
 }
}
for(const [i,s] of [-1,1].entries()){
 const paw=group(cat);
 egg(paw,feetMat,0,0,0,.136,.107,.166);
 for(let j=-1;j<=1;j++)egg(paw,feetMat,j*.068,-.018,.106-.022*Math.abs(j),.064,.075,.073);
 const rear=egg(cat,feetMat,0,0,0,.142,.113,.191);
 const thigh=furOval(cat,'hip'+i,0,0,0,.253,.31,.294,1500);
 legs.push({s,paw,rear,thigh,arm:pipe('arm',16,16),calf:pipe('shin',12,14),shadow:shade(cat,0,0,.49,.52,.47,.02),hindShadow:shade(cat,0,0,.52,.59,.4,.02)})
}
const tail=pipe('tail',44,18);
function paintCat(idx){
 coat=idx;cols=coats[coat].slice(1).map(color);skins.forEach(f=>f());
 const bright=coat===4?0x99a0ac:coat===5?0x664637:coat===1?0xffdbad:0xfff4e0;
 feetMat.color.set(bright);faceMat.color.set(coat===4?0xb9b9be:coat===5?0xb87a49:0xfff3de);
 nose.material.color.set(coat===4||coat===5?0x563e43:0xc86f68);
 $('breed').textContent=coats[idx][0]
}
paintCat(0);
