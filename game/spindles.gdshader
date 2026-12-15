shader_type spatial;
uniform sampler2D walnut : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int stage;
varying vec2 cross_section;

void vertex() {
	cross_section = VERTEX.xy;
}

// As on the lathe, UV is an angle and a distance from the centre.
// UV2 carries the stock and half-length of the roll in millimetres.
float line(float x, float width, float softness) {
	return 1. - smoothstep(width-softness,width+softness,abs(x));
}

void fragment() {
	float a = UV.x;
	float z = UV.y;
	float d = UV2.y-abs(z);
	int stock = int(UV2.x+.5);
	float aa = clamp(.43*fwidth(z),.16,1.65);
	vec2 grain = vec2(z,a*20.);
	float long_grain = texture(walnut,grain/vec2(341.,124.)).r-.372;
	float fine = texture(walnut,grain/vec2(121.,91.)).r-.372;
	float tooth = .15*long_grain+.23*fine;
	float crown = sin(a);
	float arc = clamp(.42*fwidth(a),.012,.21);
	vec3 color;
	float polish = .21;
	float metal = 0.;
	float spec = .32;
	if (stock == 0) {
		float edge = exp(-.096*d);
		color = vec3(.843,.749,.59) + vec3(.66,.88,1.)*tooth;
		color *= .70+.31*max(0.,crown)+.056*cos(a*3.+1.4);
		color -= vec3(.19,.27,.32)*edge;
		// Two faint ruled lines survive at the hem of the wound chart.
		color *= 1.-vec3(.25,.48,.53)*line(d-8.,.86,aa);
		color *= 1.-vec3(.43,.33,.29)*line(d-12.,.49,aa);
		// The two lips wind in opposite directions. A sliver of reflected
		// light catches the raised lip where the last turn overlaps.
		float hand = UV2.y > 300. ? sign(cross_section.x) : 1.;
		float lap = (a - PI*.5)*hand - .72 - .034*long_grain;
		color *= 1.-.36*line(lap,.025,arc)+.14*line(lap-.058,.035,arc);
		color *= .82+.18*smoothstep(.0,2.,d);
		if (UV2.y<300.) {
			color *= vec3(1.,.97,.92)*(.92+.07*cos(a*7.));
		}
		spec = .07;
	} else if (stock == 6) {
		float r = 20.-4.*d;
		float leaf = abs(fract(r*.30-a/TAU)-.5);
		color = mix(vec3(.29,.14,.06),vec3(.88,.72,.50),smoothstep(.1,.37,leaf));
		color *= smoothstep(1.,8.,r);
	} else {
		float gleam = .45+.20*cos(2.*a-.3)+.15*sin(5.*a)+.15*cos(8.*a-.7);
		float warm = .67+.69*gleam+tooth;
		if (stock == 1 || stock == 2) {
			color = stock == 1 ? vec3(.975,.657,.292) : vec3(.48,.254,.091);
			color *= warm;
			metal = .32;
			polish = .68;
			// Mill a ribbed grip and countersink the pin at each end.
			float ribs = .5+.5*cos(a*36.);
			float milled = line(z-12.,1.34,aa) * (1.-smoothstep(.043,.13,arc));
			color *= 1.-milled*(.35*ribs+.07);
			if (z > 34.) {
				vec2 q = cross_section - vec2(sign(cross_section.x)*551.,22.);
				float r = length(q);
				float ink = line(r-5.15,.41,.36);
				if (stage == 2) {
					vec2 rays = abs(q);
					vec2 b = abs(vec2(q.x+q.y,q.x-q.y))*.707;
					float star = min(max(rays.x,rays.y)+min(rays.x,rays.y)*3.3,
						max(b.x,b.y)+min(b.x,b.y)*3.3+1.);
					ink += 1.-smoothstep(3.5,4.5,star);
				} else {
					ink += line(q.x+.38*q.y,.54,.3)*(1.-smoothstep(3.6,4.2,r));
				}
				color *= 1.-.77*ink;
			}
		} else if (stock == 3) {
			color = vec3(.282,.102,.053)*warm + vec3(.53,.21,.071)*tooth;
			polish = .61;
		} else {
			bool silk = stock == 5;
			color = silk ? vec3(.47,.091,.053) : (stage==2 ? vec3(.045,.285,.236) : vec3(.065,.16,.27));
			color *= warm;
			float trim = silk ? line(abs(abs(z)-124.)-4.,.72,aa) : line(z-7.,.61,aa);
			if (silk) {
				color *= 1.-.50*line(abs(abs(z)-124.)-5.6,.49,aa);
			} else if (stage == 2) {
				float lozenge = abs(mod(20.*a,TAU)-PI)*.54+abs(z-7.);
				trim = line(lozenge-1.8,.35,aa);
			}
			color = mix(color,vec3(.98,.69,.29)*warm,trim*.89);
			polish = silk ? .29 : .64;
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color,vec3(0.)),vec3(2.2));
	ROUGHNESS = 1.-polish;
	METALLIC = metal;
	SPECULAR = spec;
}
