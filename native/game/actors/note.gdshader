shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float peel=0.;
uniform float shiver=0.;
uniform float strength=1.;
void vertex(){
	float corner=smoothstep(.42,1.,UV.y+.14*UV.x);
	VERTEX+=NORMAL*(corner*(.006*sin(TIME*20.)*shiver+.04*peel));
}
float dot_mark(vec2 uv,vec2 center,vec2 axis){
	return 1.-smoothstep(.89,1.,length((uv-center)/axis));
}
void fragment(){
	vec2 uv=UV;
	vec2 corner=abs(uv-.5)-.438;
	if(length(max(corner,vec2(0.)))>.058)discard;
	float stamp=dot_mark(uv,vec2(.50,.592),vec2(.155,.141));
	stamp+=dot_mark(uv,vec2(.41,.644),vec2(.091,.089))+dot_mark(uv,vec2(.59,.644),vec2(.091,.089));
	stamp+=dot_mark(uv,vec2(.425,.338),vec2(.062,.086))+dot_mark(uv,vec2(.575,.338),vec2(.062,.086));
	stamp+=dot_mark(uv,vec2(.292,.436),vec2(.056,.073))+dot_mark(uv,vec2(.708,.436),vec2(.056,.073));
	vec3 base=mix(vec3(1.,.57,.13),vec3(.995,.784,.316),smoothstep(.0,.8,uv.y));
	if(FRONT_FACING)base=mix(base,vec3(.385,.068,.023),min(1.,stamp));
	else base=mix(base,vec3(.385,.068,.023),min(1.,stamp)*.29);
	ALBEDO=base;
	ROUGHNESS=.88;
	EMISSION=base*.1;
}
