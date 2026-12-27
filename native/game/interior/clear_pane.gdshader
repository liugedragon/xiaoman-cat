shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded, depth_draw_never, fog_disabled, shadows_disabled;
// A small-angle reflection of the warm inside lights on dry glazing. All
// probes sit in room space and move behind the glass with a real eye orbit.
uniform float day=1.;
uniform vec3 lamp_at;
uniform vec3 fill_at;
varying vec3 world_pos;
void vertex(){
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float shine(vec3 ray,vec3 point,float range){
    vec3 delta=point-world_pos;
    float along=max(.0,dot(ray,delta));
    vec3 offset=(ray*along-delta)/range;
    return exp2(-1.65*dot(offset,offset))*smoothstep(.0,.6,along);
}
void fragment(){
    vec3 gaze=normalize(world_pos-CAMERA_POSITION_WORLD);
    vec3 reflection=vec3(gaze.xy,-gaze.z);
    float grazing=pow(1.-abs(gaze.z),3.);
    float vertical=min(min(abs(world_pos.x+6.6),abs(world_pos.x+3.87)),
                       min(abs(world_pos.x+1.10),abs(world_pos.x-1.56)));
    float horizontal=min(min(abs(world_pos.y-.67),abs(world_pos.y-2.44)),abs(world_pos.y-6.92));
    float distance_to_edge=min(vertical,horizontal);
    float putty=1.-smoothstep(.066,.164,distance_to_edge);
    float edge=1.-smoothstep(.064,.087,distance_to_edge);
    float night=1.-day;
    float shade=shine(reflection,lamp_at,.49);
    float brass=shine(reflection,lamp_at-vec3(.0,.59,.0),.31);
    float bulb=shine(reflection,lamp_at,.185);
    float glow=shine(reflection,fill_at,1.35);
    vec3 far_wall=world_pos+reflection*(11.97/max(.31,reflection.z));
    float upright=exp2(-pow(abs(abs(far_wall.x+.25)-1.76)*3.3,2.));
    float lamp=(shade*.46+brass*.083+bulb*.23+glow*.207)*(.095+.86*night);
    float dust=.67+.17*sin(world_pos.y*63.+world_pos.x*4.)+.16*cos(world_pos.y*24.-world_pos.x*187.);
    vec3 glass=mix(vec3(.116,.178,.246),vec3(.29,.371,.438),day);
    ALBEDO=mix(glass,vec3(1.,.673,.33),clamp(lamp*4.23,0.,1.))*(1.-.74*edge);
    ALPHA=clamp(.019+.12*grazing+(.051*putty+.119*edge)*dust+.034*upright+lamp*.47,.0,.44);
}
