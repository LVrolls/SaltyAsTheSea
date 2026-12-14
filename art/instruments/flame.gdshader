shader_type spatial;
render_mode unshaded, cull_disabled;

varying float height;

void vertex() {
	height = clamp((VERTEX.y - 107.) / 84., 0., 1.);
	VERTEX.x += height * height * (4. * sin(TIME * 4.5) + 3. * cos(TIME * 8.3));
	VERTEX.y += height * (3. * sin(TIME * 5.7) + 2. * sin(TIME * 9.8));
}

void fragment() {
	float hot = clamp(dot(NORMAL, VIEW) + .27 - height * .9, 0., 1.);
	vec3 color = mix(vec3(1., .25, .035), vec3(1., .85, .27), smoothstep(.0, .59, hot));
	ALBEDO = mix(color, vec3(1., 1., .94), smoothstep(.46, .88, hot));
}
