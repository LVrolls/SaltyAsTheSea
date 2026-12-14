shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform float storm;
float drops(vec2 p, float rate) {
	p.x += .14*p.y;
	p *= vec2(227.,9.);
	float column = floor(p.x);
	float h = fract(sin(column * 14.832) * 2751.);
	p.y -= TIME * rate * (1. + .3*h) + h*164.;
	float y = fract(p.y);
	float streak = (1. - smoothstep(.04,.35,abs(fract(p.x)-.5)));
	return streak * smoothstep(.0,.27,y) * (1. - smoothstep(.27,.31,y)) * step(.38,h);
}
void fragment() {
	float rain = drops(UV,6.0) + .67*drops(UV*1.7+vec2(.23,.22),7.8);
	ALBEDO = vec3(.82,.9,.96);
	ALPHA = min(1.,rain) * storm * .46;
}
