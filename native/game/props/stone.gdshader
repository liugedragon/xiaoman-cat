shader_type spatial;
uniform vec3 glaze:source_color=vec3(.78,.77,.72);
varying vec3 p;
float chaff(vec3 a){
	a=fract(a*.1031);
	a+=dot(a,a.zyx+31.32);
	return fract((a.x+a.y)*a.z);
}
void vertex(){p=VERTEX;}
void fragment(){
	vec3 cell=p*142.0;
	float dot_seed=chaff(floor(cell));
	float fleck=smoothstep(.88,.985,dot_seed)*(1.0-smoothstep(.105,.226,length(fract(cell)-.5)));
	float gradient=0.92+.09*smoothstep(0.0,.17,p.y);
	float glaze_line=smoothstep(0.107,.109,p.y)*(1.-smoothstep(.111,.114,p.y));
	ALBEDO=glaze*(gradient-fleck*.67)-glaze*.2*glaze_line;
	ROUGHNESS=.25+.20*fleck;
	SPECULAR=.46;
	CLEARCOAT=.36;
	CLEARCOAT_ROUGHNESS=.27;
}
