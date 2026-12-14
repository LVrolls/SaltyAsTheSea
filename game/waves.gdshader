shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

uniform sampler2D ripple_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D foam_tex : repeat_enable, filter_linear_mipmap;
uniform float radius;
uniform vec3 sun_direction = vec3(-0.34, 0.08, -1.0);
varying vec3 surface_m;
varying vec2 slope;

// Displacement and gradient of a travelling swell, measured in metres.
void swell(vec2 p, vec2 dir, float k, float height, float phase,
		inout vec3 offset, inout vec2 gradient) {
	float a = dot(p, dir) * k - TIME * sqrt(9.81 * k) * 0.65 + phase;
	float c = height * cos(a);
	offset.xz -= dir * c * 0.74;
	offset.y += height * sin(a);
	gradient += dir * c * k;
}

void vertex() {
	// Concentrate triangles where individual crests are visible.
	float angle = UV.x * TAU;
	float r = UV.y * UV.y * radius * 0.001;
	vec2 p = vec2(sin(angle), cos(angle)) * r;
	float near = 1.0 - smoothstep(15.0, 45.0, r);
	vec3 offset = vec3(0.0);
	vec2 gradient = vec2(0.0);
	swell(p, vec2(0.32, -0.95), 0.54, 0.205, 1.5, offset, gradient);
	swell(p, vec2(-0.72, -0.69), 0.93, 0.102, 4.8, offset, gradient);
	swell(p, vec2(-0.1, -0.995), 1.68, 0.064, 2.2, offset, gradient);
	swell(p, vec2(0.56, -0.83), 2.9, 0.029 * near, 0.0, offset, gradient);
	swell(p, vec2(0.89, 0.46), 4.4, 0.014 * near, 1.1, offset, gradient);
	offset *= 1.0 - smoothstep(41.0, 116.0, r);
	slope = gradient;
	surface_m = vec3(p.x, 0.0, p.y) + offset;
	VERTEX = surface_m * 1000.0;
}

vec2 ripple(vec2 uv) {
	return texture(ripple_tex, uv, -1.25).rg * 2.0 - 1.0;
}

void fragment() {
	vec3 to_eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 sun = normalize(sun_direction);
	vec2 p = surface_m.xz;
	float d = length(p);
	vec2 long_wind = ripple(p * vec2(0.065, 0.118) + TIME * vec2(0.008, 0.047));
	vec2 cross_wind = ripple(p.yx * vec2(0.25, 0.16) + TIME * vec2(0.054, -0.025)).yx;
	vec2 capillary = ripple(p * vec2(0.41, 0.73) + TIME * vec2(-0.044, 0.089));
	vec2 waves = slope + long_wind * 0.54 + cross_wind * 0.34 + capillary * 0.24;
	vec3 n = normalize(vec3(-waves.x, 1.0, -waves.y));
	vec3 sky_ray = reflect(-to_eye, n);
	float view_angle = max(0.0, dot(n, to_eye));
	float fresnel = 0.05 + 0.83 * pow(1.0 - view_angle, 4.0);

	// Cool water under a luminous west sky. The side of each wave facing
	// away from the setting sun picks up a translucent green rim.
	float crest = smoothstep(-0.28, 0.36, surface_m.y);
	float backlight = max(0.0, -dot(n, sun)) * crest;
	vec3 water = mix(vec3(0.022, 0.093, 0.125), vec3(0.034, 0.24, 0.27), crest);
	water += vec3(0.095, 0.32, 0.28) * backlight;
	float west = max(0.0, dot(normalize(-to_eye.xz), normalize(sun.xz)));
	float horizon = pow(west, 11.0);
	vec3 sky = mix(vec3(0.36, 0.42, 0.48), vec3(0.67, 0.38, 0.21), horizon);
	sky = mix(sky, vec3(0.15, 0.32, 0.43), smoothstep(0.0, 0.65, sky_ray.y));
	vec3 color = mix(water, sky, fresnel);

	// Fragmented whitecaps break up along the high points of the swells.
	float froth = texture(foam_tex, p * vec2(0.20, 0.53) + TIME * vec2(0.016, 0.083)).r;
	float bubbles = texture(foam_tex, p.yx * 1.39 + TIME * vec2(0.12, -0.025)).r;
	float foam = smoothstep(0.84, 1.02, froth * 0.62 + bubbles * 0.25 + crest * 0.38);
	color = mix(color, vec3(0.64, 0.69, 0.67), foam);

	// Broad amber reflections surround the narrow line of bright glints.
	vec3 delta = sky_ray - sun;
	float error = dot(delta, delta);
	float glow = exp(-error * 31.0);
	float spark = exp(-error * 430.0);
	color += vec3(0.75, 0.315, 0.052) * glow;
	color += vec3(1.85, 1.18, 0.53) * spark;
	vec3 haze = mix(vec3(0.16, 0.19, 0.21), vec3(0.29, 0.22, 0.18), horizon);
	color = mix(color, haze, smoothstep(27.0, 110.0, d) * 0.75);
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}
