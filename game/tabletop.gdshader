shader_type spatial;
uniform sampler2D walnut : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int stage;
varying vec2 mm;

void vertex() {
	mm = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

float stripe(float d, float width, float aa) {
	return 1.-smoothstep(width-aa,width+aa,abs(d));
}

void fragment() {
	vec2 p = mm;
	float aa = clamp(.42 * fwidth(p.y), .29, 2.);
	float plank = (p.y+641.5)/125.;
	float board = floor(plank);
	float gap = abs(fract(plank+.5)-.5)*125.;
	float cut = fract(.187*board*board+.433*board+.77);
	// Each board presents a different lengthwise section of the same heartwood.
	vec2 grain = vec2(.438+p.x/2380.+.124*cut, .023+.726*cut+.23*fract(plank));
	vec3 raw = texture(walnut,grain).rgb;
	float fibre = texture(walnut,p/vec2(599.,175.)).r - .38;
	vec3 color = vec3(.26,.155,.12)+raw*vec3(.36,.44,.59);
	if (stage == 1) {
		color = vec3(.123,.073,.061)+raw*vec3(.53,.65,.80);
	} else if (stage == 2) {
		color = vec3(.064,.043,.046)+raw*vec3(.59,.68,.91);
	}
	color *= (.91 + .17*cut + .22*fibre);
	color *= 1.-(stage==2 ? .38 : .71)*stripe(gap,stage==2 ? .48 : 1.24,aa);
	color += vec3(.12,.077,.036)*stripe(fract(plank)*125.-2.3,.6,aa)*(.79+fibre);
	// Recess around the mat and falloff against the raised rails.
	vec2 pad = abs(p-vec2(0.,-85.))-vec2(595.,380.);
	float rim = length(max(pad,0.));
	float rail = min(921.-abs(p.x),p.y+619.);
	color *= (1.-.57*exp(-.087*rim)) * (1.-.42*exp(-.047*max(0.,rail)));
	// At first there is a single tube. The later bundles rest on two rolls.
	float back = abs(p.y + 559.);
	float front = stage > 0 ? abs(p.y+516.) : back;
	float contact = length(vec2(max(0.,abs(p.x-231.)-187.),min(back,front)));
	color *= 1.-.77*exp(-.0043*contact*contact);
	float edge = min(898.-abs(p.x),min(p.y+592.,326.-p.y));
	if (stage > 0) {
		float key = stripe(edge,1.1,aa);
		if (stage == 2) {
			key = max(key,stripe(edge-6.,.58,aa));
			color *= 1.-.53*stripe(edge-3.,3.3,aa);
		}
		color = mix(color,vec3(.68,.44,.22)*(.8+fibre),key);
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color,vec3(2.2));
	ROUGHNESS = .79 - float(stage)*.12 + .17*fibre;
	SPECULAR = .19;
}
