shader_type sky;
uniform float overcast = 0.0;
uniform float daylight = 1.0;
uniform float twilight = 0.0;
float hash43(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise43(vec2 p){vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);return mix(mix(hash43(i),hash43(i+vec2(1,0)),f.x),mix(hash43(i+vec2(0,1)),hash43(i+vec2(1,1)),f.x),f.y);}
float fbm43(vec2 p){float v=0.0;float a=.5;for(int i=0;i<5;i++){v+=a*noise43(p);p=p*2.04+vec2(17.2,9.3);a*=.5;}return v;}
void sky(){
 float h=max(EYEDIR.y,0.0);
 vec3 sky_color=mix(vec3(.66,.76,.85),vec3(.16,.36,.64),pow(h,.55));
 if(EYEDIR.y>0.01){
 vec2 p=EYEDIR.xz/(h+.23)*3.0+vec2(TIME*.003,0.0);
 float coverage=fbm43(p);
 float cloud=smoothstep(.48,.69,coverage)*smoothstep(.01,.17,h);
 float shade=fbm43(p+vec2(.12,.09));
 vec3 cloud_color=mix(vec3(.53,.60,.67),vec3(.97,.96,.92),smoothstep(.39,.72,shade));
 sky_color=mix(sky_color,cloud_color,cloud*.94);
 }
 if(LIGHT0_ENABLED){float d=max(dot(EYEDIR,LIGHT0_DIRECTION),0.0);sky_color+=LIGHT0_COLOR*(pow(d,180.0)*.22+smoothstep(.9997,.99995,d)*2.0);}
 vec3 night=mix(vec3(.055,.080,.13),vec3(.008,.016,.045),pow(h,.5));
 vec2 star_grid=vec2(atan(EYEDIR.z,EYEDIR.x),asin(clamp(EYEDIR.y,-1.0,1.0)))*280.0;
 float star=step(.997,hash43(floor(star_grid)))*(1.0-smoothstep(.05,.35,length(fract(star_grid)-.5)))*smoothstep(.02,.3,h);
 night+=vec3(.75,.82,1.0)*star*.65;
 sky_color=mix(night,sky_color,daylight);
 sky_color=mix(sky_color,mix(vec3(.035,.045,.06),vec3(.43,.48,.53),daylight),overcast);
 sky_color+=vec3(.15,.065,.018)*twilight*exp(-h*12.0)*daylight;
 COLOR=mix(mix(vec3(.015,.022,.032),vec3(.34,.37,.33),daylight),sky_color,smoothstep(-.12,.035,EYEDIR.y));
}
