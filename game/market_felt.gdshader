shader_type canvas_item;
render_mode unshaded;

// Local pixels on the workbench. Each rect stores centre and half-extents.
uniform vec2 extent;
uniform vec4 frame;
uniform vec4 cloth;
uniform vec4 tray;
uniform sampler2D walnut : source_color, filter_linear, repeat_enable;

float inside(float d) {
	return 1.0 - smoothstep(-0.72, 0.72, d);
}

float line_at(float d, float width) {
	return inside(abs(d) - width);
}

float box_dist(vec2 p, vec4 rect, float radius) {
	vec2 q = abs(p - rect.xy) - rect.zw + radius;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

// Value noise fixed to the work, independent of the camera or game clocks.
float nap(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec4 x = fract((cell.x + vec4(0.,1.,0.,1.)) * .1031);
	vec4 y = fract((cell.y + vec4(0.,0.,1.,1.)) * .11369);
	vec4 k = x*(y+33.33)+y*(x+19.71);
	vec4 v = fract((x+y+2.*k)*(x+k));
	return mix(mix(v.x,v.y,f.x),mix(v.z,v.w,f.x),f.y)-.5;
}

vec3 baize(vec2 p, float d) {
	vec2 uv = (p-cloth.xy) / cloth.zw;
	vec2 bias = mat2(vec2(.81,.586),vec2(-.586,.81))*p;
	float bloom = nap(bias*.011);
	float pile = nap(bias*vec2(.045,.126)+bloom);
	float fuzz = nap(bias*vec2(.32,.89)+.36*pile);
	float lint = nap(p+17.4);
	float fleck = smoothstep(.33,.73,lint+.52*fuzz);
	// Scrubbed wool takes the light differently across and along the warp.
	float patina = .031*bloom+.042*pile+.090*fuzz+.067*lint+.046*fleck;
	float light = 1.01 - .135*dot(uv,uv) - .095*uv.x - .07*uv.y;
	vec3 color = vec3(.062,.337,.268)*light + vec3(.90,1.18,.93)*patina;
	color += vec3(.022,.042,.015)*exp(-dot(uv+.43,uv+.43)*2.6);
	// The lip shades the wool at the back and along the left side.
	float occlusion = max(0.,-box_dist(p-vec2(3.,5.),cloth,18.));
	color *= (1.-.54*exp(-occlusion*.14))*(1.-.40*exp(d*.043));
	float seam = -box_dist(p,cloth,33.)-13.+.36*fuzz;
	float thread = line_at(seam,.67) + .67*line_at(seam-3.5,.38);
	color = mix(color,vec3(.86,.72,.41)+patina,thread*(.66+.32*lint));
	return color;
}

vec3 gold(float v) {
	return mix(vec3(.24,.105,.046),vec3(.98,.68,.30),clamp(v,0.,1.))
		+ vec3(.42,.61,.64)*max(v-.79,0.);
}

// Fold coordinates into the four corners. A fitted brass shoe has a scalloped
// tail on each arm, a chased border, a cut lozenge and a slotted screw.
vec3 shoe(vec3 wood, vec2 p, vec4 rect, float edge, bool small) {
	vec2 sign_xy = sign(p-rect.xy);
	vec2 a = rect.zw - abs(p-rect.xy);
	float arm = max(a.x,a.y);
	float across = min(a.x,a.y);
	float span = small ? 48. : 77.;
	float band = small ? 12. : 14.;
	float ridge = max(0.,1.-abs(arm-span+9.)/8.);
	float bevel = clamp((arm-28.)*.25,0.,1.);
	float inset = abs(across-band)-mix(band-3.,band*.49,bevel)+ridge*2.5;
	float tip = length(vec2(arm-span,across-band))-band*.49;
	float outline = min(max(inset,arm-span),tip);
	outline = max(max(outline,3.-edge),length(max(vec2(26.)-a,0.))-23.);
	float rolled = min(outline,length(a-vec2(small ? 17. : 18.))-10.75);
	float brushed = .15*nap(vec2(arm*.14,across))+.13*nap(p);
	float shine = .59+.16*sin(dot(p,vec2(.106,.073)))+.09*sin(dot(p,vec2(.023,-.204)));
	float shine_band = exp(-abs(dot(a,vec2(.9,1.18))-48.)*.12);
	vec3 brass = gold(shine+.44*shine_band+brushed);
	brass = mix(brass,gold(1.18),line_at(rolled+.95,.60)*.90);
	brass *= 1.-.53*line_at(rolled+2.55,.37);
	float diamond = abs(arm-(span+30.)*.5)*.33+abs(across-band);
	brass = mix(brass,gold(.085),inside(diamond-3.25));
	brass = mix(brass,gold(1.15),inside(diamond-1.55));
	float tack = length(vec2(arm-span,across-band));
	brass = mix(brass,gold(.16),inside(tack-2.9));
	brass = mix(brass,gold(1.13-.27*tack),inside(tack-1.85));
	vec3 base = mix(wood*(1.-.57*inside(rolled-1.35)),brass,inside(rolled));
	vec2 b = (a-vec2(small ? 17. : 18.))*sign_xy;
	float r = length(b);
	float spin = dot(sign_xy,vec2(1.27,.42)) + (small ? .57 : 0.);
	float cut = abs(dot(b,vec2(cos(spin),sin(spin))));
	base *= 1.-.67*inside(length(b-vec2(.9,1.6))-8.4);
	base = mix(base,gold(.14),inside(r-8.65));
	base = mix(base,gold(.62+.036*(b.x+b.y)),inside(r-7.6));
	base = mix(base,gold(.02),inside(r-6.62));
	float luster = 1.-.076*(b.x+b.y)-.009*r*r+.33*exp(-length(b+2.));
	base = mix(base,gold(luster),inside(r-5.52));
	return mix(base,gold(.04),inside(max(r-4.95,cut-.86)));
}

// Inlaid mariner’s rose on the centre of each moulding, cut in two tones.
vec3 rose(vec3 wood, vec2 p, float glint) {
	vec2 a = abs(p);
	float d = length(p);
	float wing = a.x + a.y*3.6;
	vec3 rim = mix(wood, gold(.18), inside(wing-42.));
	rim = mix(rim, gold(glint+.17), inside(wing-36.));
	rim = mix(rim, gold(.03), inside(wing-29.));
	rim = mix(rim, gold(.91), inside(wing-18.));
	rim = mix(rim, gold(.09), inside(d-10.6));
	rim = mix(rim, gold(.97 + .03*p.y), inside(d-9.5));
	rim = mix(rim, vec3(.036,.138,.13), inside(d-8.15));
	vec2 b = abs(vec2(p.x-p.y,p.x+p.y))*.707;
	float rays = min(min(a.x,a.y)*3.3+max(a.x,a.y), min(b.x,b.y)*3.3+max(b.x,b.y)+1.65);
	return mix(rim,gold(1.16-.042*p.y),inside(rays-8.45));
}

vec3 timber(vec2 p, vec4 rect, float edge, bool small) {
	vec2 q = p - rect.xy;
	vec2 gap = rect.zw - abs(q);
	vec2 grain = (!small && gap.x < gap.y) ? p.yx : p;
	vec2 uv = grain / vec2(1540.,770.) + (small ? vec2(.1,-.43) : vec2(.065,.14));
	vec3 wood = texture(walnut,uv).rgb;
	float mottling = nap(p*.046);
	float grit = nap(p);
	float raking = .5+.5*sin(.013*p.x+.008*p.y+.33*mottling);
	float warm = .21*mottling + .23*grit + .16*raking;
	vec3 board = wood * vec3(.93,.84,.82) + vec3(.036,.012,.018);
	board *= (small ? .79-.23*q.y/rect.w : .97)+.12*raking;
	float face = gap.x<gap.y ? -sign(q.x)*.67 : -sign(q.y);
	// A polished, rounded edge catches the window along the upper moulding.
	board *= .52+.48*smoothstep(0.,6.,edge);
	board += vec3(.56,.37,.19)*exp(-abs(edge-2.5)*.64)*(.72+.61*face+warm);
	board *= 1.-.66*line_at(edge-6.,.79);
	board += vec3(.28,.18,.09)*line_at(edge-7.45,.43);
	float inlay = small ? 10. : 14.;
	float gild = .54+warm+.30*sin(p.x*.038+p.y*.015);
	board = mix(board,gold(gild),line_at(edge-inlay,.73));
	if (!small) {
		board = mix(board,gold(gild),line_at(edge-17.,.30));
		float along = gap.x < gap.y ? q.y : q.x;
		if (abs(along)<44.) {
			board = rose(board,vec2(along,edge-14.4),gild);
		}
	}
	if (max(gap.x,gap.y)<91.) {
		board = shoe(board,p,rect,edge,small);
	}
	return board;
}

void fragment() {
	vec2 p = UV * extent;
	float rim = box_dist(p,frame,26.);
	float skirt = box_dist(p-vec2(0.,10.),frame,26.);
	float cast = box_dist(p-vec2(7.,16.),frame,26.);
	float shadow = .73*(1.-smoothstep(-9.,20.,cast));
	vec3 color = vec3(.035,.013,.008);
	float alpha = max(shadow,inside(min(skirt,rim)));
	if (skirt < .8 && rim > -.8) {
		color = mix(color,vec3(.25,.102,.051)*(.72+.31*nap(p*.25)),inside(skirt));
		color += vec3(.22,.12,.044)*line_at(skirt+3.,.60);
	}
	if (rim < .8) {
		float d = box_dist(p,cloth,18.);
		float rail = box_dist(p,tray,19.);
		vec3 top;
		if (rail < -.8) {
			// No need to sample the felt under the solid part of the tray.
			top = vec3(0.);
		} else if (d < -.70) {
			top = baize(p,d);
		} else {
			top = timber(p,frame,-rim,false);
			top = mix(top,gold(.84+.22*sin(.02*p.x+.024*p.y)),line_at(d-5.,1.04));
			top *= .25+.75*smoothstep(0.,4.,d);
		}
		float foot = box_dist(p-vec2(0.,6.),tray,19.);
		float ambient = box_dist(p-vec2(4.,9.),tray,19.);
		top *= .27+.73*smoothstep(-3.,15.,ambient);
		top = mix(top,vec3(.19,.072,.036)+vec3(.18,.094,.053)*line_at(foot+2.,.69),inside(foot));
		if (rail < .8) {
			top = mix(top,timber(p,tray,-rail,true),inside(rail));
		}
		color = mix(color,top,inside(rim));
	}
	COLOR = vec4(color,alpha);
}
