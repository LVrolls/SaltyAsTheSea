shader_type spatial;
render_mode blend_mix, cull_back, unshaded, depth_draw_never;

uniform bool dome = false;
varying vec3 local;
void vertex() {
	local = VERTEX;
}

void fragment(){
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float fresnel = pow(1. - clamp(dot(VIEW, NORMAL), 0., 1.), 2.6);
	float glint = pow(max(0., dot(reflected, normalize(vec3(-.98, .24, .03)))), 30.);
	float tube = atan(local.x, local.z);
	float stroke = smoothstep(.974, .999, cos(tube * 2.9 + 2.55));
	float falloff = exp(-pow(abs((local.y - 132.) / 54.), 2.));
	float rim = pow(max(0., 1. - abs(sin(tube * 1.91 - .72))), 54.);
	float reflection = .31 * glint + .37 * fresnel;
	reflection += dome ? 0. : falloff * (.39 * stroke + .17 * rim);
	ALBEDO = dome ? vec3(.84, .93, 1.) : vec3(1., .85, .61);
	ALPHA = clamp(.043 + reflection, 0., .79);
}
