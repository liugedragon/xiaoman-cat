shader_type spatial;
render_mode depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;
// A shallow corneal dome sits in the socket. The two eyelids have different
// arcs and slide against the dome while the iris moves underneath.
uniform sampler2D face:source_color,repeat_disable;
uniform float side=1.;
uniform int coat_id=0;
uniform float lid=0.;
uniform float snarl=0.;
uniform vec2 gaze;
uniform float pupil=1.;
uniform float iris_light=1.;
uniform float iris_activity=0.;
varying vec3 loc;
varying vec3 eye_view;

void vertex(){
    loc=VERTEX;
    // The original sphere stood well proud of the cheek in profile.
    float flatten=coat_id==8?.612:.795;
    VERTEX.z=VERTEX.z*flatten+(coat_id==8?.179:.075);
    NORMAL=normalize(vec3(NORMAL.xy,NORMAL.z/flatten));
    eye_view=normalize((inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz);
}

float hash(float s){
    vec3 p=fract(vec3(s,s,s)*vec3(.1031,.11369,.13787));
    p+=dot(p,p.yzx+19.19);
    return fract((p.x+p.y)*p.z);
}
float value(float s){
    float k=floor(s);
    return mix(hash(k),hash(k+1.),smoothstep(0.,1.,fract(s)));
}

// Height of the lid seam and the open aperture. x increases towards the ear.
vec3 eyelids(float x,float blink,float hiss,float tom){
    float rr=min(1.,x*x);
    float extent=max(.0,1.-rr);
    float close_line=.313*x+.192*rr-.169;
    float relaxed=.173*x-.024*rr+.039*tom*x;
    float line=mix(relaxed,close_line,blink);
    line+=hiss*(.081*x-.161*rr+.026);
    float reach=(1.-blink)*(1.-.057*tom);
    float top=reach*pow(extent,.659)*(.95+.051*x-.076*tom);
    float base=reach*pow(extent,.619)*(1.016-.058*tom-.026*x);
    // The medial corner narrows first. The lower lid rises in a hiss.
    float taper=1.-.215*smoothstep(.54,1.,-x);
    top*=taper*(1.+hiss*(.145+.205*x));
    base*=taper*(1.-hiss*.18);
    return vec3(line,top,base);
}

void fragment(){
    float tom=coat_id==8?1.:0.;
    float hiss=smoothstep(.1,.96,snarl);
    float blink=clamp(lid,0.,1.);
    float soft_close=smoothstep(.028,.972,blink);
    blink=mix(blink,soft_close,(1.-hiss)*mix(.32,.58,smoothstep(.31,.92,blink)));
    float width=(.965-.067*tom)*(1.-.139*smoothstep(.65,1.,blink));
    vec2 p=loc.xy;
    float x=(p.x*side+.113*loc.z)/width;
    x*=1.+(.121*tom+.268*hiss)*smoothstep(.02,.799,x);
    vec3 edges=eyelids(x,blink,hiss,tom);
    float upper=edges.x+edges.y-p.y;
    float lower=p.y-edges.x+edges.z;
    float edge=min(upper,lower);
    if(loc.z<.012 || edge<-.044 || abs(x)>=1. || blink>.999)discard;
    float h=p.y-edges.x;
    // Match the skew of the socket, then allow a small parallax under
    // the cornea. Keep the limbal ring independent of pupil dilation.
    vec2 fixation=vec2(-side*(.176+.068*tom),.014+.043*tom)+gaze*vec2(.687,.634);
    fixation.y-=.175*hiss;
    vec2 q=(p-fixation+.041*eye_view.xy*(1.-loc.z))*vec2(1.,.825);
    float r=length(q);
    float angle=atan(q.y,q.x);
    float aperture=smoothstep(-.09,1.05,clamp((pupil-1.02)/.92+.116*iris_activity,0.,1.));
    float px=mix(.177,.608,aperture);
    float py=mix(.553,.677,aperture);
    if(coat_id==8){
        px=.552+.105*aperture;
        py=.59+.092*aperture;
    }
    px*=1.-.061*hiss;
    vec2 pupil_coord=q/vec2(px,py);
    float pupil_r=length(pupil_coord)+.105*(1.-tom)*(1.-aperture)*abs(pupil_coord.y*pupil_coord.x);
    float iris=smoothstep(.913,1.104,pupil_r);
    float limbus=smoothstep(.688,.932,r);
    float fibres=value(43.*angle+.78*value(14.*r+angle)+1.18*value(7.*r+14.*angle));
    float lines=value(105.*angle+2.6*r+1.28*value(9.*r+4.*angle));
    float flecks=value(r*43.+1.7*angle);
    vec2 cell=vec2(.67,.548)+vec2(.021+.02*r,.033)*vec2(cos(angle),sin(angle));
    float motes=texture(face,cell).g;
    float grain=.602+.389*fibres+.202*lines+.139*flecks+.23*motes;
    float transition=smoothstep(.02,.48,(1.-1./max(1.,pupil_r))*r);
    vec3 inner=vec3(.281,.352,.145);
    vec3 outer=vec3(.664,.518,.304);
    if(coat_id==1 || coat_id==4){
        inner=vec3(.454,.284,.085); outer=vec3(.75,.475,.124);
    }
    if(coat_id==2 || coat_id==3 || coat_id==6){
        inner=vec3(.163,.292,.167); outer=vec3(.49,.552,.264);
    }
    if(coat_id==8){
        inner=vec3(.207,.16,.071); outer=vec3(.391,.307,.171);
    }
    if(coat_id==5){
        inner=vec3(.40,.36,.055);outer=vec3(.71,.542,.141);
    }
    float pupil_edge=mix(.65,1.,smoothstep(.95,1.145,pupil_r));
    vec3 pigment=mix(inner,outer,transition)*grain*pupil_edge;
    pigment*=1.-.781*limbus;
    pigment*=.95-.31*smoothstep(-.31,.71,h);
    // Cast shadow from the brow; retain warm iris detail on the lower rim.
    pigment*=mix(.41,1.06,smoothstep(0.,.56,upper));
    vec3 dark=mix(vec3(.009,.011,.012),vec3(.021,.014,.008),tom);
    vec3 color=mix(dark,pigment,iris);
    float rim=1.-smoothstep(.0,.208,edge);
    color=mix(color,mix(dark,inner,.139),.82*rim);
    float upper_shadow=smoothstep(.0,.35,upper);
    color*=mix(.65,1.,upper_shadow);
    // The inner and outer corners stay in shadow even where the eye meets the cheek.
    float corner=smoothstep(.38,.93,abs(x-.04));
    color=mix(color,mix(dark,inner,.111),corner*.83);
    float tear=exp(-pow(abs(lower-.043)*37.,2.))*(1.-smoothstep(.48,.94,abs(x)));
    // Keep the window catchlight inside the aperture as the cheek rises.
    // A shorter secondary reflection follows the warm lamp at dusk.
    float gx=-.217-.204*side+.245*eye_view.x;
    vec3 g_edges=eyelids((gx*side+.061)/width,blink,hiss,tom);
    float gy=g_edges.x+g_edges.y*clamp(.356+.166*eye_view.y,.14,.675);
    vec2 glint=p-vec2(gx,gy);
    vec2 g=glint*mat2(vec2(.994,.105),vec2(-.105,.994));
    float window=1.-smoothstep(.028,.087,length(g*vec2(.937,1.125)));
    float pane=1.-smoothstep(.035,.117,max(.721*abs(g.x),1.19*abs(g.y)));
    window=mix(pane,window,.864);
    float glow=exp(-dot(glint,glint)*27.);
    float spot=1.-smoothstep(.017,.043,length(g+vec2(.122,.061)));
    vec3 hue=mix(vec3(1.,.762,.533),vec3(.911,.967,1.),iris_light);
    float gleam=(window*.885+glow*.061+spot*.121)*(.708-.316*side*tom);
    gleam*=mix(.43,1.,iris_light)*smoothstep(.012,.106,edge)*smoothstep(.028,.231,1.-blink);
    float feather=(1.-smoothstep(.691,.941,x))*(1.-smoothstep(.792,1.,-x));
    ALPHA=smoothstep(-.04,.092,edge)*smoothstep(.016,.248,loc.z)*feather;
    ALBEDO=color;
    ROUGHNESS=.277;
    SPECULAR=.067;
    EMISSION=gleam*hue+vec3(.082,.066,.051)*tear+color*.083;
}
