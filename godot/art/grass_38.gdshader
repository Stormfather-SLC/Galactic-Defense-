shader_type spatial;
render_mode cull_disabled;
varying vec3 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; float gust=sin(TIME*1.4+wp.x*.17+wp.z*.12)+.35*sin(TIME*2.8+wp.z*.7); float flex=pow(clamp(VERTEX.y/.57,0.0,1.0),2.0); VERTEX.x+=gust*flex*.09; VERTEX.z+=gust*flex*.05; }
void fragment(){float variation=fract(sin(dot(floor(wp.xz*.8),vec2(12.9898,78.233)))*43758.5453); ALBEDO=mix(vec3(.21,.26,.085),vec3(.055,.08,.023),clamp(UV.y,0.0,1.0))*(.78+.4*variation); ROUGHNESS=.92; BACKLIGHT=vec3(.08,.11,.025); }
