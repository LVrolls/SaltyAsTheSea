shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D painted_sky : source_color, filter_linear, repeat_disable;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform float daylight;
uniform float night;
uniform float flash;
uniform float storm;
uniform float drift;
uniform float azimuth;
void fragment() {
	vec2 uv = UV + vec2(azimuth,0.);
	vec3 dusk = texture(painted_sky,uv).rgb;
	if (!OUTPUT_IS_SRGB) dusk = pow(dusk,vec3(.4545));
	float elevation = clamp((.84-uv.y)*4.5,0.,1.);
	// Wind-blown cloud banks move more quickly above the horizon.
	vec2 p = vec2(uv.x*1.37, uv.y*2.78) + vec2(drift+TIME*.004,0.);
	float density = texture(clouds,p).r*.68 + texture(clouds,p*2.35+vec2(drift*.6,0.)).r*.32;
	float detail = clamp((dusk.g-dusk.b)*.45 + dusk.b*.66,0.,1.);
	float edge = smoothstep(.52,.68,density + detail*.12);
	vec3 sky = mix(vec3(.89,.93,.95),vec3(.18,.59,.84),smoothstep(.0,.58,elevation));
	sky = mix(sky,vec3(.055,.315,.635),smoothstep(.55,1.2,elevation));
	vec3 cumulus=mix(vec3(.53,.68,.76),vec3(1.,.985,.92),smoothstep(.45,.74,density));
	sky=mix(sky,cumulus,edge*.94);
	vec3 clear = mix(dusk,sky,daylight);
	vec3 rain = mix(vec3(.047,.091,.17),vec3(.38,.45,.51),smoothstep(.21,.82,density));
	rain += vec3(.21,.22,.20)*exp(-elevation*7.);
	vec3 col=mix(clear,rain,storm);
	vec2 lattice = uv * vec2(410.,168.);
	float seed = fract(52.982 * fract(dot(floor(lattice),vec2(.06711,.00583))));
	float stars = smoothstep(.975,1.,seed) * (1.-smoothstep(.0,.22,length(fract(lattice)-.5)));
	vec3 midnight=mix(vec3(.095,.174,.29),vec3(.016,.029,.091),elevation);
	midnight+=.14*edge*vec3(.30,.52,.70)+stars*(1.-storm)*(1.-edge)*.85*elevation;
	col=mix(col,midnight,night);
	col+=vec3(.54,.7,.8)*flash;
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col,vec3(2.2));
}
