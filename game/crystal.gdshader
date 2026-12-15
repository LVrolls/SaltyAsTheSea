shader_type spatial;
render_mode unshaded, cull_disabled;
// A convex crystal catching the two lights over the chart.
void fragment() {
	vec2 p = UV * 2. - 1.;
	float r = length(p);
	if (r > 1.) discard;
	vec2 q = p + vec2(.11,.05);
	float soft = smoothstep(-.14,.7,-p.x - .5*p.y);
	float bevel = smoothstep(.76,1.,r);
	float arc = (1.-smoothstep(.012,.054,abs(length(q)-.66))) * smoothstep(.35,.64,-p.x-p.y);
	float shine = smoothstep(.70,.99,cos(dot(p,vec2(9.,6.)) + .3*r)) * soft;
	ALBEDO = mix(vec3(.035,.19,.23),vec3(.38,.79,.82),soft+bevel*.33)
		+ vec3(1.,.96,.79)*(arc + .3*shine);
	ALPHA = min(1.,.38 + bevel*.39 + .44*arc + .23*shine);
}
