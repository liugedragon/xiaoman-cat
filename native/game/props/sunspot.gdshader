shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform float fade = 0.74;

void fragment(){
	vec2 p=(UV-.5)*2.;
	float w=sin(TIME*5.1);
	float phase=atan(p.y+.0001,p.x);
	float rim=length(p*vec2(1.,1.07))*(1.+.036*sin(5.*phase+.4*w)+.044*sin(3.*phase-TIME*2.3));
	float core=1.-smoothstep(.171,.301,rim+.014*w);
	float halo=1.-smoothstep(.02,.965,rim);
	float bounce=1.-smoothstep(.014,.083,length(p-vec2(.32,.185+.033*w)));
	ALBEDO=vec3(1.58,.87,.275)*halo*halo+vec3(2.72,2.14,1.52)*core+vec3(.58,.395,.12)*bounce;
	ALPHA=fade;
}
