shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D weave:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dye:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
void fragment(){
    vec2 p=UV;
    vec3 tex=texture(dye,p*vec2(.32,.89)).rgb;
    float muslin=dot(tex,vec3(.21,.72,.07));
    float warps=.77+.48*muslin;
    float v=p.y+.0017*sin(p.x*13.);
    float d=min(1.-p.x,p.x);
    float stripe=1.-smoothstep(.017,.019,abs(v-.812));
    float pin=1.-smoothstep(.0018,.0035,abs(abs(v-.812)-.03));
    float selvedge=1.-smoothstep(.007,.016,d);
    float woven=.86+.11*smoothstep(.008,.075,d);
    float border=max(pin*.78,stripe*.81);
    vec3 col=mix(vec3(.61,.532,.398),vec3(.053,.128,.144),border);
    col*=woven*(1.-.086*selvedge);
    ALBEDO=col*warps;
    ROUGHNESS=.982;
    NORMAL_MAP=texture(weave,p*vec2(.43,1.34)).rgb;
    NORMAL_MAP_DEPTH=.28;
    RIM=.16;
    RIM_TINT=.82;
    SPECULAR=.115;
}
