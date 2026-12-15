shader_type spatial;
render_mode diffuse_lambert,specular_disabled,cull_disabled;
uniform sampler2D fiber : repeat_enable, filter_linear_mipmap;
uniform sampler2D chart : source_color, filter_linear, repeat_disable;
uniform sampler2D silhouette : filter_linear, repeat_disable;
uniform vec4 watch; // darkness, twilight, window angle, lightning
uniform float shadow;
uniform float wet;
uniform bool lamplight;
uniform bool glazing;
uniform bool soft_light;

float penumbra(vec2 p) {
	vec2 q = vec2(.00195,.0035) * (1.5 - .66 * watch.w);
	float a = texture(silhouette,p).a * .25;
	vec2 x = vec2(q.x, 0.);
	vec2 y = vec2(0., q.y);
	a += (texture(silhouette,p+x).a + texture(silhouette,p-x).a
		+ texture(silhouette,p+y).a + texture(silhouette,p-y).a) * .125;
	a += (texture(silhouette,p+q).a + texture(silhouette,p-q).a
		+ texture(silhouette,p+x-y).a + texture(silhouette,p-x+y).a) * .0625;
	return a;
}

float grain(vec2 p) {
	return texture(fiber,p).r-.5;
}

// At close range use the central cross of a Catmull-Rom reconstruction.
// The four omitted corner weights together never exceed 1/64. Renormalise
// and clamp to premultiplied colour to avoid light outlines around notes.
vec4 magnify(vec2 p, vec2 size, float footprint) {
	vec2 base = floor(p * size - .5) + .5;
	vec2 t = p * size - base;
	vec2 lobes = -.5 * t * (1.-t) * (1.-smoothstep(.4, 1., footprint));
	vec2 left = lobes * (1.-t);
	vec2 right = lobes * t;
	vec2 centre = 1.-lobes;
	vec2 mid = (base + (t + left - 2.*right) / centre) / size;
	vec2 lo = (base - 1.) / size;
	vec2 hi = (base + 2.) / size;
	vec4 ink = texture(chart,mid) * centre.x * centre.y;
	ink += centre.x * (left.y * texture(chart,vec2(mid.x,lo.y))
		+ right.y * texture(chart,vec2(mid.x,hi.y)));
	ink += centre.y * (left.x * texture(chart,vec2(lo.x,mid.y))
		+ right.x * texture(chart,vec2(hi.x,mid.y)));
	ink /= 1. - lobes.x * lobes.y;
	ink.a = clamp(ink.a, 0., 1.);
	ink.rgb = clamp(ink.rgb, vec3(0.), vec3(ink.a));
	return ink;
}

// Otherwise integrate the oblique pixel footprint at the desk.
vec4 impression(vec2 p) {
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	vec2 size = vec2(textureSize(chart, 0));
	vec2 extent = (abs(dx) + abs(dy)) * size;
	float footprint = max(extent.x, extent.y);
	if (footprint < 1.) {
		return magnify(p,size,footprint);
	}
	float side = .24 * smoothstep(1., 1.8, footprint);
	dx *= side;
	dy *= side;
	return .25 * (texture(chart,p+dx+dy) + texture(chart,p-dx-dy)
		+ texture(chart,p+dx-dy) + texture(chart,p-dx+dy));
}

// The worn lip catches the light beside the compressed fibres of a fold.
float fold(float dist) {
	return .068*exp(-abs(dist)*.71) - .042*exp(-abs(dist-1.8)*.51);
}

vec3 vellum(vec2 p, vec4 writing) {
	vec2 mm = p * vec2(1096.,605.);
	vec2 margin = min(p, 1.-p) * vec2(1096.,605.);
	float edge = min(margin.x,margin.y);
	float broad = grain(p * vec2(.17,.095) + .27);
	float size = grain(p * vec2(.62,.34) + .008*broad);
	float pulp = grain(p * vec2(2.3,1.27) + .016*size);
	float tooth = grain(p * vec2(9.4,5.1) + .032*pulp);
	float lint = grain(mm * vec2(.004,.028) + mm.yx * vec2(-.001,.0032));
	float nap = grain(mm * vec2(.042,.026) + .025*tooth);
	// A few long, slightly curved flax fibres resolve only at close range.
	float flax = grain(mm * vec2(.008,.061) + mm.yx * vec2(.003,-.014) + .074*pulp);
	float relief = .072*broad + .047*size + .042*pulp + .054*tooth + .054*lint
		+ .084*nap + .061*flax;

	// Darken the cut edge and wick a little ochre unevenly into the margins.
	// Keep the centre free of dark blotches where the navigator writes.
	float burn = exp(-max(0.,edge+11.*size+5.*pulp+2.*tooth)/29.);
	float trim = exp(-max(0.,edge+3.*pulp+1.2*lint)/2.1);
	float tide = edge - 26. + 98.*broad + 24.*size + 8.*pulp + 2.*tooth;
	float wash = 1.-smoothstep(-17.,1.,tide) + 1.25*exp(-abs(tide)*.34);
	float foxing = smoothstep(.272,.47,tooth + .38*size + .38*nap + .29*pulp);
	vec2 crease = vec2(mod(mm.x+137.,274.)-137.,mm.y-302.5) + 1.2*size+.83*pulp+.52*tooth;
	float ridge = (fold(crease.x)+fold(crease.y))*(1.+size+.5*lint);
	vec3 page = vec3(.891,.816,.697) + relief - ridge;
	page -= vec3(.171,.217,.237)*burn + vec3(.13,.16,.17)*trim;
	page -= vec3(.034,.051,.073)*wash + vec3(.105,.153,.171)*foxing;
	// Water wicks preferentially through the rough cut edges and low fibres.
	// Keep the wet front in page space so a camera move cannot drag it.
	if (wet > .0) {
		float front = edge + 132.*size + 47.*pulp + 21.*tooth + 7.*lint;
		float dist = front - 79.*wet;
		float tide_line = 1. - smoothstep(-3.,4.,abs(dist));
		float stain = 1. - smoothstep(-18.,10.,dist);
		float patches = smoothstep(.11,.31,pulp+.68*size+.33*tooth+.05*nap);
		page *= 1. - wet * vec3(.25,.191,.126) * (.61*stain+.48*tide_line+.45*patches);
	}
	// The drawing viewport stores premultiplied colour. Pigment settles into
	// the tooth of the sheet, but dark text never takes on a pale overlay.
	return page*(1.-writing.a) + writing.rgb*(.955+.47*relief-.28*ridge);
}

// Two intersecting trains of waves refract the reflected sky into soft
// moving ribbons. Their motion is independent of the static paper texture.
float caustics(vec2 p, float t) {
	vec2 wave = p * vec2(36.,29.);
	vec2 swell = sin(wave.yx * vec2(.72,.43) + vec2(t,-t*.69));
	vec2 bent = wave + 1.42*swell + .45*sin(wave.yx*1.61 - t*.61);
	vec2 ray = sin(bent + vec2(.31,-.45)*t);
	float line = abs(ray.x+.75*ray.y);
	return .63*exp(-line*6.5) + .37*exp(-line*1.7);
}

void vertex(){
	// The paper curls up to meet the two wooden spindles only outside the drawing area.
	float edge=max(0.,abs(UV.x-.5)*2.-.945)/.055;
	VERTEX.y+=edge*edge*20.;
	NORMAL=normalize(vec3(-sign(VERTEX.x)*edge*1.5,1.,0.));
}

void fragment() {
	vec2 p = UV;
	vec3 col = vellum(p, impression(p));
	float t = soft_light ? 0. : TIME;
	float sway = .009*sin(t*.92)+.004*cos(t*1.57);
	vec2 projected = p + vec2((p.y-.5)*.24,-p.x*.09) * watch.z;
	projected.x += watch.z*.23 + sway;
	vec2 pane = abs(fract(projected*vec2(3.15,1.9)+.16)-.5);
	float lattice = smoothstep(.38,.505,max(pane.x,pane.y));
	float falloff = 1.-smoothstep(.19,.82,p.y+.07*p.x);
	float shade = (glazing ? .134 : .026) * lattice * falloff;
	float caustic = caustics(projected,t*.63)*falloff*(1.-.78*lattice);
	float vignette = 1. - .066*pow(length((p-.5)*1.41),3.);
	vec3 tint = mix(vec3(.816,.833,.877),vec3(.816,.937,1.118),watch.x);
	tint *= mix(vec3(1.),vec3(1.,.89,.77),watch.y);
	tint *= (1. - shade*vec3(1.,.92,.69)) * vignette;
	tint += caustic * mix(vec3(.037,.056,.078),vec3(.051,.085,.109),watch.x);

	// Oil light falls across the sheet from the wick at (-720,146,-430).
	// Separate this bounce from the sky so the glazing never shadows it.
	vec2 offset = p*vec2(1096.,662.) + vec2(172.,14.);
	float pool = lamplight ? 1./(1. + dot(offset,offset)/132000.) : 0.;
	float flicker = 1. + .016*sin(t*5.7) + .01*sin(t*9.8);
	float warmth = pool * watch.x;
	tint.b *= 1. - .68*warmth;
	vec3 light = vec3(1.,.416,.062)*pool*(.024+1.34*watch.x)*flicker;
	light += watch.w*vec3(.21,.265,.33) + watch.x*vec3(.041,.094,.122);
	if (shadow > .001) {
		vec3 umbra = mix(vec3(.455,.50,.56), vec3(.29,.34,.41), watch.w);
		if (soft_light) {
			umbra += vec3(.11);
		}
		col *= mix(vec3(1.),umbra,shadow * penumbra(p));
	}
	// Modulate both contributions by the pigment, even during lightning.
	vec3 glow = light * col;
	col *= tint * (1.-.07*watch.w);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(max(col,vec3(0.)),vec3(2.2));
	EMISSION = OUTPUT_IS_SRGB ? glow : pow(max(glow,vec3(0.)),vec3(2.2));
	ROUGHNESS = 1.;
}
