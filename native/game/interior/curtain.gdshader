shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// UV.y points upwards; the lower turn-back seam is sewn through two fabric layers.
uniform vec3 transmitted : source_color=vec3(.95,.91,.79);
uniform sampler2D weave : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
void vertex(){
	float curtain=1.-smoothstep(.19,.88,UV.y);
	float draft=sin(1.04*TIME+UV.x*3.47+MODEL_MATRIX[3].x)+.36*sin(1.76*TIME+UV.x*2.39);
	VERTEX.z+=.009*curtain*draft;
	VERTEX.x+=.007*curtain*draft;
}

void fragment(){
	vec2 p=UV;
	float k=p.x*6.2831853*5.86+.47*sin(p.x*9.+p.y*4.);
	float folds=.83+.17*sin(k);
	float hem=1.-smoothstep(.016,.017,p.y);
	float seam=1.-smoothstep(.00008,.0007,abs(p.y-.0155));
	float braid=1.-smoothstep(.008,.014,min(p.x,1.-p.x));
	float foot=1.-smoothstep(.00033,.0012,abs(p.y-.0237));
	float yarn=1.+.032*cos(p.x*932.0)*(.7+.3*sin(p.y*346.));
	vec3 base=vec3(.718,.674,.59)*(.814+.186*smoothstep(.0,.098,p.y))*yarn*(1.-foot*.17);
	ALBEDO=base*folds*(1.-.067*hem-.084*seam-.096*braid);
	ROUGHNESS=.962;
	SPECULAR=.16;
	RIM=.14;
	RIM_TINT=.88;
	NORMAL_MAP=texture(weave,p*vec2(.31,1.34)).rgb;
	NORMAL_MAP_DEPTH=.13;
	BACKLIGHT=transmitted*folds*(1.-.63*hem-.38*braid);
}
