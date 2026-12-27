shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Projection is continuous across the wood, the rug and the binding. Its
// direction is the current daylight vector; knots and threads never slide.
uniform sampler2D diffuse : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gloss : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D canopy : source_color,repeat_disable,filter_linear_mipmap;
uniform vec3 beam;
uniform vec4 ball_contact=vec4(0.);
uniform bool jute=false;
varying vec3 pos;

void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec2 plane=pos.xz;
	vec2 uv=plane*vec2(1.,-1.)*(jute?.23:.11);
	vec3 base=texture(diffuse,uv).rgb;
	vec2 warp=texture(relief,uv).rg*2.-1.;
	vec2 edge_note=vec2(0.);
	float AOlocal=1.;
	if(jute){
		// Mist-coloured yarn. Both the seam and the returning stitches
		// follow the same woven thread pattern, fading at grazing angles.
		vec2 room=vec2(2.29,1.575)-abs(plane);
		float edge=min(room.x,room.y);
		float run=room.x<room.y?plane.y:plane.x;
		float thickness=max(.001,.53*fwidth(edge));
		float stitch=6.2831853*run*54.;
		float visible=1.-smoothstep(.004,.017,fwidth(run));
		float cord=(1.-smoothstep(.016-thickness,.016+thickness,edge));
		float line=1.-smoothstep(.0021,.0026+thickness,abs(edge-.029));
		float turn=1.-smoothstep(.003,.009+thickness,abs(edge-.019));
		float joint=sin(stitch+449.*edge);
		float fall=.6+.4*visible*joint;
		float highlight=1.-smoothstep(.002,.016,abs(edge-.009));
		float local=1.-smoothstep(.0,.04,edge);
		base=base*vec3(1.376,1.286,1.186)+vec3(.049,.048,.039);
		base=mix(base,vec3(.52,.401,.267)*(.89+.24*fall),cord);
		base*=1.+.18*highlight-.22*turn-.38*line*fall;
		base*=.951+.049*smoothstep(.0,.064,edge);
		warp*=.335;
		edge_note=sign(plane)*vec2(room.x<room.y?1.:0.,room.x<room.y?0.:1.)*
			(.12*cos(stitch)*visible*local+.25*highlight-.08*turn);
		ROUGHNESS=.964;
		SPECULAR=.178;
		BACKLIGHT=base*.048;
	}else{
		vec2 d=max(abs(plane)-vec2(2.29,1.575),vec2(0.));
		AOlocal*=.64+.36*smoothstep(.0,.065,length(d));
		base*=vec3(1.032,1.16,1.27);
		warp*=.326;
		ROUGHNESS=clamp(.385+.401*texture(gloss,uv).r,.427,.825);
		SPECULAR=.292;
	}
	// Keep broad dapple well below the contrast of the window shadow.
	// Filter foliage in texture space to avoid shimmer when moving the lens.
	vec2 projected=plane-vec2(beam.x,beam.y)*(2.18-pos.y);
	vec2 breeze=vec2(.0015*sin(TIME*.43+projected.y*.49),.00151*cos(TIME*.63+projected.x*.28));
	vec2 leaves=.51+projected*vec2(.071,.092)+breeze;
	float canopy_lum=dot(textureLod(canopy,clamp(leaves,vec2(.016),vec2(.982)),3.21).rgb,vec3(.23,.69,.08));
	float opening=(1.-smoothstep(1.86,3.23,plane.x))*(1.-smoothstep(2.,3.88,plane.y));
	float mottled=smoothstep(.056,.48,canopy_lum);
	base*=mix(1.,.863+.194*mottled,beam.z*opening);
	// A small tight contact below the rolling ball, disappearing as it rises.
	vec2 dist=plane-ball_contact.xy;
	float contact=ball_contact.z*exp(-dot(dist,dist)*117.);
	AOlocal*=1.-.69*contact;
	vec3 view=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
	vec2 tangent=warp+edge_note;
	vec3 perturbed=normalize(view+vec3(tangent.x,0.,-tangent.y)*smoothstep(.15,.97,view.y));
	NORMAL=normalize((VIEW_MATRIX*vec4(perturbed,0.)).xyz);
	ALBEDO=base*AOlocal;
}
