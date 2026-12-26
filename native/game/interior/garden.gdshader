shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, shadows_disabled;
uniform sampler2D garden : source_color, repeat_disable, filter_linear_mipmap;
uniform float daylight=1.;
uniform float gold=0.;
uniform float cloud=0.;
void fragment() {
	// Focus is on the nearer branch, not on the very distant tree canopy.
	vec3 p=textureLod(garden,UV,1.45).rgb;
	float l=dot(p,vec3(.248,.672,.08));
	vec3 bright=mix(vec3(l),p,.91)*vec3(1.042,1.068,1.024);
	bright=mix(bright,bright*vec3(1.132,.933,.665)+vec3(.032,.011,.001),gold);
	vec3 dark=(mix(vec3(l),p,.31)+.036)*vec3(.073,.119,.207);
	vec3 day_color=bright*(1.-.09*l)+vec3(.011,.017,.023);
	ALBEDO=mix(dark,day_color,daylight);
}
