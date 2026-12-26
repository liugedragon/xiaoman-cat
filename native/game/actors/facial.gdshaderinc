// Shared deformation in skull-local rest coordinates. The same displacement
// is evaluated by the skin, hair ribbons and the base ring of each whisker.
// Orbit: alertness, blink, relaxed lids, gaze bias
uniform vec4 face_eye = vec4(0.);
// Nose and upper lip: inspiration, whisker advance, lick, hiss
uniform vec4 face_nose = vec4(0.);
// Jowl: lower-lid pressure, paw contact, working side of the tongue, recovery
uniform vec4 face_jowl = vec4(0.);
// XYZ anchor and geodesic patch approximation radius in bind space
uniform vec4 face_pin = vec4(0.);

float cat_face_contact(vec3 p) {
    if (face_pin.w <= .0) return 1.;
    vec3 delta = p-face_pin.xyz;
    float r2 = face_pin.w*face_pin.w;
    return smoothstep(r2*.93,r2*2.64,dot(delta,delta));
}

// Compact quadratic falloff and the matching inverse-transpose correction.
// The first-order term suffices for these small skin excursions and avoids
// resampling the entire face at displaced positions to reconstruct normals.
void cat_pull(vec3 p, vec3 center, vec3 radii, vec3 shift,
              vec3 n, inout vec3 delta, inout vec3 bend) {
    vec3 q = (p-center)/radii;
    float w = max(0.,1.-dot(q,q));
    delta += shift*(w*w);
    bend += (4.*w*dot(shift,n))*(q/radii);
}

vec3 cat_face_delta(vec3 point, inout vec3 normal) {
    float a = abs(point.x);
    float side = sign(point.x);
    float surface = smoothstep(.018,.105,point.z)
                  * (1.-smoothstep(.242,.293,a))
                  * cat_face_contact(point);
    vec3 p = vec3(a,point.yz);
    vec3 n = vec3(normal.x*side,normal.yz);
    vec3 delta = vec3(0.);
    vec3 bend = vec3(0.);
    float focus = face_eye.x;
    float close = face_eye.y;
    float ease = face_eye.z;
    float glance = face_eye.w*side;
    float sniff = face_nose.x;
    float advance = face_nose.y;
    float lick = face_nose.z;
    float hiss = face_nose.w;
    float bunch = face_jowl.x;
    float touch = max(0.,face_jowl.y*side);
    float tongue_side = face_jowl.z*side;
    float release = face_jowl.w;
    // Keep the corneal aperture fixed. Lift the fur just outside it and
    // bunch the cheek under the lower eyelid during a slow blink.
    vec2 eye = vec2((a-.11)/.059,(p.y-.003)/.044);
    float outside = smoothstep(.59,1.37,dot(eye,eye));
    if (point.y>-.10) {
        float lift = .0104*focus-.0048*ease-.0061*close+.0049*glance;
        cat_pull(p,vec3(.117,.067,.174),vec3(.104,.066,.102),
                 vec3(.0014*focus,lift,.0033*(focus+close)),n,delta,bend);
        cat_pull(p,vec3(.063,.043,.198),vec3(.076,.069,.101),
                 vec3(-.0047*hiss,.004*focus-.0057*hiss,.0032*hiss),n,delta,bend);
        cat_pull(p,vec3(.132,-.046,.191),vec3(.102,.061,.093),
                 vec3(.0026*bunch,.0062*close+.0029*touch,.0036*bunch),n,delta,bend);
    }
    if (point.y<.061) {
        // Separate nostril wings, a short lift over the nose bridge, and
        // the wider pad that moves forward just after the nose.
        float outwards = smoothstep(.0,.022,a);
        cat_pull(p,vec3(.026,-.116,.275),vec3(.034,.037,.059),
                 vec3(.0037*sniff*outwards,.0025*sniff,.0038*sniff),n,delta,bend);
        cat_pull(p,vec3(0.,-.088,.258),vec3(.062,.078,.074),
                 vec3(0.,.0028*sniff+.0053*hiss,.0017*sniff+.0026*hiss),n,delta,bend);
        float traction = (.0077*advance+.0031*sniff-.0058*lick-.0057*touch);
        float rise = .0065*lick+.0035*tongue_side+.0024*sniff+.0047*touch;
        cat_pull(p,vec3(.081,-.127,.259),vec3(.080,.062,.089),
                 vec3(.0047*advance+.0037*lick+.0031*hiss,rise,traction),n,delta,bend);
        // The outer cheek rolls back in a hiss and follows a rubbing paw.
        cat_pull(p,vec3(.192,-.081,.139),vec3(.113,.125,.174),
                 vec3(.0053*bunch-.008*touch-.0031*hiss,
                      .0043*bunch+.0078*touch+.0029*hiss,
                      .0034*focus-.0086*hiss-.0042*release),n,delta,bend);
        cat_pull(p,vec3(.159,-.166,.147),vec3(.084,.088,.124),
                 vec3(.0035*release,.0063*release+.0031*tongue_side,-.0037*lick),n,delta,bend);
    }
    // Protect the hinge of the lower jaw and the fixed tooth sockets.
    float lip = max(smoothstep(.094,.156,a),smoothstep(-.184,-.142,p.y));
    vec3 gum=(p-vec3(.055,-.136,.238))/vec3(.029,.024,.021);
    float socket=smoothstep(.28,1.46,dot(gum,gum));
    float k = surface*outside*lip*socket;
    delta.x *= side;
    bend.x *= side;
    normal = normalize(normal+bend*k*.84);
    return delta*k;
}
