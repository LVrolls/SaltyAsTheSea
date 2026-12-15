shader_type spatial;
render_mode diffuse_lambert,specular_disabled,cull_disabled;
uniform sampler2D fiber : repeat_enable, filter_linear;
uniform sampler2D chart : source_color, filter_linear, repeat_disable;
uniform sampler2D silhouette : filter_linear, repeat_disable;
uniform vec4 watch; // darkness, twilight, window angle, lightning
uniform float shadow;
uniform bool lamplight;
uniform bool glazing;

float penumbra(vec2 p) {
	vec2 q = vec2(.00195,.0035) * (1.5 - .66 * watch.w);
	float a = texture(silhouette,p).a * .28;
	a += texture(silhouette,p+q).a * .18;
	a += texture(silhouette,p-q).a * .18;
	a += texture(silhouette,p+vec2(q.x,-q.y)).a * .18;
	a += texture(silhouette,p+vec2(-q.x,q.y)).a * .18;
	return a;
}

float grain(vec2 p) {
	return texture(fiber,p).r-.5;
}

// The drawing viewport has twice as many texels as the sheet. Integrate the
// oblique pixel footprint so fine engraving survives the seated camera angle.
vec4 impression(vec2 p) {
	vec2 dx = dFdx(p)*.24;
	vec2 dy = dFdy(p)*.24;
	return .25*(texture(chart,p+dx+dy)+texture(chart,p-dx-dy)
		+texture(chart,p+dx-dy)+texture(chart,p-dx+dy));
}

// A folded sheet catches light on one lip and collects dirt in the valley.
float fold(float dist) {
	return .043*exp(-abs(dist)*.34)-.028*exp(-abs(dist-2.2)*.42);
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
	float tooth=grain(p*vec2(3.2,8.));
	float pulp=grain(p*vec2(.28,.16));
	float weather=.077*pulp+.049*n+.038*tooth+.021*grain(p*vec2(15.,2.));
	float folds=(fract(p.x*4.+.5)-.5)*274.;
	float crease=fold(folds+.85*n)+fold((p.y-.5)*605.-n);
	float burn=exp(-max(0.,d+.033*n+.009*tooth)*19.);
	float stain=smoothstep(.11,.3,pulp+.17*n)*(.025+.085*burn);
	vec3 col=vec3(.884,.808,.665)+weather-vec3(.23,.32,.34)*burn-crease
		-vec3(.55,.88,1.)*stain;
	// Uneven sizing and faint ochre specks show through bare paper in daylight.
	float sizing=grain(p*vec2(.72,.61));
	float mottling=.056*sizing+.021*n+.023*tooth;
	float specks=smoothstep(.16,.32,.76*n+.26*sizing+.13*tooth);
	col+=(1.-watch.x)*(vec3(mottling)-vec3(.036,.056,.066)*specks);
	vec4 writing=impression(p);
	col=col*(1.-writing.a)+writing.rgb*(.955+.36*weather-.25*crease);
	// Warm filtered daylight, moving bars of the gallery window, and
	// caustics reflected from the sea onto the back of the sheet.
	float sway = .012*sin(TIME*.92)+.004*cos(TIME*1.57);
	vec2 projected = p + vec2((p.y-.5)*.22,-p.x*.09) * watch.z;
	projected.x += watch.z*.23 + sway;
	vec2 pane = abs(fract(projected * vec2(3.15,1.9)+.16)-.5);
	float lattice = smoothstep(.415,.50,max(pane.x,pane.y));
	float falloff = 1.-smoothstep(.27,.91,p.y+.12*p.x);
	float shade = (glazing ? .155 : .045) * lattice * falloff;
	float ripple = abs(grain(projected*vec2(1.3,2.)+vec2(sway,TIME*.025))+
		.5*grain(projected*vec2(2.1,2.8)-vec2(TIME*.04,sway)));
	float caustic = .034 * exp(-ripple * 36.) * falloff;
	vec3 tint = mix(vec3(.935,.924,.91),vec3(.84,.97,1.255),watch.x);
	tint *= mix(vec3(1.),vec3(1.,.89,.77),watch.y);
	col *= tint * (1. - shade + caustic - .055 * pow(length((p-.5)*1.41),3.));
	float lamp = lamplight ? exp(-length((p+vec2(.04,-.065))*vec2(3.9,1.88))) : 0.;
	vec3 light = lamp*(.04+1.60*watch.x)*vec3(1.,.38,.04) + watch.w*vec3(.26,.34,.43);
	col.b *= 1. - .57 * watch.x * lamp;
	float arm = 0.;
	if (shadow > .001) {
		arm = shadow * penumbra(UV);
		col *= mix(vec3(1.),vec3(.172,.214,.288),arm);
	}
	// Multiply by the paper colour so ink remains dense even under the flash.
	vec3 glow=(light+watch.x*vec3(.095,.115,.135))*col;
	ALBEDO=OUTPUT_IS_SRGB?col:pow(max(col,vec3(0.)),vec3(2.2));
	EMISSION=OUTPUT_IS_SRGB?glow:pow(max(glow,vec3(0.)),vec3(2.2));
	ROUGHNESS=1.;
}
