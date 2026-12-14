shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = distance(UV, vec2(.5));
	float pulse = .94 + .036 * sin(TIME * 5.7) + .024 * sin(TIME * 9.8);
	ALBEDO = vec3(1., .45, .087);
	ALPHA = (exp(-d*d*29.) * .56 + exp(-d*d*158.) * .5) * pulse;
}
