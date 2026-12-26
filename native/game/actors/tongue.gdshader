shader_type spatial;
varying vec3 local_pt;
void vertex(){
	local_pt=VERTEX;
	float center=1.-smoothstep(.0,.27,abs(VERTEX.x));
	VERTEX.z*=1.-.38*center;
	VERTEX.z+=.075*VERTEX.y*VERTEX.y;
}
void fragment(){
	float groove=1.-smoothstep(.015,.096,abs(local_pt.x));
	float grain=fract(sin(dot(floor(local_pt.xy*vec2(48.,105.)),vec2(12.16,73.16)))*40263.);
	ALBEDO=mix(vec3(.21,.041,.038),vec3(.62,.219,.23),(1.-smoothstep(-.31,.4,local_pt.y)))*(.95+.09*grain-.15*groove);
	ROUGHNESS=.37;
	SPECULAR=.28;
}
