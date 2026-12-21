shader_type spatial;
render_mode unshaded, cull_disabled;

// Material across the single indexed mesh: laid paper, its cut edge, brass,
// silk, twisted cord and the impressed seal.
uniform sampler2D band : source_color, filter_linear, repeat_disable;
uniform vec4 dye : source_color;
uniform float raised;
uniform float tilt;
uniform bool stowed;
varying vec3 point;
varying vec3 outward;

void vertex() {
	// When stored side by side, tuck the loose cord ends against the roll.
	if (stowed && UV2.x > 3.5 && UV2.x < 4.5 && VERTEX.y < -34.) {
		VERTEX.z -= (-34. - VERTEX.y) * .76;
		VERTEX.y = -34. + (VERTEX.y + 34.) * .12;
	}
	point = VERTEX;
	outward = MODELVIEW_NORMAL_MATRIX * NORMAL;
}

float noise(vec2 p) {
	return fract(52.982 * fract(dot(floor(p), vec2(.06711, .00584)))) - .5;
}

void fragment() {
	vec3 n = normalize(outward);
	vec3 sun = normalize(vec3(-.45,.79,.48));
	sun.xy = mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt))) * sun.xy;
	float light = max(0., dot(n,sun));
	float ambient = .5 + .5 * n.z;
	float glint = max(0., dot(n, normalize(sun + vec3(0.,0.,1.))));
	float grit = noise(point.xy * 3. + point.z) + .45 * noise(point.xy * .55 + point.z * .1);
	float kind = UV2.x;
	vec3 c = COLOR.rgb;
	if (kind < .5) {
		// Ink, a pasted title strip and engraved ruling follow the actual turns.
		float x = abs(point.x);
		float stripe = abs(x-78.);
		float edge = smoothstep(72.,89.,x);
		float fibre = .035 * sin(4.6*point.y + 2.*sin(.21*point.x) + point.z);
		float bloom = sin(.15 * point.z + sin(.18 * point.x)) * .034;
		c *= vec3(1.,.969,.929) - vec3(.16,.265,.30) * edge;
		c = mix(c,dye.rgb, .91 * (1. - smoothstep(1.8,2.3,stripe)));
		float twin = abs(stripe-4.4);
		c = mix(c,vec3(.57,.24,.11), .83 * (1. - smoothstep(.36,.86,twin)));
		vec2 stamp = (UV - vec2(-30.,1.)) / vec2(85.,40.);
		float mask = max(abs(stamp.x),abs(stamp.y));
		c *= .63 + .37 * smoothstep(.5,.56,mask);
		if(mask < .5) {
			c = texture(band, .5 + stamp * vec2(1.,-1.)).rgb;
		}
		float seal = length(UV - vec2(40.,-4.));
		float occlusion = (.66 + .34*smoothstep(13.,19.,abs(point.x-37.))) * (.42 + .58*smoothstep(19.,26.,seal));
		c *= (1. + fibre + bloom + .16*grit) * (vec3(.29,.24,.205) + .30*ambient + .58*light) * occlusion;
		c += vec3(.045,.037,.023) * pow(glint,8.);
	} else if (kind < 1.5) {
		c *= .47 + .34*light + .20*ambient + .15*grit;
	} else if (kind < 2.5) {
		// A turned surface catches the bright window, the dark rail and the table.
		vec3 reflected = reflect(vec3(0.,0.,-1.),n);
		float sky = smoothstep(-.35,.65,reflected.y);
		float rail = smoothstep(.02,.38,abs(reflected.y+.36));
		float rim = pow(max(0.,1.-abs(n.z)),3.);
		c *= (.38 + .51*sky + .43*light + .09*grit) * (.56 + .44*rail);
		c += vec3(1.,.89,.56) * (.77*pow(glint,22.) + .28*rim + .21*pow(sky,7.));
	} else if(kind < 3.5) {
		float weave = .08*sin(5.*UV.y) + .055 * sin(4.*UV.x);
		c *= .47 + .61*light + .06*grit + weave;
	} else if(kind < 4.5) {
		float twist = .5 + .5 * cos(UV.x * 6. + UV.y * 1.96);
		c *= (.63 + .45*twist) * (.52 + .65*light + .13*grit);
		c += vec3(.29,.19,.093) * pow(glint,7.) * twist;
	} else {
		c *= .59 + .55*light + .10*grit;
		c += vec3(.57,.32,.21)*pow(glint,16.) + vec3(.17,.033,.011) * pow(max(0.,1.-n.z),2.);
	}
	ALBEDO = c * (1. + .074*raised);
}
