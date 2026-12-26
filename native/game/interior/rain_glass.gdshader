shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Film on the glass. Reproject the exterior panorama in world space so the drops
// stay on the frame while the garden tracks the eye's parallax, never the HUD.
uniform sampler2D garden : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D opaque_scene : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float daylight : hint_range(0., 1.) = 1.;
uniform float wetness : hint_range(0., 1.) = 1.;
varying vec3 position_world;

void vertex() {
	position_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

vec3 random3(vec2 cell) {
	vec3 x=fract(vec3(cell.xyx)*vec3(.1031,.11369,.13787));
	x+=dot(x,x.yxz+19.19);
	return fract((x.xxy+x.yzz)*x.zyx);
}

vec2 mirror_uv(vec2 p) {
	return 1.-abs(mod(p,2.)-1.);
}

vec4 lens(vec2 q, float shine) {
	float r2=dot(q,q);
	float inside=1.-smoothstep(.60,1.02,r2);
	vec2 spec=q-vec2(-.24,-.30);
	float edge=smoothstep(.24,.78,r2);
	float highlight=exp2(-dot(spec,spec)*13.)*1.1 + edge*max(0.,q.y)*.48;
	return vec4(q*inside,inside,inside*shine*highlight);
}

vec4 settled(vec2 p, float t) {
	vec2 key=floor(p);
	vec3 rnd=random3(key);
	vec2 local=fract(p)-.5-(rnd.xy-.5)*.49;
	float mass=smoothstep(.12,.98,rnd.z);
	float radius=.035+.168*mass;
	vec2 q=local*vec2(1.,.91)/radius;
	float life=.5+.5*sin(t*(.39+.26*rnd.y)+rnd.z*31.);
	return lens(q,.70)*smoothstep(.02,.33,life)*smoothstep(.17,.5,rnd.z);
}

vec4 sliding(vec2 p, float t, float scale){
	// Columns fall at different speeds. Their trajectories wobble gently and
	// leave sharply focused channels of water that evaporate behind each bead.
	vec2 g=p*scale;
	float lane=floor(g.x);
	vec3 rand=random3(vec2(lane,2.8));
	float time=t*(.199+.23*rand.x)+rand.y*7.2;
	vec2 uv=vec2(g.x,g.y*.16-time);
	vec3 scatter=random3(floor(uv));
	float path=.48+(rand.y-.5)*.27+.077*sin(g.y*.94+lane*11.)+.044*sin(g.y*2.03+rand.x);
	float phase=sin(time*5.+rand.z*12.);
	float y=(fract(uv.y)-.66-.053*phase)*6.25;
	float x=fract(uv.x)-path;
	vec2 q=vec2(x,y*.71)/(.111+.119*scatter.z);
	vec4 head=lens(q,1.18);
	float path_strength=smoothstep(-3.9,-.28,y)*(1.-smoothstep(-.22,.0,y));
	float line=(1.-smoothstep(.024,.081,abs(x)))*path_strength;
	head.xy+=vec2(.44*x*line,.003*line);
	head.z+=.67*line;
	head.w+=.123*line;
	// Smaller drops caught on the track stay put as the main bead accelerates.
	float child=fract(g.y*1.85+rand.x)-.5;
	vec4 trail_bead=lens(vec2(x*15.,child*6.4),.61);
	head+=trail_bead*path_strength*.57;
	return head*(.52+.48*scatter.y);
}

float falling(vec2 p,float t) {
	vec2 q=vec2(p.x+p.y*.107,p.y);
	float column=floor(q.x*20.);
	vec3 r=random3(vec2(column,.78));
	float u=abs(fract(q.x*20.)-.5);
	float v=fract(q.y*1.9-t*(3.1+1.9*r.y)+r.x);
	return (1.-smoothstep(.014,.079,u))*smoothstep(.64,.99,v)*r.z;
}

void fragment() {
	vec3 ray=position_world-CAMERA_POSITION_WORLD;
	vec3 v=position_world+ray*((-12.74-position_world.z)/min(-.0001,ray.z));
	vec2 uv=vec2(.5+(v.x+2.02)/35.,.5-(v.y-4.20)/19.7);
	vec2 p=vec2(position_world.x+8.62,8.-position_world.y);
	float t=TIME;
	vec4 a=sliding(p,t,4.12);
	vec4 b=sliding(p+vec2(1.31,3.62),t*1.17,6.9);
	vec4 c=settled(p*7.6,t);
	vec4 d=settled(p*16.2+.4,t);
	vec4 water=(a+b+c*.93+d*.41)*wetness;
	float wet=clamp(water.z,0.,1.);
	vec2 shift=water.xy*vec2(.053,.096);
	float blur=2.74-1.17*wet;
	vec3 outside=textureLod(garden,mirror_uv(uv-shift),blur).rgb;
	float lum=dot(outside,vec3(.235,.666,.099));
	vec3 mist=mix(vec3(.039,.054,.082),vec3(.29,.391,.484),daylight);
	vec3 rain=mix(vec3(lum),outside,.48)*vec3(.61,.773,1.08)*mix(.095,1.39,daylight);
	rain=mix(rain,mist,.327-.168*wet);
	// Keep nearby exterior geometry (the branch and visiting bird) visible
	// through the water film, while the garden behind stays misted.
	float z_scene=textureLod(opaque_depth,SCREEN_UV,0.).r;
	vec4 h=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z_scene,1.);
	vec3 world=(INV_VIEW_MATRIX*vec4(h.xyz/max(h.w,.00001),1.)).xyz;
	float nearby=smoothstep(-9.1,-7.9,world.z)*(1.-smoothstep(-4.93,-4.79,world.z));
	vec2 under=clamp(SCREEN_UV-shift*vec2(.103,-.112),vec2(.001),vec2(.999));
	vec4 refracted=INV_PROJECTION_MATRIX*vec4(under*2.-1.,textureLod(opaque_depth,under,0.).r,1.);
	vec3 refracted_world=(INV_VIEW_MATRIX*vec4(refracted.xyz/max(refracted.w,.00001),1.)).xyz;
	// Reject taps on foreground furniture or the frame. Water is on the
	// outside face of the glass and must never refract an indoor object.
	vec2 safe_tap=mix(under,SCREEN_UV,smoothstep(-4.96,-4.78,refracted_world.z));
	vec3 visitor=textureLod(opaque_scene,safe_tap,0.).rgb;
	visitor=mix(visitor*vec3(.91,1.02,1.092),mist,.104);
	rain=mix(rain,visitor,nearby*(1.-.68*wet));
	rain*=1.-.24*wet;
	rain+=vec3(.70,.84,1.)*((.106*falling(p,t)+.068*falling(p*1.39+.51,t*1.41))*wetness+water.w*.93)*(.18+.82*daylight);
	// The steep edge of the window catches a little reflected indoor lamplight.
	float grazing=pow(1.-abs(normalize(ray).z),2.);
	rain+=vec3(.155,.115,.069)*grazing;
	ALBEDO=rain;
}
