shader_type spatial;
render_mode diffuse_burley;

float cane(vec2 p, float stripe) {
	float value=smoothstep(.70,.80,abs(sin(p.x*3.141593)));
	return (1.-value)*(.537+.33*abs(cos(p.x*3.141593))+.11*sin(p.x*61.+.05*p.y)+.093*cos(stripe));
}
void fragment(){
	vec2 q=UV*vec2(23.,21.);
	float warp=sin(q.x*3.14159)*sin(q.y*3.14159);
	float stalk=cane(q,q.y*1.27)+cane(q.yx,q.x*1.85);
	float cross1=cane((q.xy+vec2(q.y,-q.x))*.5+vec2(.25,.11),q.x+q.y);
	float cross2=cane((q.xy-vec2(q.y,-q.x))*.5+vec2(.51,.61),q.x-q.y);
	float border=smoothstep(0.,.12,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
	float hole=clamp((stalk+.59*(cross1+cross2))*.76,0.,1.);
	ALBEDO=mix(vec3(.021,.009,.004),vec3(.396,.252,.107)*(.83+.12*warp),hole)*(.61+.39*border);
	ROUGHNESS=.86;
	SPECULAR=.15;
}
