shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float opening=0.;
uniform sampler2D palate_map:source_color,filter_linear_mipmap,repeat_disable;
varying float surface_id;

void vertex(){
	// UV2 holds each vertex's collapsed YZ position behind the muzzle.
	// Tooth bases stay in their sockets as the lower lip follows the chin.
	surface_id=COLOR.a;
	float travel=opening;
	if(surface_id>.30 && surface_id<.55){
		travel=smoothstep(.17,.82,opening);
		VERTEX.y+=.027*(opening-travel);
	}
	VERTEX.yz=mix(UV2,VERTEX.yz,travel);
	if(surface_id>.55)VERTEX.z-=.041*(1.-smoothstep(.35,.73,opening));
	NORMAL.y/=max(.32,travel);
	NORMAL=normalize(NORMAL);
}

float speck(vec2 v){
	return fract(sin(dot(floor(v),vec2(27.87,13.41)))*25113.6);
}
void fragment(){
	float enamel=step(.30,surface_id)*(1.-step(.55,surface_id));
	float lingual=step(.55,surface_id)*(1.-step(.8,surface_id));
	float lip=step(.8,surface_id);
	float grain=speck(UV*vec2(113.,174.));
	vec3 tint=COLOR.rgb;
	float gloss=.36;
	if(lingual>.0){
		// Restricted to the lower tongue in the supplied photo, never the
		// photographed teeth. The median groove has its own surface relief.
		vec2 sample_uv=(vec2(218.,277.)+vec2(41.,48.)*UV)/vec2(578.,815.);
		vec3 tissue=texture(palate_map,sample_uv).rgb;
		float tone=clamp(dot(tissue,vec3(.41,.47,.12))*2.31,.08,.42);
		float recess=1.-smoothstep(.13,.72,UV.y);
		tint*=(.806+.667*tone+.139*grain)*(1.-.19*recess);
		gloss=.305+.118*grain+.115*recess;
	}
	if(enamel>.0)gloss=.257+.016*grain;
	if(lip>.0)gloss=.239+.114*grain;
	if(!FRONT_FACING)NORMAL=-NORMAL;
	ALBEDO=tint;
	SPECULAR=mix(.293,.43,enamel)*(1.-lingual*(1.-smoothstep(.41,.88,UV.y)));
	ROUGHNESS=gloss;
	EMISSION=tint*mix(.191,.214,enamel);
	BACKLIGHT=tint*mix(.085,.022,enamel);
}
