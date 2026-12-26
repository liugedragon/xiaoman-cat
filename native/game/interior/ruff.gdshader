shader_type spatial;
// Contour, mantle and flight feathers have different orientations. All marks are
// evaluated in the rest space of the moving part (the texture cannot swim).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform int zone=0;
uniform vec3 base_color:source_color=vec3(.2,.12,.07);
uniform vec3 tips:source_color=vec3(.49,.31,.19);
varying vec3 bind;
void vertex() {
	bind=VERTEX;
}
float hash21(vec2 p){
	vec3 r=fract(p.xyx*vec3(.1071,.11369,.13787));
	r+=dot(r,r.yzx+26.33);
	return fract((r.x+r.y)*r.z);
}
float noise(vec2 p){
	vec2 b=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash21(b),hash21(b+vec2(1.,0.)),f.x),
	           mix(hash21(b+vec2(0.,1.)),hash21(b+vec2(1.)),f.x),f.y);
}
float mask(vec2 p, vec2 axes, float fleck){
	return 1.-smoothstep(.82,1.11,length(p/axes)+fleck);
}
void fragment() {
	vec3 dark=vec3(.015,.010,.007);
	vec3 cream=vec3(.76,.68,.522);
	vec3 c=base_color;
	vec2 f=bind.xy;
	float detail=0.;
	if(zone<=1) {
		float n=noise(f*vec2(36.,87.));
		vec2 fibers=vec2(f.x+.16*f.y,f.y-.06*f.x+.045*sin(f.x*3.7));
		float nap=noise(fibers*vec2(23.,114.));
		float fleck=(n-.5)*.071+(nap-.5)*.118;
		if(zone==0){
			// Tree sparrow with a chestnut cap, pale face, ear spot and black bib.
			float cap=smoothstep(.04,.18,f.y+.235*f.x+fleck);
			float chin=1.-smoothstep(-.86,-.67,f.x+f.y*.39+fleck);
			float ear_spot=mask(f-vec2(.157,-.21),vec2(.193,.17),fleck);
			float mask_eye=mask(f-vec2(-.62,.006+.05*f.x),vec2(.406,.135),fleck);
			c=mix(cream,base_color,cap);
			c=mix(c,dark,max(chin,max(ear_spot,mask_eye)));
			float collar=smoothstep(.556,.72,f.x-f.y*.39+fleck);
			c=mix(c,cream*.91,.82*collar*(1.-smoothstep(.19,.33,f.y)));
		}else{
			float obscured=smoothstep(-.67,.46,f.y+fleck);
			float collar=(1.-smoothstep(-.77,-.36,f.x+fleck))*smoothstep(-.72,-.24,f.y+fleck);
			float bib=1.-smoothstep(-.95,-.77,f.x+f.y*.21+fleck);
			c=mix(tips,base_color,obscured);
			c=mix(c,cream*.93,collar);
			c=mix(c,dark,bib);
			float dashes=noise(f*vec2(4.,21.)+n*.43);
			c*=1.-.48*obscured*smoothstep(.54,.89,dashes);
		}
		detail=(n-.5)*.26+(nap-.5)*.395;
	} else {
		vec2 feather=UV;
		float across=feather.y*2.-1.;
		float edge=pow(abs(across),3.);
		float end=smoothstep(.836,1.,feather.x);
		float shaft=1.-smoothstep(.018,.081,abs(across));
		float barbs=sin(feather.x*117.-abs(across)*12.)*.5+.5;
		c=mix(base_color,tips,clamp(edge*.594+end*.56+shaft*.149,0.,1.));
		detail=(barbs-.5)*.097;
	}
	ALBEDO=c*(.98+detail);
	ROUGHNESS=.87;
	SPECULAR=.185;
	RIM=.11;
	RIM_TINT=.67;
	BACKLIGHT=c*.22;
}
