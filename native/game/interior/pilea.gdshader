shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 tint : source_color=vec3(.22,.44,.18);
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float theta=atan(p.y+.0001,p.x);
	float rib=abs(sin(4.*theta+.135*sin(r*12.)+r*.17));
	float veins=1.-smoothstep(.01,.085,rib*(.44+r));
	float edge=smoothstep(.84,.99,r);
	float secondary=pow(.5+.5*sin(r*62.+6.*theta),6.)*smoothstep(.04,.98,rib);
	vec3 c=tint*(.78+r*.53+.11*cos(theta*11.+r*13.)+.086*secondary);
	ALBEDO=mix(c,vec3(.26,.34,.081),.30*veins+.13*edge);
	ROUGHNESS=.52;
	SPECULAR=.33;
	BACKLIGHT=ALBEDO*.59;
}
