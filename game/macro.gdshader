shader_type spatial;
// The lens sits in front of the tabletop. Resolve a small disc of confusion
// from the real depth buffer, leaving the paint at the focal plane sharp.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D plate : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float focus;
uniform float span;
uniform float aperture = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1., 1.);
}
void fragment() {
	vec2 p = SCREEN_UV;
	float z = textureLod(depth, p, 0.).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = 2. * z - 1.;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(p * 2. - 1., z, 1.);
	float distance_to_glass = -v.z / v.w;
	float offset = abs(distance_to_glass - focus) / span;
	float circle = smoothstep(.195, .82, offset) * aperture;
	vec2 q = (p - .5) * vec2(1.67, 1.64);
	float r = dot(q,q);
	float lod = circle * 2.7;
	vec3 paper = textureLod(plate,p,lod).rgb;
	if (circle > .04) {
		vec2 step_uv = circle * vec2(.0015, .0024);
		vec3 bokeh = vec3(0.);
		for (int i=0;i<6;i++) {
			float a = float(i) * 1.04719755;
			bokeh += textureLod(plate,p+vec2(cos(a),sin(a))*step_uv,lod*.8).rgb;
		}
		paper = mix(paper,bokeh/6.,.74);
	}
	paper *= 1.0 - .29 * smoothstep(.31,1.52,r);
	ALBEDO = paper;
	ALPHA = 1.;
}
