shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D fiber : repeat_enable, filter_linear;
uniform sampler2D chart : source_color, filter_linear, repeat_disable;
uniform bool paper = false;
float grain(vec2 p) {
	return texture(fiber, p).r - .5;
}
void fragment() {
	vec2 p=UV;
	float n=grain(p);
	vec3 col;
	if (paper) {
		vec2 edge=min(p, 1.-p) * vec2(1.7,1.);
		float d=min(edge.x,edge.y);
		float weather = .065*grain(p*.65)+.071*n+.075*grain(p*vec2(7.0,4.))+.06*grain(p*vec2(16.,29.));
		float folds = abs(fract(p.x*4.+0.5)-.5);
		float crease = 0.029*exp(-folds*80.) + .026*exp(-abs(p.y-.5)*120.);
		float burn=exp(-max(0.,d+.013*n)*21.);
		float stain=smoothstep(.13,.3,grain(p*vec2(1.,1.3))+.10*n)*.058;
		col=vec3(.932,.802,.621) + weather - vec3(.22,.34,.34)*burn - crease - stain;
		vec4 writing=texture(chart, p);
		// The transparent SubViewport already contains premultiplied color.
		col=col*(1.-writing.a)+writing.rgb;
	} else {
		float twist=grain(p*vec2(.35,.85));
		float rings=grain(vec2(p.x*.6,(p.y+.005*twist)*9.5));
		float wood=sin(p.y*1900.+twist*54.+rings*8.)*.022+.2*rings+.065*n;
		float joint=abs(fract(p.y*5.8+0.13)-.5);
		float light=1.-.55*distance(p,vec2(.34,.36));
		col=vec3(.37,.195,.114)*(1.0+wood*1.85+floor(p.y*5.8+.63)*.02)*light;
		col*=1.-.86*exp(-joint*150.);
		col+=.036*exp(-abs(joint-.011)*320.);
	}
	ALBEDO=OUTPUT_IS_SRGB?col:pow(max(col,vec3(0.)),vec3(2.2));
	ROUGHNESS=1.;
}
