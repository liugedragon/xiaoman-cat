shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform float life=0.;
uniform float protract=0.;
uniform float follow=0.;
uniform float snarl=0.;
#include "res://actors/facial.gdshaderinc"
varying float root;
void vertex(){
  // Each ring receives the displacement of its own follicle. Let longer
  // shafts trail the muzzle; do not drag the skin after the free ends.
  vec3 base=vec3(UV,UV2.x);
  float u=UV2.y;
  float side=sign(base.x);
  float brow=step(.031,base.y);
  float amount=u*u*(1.-brow);
  vec3 n=vec3(0.,0.,1.);
  vec3 shift=cat_face_delta(base,n);
  float row=clamp((base.y+.16)/.045,0.,1.);
  float flex=face_nose.x*.32+face_nose.y*.64;
  float brushed=max(.0,side*face_jowl.y);
  root=u;
  VERTEX+=shift*(1.-u*.36);
  float rise=snarl*(1.-brow);
  VERTEX+=vec3(.025*sign(VERTEX.x),.038,-.009)*rise*(1.-u*.66);
  float lift=(.8+.23*row)*protract;
  float arc=(u-u*u)*(1.-brow);
  VERTEX.z+=arc*(.072*flex-.046*brushed);
  VERTEX.z+=amount*(.089*lift-.058*follow*side-.043*brushed-.018*snarl);
  VERTEX.y+=amount*(.022*lift+.028*brushed+.017*face_nose.z+
                    .005*sin(life+.51*side+row*.72-.79*u));
  VERTEX.x-=side*amount*(.021*abs(lift)+.014*brushed);
  VERTEX.y+=brow*u*(.004*face_eye.x-.0024*face_eye.y);
  VERTEX.z+=brow*u*(.009*face_eye.x-.012*face_nose.w);
  if(face_pin.w>.0 && face_pin.x*side>.0){
    // A whisker brushes outwards over the edge of a stuck note. The base
    // stays rooted, including during the cheek's short reaction.
    vec3 tangent=VERTEX-face_pin.xyz;
    float pressure=(1.-smoothstep(.0,1.53,dot(tangent,tangent)/(face_pin.w*face_pin.w)));
    float away=pressure*smoothstep(.0,.35,u);
    VERTEX+=vec3(side*.018,-.024,.026)*away;
  }
  VERTEX+=NORMAL*(.00017+.00005*u)*(1.-.58*brow);
}
void fragment(){
  ALBEDO=mix(vec3(.385,.269,.145),vec3(.739,.649,.485),smoothstep(0.,.39,root));
  BACKLIGHT=ALBEDO*.45;
  SPECULAR=.26;
  ROUGHNESS=.64;
}
