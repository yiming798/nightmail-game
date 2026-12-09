shader_type canvas_item;
render_mode unshaded;
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear;
uniform float morning : hint_range(0.,1.) = 0.;
uniform float indoor : hint_range(0.,1.) = 0.;
uniform vec2 camera_offset = vec2(0.);
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);}
void fragment(){
	vec2 pos=SCREEN_UV/SCREEN_PIXEL_SIZE+camera_offset;
	float pigment=noise(pos*vec2(.044,.083)+vec2(noise(pos*.018)*.7));
	float fibre=hash(floor(pos*.89));
	float grain=noise(pos*vec2(.45,.19))*.55+fibre*.45;
	vec2 wobble=(vec2(pigment,noise(pos*vec2(.13,.079)))-.5)*.32;
	vec3 c=texture(picture,SCREEN_UV+wobble*SCREEN_PIXEL_SIZE).rgb;
	float lum=dot(c,vec3(.23,.62,.15));
	vec3 dusk=c*vec3(.90,.955,1.00)+vec3(.014,.010,.019);
	vec3 sun=c*vec3(1.,.984,.959)+vec3(.010,.006,.004);
	vec3 paint=mix(dusk,sun,mix(morning,.7,indoor));
	paint+=(pigment-.5)*.020+(grain-.5)*.018;
	paint+=vec3(.014,.006,-.009)*smoothstep(.65,.95,lum);
	COLOR=vec4(clamp(paint,0.,1.),1.);
}
