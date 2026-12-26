shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec3 bark_light:source_color=vec3(.49,.33,.17);
uniform vec3 bark_dark:source_color=vec3(.06,.03,.01);
uniform float moss:hint_range(0.,1.)=.6;
uniform float damp:hint_range(0.,1.)=0.;
varying vec3 xyz;
varying vec3 nor;

float hash(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.103,.118,.091));
	q+=dot(q,q.yzx+31.91);
	return fract((q.x+q.y)*q.z);
}

float grain(vec2 p) {
	vec2 b=floor(p);
	vec2 r=fract(p);
	r=r*r*(3.-r*2.);
	return mix(mix(hash(b),hash(b+vec2(1.,0.)),r.x),mix(hash(b+vec2(0.,1.)),hash(b+vec2(1.)),r.x),r.y);
}

void vertex() {
	xyz=VERTEX;
	nor=NORMAL;
}

void fragment() {
	// Longitudinal fissures follow the branch, with patches of sun-bleached
	// lichen on upper wood. Use unwrapped normal direction to avoid UV seams.
	vec2 t=vec2(xyz.x+xyz.y*.37-xyz.z*.51,(nor.y-nor.z*.53)*.107);
	float warp=grain(t*vec2(14.,53.))*.28+grain(t*vec2(35.,90.))*.19;
	float streaks=grain(t*vec2(13.,112.)+warp*3.);
	float flakes=grain(t*vec2(109.,144.)+streaks*.87);
	float flecks=grain(t*vec2(286.,326.));
	float mip=smoothstep(.003,.017,length(fwidth(t)));
	float grain_mix=streaks*.39+flakes*.26+flecks*.24+.11*warp;
	grain_mix=mix(grain_mix,.48+.136*(grain(t*vec2(7.,17.))-.5),.765*mip);
	float density=smoothstep(.25,.81,grain_mix);
	vec3 wood=mix(bark_dark,bark_light,density);
	float lichen=grain(t*vec2(13.,44.)+flecks*.15);
	lichen=smoothstep(.51,.67,lichen)*smoothstep(-.34,1.14,nor.y);
	wood=mix(wood,vec3(.155,.148,.061)*(.59+grain_mix),moss*lichen);
	wood*=.78+.24*smoothstep(-.78,.46,nor.y);
	ALBEDO=wood*(1.-.24*damp);
	ROUGHNESS=.91-.26*damp;
	SPECULAR=.16+.16*damp;
}
