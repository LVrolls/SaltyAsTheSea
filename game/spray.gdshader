shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D chart : source_color, filter_linear, repeat_disable;
uniform sampler2D froth : repeat_enable, filter_linear_mipmap;
uniform vec4 weather; // rain, impact, elapsed time, time since first strike
uniform bool soft;
varying vec4 state;
varying vec2 paper;
varying vec2 local;

// The force of the impact is directed inward, away from the rail.
vec2 inward(vec3 base) {
	return normalize(vec2(-base.x,-base.z-85.));
}

// A curved sheet of brine runs towards the captain. The leading lip folds
// back over the thin wake before the water falls past the edge of the desk.
vec3 breaker(vec2 uv, float t) {
	float theta = -.156 + 1.83 * uv.x + .23*t;
	float along = 20.*uv.x + 1.1*sin(12.*uv.x+.7);
	float chop = sin(along + 3.*t) + .49*sin(2.7*along - 6.*t) + .21*sin(97.*uv.x);
	float crest = smoothstep(.22,.79,uv.y) * (1.-.93*smoothstep(.79,1.,uv.y));
	float height = (33.+10.*chop+18.*sin(10.*uv.x)*sin(10.*uv.x)) * crest;
	float reach = 24. + 1030.*t;
	float depth = (uv.y-.72) * (reach*1.16+9.*chop) + 9.*crest;
	float run = reach + depth + 6.*chop;
	vec2 front = vec2(-1.28*cos(theta)-.15, sin(theta)+.125) * run;
	return vec3(front.x, height + 2.*uv.y, front.y);
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec2 q = 2. * UV - 1.;
	vec4 info = INSTANCE_CUSTOM;
	float kind = info.a;
	float radius = info.g;
	float seed = info.b;
	float age = (fract(weather.z * (.32 + .18 * seed) + info.r) - .10) / (.32 + .18 * seed);
	float amount = max(weather.x, .76 * weather.y);
	vec3 velocity = vec3(0.);
	if (kind > 4.5) {
		age = weather.w - (base.x < 0. ? .079 : 0.);
		amount = weather.y;
		base.x += soft ? 62. * sign(base.x) : 0.;
		base.xz += inward(base) * 32.;
	}
	vec3 pos = base;
	local = q;
	if (kind < .5) {
		// Viewed obliquely, the footprint flattens and follows the paper.
		float scale = radius * (1. + .28 * exp(-max(0.,age) * 16.) * sin(44. * age));
		amount *= step(0.,age) * (1. - smoothstep(1.38,1.99,age));
		local *= 2.38;
		pos.xz += local * scale * vec2(.94 + seed * .21, 1.12 - seed * .11);
	} else if (kind > 16.5) {
		// The two pieces meet at the little step from leather to wood.
		pos.x = 151. + 377. * q.x;
		pos.z = info.r < .5 ? mix(246.,295.,UV.y) : mix(295.,352.,UV.y);
		pos.y = info.r < .5 ? 4.52 : .89;
		local = pos.xz - vec2(288.,246.);
		amount = sqrt(amount);
	} else if (kind > 14.5) {
		float t = max(age,0.);
		vec2 uv = kind > 15.5 ? vec2(info.r,.74) : UV;
		pos += breaker(uv,t);
		amount *= smoothstep(.005,.094,t) * (1.-smoothstep(.253,.428,t));
		amount *= smoothstep(.0,.17,uv.x) * (1.-smoothstep(.73,1.,uv.x));
		if (kind > 15.5) {
			// Beads lifted clear of the faster moving lip.
			float fly = t - .016 - .132*info.g;
			float lift = 230. + 710.*seed;
			pos.y += fly * (lift - 3590.*fly);
			pos.xz += vec2(-262.*seed, 368.*info.g) * fly;
			amount *= smoothstep(.0,.018,fly) * (1.-smoothstep(.75,1.,3590.*fly/lift));
			float r = 1.13 + 2.48*fract(seed*87.);
			pos += INV_VIEW_MATRIX[0].xyz * q.x * r + INV_VIEW_MATRIX[1].xyz * q.y * r*1.18;
			kind = 5.;
		} else {
			local = uv;
		}
	} else if (kind > 13.5) {
		// A spreading film beneath the breaking rim.
		pos.xz += q * (83. + 106. * smoothstep(.0,.47,age));
		amount *= smoothstep(.0,.12,age);
	} else if (kind > 12.5) {
		float a = UV.x * TAU;
		float h = UV.y;
		float crest = .5+.5*sin(13.*a+1.4*sin(5.*a)+seed+.4*sin(a*23.));
		float run = sin(7.*a+seed)+.46*sin(25.*a+seed);
		float tip = pow(crest,5.) * (.57+.31*sin(3.*a));
		float arc = smoothstep(.0,.092,age) * (1.-smoothstep(.14,.31,age));
		float size = 57.+ 232.*age + run*8. + h*(h*(16.+28.*tip)-6.);
		pos.xz += vec2(cos(a),sin(a)) * size + inward(base) * 21.*h;
		pos.y += h * arc * (31.+12.*run+52.*tip+3.*sin(38.*a+age*13.));
		amount *= arc;
		local = vec2(a,h);
	} else {
		if (kind < 1.5) {
			float gust = sin((weather.z-age)*3.17);
			velocity = vec3(1240.+535.*seed+215.*gust, -3270.-620.*seed, -310.);
			pos += velocity * age;
			radius = .93 + .16 * radius;
			amount *= smoothstep(-.176,-.062,age) * (1.-smoothstep(-.014,0.,age));
		} else if (kind < 4.5) {
			// The rain crown breaks into three shorter, ballistic arcs.
			float angle = seed * TAU + kind * 2.12;
			float lift = 213. + radius * 47. + 70. * sin(angle*4.);
			velocity = vec3(cos(angle)*176.+37., lift, sin(angle)*176.);
			pos += age * velocity;
			pos.y -= 3340. * age * age;
			velocity.y -= 6680. * age;
			radius *= .36;
			amount *= step(0.,age) * smoothstep(0.,8.,pos.y-base.y);
		} else {
			// A wave breaks over the coaming. Water leaves in narrow fingers,
			// then breaks apart as the fast tips outrun the heavy droplets.
			float finger = kind - 5.;
			float hash = fract((seed + .3183) * (finger*finger + 6.) * 47.31);
			age -= .052 * info.r + .04 * hash + .008 * finger;
			float angle = (info.g - .5) * (seed < .33 ? TAU : 3.92) + .145 * (hash - .5) * finger;
			vec2 axis = inward(base);
			vec2 dir = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle))) * axis;
			pos.xz += dir * (52. + 17. * hash);
			vec2 run = dir * (139. + 435. * seed + 213. * hash) + axis * 215.;
			velocity = vec3(run.x, (742. + 1220. * info.r) * (1.11 - .073*finger - .17*hash), run.y);
			float flight = velocity.y / 3740.;
			radius = (1.24 + 4.83*hash*hash) * (1.-.055*finger);
			if (age > flight) {
				// A returning bead strikes the same plane it sprang from.
				pos.xz += run * flight;
				kind = 0.;
				age -= flight;
				local *= 2.4;
				amount *= .79 * (1.-smoothstep(.27,.61,age));
				if (abs(pos.x) > 514. || abs(pos.z+85.) > 324.) {
					amount = 0.;
				}
				pos.xz += local * radius;
			} else {
				pos += velocity * age;
				pos.y -= 3740. * age * age;
				velocity.y -= 7480. * age;
				amount *= smoothstep(0.,.019,age) * smoothstep(0.,12.,pos.y-base.y);
			}
		}
		// Project velocity into the plane of the lens for the exposure trail.
		if (kind > .5) {
			vec3 eye = INV_VIEW_MATRIX[2].xyz;
			vec3 axis = velocity - eye * dot(eye,velocity);
			float stretch = length(axis) * (kind < 1.5 ? .011 : .0046);
			axis = normalize(axis + vec3(.001,0.,0.));
			pos += axis * q.y * (radius + stretch) + cross(eye,axis) * q.x * radius;
		}
	}
	if (soft) {
		amount *= kind < .5 ? .77 : .38;
	}
	// Only collapse complete billboards. Pulling the faded ends of a
	// continuous mesh to its origin would stretch the foam into triangles.
	VERTEX = kind > 12.5 || amount > .001 ? pos : base;
	state = vec4(kind, amount, age, seed);
	paper = (pos.xz + vec2(548.,416.)) / vec2(1096.,662.);
}

void fragment() {
	vec2 q = local;
	float amount = state.y;
	float age = state.z;
	float seed = state.w;
	vec3 col;
	float opacity;
	if (state.x < .5) {
		float r = length(q);
		float aa = clamp(.42 * fwidth(r),.04,.38);
		float jag = .053 * sin(dot(q,vec2(4.1,1.78))+seed*38.) * sin(q.y*5.1+seed*8.);
		r += jag;
		float soak = 1.08 + .87 * smoothstep(.0,1.52,age);
		float stain = 1. - smoothstep(soak-.54,soak+.24,r+2.9*jag);
		float pearl = 1.-smoothstep(.37,1.79,age);
		float drop = 1.-smoothstep(1.-aa,1.+aa,r);
		float lip = smoothstep(.49,.97,r) * drop;
		float focus = smoothstep(.37,.79,dot(q,vec2(.44,.9))) * drop;
		float sky = 1.-smoothstep(.02,.19+aa,length(q+vec2(.31,.48)));
		float gleam = 1.-smoothstep(.05,.17+aa,abs(r-.78));
		gleam *= smoothstep(.25,.72,-q.y-.66*q.x) * .61;
		// A shallow lens draws the chart inward. Keep dark strokes visible
		// even along the silvered rim, where the specular term peaks.
		bool page = all(greaterThan(paper,vec2(0.))) && all(lessThan(paper,vec2(1.)));
		vec4 ink = texture(chart,paper);
		vec4 bent = texture(chart,paper-.0012*q);
		float writing = page ? ink.a - ink.r : 0.;
		float refraction = page ? max(0.,bent.a-bent.r) : 0.;
		float dark = .185 * stain + pearl * (lip * .44 + .087 * drop + .45*refraction*drop);
		float bright = pearl * max(1.17*sky + gleam,.58*focus);
		col = mix(vec3(.048,.113,.131),vec3(.83,.961,1.),smoothstep(.06,.55,bright));
		opacity = max(dark,bright) * (1. - .87*writing);
	} else if (state.x < 1.5) {
		float trail = (1.-smoothstep(.12,1.,abs(q.x))) * smoothstep(-1.,.92,q.y);
		col = vec3(.76,.89,.99);
		opacity = .75 * trail;
	} else if (state.x > 16.5) {
		// At the roll the flow forks. The fast branch follows the vellum,
		// while the slower one spills over the pad and beads along the grain.
		float patch = texture(froth,q/vec2(1240.,716.)).r - .5;
		float along = q.x + .72*q.y + 46.*patch + 13.*sin(q.y*.091);
		float run = abs(along) * (along < 0. ? 1. : 1.68);
		float t = age - .067 - run*.00078 - .00056*q.y;
		float crest = 1.-smoothstep(.0,.074,abs(t-.018));
		float grain = texture(froth,q/vec2(386.,166.) - vec2(age*.04,0.)).r;
		float lap = q.y - 16. - 6.*sin(.049*q.x) - 9.*smoothstep(.0,.36,t);
		float spill = q.y - 71. - 9.*sin(.023*q.x) - 15.*smoothstep(.02,.35,t);
		float depth = 37. - run*.101 + 8.*crest;
		float d = min(abs(lap)-max(depth,8.),abs(spill)-.89*depth) + 71.*patch + 14.*grain;
		float edge = 1.-smoothstep(.65,4.,abs(d));
		float film = 1.-smoothstep(.0,6.,d);
		float foam = smoothstep(.49,.73,grain + .13*crest);
		float shine = max(edge*(.32+foam), film*(.24+.53*crest)*foam);
		col = mix(vec3(.015,.065,.082),vec3(.81,.951,1.),shine);
		opacity = (.45*film+.36*shine) * smoothstep(-.026,.025,t) * (1.-smoothstep(.22,.63,t));
		opacity *= smoothstep(0.,17.,min(q.y,106.-q.y)) * (1.-smoothstep(317.,413.,run));
	} else if (state.x > 14.5) {
		vec2 p = q * vec2(.71,.26) - vec2(age*.14,age*.73);
		float foam = texture(froth,p).r;
		float air = texture(froth,p*3.94+vec2(0.,age)).r;
		float rip = q.y + .23*(foam-.5)+.1*(air-.5);
		float roll = 1.-smoothstep(.04,.19,abs(rip-.74));
		float curl = 1.-smoothstep(.012,.07,abs(rip-.85));
		float veins = smoothstep(.522,.71,foam+.46*(air-.5));
		float white = smoothstep(.59,.96,.45*roll+.86*foam+.42*(air-.45));
		col = mix(vec3(.036,.174,.226),vec3(.41,.702,.796),.53*foam+.38*roll);
		col = mix(col,vec3(.945,1.,1.),max(max(curl,white),veins));
		opacity = (.23 + .26*foam + .49*roll + .31*veins) * smoothstep(.0,.34,rip);
		opacity *= 1.-smoothstep(.82,.99,rip);
	} else if (state.x > 13.5) {
		float eddy = sin(q.x*11.+sin(q.y*7.)) + .41*sin(q.y*27.+q.x*6.7);
		float r = length(q) + .055*eddy;
		float rim = 1.-smoothstep(.0,.034,abs(r-.78));
		float film = 1.-smoothstep(.66,.85,r);
		float sparkle = smoothstep(.25,.97,eddy) * rim;
		vec4 ink = texture(chart,paper);
		vec2 edge = min(paper,1.-paper);
		float mask = smoothstep(0.,.034,min(edge.x,edge.y));
		col = mix(vec3(.039,.141,.169),vec3(.73,.94,1.),sparkle);
		opacity = (.21*film+.49*rim) * mask * (1.-.89*(ink.a-ink.r));
	} else if (state.x > 12.5) {
		float glint = .5 + .5 * sin(63.*q.x + 2.*sin(7.*q.x) + 11.*q.y);
		float line = smoothstep(.79,.99,q.y);
		float shine = max(line,.89 * (1.-smoothstep(.016,.19,abs(q.y-.17))));
		col = mix(vec3(.095,.246,.31),vec3(.96,1.,1.),shine+.34*glint);
		opacity = .46 + .57*shine*(.4+glint);
		opacity *= .75+.25*sin(q.x*11.+state.w);
	} else {
		float r = length(q);
		float rim = smoothstep(.4,.97,r);
		float sparkle = 1.-smoothstep(.08,.52,length(q+vec2(.3,.33)));
		col = mix(vec3(.159,.384,.49),vec3(.92,1.,1.),.44+.41*rim+.62*sparkle);
		opacity = (1.-smoothstep(.65,1.,r)) * (.36 + .43*rim + .62*sparkle);
	}
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col,vec3(2.2));
	ALPHA = min(1.,amount * opacity);
}
