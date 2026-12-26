shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float splash = 0.0;
uniform float elapsed = 0.0;
uniform vec2 origin = vec2(0.0);
varying vec2 p;
void vertex() {
	p = VERTEX.xz;
}
void fragment() {
	vec2 d = p - origin;
	float r = length(d);
	float crest = 115.0*r - elapsed*17.2;
	float pulse = exp(-pow((r - elapsed*0.51)*10.0, 2.0));
	float wave = sin(crest)*pulse + 0.15*sin(crest*0.73);
	vec2 grad = d/max(r,0.002)*wave*splash;
	NORMAL = normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(-grad.x*.26, 1.0, -grad.y*.26, 0.0)).xyz);
	float fres = pow(1.0 - max(dot(VIEW, NORMAL), 0.0), 4.0);
	float rim = smoothstep(0.266,0.298,length(p));
	float glint = smoothstep(0.74,1.0,cos(crest)) * pulse*splash;
	ALBEDO = mix(vec3(.085,.227,.249),vec3(.205,.387,.382),fres)+glint*.11-rim*.033;
	EMISSION = vec3(.035,.056,.057)*(.45+fres)+glint*.14;
	ROUGHNESS=.085;
	SPECULAR=.71;
}
