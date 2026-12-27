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
    float flatten=coat_id==8?.584:.722;
    VERTEX.z=VERTEX.z*flatten+(coat_id==8?.189:.096);
    // The overlying folded edge swells as it crosses the cornea. Match its
    // outer profile so it covers the eye along an arc, not a hard vertical cut.
    float fold=smoothstep(.12,.42,lid)*(1.-smoothstep(.71,.964,lid));
    float temple=smoothstep(.099,.531,VERTEX.x*side);
    VERTEX.z+=(.066+.168*temple)*fold*smoothstep(.26,.788,loc.z);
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
    // Express the skin's quadratic crease in the corneal tangent frame.
    // The upper lid does most of the travelling during a quick blink.
    float close_line=.322*x+.279*rr-.181;
    float relaxed=(.167+.116*tom)*x-.026*rr;
    float line=mix(relaxed,close_line,blink);
    line+=hiss*(.075*x-.156*rr+.027);
    float reach=(1.-blink)*(1.-.054*tom);
    float top=reach*pow(extent,.712)*(.889+.027*x-.086*tom);
    float base=reach*pow(extent,.637)*(.962-.027*tom-.067*x);
    // The medial corner narrows first. The lower lid rises in a hiss.
    float taper=1.-.292*smoothstep(.49,1.,-x);
    top*=taper*(1.+hiss*(.145+.205*x));
    base*=taper*(1.-hiss*.18);
    top*=1.-.19*smoothstep(.37,1.,x);
    base*=1.-.115*smoothstep(.43,1.,x);
    return vec3(line,top,base);
}

void fragment(){
    float tom=coat_id==8?1.:0.;
    float hiss=smoothstep(.1,.96,snarl);
    float blink=clamp(lid,0.,1.);
    float soft_close=smoothstep(.028,.972,blink);
    blink=mix(blink,soft_close,(1.-hiss)*mix(.32,.58,smoothstep(.31,.92,blink)));
    float width=(.968-.054*tom)*(1.-.146*smoothstep(.65,1.,blink));
    vec2 p=loc.xy;
    float x=(p.x*side+.113*loc.z)/width;
    x*=1.+(.095*tom+.203*hiss+.16*blink)*smoothstep(.01,.839,x);
    vec3 edges=eyelids(x,blink,hiss,tom);
    float upper=edges.x+edges.y-p.y;
    float lower=p.y-edges.x+edges.z;
    float edge=min(upper,lower)-.065*smoothstep(.57,.91,x)*(hiss+.57*blink);
    if(loc.z<.012 || edge<-.086 || abs(x)>=1. || blink>.998)discard;
    float h=p.y-edges.x;
    // Match the skew of the socket, then allow a small parallax under
    // the cornea. Keep the limbal ring independent of pupil dilation.
    vec2 fixation=vec2(-side*(.163+.054*tom),.031+.096*tom)+gaze*vec2(.857,.792);
    fixation.y-=.181*hiss;
    vec2 q=(p-fixation+.056*eye_view.xy*(1.-loc.z))*vec2(1.,.832);
    float r=length(q);
    float angle=atan(q.y,q.x);
    float aperture=smoothstep(-.09,1.05,clamp((pupil-1.02)/.92+.116*iris_activity,0.,1.));
    float px=mix(.174,.601,aperture);
    float py=mix(.529,.672,aperture);
    if(coat_id==8){
        px=.451+.154*aperture;
        py=.488+.146*aperture;
    }
    px*=1.-.061*hiss;
    vec2 pupil_coord=q/vec2(px,py);
    float pupil_r=length(pupil_coord)+.105*(1.-tom)*(1.-aperture)*abs(pupil_coord.y*pupil_coord.x);
    float iris=smoothstep(.957,1.077,pupil_r);
    float limbus=smoothstep(.733,.958,r);
    float fibres=value(43.*angle+.78*value(14.*r+angle)+1.18*value(7.*r+14.*angle));
    float lines=value(105.*angle+2.6*r+1.28*value(9.*r+4.*angle));
    float flecks=value(r*43.+1.7*angle);
    vec2 cell=vec2(.67,.548)+vec2(.021+.02*r,.033)*vec2(cos(angle),sin(angle));
    float motes=texture(face,cell).g;
    float corona=value(12.8*angle+1.2*flecks+2.03*lines);
    float grain=.521+.406*fibres+.265*lines+.109*flecks+.115*corona+.191*motes;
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
        inner=vec3(.209,.15,.056); outer=vec3(.456,.352,.184);
    }
    if(coat_id==5){
        inner=vec3(.40,.36,.055);outer=vec3(.71,.542,.141);
    }
    float pupil_edge=mix(.65,1.,smoothstep(.95,1.145,pupil_r));
    vec3 pigment=mix(inner,outer,transition)*grain*pupil_edge;
    pigment*=1.-.781*limbus;
    pigment*=1.017-.42*smoothstep(-.214,.682,h);
    float collarette=smoothstep(1.03,1.13,pupil_r)*(1.-smoothstep(1.11,1.27,pupil_r+.107*corona));
    pigment*=1.+.18*collarette*(.42+lines);
    // Cast shadow from the brow; retain warm iris detail on the lower rim.
    pigment*=mix(.41,1.06,smoothstep(0.,.56,upper));
    vec3 dark=mix(vec3(.009,.011,.012),vec3(.021,.014,.008),tom);
    vec3 color=mix(dark,pigment,iris);
    float rim=1.-smoothstep(.0,.163,edge);
    color=mix(color,mix(dark,inner,.139),.82*rim);
    float upper_shadow=smoothstep(.0,.35,upper);
    color*=mix(.65,1.,upper_shadow);
    // The inner and outer corners stay in shadow even where the eye meets the cheek.
    float corner=smoothstep(.43,.95,abs(x-.04));
    color=mix(color,mix(dark,inner,.111),corner*.83);
    float tear=exp(-pow(abs(lower-.039)*39.,2.))*(1.-smoothstep(.51,.93,abs(x)));
    // A broad dim window and two small highlights move on the curved surface,
    // independent of the rotating iris. An eyelid occludes the reflection.
    vec3 dome=normalize(vec3(p*vec2(.783,.885),.41+.596*loc.z));
    vec3 ray=reflect(-normalize(eye_view),dome);
    vec2 offset=ray.xy-vec2(-.263-.188*side,.432-.232*hiss);
    vec2 g=offset*mat2(vec2(.994,.105),vec2(-.105,.994));
    g+=vec2(.053*ray.y*ray.y,.141*ray.x*ray.x);
    float aperture_light=smoothstep(-.015,.57,ray.z);
    float pane=1.-smoothstep(.086,.411,max(abs(g.x)*.877,abs(g.y)*1.676));
    float sash=(.53+.47*smoothstep(.02,.063,abs(g.x+.054)))*(.6+.4*smoothstep(.014,.045,abs(g.y-.056)));
    float glow=exp(-dot(g,g)*10.);
    float spot=1.-smoothstep(.024,.111,length((g+vec2(.061,.064))*vec2(1.,1.32)));
    float speck=1.-smoothstep(.014,.053,length(g+vec2(.252,-.046)));
    vec3 hue=mix(vec3(1.,.704,.452),vec3(.881,.961,1.),iris_light);
    float gleam=(glow*.041+pane*sash*.042+spot*.718+speck*.213)*(.83-.104*side*tom);
    float direct=mix(.41,1.,iris_light)*aperture_light;
    vec2 lamp=p-vec2(-.109-.243*side+.29*eye_view.x,.147+.18*eye_view.y-.19*hiss);
    float lamp_sheen=(1.-smoothstep(.024,.122,length(lamp)))*mix(.303,.045,iris_light);
    gleam=(gleam*direct+lamp_sheen)*smoothstep(.015,.099,edge)*smoothstep(.039,.27,1.-blink);
    float feather=(1.-smoothstep(.573-.112*blink,.927-.125*blink,x))*(1.-smoothstep(.731,1.,-x));
    float outside=smoothstep(.09,.349,loc.z);
    ALPHA=smoothstep(-.078,.096,edge)*outside*feather*smoothstep(.017,.145,1.-blink);
    ALBEDO=color;
    ROUGHNESS=.223;
    SPECULAR=.046;
    EMISSION=gleam*hue+vec3(.111,.087,.064)*tear*(.44+.56*lines)+color*.078;
}
