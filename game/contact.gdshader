shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

void fragment() {
	float r = length(2.0*UV-1.0);
	ALBEDO = vec3(.044,.02,.01);
	ALPHA = .70*(1.0-smoothstep(.54,1.0,r));
}
