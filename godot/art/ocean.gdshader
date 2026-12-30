shader_type spatial;
render_mode cull_disabled, blend_mix;
varying vec3 world_position;
void vertex() {
 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
 vec2 p = world_position.xz;
 float a = dot(p,vec2(0.28,0.17)) + TIME*0.8;
 float b = dot(p,vec2(-0.43,0.52)) - TIME*1.1;
 float c = dot(p,vec2(1.9,0.85)) + TIME*1.8;
 float d = dot(p,vec2(-2.8,1.7)) - TIME*2.2;
 float ripple = dot(p,vec2(5.7,-4.1))+TIME*3.2;
 vec2 slopes = vec2(cos(a)*0.14+cos(b)*0.09+cos(c)*0.05+cos(ripple)*.018,cos(b)*0.13+cos(c)*0.04+cos(d)*0.04+sin(ripple)*.018);
 NORMAL_MAP = normalize(vec3(slopes,1.0))*0.5+0.5;
 float fresnel = pow(1.0-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0),4.0);
 float wave = sin(a)*0.55+sin(b)*0.30+sin(c)*0.15;
 ALBEDO = mix(vec3(0.025,0.13,0.17),vec3(0.19,0.35,0.42),clamp(fresnel*0.72+wave*0.10,0.0,1.0));
 float cross_wave = sin(dot(p,vec2(.74,-.93))+TIME*.61)*sin(dot(p,vec2(.25,.42))-TIME*.37);
 float distance_fade=1.0-smoothstep(70.0,350.0,distance(CAMERA_POSITION_WORLD,world_position));
 NORMAL_MAP=mix(vec3(.5,.5,1.0),NORMAL_MAP,.45+.55*distance_fade);
 float crest = smoothstep(.74,.98,wave+cross_wave*.13+sin(ripple)*.045);
 ALBEDO = mix(ALBEDO,vec3(.47,.59,.61),crest*.62);
 float surface_detail = sin(dot(p,vec2(8.0,3.2))+TIME*3.1)*sin(dot(p,vec2(-4.1,7.2))-TIME*2.4);
 ALBEDO *= 1.0+surface_detail*.035*distance_fade;
 ROUGHNESS = 0.10+0.22*(1.0-fresnel)+crest*.16;
 METALLIC = 0.0;
 SPECULAR = 0.5;
 ALPHA = mix(0.49,0.93,fresnel);

 float foam90=smoothstep(.83,.98,wave+cross_wave*.22)*distance_fade;
 float broken_foam = smoothstep(-.3,.65,sin(p.x*2.2+p.y*1.7+TIME*.4)*cos(p.y*2.8-p.x*.9));
 ALBEDO=mix(ALBEDO,vec3(.68,.76,.75),foam90*.65*broken_foam);
 ROUGHNESS=mix(ROUGHNESS,.49,foam90*.65);
 ALPHA=mix(ALPHA,.95,foam90*.45);

 // Secondary wind ripples across the wave crests.
 float wind91=sin(dot(p,vec2(11.0,2.7))+TIME*4.0)*cos(dot(p,vec2(3.2,-8.4))-TIME*2.3);
 NORMAL_MAP.xy+=vec2(wind91,-wind91)*.009*distance_fade;
 ROUGHNESS=clamp(ROUGHNESS+wind91*.025*distance_fade,.08,.85);
 // Fine intersecting capillary waves with distance attenuation.
 float cap_a=dot(p,vec2(17.1,9.3))+TIME*5.1;
 float cap_b=dot(p,vec2(-12.3,19.7))-TIME*4.4;
 NORMAL_MAP.xy+=vec2(cos(cap_a),cos(cap_b))*.012*distance_fade;
 float foam_cells=smoothstep(.18,.65,sin(p.x*3.7+p.y*2.9+TIME*.6)*cos(p.x*2.1-p.y*4.2));
 ALBEDO=mix(ALBEDO,vec3(.66,.73,.72),foam_cells*foam90*.25);

}
