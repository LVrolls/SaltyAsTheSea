shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

// The tiny highlights on turned brass come from the reflected cabin windows.
// Keep this independent of a sky cubemap so it works on the compatibility renderer.
varying vec3 model_point;

void vertex() {
	model_point = VERTEX;
}

float dust(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 reflection = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	float panel = pow(max(0., dot(reflection, normalize(vec3(-1., .46, .04)))), 16.);
	float lamp = pow(max(0., dot(reflection, normalize(vec3(.08, .41, -.91)))), 26.);
	float stripe = smoothstep(.97, .997, cos(13. * atan(reflection.z, reflection.x)));
	float edge = pow(1. - clamp(dot(VIEW, n), 0., 1.), 3.);
	float grain = dust(floor(model_point * 1.8)) - .5;
	float turned = .04 * sin(model_point.y * 5. + grain)
		+ .018 * sin(length(model_point.xz) * 4.8);
	float reflection_strength = .055 + .18 * edge + .32 * stripe
		+ .42 * panel + .5 * lamp + .13 * smoothstep(.26, .44, reflection.y);
	vec3 base = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		base = pow(base, vec3(2.2));
	}
	ALBEDO = base * (.81 + .10 * grain + turned);
	METALLIC = .45;
	SPECULAR = .55;
	ROUGHNESS = .32 + grain * .075;
	EMISSION = base * reflection_strength * (1. + grain * .065);
}
