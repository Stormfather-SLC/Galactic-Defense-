shader_type spatial;
uniform float night_amount = 0.0;
uniform float facade_type = 0.0;
varying vec3 wp;
varying vec3 wn;
uniform vec4 wall_tint : source_color = vec4(.48,.52,.55,1.0);
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec3 wall_color=wall_tint.rgb;
 vec2 p=vec2(abs(wn.x)>abs(wn.z)?wp.z:wp.x,wp.y);
 vec2 spacing = vec2(3.1,3.6);
 if(facade_type>0.5 && facade_type<1.5){spacing=vec2(2.15,3.2);}
 if(facade_type>1.5 && facade_type<2.5){spacing=vec2(4.2,3.1);}
 if(facade_type>2.5){spacing=vec2(1.65,3.8);}
 vec2 cell=fract(p/spacing);
 float glass=step(.14,cell.x)*step(cell.x,.86)*step(.19,cell.y)*step(cell.y,.83)*(1.0-step(.6,abs(wn.y)));
 float seed=fract(sin(dot(floor(p/spacing),vec2(127.1,311.7)))*43758.5453);
 vec3 window=mix(vec3(.09,.15,.19),vec3(.27,.36,.42),seed);
 float mullion=1.0-step(.018,abs(cell.x-.5));
 if(facade_type>2.5){glass=step(.07,cell.x)*step(cell.x,.93)*step(.08,cell.y)*step(cell.y,.91)*(1.0-step(.6,abs(wn.y)));}
 if(facade_type>1.5 && facade_type<2.5){glass*=step(.30,cell.y); wall_color*=vec3(1.05,.94,.84);}
 float recess = smoothstep(.14,.20,cell.x)*smoothstep(.14,.20,1.0-cell.x)*smoothstep(.19,.25,cell.y)*smoothstep(.17,.23,1.0-cell.y);
 float interior = step(.79,seed)*step(.48,cell.y);
 vec3 reflected = mix(window,vec3(.38,.46,.50),smoothstep(.35,.95,cell.y)*.45);
 reflected = mix(reflected,vec3(.47,.40,.30),interior*.55);
 ALBEDO=mix(wall_color*(.9+.15*seed),mix(reflected*.72+reflected*.28*recess,wall_color,mullion),glass);
 float edge=pow(1.0-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0),4.0);
 ALBEDO=mix(ALBEDO,vec3(.49,.59,.68),edge*glass*.24);
 EMISSION=vec3(1.0,.76,.45)*glass*(1.0-mullion)*step(.68,seed)*night_amount*.85;
 METALLIC=mix(.04,.65,glass); ROUGHNESS=mix(.85,.16+.18*seed,glass);
 ALBEDO*=mix(.78,1.0,smoothstep(.0,.07,abs(cell.y-.0)));
 ALBEDO*=mix(1.0,.75,glass*(1.0-recess));
 float seam=1.0-smoothstep(.006,.018,min(cell.x,1.0-cell.x));
 float slab=1.0-smoothstep(.018,.045,min(cell.y,1.0-cell.y));
 ALBEDO*=1.0-(1.0-glass)*(.10*seam+.16*slab);
 float micro=fract(sin(dot(floor(p*35.0),vec2(12.9898,78.233)))*43758.5453);
 ALBEDO*=1.0-(1.0-glass)*micro*.08;
 float dirt=pow(1.0-cell.y,4.0)*(.04+.10*seed);
 ALBEDO*=1.0-dirt*(1.0-glass);
 float streak=pow(1.0-cell.y,2.0)*smoothstep(.75,.98,fract(sin(dot(floor(vec2(p.x*8.0,p.y/spacing.y)),vec2(51.3,19.7)))*43758.5453));
 ALBEDO*=1.0-streak*(1.0-glass)*.10;
 float frame_edge=glass*(1.0-smoothstep(.0,.028,min(abs(cell.x-.14),abs(cell.x-.86))));
 ALBEDO=mix(ALBEDO,wall_color*.7,frame_edge*.5);
 float blind=step(.84,seed)*glass*step(.43,cell.y);
 float slat=smoothstep(.35,.70,fract(cell.y*28.0));
 ALBEDO=mix(ALBEDO,vec3(.23,.25,.25)*(.7+.3*slat),blind*.55);
 // Subtle glass tint variation and warm interior ceiling bands.
 float ceiling=glass*step(.72,cell.y)*step(.68,seed);
 ALBEDO=mix(ALBEDO,vec3(.39,.36,.30),ceiling*.22);
 float pane=glass*(1.0-mullion);
 ROUGHNESS=mix(ROUGHNESS,.21+seed*.13,pane*.65);
 EMISSION+=vec3(.75,.62,.46)*ceiling*night_amount*.20;

 float sill90=glass*(1.0-smoothstep(.0,.045,abs(cell.y-.21)));
 float reflection90=smoothstep(.25,.8,cell.y+cell.x*.15);
 ALBEDO=mix(ALBEDO,vec3(.43,.51,.58),pane*reflection90*edge*.18);
 ALBEDO=mix(ALBEDO,wall_color*.65,sill90*.6);

 // Fine horizontal panel joints and sun-faded exterior cladding.
 float joint91 = 1.0-smoothstep(.006,.020,abs(cell.y-.12));
 float viewfade91=1.0-smoothstep(80.0,350.0,distance(CAMERA_POSITION_WORLD,wp));
 ALBEDO*=1.0-joint91*(1.0-glass)*.18*viewfade91;
 float reflection91=pow(clamp(1.0-cell.y*.8+cell.x*.09,0.0,1.0),2.0);
 ALBEDO=mix(ALBEDO,vec3(.35,.45,.52),glass*(1.0-mullion)*reflection91*.11);
}
