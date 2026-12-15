shader_type canvas_item;
render_mode unshaded;

// The four corners of a patch of pulp, interpolated in sheet coordinates.
float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	vec4 h = fract((cell.xxyy + vec4(0.,1.,0.,1.))*vec4(.1031,.1031,.11369,.11369));
	vec4 x = h.xyxy;
	vec4 y = h.zzww;
	vec4 k = x*(y+33.33)+y*(x+19.71);
	vec4 v = fract((x+y+2.*k)*(x+k));
	return mix(mix(v.x,v.y,f.x),mix(v.z,v.w,f.x),f.y)-.5;
}

float fold(float d) {
	return .055*exp(-abs(d)*.68) - .040*exp(-abs(d-1.7)*.48);
}

void fragment() {
	vec2 p = UV * vec2(1096.,605.);
	vec2 margin = min(UV,1.-UV)*vec2(1096.,605.);
	float broad = grain(p*.008+17.);
	float sizing = grain(p*.036+broad);
	float pulp = grain(p*.162+1.4*sizing);
	float tooth = grain(mat2(vec2(.54,.29),vec2(-.29,.54))*p + pulp*.34);
	float lint = grain(p*vec2(.36,1.76)+p.yx*vec2(-.07,.24));
	vec2 dust = fract(floor(2.*p)*vec2(.1031,.11369));
	float k = dust.x*(dust.y+33.33)+dust.y*(dust.x+19.71);
	float fleck = fract((dust.x+dust.y+2.*k)*(dust.x+k))-.5;
	float weather = .066*broad+.044*sizing+.039*pulp+.037*tooth+.042*lint+.048*fleck;

	// Water dries in a narrow tide line just inside the weathered margin.
	float edge = min(margin.x,margin.y);
	float wear = exp(-max(0.,edge+9.*sizing+4.*pulp+1.6*tooth)/31.);
	float rim = exp(-max(0.,edge+2.4*pulp+1.2*lint)/2.);
	float tide = edge - 39. + 135.*broad + 21.*sizing + 6.*pulp + 2.*tooth;
	float wash = 1.-smoothstep(-18.,1.,tide) + 1.4*exp(-abs(tide)*.38);
	float spots = smoothstep(.44,.65,tooth+.35*pulp+.24*fleck+.21*sizing);

	// Match the four panels and horizontal fold on the chart table.
	vec2 crease = vec2(mod(p.x+137.,274.)-137.,p.y-302.5) + .94*sizing+.55*pulp+.38*tooth;
	float valley = (fold(crease.x)+fold(crease.y))*(1.+sizing+.67*lint);
	vec3 sheet = vec3(.936,.864,.732) + weather - valley;
	sheet -= vec3(.114,.155,.18)*wear + vec3(.125,.153,.16)*rim;
	sheet -= vec3(.029,.043,.057)*wash + vec3(.095,.14,.16)*spots;
	COLOR = vec4(sheet,1.);
}
