shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D face_map:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D coat_map:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform int style=0;
uniform bool strand=false;
uniform float eyelid=0.;
uniform float jaw=0.;
uniform float snarl=0.;
uniform sampler2D hiss_map:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform mat3 head_frame;
uniform vec2 flex_toes;
uniform float wake=0.;
uniform float nose_wet=.58;
varying vec4 donor;
varying vec3 follicle_view;
uniform vec4 brush=vec4(0.);
uniform vec4 trail_a=vec4(0.);
uniform vec4 trail_b=vec4(0.);
uniform vec4 comb=vec4(0.);
varying float brushed;
#include "res://actors/facial.gdshaderinc"

float stroke_weight(vec3 p,vec4 centre,float inv_r2) {
    vec3 v=p-centre.xyz;
    float g=clamp(1.-dot(v,v)*inv_r2,0.,1.);
    return g*g*(3.-2.*g)*centre.w;
}

// Project the supplied portrait onto the *rest* face. Its 327x350 pixels
// are never used as a camera billboard; the coordinate system moves with skin.
vec2 portrait_uv(vec2 square){
    vec2 q=(square-vec2(.5,.554))/vec2(1.55,-1.548);
    float u=164.+q.x*(483.-56.*smoothstep(.115,.282,abs(q.x)));
    float v=115.-q.y*(508.-117.*smoothstep(.125,.229,q.y))-10.*q.x;
    v=max(v,32.+.0084*pow(max(0.,abs(u-158.)-12.),2.));
    return vec2(u/327.,v/350.);
}
float soft_bean(vec2 p,vec2 center,vec2 scale){
    return 1.-smoothstep(.78,1.08,length((p-center)/scale));
}
float pawpad(float x,float y,float z) {
    // Coordinates relative to the weighted rest foot. No mirror seam on the far paws.
    vec2 p=vec2(abs(x)-(z>0.?.150:.162),z-(z>0.?.523:-.495));
    float beans=soft_bean(p,vec2(0.,.032),vec2(.038,.026));
    beans+=soft_bean(p,vec2(-.024,.016),vec2(.021,.022))+soft_bean(p,vec2(.024,.016),vec2(.021,.022));
    for(int k=0;k<4;k++){
        float i=float(k)-1.5;
        vec2 toe=vec2(i*.038,.110-i*i*.010);
        vec2 r=p-toe;
        beans+=soft_bean(vec2(r.x+i*.137*r.y,r.y),vec2(0.),vec2(.0153,.024));
    }
    return min(1.,beans)*(1.-smoothstep(.017,.032,y));
}
float fur_sample(vec3 c){
    return dot(c,vec3(.299,.587,.114));
}
vec2 mirrored_fur(vec2 p){
    // A cropped coat is not tileable. Continue over a reflected interior
    // edge so neither the low-frequency pigment nor the fibre grain jumps.
    return .041+.918*(1.-abs(mod(p,vec2(2.))-1.));
}
float fleck(vec2 p) {
    return .55*sin(241.*p.x+sin(74.*p.y)*2.)+.25*sin(431.*p.x-318.*p.y)+.2*sin(603.*p.y+77.*p.x);
}
float noise2(vec2 p) {
 return fract(sin(dot(floor(p),vec2(13.41,19.17)))*14178.041);
}
// The three staggered rows stay in the undeformed pad's UV frame as
// the skin rolls over the muzzle. Fade below a pixel to prevent shimmer.
float follicles(float x,float y,float side,float footprint){
    vec2 uv=vec2((x-.068)/.019,(y+.152-.34*(x-.075))/.012);
    vec2 cell=vec2(uv.x-.5*mod(floor(uv.y+.5),2.),uv.y);
    vec2 id=floor(cell+.5);
    float tone=noise2(id+vec2(17.*side,9.));
    float delta=length((cell-id-vec2(.166,.217)*(tone-.5))*vec2(1.,.765));
    float depth=1.-smoothstep(.068,.21+footprint*20.,delta);
    return depth*(.11+.36*tone)*(1.-smoothstep(.0029,.0059,footprint))*
       smoothstep(.043,.062,x)*(1.-smoothstep(.117,.146,x))*
       smoothstep(-1.36,-.93,uv.y)*(1.-smoothstep(1.7,2.49,uv.y));
}
// Physical lid swell is restricted to the front surface of the head.
void vertex(){
 donor=CUSTOM0;
 // The stored rest coordinates remain stable under skeletal yaw, pitch and
 // locomotion. Guard hairs are driven by their skin root, not the loose tip.
 if(COLOR.r<.1 && COLOR.a>.012 && UV2.y>.835 && abs(UV2.x)<.293){
    vec3 bind_point=vec3(UV2.x,(.554-UV.y)/1.548,UV2.y-.817);
    if(bind_point.y>-.265 && bind_point.y<.15){
       vec3 local_normal=NORMAL*head_frame;
       vec3 facial_offset=cat_face_delta(bind_point,local_normal);
       VERTEX+=head_frame*facial_offset;
       NORMAL=head_frame*local_normal;
    }
 }
 // Double-sided ribbon faces have different winding, but both sides
 // inherit their root's skin normal after skeletal deformation.
 follicle_view=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
 brushed=0.;
 if(brush.w+trail_a.w+trail_b.w>.0001){
    // Body UVs store the undeformed root. Ear UVs and tail UVs use
    // their own rest spaces; the hand never projects through the cat.
    vec3 p=vec3(UV2.x,COLOR.g*2.-.4,UV2.y);
    if(COLOR.r<.1)p.y=1.244+(.554-UV.y)/1.548;
    if(COLOR.r>.4 && COLOR.r<.6)p+=vec3(0.,1.244,.817);
    float small=max(smoothstep(.72,.92,p.z),smoothstep(.59,.71,COLOR.r));
    float radius=mix(24.,73.,small);
    float spot=stroke_weight(p,brush,radius);
    float previous=max(stroke_weight(p,trail_a,radius),stroke_weight(p,trail_b,radius));
    float safe=1.-smoothstep(.936,1.006,p.z)*smoothstep(.95,1.15,p.y);
    safe*=smoothstep(.076,.19,p.y);
    brushed=max(spot,previous*.72)*safe;
    vec3 slide=mix(comb.xyz,head_frame*comb.xyz,smoothstep(.67,.925,p.z));
    vec3 tangent=slide-NORMAL*dot(NORMAL,slide);
    float tip=strand && (VERTEX_ID%3==2) ? 1. : 0.;
    VERTEX-=NORMAL*(spot*safe*.013+tip*brushed*(.006-.012*comb.w));
    VERTEX+=tangent*brushed*(.003+.019*tip);
    NORMAL=normalize(NORMAL+brushed*tangent*.25);
    follicle_view=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
 }
 // Keep short ground-facing fibres on the plantar side of the paw.
 if(strand && COLOR.r<.01 && COLOR.g<.245){
    float h=1.244+(.554-UV.y)/1.548;
    VERTEX.y+=(style==6?.018:.011)*(1.-smoothstep(.003,.023,h));
 }
 if(COLOR.r<.01 && COLOR.g<.275){
    float weight=UV2.x>0.?flex_toes.y:flex_toes.x;
    float pad=pawpad(UV2.x,COLOR.g*2.-.4,UV2.y);
    VERTEX+=NORMAL*pad*(.0034+.0011*weight);
    if(UV2.y>.57){
        VERTEX+=NORMAL*weight*smoothstep(.57,.671,UV2.y)*.0052;
    }
 }
 if(COLOR.r<.1 && UV2.y>.926 && COLOR.a>.66){
    vec2 r=vec2(abs(UV.x-.5)-.173,UV.y-.551);
    float across=r.y+.27*r.x+2.95*r.x*r.x-.012;
    float support=1.-smoothstep(.68,1.41,length(vec2(r.x/.074,across/.06)));
    float fold=1.-smoothstep(.002,.013,abs(across));
    float lid_room=cat_face_contact(vec3(UV2.x,(.554-UV.y)/1.548,UV2.y-.817));
    float lid_ridge=exp(-pow(abs(across+.012)*81.,2.));
    float lower_rim=exp(-pow(abs(across-.014)*74.,2.));
    VERTEX+=NORMAL*(eyelid*support*(.0083+.0046*lid_ridge+.0027*lower_rim-.0026*fold)*mix(.45,1.,lid_room));
    float x=UV2.x;
    float y=(.554-UV.y)/1.548;
    float gap=y+.196-.163*abs(x)-.006*smoothstep(.0,.061,abs(x));
    float lower=(1.-smoothstep(-.011,.013,gap))*smoothstep(.950,1.016,UV2.y)*(1.-smoothstep(.090,.184,abs(x)));
    VERTEX+=head_frame*vec3(0.,-.069*jaw,-.015*jaw)*lower;
    float mouth=(1.-smoothstep(.003,.014,abs(gap)))*(1.-smoothstep(.072,.113,abs(x)));
    VERTEX-=NORMAL*mouth*jaw*.013;
    if(snarl>.001){
       float w=(1.-smoothstep(.038,.154,abs(x)));
       float low=1.-smoothstep(-.017,.014,gap);
       float hinge=w*smoothstep(.913,1.024,UV2.y)*snarl;
       float lower_lip=smoothstep(-.073,-.019,gap);
       float cheek_lift=smoothstep(.05,.112,abs(x))*(1.-smoothstep(.12,.225,abs(x)));
       float snout=exp(-pow(abs(gap-.023)*18.,2.));
       float press=exp(-pow(abs(y-.046)*26.,2.))*smoothstep(.012,.058,abs(x));
       VERTEX+=head_frame*vec3(.012*sign(x)*snout*hinge,
           (.036*snout-(.081+.060*lower_lip)*low-.014*press)*hinge-.014*cheek_lift*snout*snarl,
           (.004*snout-.014*low-.058*(1.-smoothstep(.003,.023,abs(gap))))*hinge);
    }
 }
}
void fragment(){
 float layer=round(COLOR.r*4.);
 float x=UV2.x;float y=COLOR.g*2.-.4;float z=UV2.y;
 vec2 uv=UV;
 float ax=abs(x);
 float footprint=max(length(dFdx(UV)),length(dFdy(UV)))/1.548;
 vec3 c;
 float white=0.;
 float detail=0.;
 float nose=0.;
 float pad=0.;
 float lip=0.;
 float eye=0.;
 float closed_crease=0.;
 float lid_light=1.;
 float plain=0.;
 float spot=0.;
 vec3 body_color=vec3(0.);
 float body_white=0.;
 float body_spot=0.;
 float body_var=1.;
 if(layer==0.){
    y=1.244+(.554-UV.y)/1.548;
    vec2 leg=vec2(.27+ax*.9+z*.34,.26+(.68-y)*1.1);
    vec2 tu=vec2(.5+x*1.35+.46*z, .52-y*.67+.25*z);
    if(style==8)tu=mirrored_fur(tu);
    vec3 tuft=texture(coat_map,tu).rgb;
    detail=clamp((fur_sample(tuft)+.029)/(fur_sample(textureLod(coat_map,tu,3.25).rgb)+.029),.45,1.7);
    pad=pawpad(x,y,z);
    c=texture(coat_map,vec2(clamp(((.8-z)/1.66),.012,.991)+.44*max(y-1.19,0.)+x*.11,clamp(((1.276-y)/.803),.043,.981)+.45*max(y-1.19,0.)+ax*.28)).rgb;
    c=mix(c,texture(coat_map,vec2(.54+x*1.23,.33+(1.28-y)*.78+.63*z)).rgb,smoothstep(1.201,1.37,y));
    vec3 lc=texture(coat_map,leg).rgb*(.62+.38*smoothstep(-.6,.3,sin(y*35.+sin(z*21.)+.8)));
    c=mix(lc,c,smoothstep(.47,.75,y));
    c=mix(c,vec3(.372,.227,.113)+.31*texture(coat_map,vec2(.54+x*1.2,.62-z*.4)).rgb,(1.-smoothstep(.08,.183,ax))*(1.-smoothstep(.631,.856,y)));
    c=mix(c,vec3(.59,.49,.374),.54*(1.-smoothstep(.09,.24,y)));
    float bib=smoothstep(.505,.766,z+.53*(.19-ax)+.021*sin(x*33.+y*17.))*(1.-smoothstep(1.057,1.304,y));
    float collar=.72+.11*sin((y+.41*abs(x)+.018*sin(21.*x))*48.)+.17*detail;
    c=mix(c,vec3(.65,.546,.441)*collar*(.847+.16*detail),.676*bib);
    c*=mix(.74+.26*detail,1.,smoothstep(.22,.83,y));
    white=max(1.-smoothstep(.18,.23,y+.04*sin(x*23.)),smoothstep(.33,.52,z+.2*(.8-y)+.095*sin(x*15.)));
    white=max(white,1.-smoothstep(.61,.79, y+.12*sin(z*7.)));
    white=white*(.14+.86*smoothstep(.13,.19,ax)+.86*smoothstep(.49,.66,z));
    white=max(white,1.-smoothstep(.134,.216,y));
    white=clamp(white,0.,1.);
    white=mix(white,1.,smoothstep(.62,.73,z+.65*(.23-ax)));
    if(style==2)white*=1.-smoothstep(.065,.105,.144-length(vec2(.224-x,.714-y)))*smoothstep(-.11,.43,z);
    spot=smoothstep(-.024,.024,sin(z*6.2+1.63*x+.45*cos(y*9.))+.65*x);
 
    body_color=c;
    body_white=white;body_spot=spot;body_var=detail;
    if(COLOR.a>.001){
        layer=1.;z-=.817;y-=1.244;
    }
 }
 if(layer==1.0 || layer==2.0){
    vec2 q=uv;
    vec2 e=vec2(abs(q.x-.5)-.173,q.y-.551);
    float edging=length(vec2(e.x/.076,(e.y+e.x*.42)/.057));
    if (layer==1.0){
        q.y=clamp(q.y,.21,.93);q.x=clamp(q.x,.075,.925);
        eye=smoothstep(.072,.131,z)*(1.-smoothstep(1.00,1.69,edging));
    }
    if(style==8)q=portrait_uv(q);
    vec3 f=texture(face_map,q).rgb;
    vec3 g=texture(coat_map,vec2(x*1.21+.52+.33*z,.36-y-.33*z)).rgb;
    detail=clamp((fur_sample(f)+.02)/(.018+fur_sample(textureLod(face_map,q,3.2).rgb)),.42,1.89);
    if(layer==1.0) {
        float mixface=smoothstep(-.08,.114,z+.011*fleck(uv));
        mixface*=1.-smoothstep(.84,.92,uv.y)*smoothstep(.08,.18,ax);
        mixface*=smoothstep(.187,.227,uv.y);
        c=mix(g*.79,f,mixface);
        float seam=e.y-.012+e.x*.27+e.x*e.x*2.95;
        vec2 lid_uv=vec2(q.x+.025,.425-.4*e.x+.59*seam);
        if(style==8)lid_uv=vec2(q.x,.238-.27*e.x+.68*seam);
        vec3 lid_color=texture(face_map,lid_uv).rgb*vec3(1.07,.92,.78);
        lid_color=mix(lid_color,f,.15*smoothstep(1.17,1.51,edging));
        float cover=smoothstep(.025,.43,eyelid);
        c=mix(c,lid_color,cover*eye);
        // A velvet edge over the lower lid, narrowing to a damp inner
        // corner. Shade it after the coat pigment, including white patches.
        float contour=seam+.00052*fleck(uv)+.00017*sin(283.*e.x);
        float taper=1.-smoothstep(.52,1.08,edging);
        float width=.00095+.00224*taper;
        float feather=clamp(footprint*1.19,.0016,.0046);
        float seal=smoothstep(.72,.988,eyelid)*(1.-.956*snarl)*smoothstep(.086,.168,z);
        closed_crease=seal*(1.-smoothstep(.61*width,width+feather,abs(contour)))*
            (1.-smoothstep(.722,1.106,edging));
        float shadow=exp(-pow(abs(contour+.001)*95.,2.));
        float upper=exp(-pow(abs(contour+.018)*72.,2.));
        float lower=exp(-pow(abs(contour-.010)*109.,2.));
        float brow=exp(-pow(abs(contour+.045)*69.,2.));
        lid_light=1.+eye*cover*((-.417*shadow+.093*upper+.107*lower-.122*brow)*seal
               -.084*(1.-smoothstep(.013,.046,abs(seam))));
        float nose_dist=length(vec2(x/.044,(y+.118)/.030));
        nose=(1.-smoothstep(.78,1.13,nose_dist))*smoothstep(.234,.266,z);
        plain=(1.-smoothstep(.79,1.10,nose_dist))*smoothstep(.246,.279,z);
        if(style>3 && style!=8)c*=mix(vec3(1.),vec3(.174,.218,.231),plain);
        plain=max(plain,(1.-smoothstep(.9,1.15,edging))*step(.135,z)*(1.-eyelid));
        spot=smoothstep(-.006,.008,x+.034*sin(y*26.)-.003+.007*fleck(uv));
        white=1.-smoothstep(.0,.019,ax-.026+.468*y+.013*sin(y*43.+x*7.)+.018+.006*fleck(uv));
        white=max(white,1.-smoothstep(-.16,-.11,y+.07*ax+.03*sin(16.*x)));
        if(style==2){
            float isle=length(vec2((x+.154)/.094,(y+.133)/.046));
            white*=smoothstep(.78,1.,isle+.088*fleck(uv));
            spot=max(spot,(1.-smoothstep(.9,1.2,isle)));
            white=max(white,1.-smoothstep(.008,.021,abs(x+.007)+y*.79-.019+.003*fleck(uv)));
        }
    } else if(layer==2.0){
        #include "res://actors/ear07.gdshaderinc"
    }
 } else if(layer==3.0) {
    c=texture(coat_map,uv).rgb;
    detail=clamp((fur_sample(c)+.027)/(fur_sample(textureLod(coat_map,uv,3.1).rgb)+.027),.43,1.83);
    float ring=smoothstep(-.36,.34,cos(z*39.+.33*sin(y*75.)));
    c=mix(c,vec3(.027,.018,.013),.59*ring+.21);
    c*=.25+.75*smoothstep(-2.,-1.88,z);
    spot=smoothstep(-1.43,-1.38,z);
 }
 if(layer==1.){
    // Soft, shared overlap: the same skin samples drive colour, occlusion and fibre flow.
    float m=clamp(COLOR.a+.13*fleck(vec2(x,z))*(1.-abs(COLOR.a*2.-1.)),0.,1.);
    m*=smoothstep(-.31,-.092,z);
    m*=1.-.82*smoothstep(.098,.26,ax)*(1.-smoothstep(-.104,.009,z));
    c=mix(body_color,c,m);
    float throat=smoothstep(-.28,-.20,y)*(1.-smoothstep(-.16,-.074,y))*smoothstep(-.084,.139,z);
    c*=1.-throat*.24;
    detail=mix(body_var,detail,m);
    white=mix(body_white,white,m);
    spot=mix(body_spot,spot,m);
 }
 float val=dot(c,vec3(.299,.587,.114));
 detail=clamp(detail,.5,1.7);
 vec3 ginger=vec3(.91,.396,.106)*pow(clamp(val*2.86,.005,1.),.64)+vec3(.20,.35,.37)*smoothstep(.24,.88,val);
 vec3 milk=vec3(.817,.765,.664)*(.63+.39*pow(val,.29))*(.74+.26*detail);
 vec3 black=vec3(.020,.018,.017)*(.74+.31*val)*(.48+.54*detail);
 vec3 mixcol=c;
 if(style==1){mixcol=mix(ginger,milk*.97,white*.57); }
 if(style==2){mixcol=mix(mix(black,ginger,spot),milk,white);}
 if(style==3){mixcol=mix(black,milk,white);}
 if(style==4){mixcol=vec3( .184,.206,.237)*(.87+.20*val)*(.71+.29*detail);}
 if(style==5){mixcol=black*1.26;}
 if(style==6){
    // The source mesh supplies a flank albedo. Preserve the animated eyes.
    vec3 pigment=pow(max(donor.rgb,vec3(.001)),vec3(2.2))*vec3(.91,.794,.68);
    pigment=pow(pigment,vec3(1.32))*1.053;
    vec3 honey=c*vec3(1.35,.965,.635);
    if(layer==1.0)honey=mix(honey,c,smoothstep(.114,.229,z)*.73);
    float relief=.66+.28*detail+.12*min(1.,2.8*val);
    mixcol=mix(honey,pigment*relief*vec3(1.12,1.14,1.13),smoothstep(.032,.988,donor.a)*.948);
    // The uncurled Mint tail is part of the main shell. Use distance down
    // the resting tail to keep its bands stable through all twelve bends.
    if(layer==0. && z<-.905){
        float end=-z;
        float phase=35.8*end+.48*sin(14.*end)+.32*sin(28.*x+17.*y)+.18*fleck(UV2);
        float dark=smoothstep(-.57,.65,cos(phase));
        dark=max(dark,smoothstep(1.933,2.014,end));
        vec3 ring=mix(vec3(.415,.178,.059),vec3(.055,.020,.007),dark);
        mixcol=mix(mixcol,ring*(.63+.37*detail),smoothstep(.922,1.12,end)*.973);
    }
    // Carry the light chest under the jaw and add broken throat bars.
    float v=1.244+(.554-uv.y)/1.548;
    float bib=smoothstep(.56,.78,UV2.y)*(1.-smoothstep(.94,1.122,v))*(1.-smoothstep(.045,.212,ax));
    float bar=smoothstep(.17,.94,cos(65.*v-14.*ax+.24*fleck(UV2)))*smoothstep(.045,.15,ax);
    mixcol=mix(mixcol,vec3(.55,.365,.207)*(.64+.36*detail),.41*bib);
    mixcol*=1.-.27*bar*bib;
 }
 if(style==8){
    // Buff tabby. The original markings live on the actual facial UVs.
    // Flank bars follow the rib cage; the throat is softly lighter.
    float sy=1.244+(.554-uv.y)/1.548;
    float sz=UV2.y;
    float v=clamp(val*1.9,0.,1.);
    vec2 flank=mirrored_fur(vec2(.29-.823*sz+.19*ax,1.23-.79*sy-.16*sz+.12*x));
    float grain=fur_sample(texture(coat_map,flank).rgb);
    float cluster=fur_sample(textureLod(coat_map,flank,3.6).rgb);
    float tuft=clamp((grain+.035)/(cluster+.035),.51,1.61);
    float offset=sin(14.*sz-4.8*sy+.83*sin(19.*sy+2.56*x));
    float stripe=.5+.5*cos(33.*sz+3.2*sy+2.7*sin(7.8*sy+3.4*sz)+.39*fleck(uv)+.86*sin(21.*sz-10.*sy)+.41*offset);
    float marking=smoothstep(.46,.94,stripe)*smoothstep(.4,.72,sy)*(.7+.25*offset+.14*sin(sy*23.+5.*x));
    float saddle=smoothstep(.65,1.24,sy+.096*ax)*smoothstep(-.55,.27,-sz);
    vec3 golden=mix(vec3(.435,.221,.094),vec3(.805,.555,.297),.26+.55*v+.16*smoothstep(.021,.319,cluster));
    golden*=(.75+.25*detail)*(.62+.38*tuft)*(1.-.251*marking-.145*saddle);
    vec3 pale=vec3(.818,.691,.507)*(.56+.19*v+.14*detail+.15*tuft);
    float pale_zone=max((1.-smoothstep(.50,.716,sy))*(1.-smoothstep(.085,.214,ax)),smoothstep(.509,.803,sz+.184*(.2-ax))*(1.-smoothstep(.94,1.23,sy)));
    float armpit=smoothstep(.183,.417,sz)*(1.-smoothstep(.536,.768,sy))*smoothstep(.342,.541,sy);
    golden=mix(golden,pale,.67*pale_zone);
    golden*=1.-.11*armpit*(1.-smoothstep(.051,.133,ax));
    // Broken necklaces and lower-contrast tabby bracelets. Keep the
    // pale centre of the bib and blend the marks into the follicle grain.
    float chest=smoothstep(.405,.62,sz)*smoothstep(.50,.82,sy)*(1.-smoothstep(1.,1.14,sy));
    float wave=51.*(sy-.29*ax+.013*sin(18.*x+4.*sz))+.21*fleck(uv);
    float bars=smoothstep(.24,.957,sin(wave));
    float front=smoothstep(.108,.26,sz)*(1.-smoothstep(.52,.756,sy))*smoothstep(.072,.26,sy);
    float bracelet=smoothstep(.28,.918,sin(49.*sy+.72*cos(21.*sz+9.*x)+.31*fleck(uv)));
    golden*=1.-.241*front*bracelet-.177*bars*chest*(.22+.78*smoothstep(.016,.096,ax));
    if(layer==3.){
       float bands=cos(39.*sz+.54*sin(sz*12.)+.57*sin(y*39.)+.39*fleck(uv));
       vec3 pale_tail=vec3(.708,.389,.164);
       golden=mix(vec3(.284,.117,.043),pale_tail,smoothstep(-.71,.63,bands));
       golden=mix(golden,vec3(.159,.069,.026),smoothstep(1.897,2.039,-sz)*.77);
       golden*=(.46+.28*detail+.25*tuft);
    }
    
    if(layer==1.0){
       vec2 projected=portrait_uv(uv);
       vec3 texel=texture(face_map,projected).rgb;
       float shore=(1.-smoothstep(.216,.269,ax))*smoothstep(.077,.153,projected.y);
       // Stop the photographed whisker ends before they stretch down the
       // underjaw. Dynamic filaments continue from the actual muzzle pads.
       float ruff=(1.-smoothstep(.098,.218,z))*(1.-smoothstep(-.162,-.066,y))*smoothstep(.074,.161,ax);
       ruff*=smoothstep(.07,.81,COLOR.a)*smoothstep(-.185,-.01,z);
       shore*=1.-.94*ruff;
       golden=mix(golden,pale,.36*ruff);
       float under=smoothstep(.934,.998,sy);
       vec2 hairs=mirrored_fur(vec2(.5+x*1.42,.34-sy*.98+sz*.66));
       vec3 hair=texture(coat_map,hairs).rgb;
       float micro=clamp((.029+fur_sample(hair))/(.029+fur_sample(textureLod(coat_map,hairs,3.).rgb)),.69,1.42);
       float light=1.11*(.68+.32*micro);
       texel*=light;
       float cover=smoothstep(.04,.34,eyelid);
       texel=mix(texel,c*1.11,eye*cover);
       mixcol=mix(golden,texel,under*shore*smoothstep(-.085,.035,z));
       mixcol*=1.-.21*snarl*smoothstep(.01,.045,y)*(1.-smoothstep(.05,.1,y))*smoothstep(.07,.19,z);
    }else if(layer==2.){
       mixcol=c;
    }
    else mixcol=golden;
    if(layer==1.)plain=0.;
 }
 c=mix(mixcol,c,plain);
 if(eye>.002){
    vec3 lid_rim=mix(vec3(.026,.014,.009),c*.136,.24);
    c=mix(c*lid_light,lid_rim,.762*closed_crease);
 }
 if(layer==1.0 && z>.19){
    float crease=abs(y+.19-.195*ax);
    float lips=(1.-smoothstep(.0,.01,crease))*(1.-smoothstep(.03,.099,ax));
    lips=max(lips,(1.-smoothstep(.0,.005,ax))*(1.-smoothstep(.016,.032,abs(y+.167))));
    float gap=y+.196-.163*ax-.006*smoothstep(.0,.061,ax);
    if(snarl>.008 && ax<.145){
       // The deformed skin closes the back of the oral cavity. Use the
       // supplied soft-tissue colours only in the recess, behind the solid
       // canines, tongue and rolling edge of the lower lip.
       float down=1.-smoothstep(-.015,.011,gap);
       float opening=smoothstep(.057,.401,snarl);
       float side=1.-smoothstep(.078,.121,ax+.015*down);
       float w=(1.-smoothstep(.011,.019,abs(gap)))*side*opening;
       float socket=exp(-pow(abs(ax-.054)*77.,2.));
       float rim=smoothstep(.007,.016,gap);
       float lower=1.-smoothstep(-.017,-.008,gap);
       float cheek=smoothstep(.043,.104,ax);
       // The corners are turned toward the light. The floor under the
       // tongue remains warmer than the roof behind the canines.
       vec3 gum=mix(vec3(.083,.013,.014),vec3(.217,.066,.047),cheek);
       gum=mix(gum,vec3(.194,.048,.043),rim*(.68+.26*socket));
       gum=mix(gum,vec3(.39,.126,.105),lower*(.92-.41*cheek));
       gum*=1.-.27*socket*smoothstep(.002,.009,gap);
       float ridge=exp(-pow(abs(ax-.073+.016*down)*142.,2.));
       float fold=exp(-pow(abs(ax-.064+.016*down)*94.,2.));
       gum+=vec3(.086,.043,.038)*ridge*smoothstep(.17,.72,down);
       gum*=1.-.23*fold;
       gum*=1.+.22*cos(26.*x)*smoothstep(.21,.67,down);
       float palate=(1.-smoothstep(.026,.059,ax))*(1.-smoothstep(.09,.44,down));
       float relief=.76+.24*cos(37.*down+13.*ax);
       gum+=vec3(.064,.017,.012)*relief*palate;
       vec2 lining=vec2((ax-.071-.021*down)/.014,(down-.666)/.22);
       gum+=vec3(.125,.057,.052)*exp(-dot(lining,lining));
       if(style==8){
          float extent=mix(234.,458.,smoothstep(.55,.79,down));
          vec2 sample_point=vec2(240.+clamp(x,-.106,.106)*extent,247.+down*80.)/vec2(578.,815.);
          vec3 wet=textureLod(hiss_map,sample_point,.53).rgb;
          wet=clamp(wet,vec3(.027,.004,.004),vec3(.418,.093,.101));
          gum=mix(gum,wet,.26);
       }
       if(strand && w>.61)discard;
       c=mix(c,gum,w);
    }
    float side_lip=1.-smoothstep(.040,.096,ax);
    lip=(1.-smoothstep(.001,.005+jaw*.004,abs(gap)))*side_lip;
    float crease_ao=(1.-smoothstep(.002,.012,abs(gap)))*side_lip;
    c*=1.-.27*lips;
    float open_region=smoothstep(.04,.35,jaw)*(1.-smoothstep(.004,.012,abs(gap)))*side_lip;
    c=mix(c,vec3(.027,.004,.004),max(open_region,lip*(.12+.88*jaw)));
    c*=1.-(.09+.46*jaw)*crease_ao;
    float mouth_guard=smoothstep(-.184,-.159,y)*(1.-smoothstep(-.114,-.085,y));
    if(ax<.159 && mouth_guard>.0 && z>.217){
       c*=1.-follicles(ax,y,sign(x),footprint)*mouth_guard*smoothstep(.216,.25,z)*(1.-snarl*.75);
       float channel=exp(-abs(x)*315.)*smoothstep(-.186,-.168,y)*(1.-smoothstep(-.142,-.122,y));
       c*=1.-.38*channel;
    }
    if(nose>.03){
        float pit=noise2(uv*859.);
        float bridge=smoothstep(-.15,-.105,y);
        float leather=(1.-smoothstep(.011+.024*bridge,.022+.024*bridge,ax))*nose;
        float hollow=length(vec2((ax-.026)/.011,(y+.122-.31*(ax-.026))/.0058));
        float pore=(1.-smoothstep(.0006,.0028,footprint))*(pit-.5);
        c*=1.+leather*pore*.27;
        c*=1.-.69*leather*(1.-smoothstep(.51,1.16,hollow));
        c*=1.+.076*leather*exp(-pow(abs(hollow-1.29)*4.,2.));
        nose=leather;
    }
 }
 if(strand && pad>.18){discard;}
 if (strand){
    NORMAL=normalize(follicle_view);
    c*=.851+COLOR.b*.288;
 }
 if(pad>.0){
    vec3 pad_col=vec3(.18,.082,.071);
    if(style==1 || style==3 || style==2) pad_col=vec3(.556,.252,.207);
    if(style==8)pad_col=vec3(.48,.213,.152);
    if(style>3 && style!=8)pad_col=vec3(.084,.05,.049);
    c=mix(c,pad_col*(.88+.18*noise2(UV2*710.)),pad);
 }
 // Burial, directional sheen and compressed fibres share the same skin
 // coordinates as the animated body. The eyes, wet nose and pads stay clear.
 float velvet=clamp(1.-max(max(nose,eye),pad),0.,1.);
 float grazing=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),2.5);
 float tip=strand ? smoothstep(.48,.88,COLOR.b) : 0.;
 float band=COLOR.r<.1 ? smoothstep(.06,.34,1.244+(.554-uv.y)/1.548) : 1.;
 c*=1.+velvet*(.067*tip-.058*(float(strand)-tip)-brushed*(.102-.04*grazing));
 c*=mix(.82,1.,band+.0);
 ALBEDO=max(c,vec3(.001));
 ROUGHNESS=mix(.878-.15*brushed,.308,min(1.,nose*(nose_wet+.27)+.63*pad));
 SPECULAR=.151+.295*nose+.117*pad+.055*tip;
 RIM=(style==5?.208:.049)+.058*tip*velvet;
 RIM_TINT=.86;
 BACKLIGHT=c*(.075+.087*velvet*grazing);
 if(style==5 || style==3){EMISSION=vec3(.063,.071,.084)*pow(1.-max(.0,dot(VIEW,NORMAL)),3.5)*(1.-white*float(style==3));}
}
