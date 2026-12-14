shader_type spatial;
render_mode diffuse_lambert,specular_disabled,cull_disabled;
uniform sampler2D fiber : repeat_enable, filter_linear;
uniform sampler2D chart : source_color, filter_linear, repeat_disable;
float grain(vec2 p) {
	return texture(fiber,p).r-.5;
}
void vertex(){
	// The paper curls up to meet the two wooden spindles only outside the drawing area.
	float edge=max(0.,abs(UV.x-.5)*2.-.945)/.055;
	VERTEX.y+=edge*edge*20.;
	NORMAL=normalize(vec3(-sign(VERTEX.x)*edge*1.5,1.,0.));
}
void fragment() {
	vec2 p=UV;
	vec2 edge=min(p, 1.-p)*vec2(1.7,1.);
	float d=min(edge.x,edge.y);
	float n=grain(p);
	float weather=.075*grain(p*.65)+.07*n+.07*grain(p*vec2(7.,4.))+.052*grain(p*vec2(16.,29.));
	float folds=abs(fract(p.x*4.+.5)-.5);
	float crease=.033*exp(-folds*80.)+.029*exp(-abs(p.y-.5)*120.);
	float burn=exp(-max(0.,d+.013*n)*21.);
	float stain=smoothstep(.13,.3,grain(p*vec2(1.,1.3))+.1*n)*.06;
	vec3 col=vec3(.952,.858,.682)+weather-vec3(.24,.36,.35)*burn-crease-stain;
	vec4 writing=texture(chart,p);
	col=col*(1.-writing.a)+writing.rgb;
	ALBEDO=OUTPUT_IS_SRGB?col:pow(max(col,vec3(0.)),vec3(2.2));
	ROUGHNESS=1.;
}
