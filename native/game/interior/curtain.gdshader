shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// UV.y points upwards; the lower turn-back seam is sewn through two fabric layers.
uniform vec3 transmitted : source_color=vec3(.95,.91,.79);
uniform sampler2D weave : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

void fragment(){
	vec2 p=UV;
	float k=p.x*6.2831853*5.86+.47*sin(p.x*9.+p.y*4.);
	float folds=.83+.17*sin(k);
	float hem=1.-smoothstep(.016,.017,p.y);
	float seam=1.-smoothstep(.00008,.0007,abs(p.y-.0155));
	float braid=1.-smoothstep(.008,.014,min(p.x,1.-p.x));
	vec3 base=vec3(.724,.669,.543)*(.816+.184*smoothstep(.0,.098,p.y));
	ALBEDO=base*folds*(1.-.067*hem-.084*seam-.096*braid);
	ROUGHNESS=.962;
	SPECULAR=.16;
	RIM=.14;
	RIM_TINT=.88;
	NORMAL_MAP=texture(weave,p*vec2(.31,1.34)).rgb;
	NORMAL_MAP_DEPTH=.13;
	BACKLIGHT=transmitted*folds*(1.-.63*hem-.38*braid);
}
