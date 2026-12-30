shader_type spatial;
uniform sampler2D ground_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D stone_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D ground_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;
varying vec3 world_pos;
void vertex(){ world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
float noise40(vec2 p){
 vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(fract(sin(dot(i,vec2(127.1,311.7)))*43758.5453),fract(sin(dot(i+vec2(1,0),vec2(127.1,311.7)))*43758.5453),f.x),mix(fract(sin(dot(i+vec2(0,1),vec2(127.1,311.7)))*43758.5453),fract(sin(dot(i+vec2(1,1),vec2(127.1,311.7)))*43758.5453),f.x),f.y);
}
void fragment(){
 vec2 p=world_pos.xz;
 float patch=noise40(p*.014)*1.3-.45;
 float fine=noise40(p*.2)*2.0-1.0;
 vec3 g=texture(ground_tex,p*.22).rgb*vec3(.58,.67,.48);
 vec3 soil=texture(stone_tex,p*.15).rgb*vec3(.55,.48,.37);
 float blend=smoothstep(.25,.8,patch+fine*.12);
 float coarse=noise40(p*.032)*.65+noise40(p*.0025)*.35;
 float detail=noise40(p*3.4);
 float pebbles=smoothstep(.76,.93,noise40(p*7.0))*blend;
 ALBEDO=mix(g*mix(vec3(.78,.86,.67),vec3(1.12,1.08,.92),coarse),soil,blend)*(.82+.18*patch+.12*detail);
 ALBEDO=mix(ALBEDO,soil*1.30,pebbles*.35);
 float grain=noise40(p*32.0);
 float grass_mottle=noise40(p*.74+vec2(6.4,2.3));
 ALBEDO*=mix(.83,1.14,grass_mottle);
 ALBEDO*=mix(.95,1.05,grain);
 float detail_fade=1.0-smoothstep(25.0,130.0,distance(CAMERA_POSITION_WORLD,world_pos));
 float grit=smoothstep(.62,.91,noise40(p*12.0));
 ALBEDO=mix(ALBEDO,ALBEDO*1.18,grit*detail_fade*.25);
 float worn=smoothstep(.45,.72,noise40(p*.055+vec2(14.0,8.0)))*smoothstep(.28,.75,noise40(p*.48));
 ALBEDO=mix(ALBEDO,soil*.86,worn*.36);
 float fleck=smoothstep(.82,.98,noise40(p*14.0));
 ALBEDO=mix(ALBEDO,vec3(.32,.30,.25),fleck*.12);
 vec3 macro_normal=texture(ground_normal,p*.22).rgb;
 vec3 micro_normal=texture(ground_normal,p*2.7).rgb;
 NORMAL_MAP=normalize(vec3((macro_normal.xy-.5)*1.15+(micro_normal.xy-.5)*.38, .5))*.5+.5;
 NORMAL_MAP_DEPTH=.65;
 float puddle=smoothstep(.53,.76,noise40(p*.43))*wetness;
 float mineral=noise40(p*.065+vec2(40.0,19.0));
 ALBEDO=mix(ALBEDO,ALBEDO*vec3(1.18,1.06,.88),blend*mineral*.23);
 ALBEDO*=1.0-wetness*.25-puddle*.16;
 ALBEDO=mix(ALBEDO,vec3(.73,.78,.81),snow_cover*smoothstep(.25,.68,noise40(p*.09)));
 NORMAL_MAP_DEPTH=mix(.65,.14,puddle);
 ROUGHNESS=mix(mix(.96,.83,blend),.17,puddle);
 SPECULAR=.5;
 // Small-scale natural color variation, faded out at distance.
 float organic=noise40(p*5.5+vec2(12.0,35.0));
 ALBEDO*=mix(1.0,mix(.89,1.12,organic),detail_fade*.6*(1.0-snow_cover));
 float fine_dirt=noise40(p*1.7+vec2(7.0,19.0));
 ALBEDO=mix(ALBEDO,soil*.92,smoothstep(.63,.88,fine_dirt)*blend*.22*detail_fade*(1.0-snow_cover));
 ROUGHNESS=clamp(ROUGHNESS+(organic-.5)*.09*(1.0-wetness),.12,1.0);

 float gravel90=smoothstep(.76,.96,noise40(p*19.0))*blend*detail_fade;
 ALBEDO=mix(ALBEDO,soil*1.45,gravel90*.28*(1.0-snow_cover));
 ROUGHNESS=clamp(ROUGHNESS+gravel90*.12*(1.0-wetness),.12,1.0);

 // Natural patches of fine dry grass among the coarse ground textures.
 float dry91=smoothstep(.48,.83,noise40(p*.43+vec2(17.0,8.0)));
 ALBEDO=mix(ALBEDO,ALBEDO*vec3(1.22,1.10,.77),dry91*(1.0-blend)*.32*(1.0-snow_cover));
}
