// Fragment-only pinna surface. Decode the original continuous.py lattice,
// not the posed normal. Inner skin therefore stays on the same side even
// when the ear rotates all the way back or disappears behind the head.
float pinna_t=clamp((.259-uv.y)/.223,0.,1.);
float pinna_u=0.;
for(int k=0;k<3;k++){
    float w=.119*pow(1.-pinna_t,.563)*(1.+.148*sin(3.14*pinna_t))+.0001;
    pinna_u=clamp((ax-.170-.066*pinna_t)/w,-1.,1.);
    pinna_t=clamp((.259-uv.y+.019*pinna_u)/.223,0.,1.);
}
float depth=z+.028+.049*pinna_t+.041*pinna_u*pow(1.-pinna_t,.66);
float front=smoothstep(-.003,.008,depth);
float edge=abs(pinna_u);
float base=smoothstep(.136,.354,pinna_t);
float tip=smoothstep(.798,.961,pinna_t);
float wall=1.-smoothstep(.47,.84,edge+.024*sin(42.*pinna_t)+.022*fleck(uv));
float inner=base*(1.-tip)*front*wall;
float helix=front*base*(1.-tip)*exp(-pow(abs(edge+.074*pinna_t-.788)*7.,2.));
float root_shadow=exp(-pow(abs(pinna_t-.37)*5.9,2.)-pow(abs(pinna_u+.028)*2.48,2.));
float ridge=exp(-pow(abs(pinna_u-.264-.213*pinna_t)*6.1,2.)-pow(abs(pinna_t-.427)*4.45,2.));
float fold=exp(-pow(abs(pinna_u+.543-.163*pinna_t)*8.2,2.)-pow(abs(pinna_t-.583)*3.85,2.));
vec2 hair_uv=vec2(.227+1.23*x+.32*z,.886-.82*pinna_t-.031*pinna_u);
vec3 pinna_sample=texture(coat_map,hair_uv).rgb;
float tone=fur_sample(pinna_sample);
float micro=clamp((tone+.037)/(fur_sample(textureLod(coat_map,hair_uv,3.2).rgb)+.037),.58,1.47);
float down=.65+.35*micro+.069*fleck(uv);
vec3 jacket=mix(vec3(.179,.091,.047),vec3(.407,.271,.163),smoothstep(.045,.54,tone));
if(style==1 || (style==2 && x>0.))jacket=vec3(.744,.331,.094)*(.781+.421*tone);
if(style==3 || style==5 || (style==2 && x<0.))jacket=vec3(.024,.021,.019)*(.804+.621*tone);
if(style==4)jacket=vec3(.18,.205,.233)*(.801+.421*tone);
if(style==6)jacket=mix(vec3(.449,.188,.056),vec3(.073,.028,.01),.56*tip+.182*edge);
if(style==8)jacket=vec3(.676,.365,.142)*(.798+.369*tone);
if(style==0)jacket=mix(jacket,pinna_sample,.54*(1.-front*wall));
float shade=.47*smoothstep(.36,.984,pinna_t)+.126*edge;
float coat_tip=(style==0 || style==6)?1.:.54;
jacket*=down*(1.-coat_tip*shade-.113*tip);
float cinnamon=(style==3 || style==5 || (style==2 && x<0.))?1.:0.;
vec3 flesh=mix(vec3(.319,.113,.073),vec3(.719,.361,.268),.24+.56*pinna_t+.126*ridge);
flesh=mix(flesh,vec3(.234,.092,.074),.62*cinnamon);
// A shallow vascular flush follows the inner fold, below the actual
// cartilage ridge. The opaque base is darker than the fine furnishings.
float vein=exp(-pow(abs(pinna_u-.095-.141*sin(pinna_t*6.12)-.014*sin(pinna_t*44.))*26.,2.));
flesh*=vec3(1.,1.-.123*vein,1.-.098*vein);
flesh*=down*(1.-.807*root_shadow+.29*ridge-.227*fold);
vec3 fuzz=mix(vec3(.843,.687,.519),vec3(.535,.423,.327),cinnamon);
if(strand){
    // Leave the bowl sparsely covered. The longer, oblique furnishings
    // grow from the rim and intercept the light ahead of the skin.
    float clump=noise2(uv*7913.);
    if(clump<inner*(.421+.257*root_shadow))discard;
    float pale=clamp(.404+.43*clump+.18*COLOR.b,0.,1.);
    flesh=mix(flesh,fuzz*down,pale*(1.-.67*root_shadow));
    jacket=mix(jacket,fuzz*down,.52*helix*pale);
}
c=mix(jacket,flesh,inner);
c*=1.-.148*helix;
plain=1.;
