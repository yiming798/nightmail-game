shader_type canvas_item;
render_mode unshaded;
varying vec2 here;
uniform float flow_time=0.0;

float hash(vec2 p){
	return fract(sin(dot(p,vec2(91.72,276.5)))*43635.32);
}
float noise(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+1.0),f.x),f.y);
}
void vertex(){
	here=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;
}
void fragment(){
	vec2 p=here;
	float t=flow_time;
	float shelf=noise(p*0.0016)+0.15*sin(p.y*0.003+p.x*0.002);
	vec3 sea=mix(vec3(0.185,0.337,0.379),vec3(0.324,0.479,0.493),smoothstep(0.10,0.94,shelf));
	float wash=noise(vec2(p.x*0.0023,p.y*0.008-t*0.012));
	sea=mix(sea,vec3(0.526,0.604,0.601),smoothstep(0.46,0.88,wash)*0.14);
	float swell=p.y*0.024+sin(p.x*0.006+t*0.11)*1.7+t*0.24;
	float shoal=noise(vec2(p.x*0.009-t*0.019,p.y*0.026+t*0.006));
	float aa=max(fwidth(swell)*0.75,0.025);
	float crest=1.0-smoothstep(0.045,0.045+aa,abs(sin(swell)));
	crest*=smoothstep(0.57,0.79,shoal);
	float trough=1.0-smoothstep(0.11,0.33,abs(sin(swell-0.16)));
	sea=mix(sea,vec3(0.229,0.386,0.403),trough*smoothstep(0.44,0.78,shoal)*0.16);
	sea=mix(sea,vec3(0.658,0.739,0.688),crest*0.30);
	float cross_swell=p.y*0.043+p.x*0.004+sin(p.x*0.009-t*0.075)*0.8-t*0.14;
	float fine_aa=max(fwidth(cross_swell)*0.8,0.03);
	float fine=1.0-smoothstep(0.035,0.035+fine_aa,abs(sin(cross_swell)));
	float quiet_patch=noise(vec2(p.x*0.017+t*0.013,p.y*0.021));
	fine*=smoothstep(0.70,0.88,quiet_patch);
	sea=mix(sea,vec3(0.605,0.707,0.681),fine*0.16);
	float brush=(noise(p*vec2(0.033,0.087))-0.5)*0.012;
	sea+=vec3(brush*0.85,brush,brush*0.9);
	COLOR=vec4(sea,1.0);
}
