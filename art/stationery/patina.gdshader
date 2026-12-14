shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform float finish = 0.6;
uniform bool translucent = false;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

float freckle(vec3 p) {
	p = fract(p * vec3(.0971, .124, .102));
	p += dot(p, p.zyx + 23.2);
	return fract((p.x + p.z) * p.y) - .5;
}

void fragment() {
	// The same brass appears on the binding, coins, spyglass and writing set.
	float metal = UV.x;
	float smooth_surface = max(metal, 1. - smoothstep(.22, .34, finish));
	float flecks = freckle(floor(point * 1.1));
	float pores = freckle(floor(point * .48));
	vec3 base = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		base = pow(base, vec3(2.2));
	}
	vec3 n = normalize(NORMAL);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	float sheen = pow(1. - clamp(dot(n, VIEW), 0., 1.), 3.);
	float glint = pow(max(0., dot(ray, normalize(vec3(-.93, .12, -.3)))), 26.);
	float daylight = smoothstep(.965, .994, cos(13.0 * atan(ray.z, ray.x)));
	float patina = .95 + .084 * pores + .078 * flecks;
	ALBEDO = base * (patina - .09 * metal);
	ROUGHNESS = mix(finish, .34, metal) + .08 * flecks;
	SPECULAR = .37;
	METALLIC = metal * .36;
	EMISSION = (base + vec3(.11, .125, .125)) * smooth_surface
		* (.04 + .14 * daylight + .23 * sheen + .46 * glint);
	if (translucent) {
		BACKLIGHT = base * .34;
	}
}
