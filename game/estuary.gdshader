shader_type spatial;
render_mode cull_disabled;

uniform float clear_sky = 0.0;
varying float haze;

void vertex() {
	// Millimetres in model space, with the origin at the waterline.
	vec3 p = VERTEX * .001;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float green = smoothstep(.01, .12, COLOR.g - COLOR.r);
	VERTEX.x += 90. * green * smoothstep(2., 7., p.y)
		* sin(TIME * 1.54 + p.z * .66 + p.y * .78);
	haze = .69 * smoothstep(22., 108., length(world.xz) * .001);
}

void fragment() {
	vec3 tint = COLOR.rgb;
	vec3 mist = mix(vec3(.79, .58, .41), vec3(.61, .76, .79), clear_sky);
	float lit = 1. - smoothstep(.01, .05, distance(tint, vec3(1., .71, .227)));
	float ember = lit * (.43 + .05 * sin(TIME * 4.5));
	vec3 finish = tint * (1. - haze);
	ALBEDO = OUTPUT_IS_SRGB ? finish : pow(finish, vec3(2.2));
	EMISSION = mist * haze + vec3(.97, .58, .23) * ember;
	ROUGHNESS = .95;
}
