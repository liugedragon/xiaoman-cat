shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, shadows_disabled;
uniform sampler2D garden : source_color, repeat_disable, filter_linear_mipmap;
uniform float daylight=1.;
uniform float gold=0.;
uniform float cloud=0.;
void fragment() {
	// Focus is on the nearer branch, not on the very distant tree canopy.
	vec2 drift=vec2(.00086*cos(11.*UV.y+TIME*.68)+.00039*sin(47.*UV.x+TIME*.91),.00026*cos(21.*UV.x-TIME*.61));
	vec3 p=textureLod(garden,UV+drift,1.73).rgb;
	float l=dot(p,vec3(.248,.672,.08));
	vec3 bright=mix(vec3(l),p,.817)*vec3(.971,1.035,1.071);
	bright=mix(bright,bright*vec3(1.132,.933,.665)+vec3(.032,.011,.001),gold);
	vec3 dark=(mix(vec3(l),p,.33)+.032)*vec3(.056,.123,.238);
	float backlit=smoothstep(.15,.74,l);
	vec3 day_color=bright*(1.-.15*l)+vec3(.023,.038,.057)+vec3(.044,.058,.049)*backlit;
	ALBEDO=mix(dark,day_color,daylight);
}
