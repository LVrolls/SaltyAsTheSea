shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform vec4 spine[105];
uniform sampler2D pores : repeat_enable, filter_linear_mipmap;
uniform float flash;
varying vec3 skin;
varying float lip;

// Turn a circular cross section into a moving frame about its centreline.
// The fourth component carries the roll of the two rows of suckers.
void vertex() {
	int i = int(UV.x + .5);
	vec4 root = spine[i];
	vec3 axis = normalize(spine[min(i+1,104)].xyz - spine[max(i-1,0)].xyz);
	vec3 right = normalize(cross(axis, vec3(0.,.94,.35)));
	vec3 cup = cos(root.w)*cross(right, axis) + sin(root.w)*right;
	mat3 frame = mat3(cup,cross(axis,cup),axis);
	skin = vec3(VERTEX.xy,UV2.x);
	lip = UV.y;
	VERTEX = root.xyz + frame * VERTEX;
	NORMAL = frame * NORMAL;
}

void fragment() {
	// A mottled hide over a warmer web. Material coordinates travel with
	// the arm so pigment and reflected droplets follow its torsion.
	vec2 p = vec2(UV2.y,skin.z*.002);
	if (lip > .5) {
		p = UV2 * .054 + UV.x * .041;
	}
	float grain = texture(pores,p*3.).r;
	float spots = texture(pores,p).r;
	float blotch = texture(pores,vec2(skin.x+skin.y,skin.z)*.00043).r+.23*(spots-.5);
	float inner = smoothstep(.47,.93,skin.x/max(length(skin.xy),.01)+.31*(spots-.5));
	vec3 color = mix(vec3(.114,.056,.146),vec3(.32,.475,.51),smoothstep(.27,.77,blotch));
	color += vec3(.27,.36,.27)*smoothstep(.62,.76,spots);
	color = mix(color, vec3(.78,.28,.185)*(.56+.66*spots), inner);
	color *= .85 + .25*grain - .26*(1.-smoothstep(.19,.328,grain));
	float texture_weight = .33;
	if (lip > .5) {
		// A scalloped rim, radial folds on the pale bowl and a tiny dark pore.
		vec3 base = mix(vec3(.53,.17,.133),vec3(.863,.399,.279),smoothstep(1.3,5.3,lip));
		vec3 cream = mix(vec3(1.,.802,.69),vec3(.889,.659,.595),smoothstep(5.4,7.6,lip));
		float r = length(UV2);
		float pleat = sin(26.*atan(UV2.y,UV2.x)+2.*spots);
		cream *= .92 + .15*grain + .041*pleat*smoothstep(.16,.52,r);
		color = mix(base*(.77+.45*spots),cream,smoothstep(4.23,6.3,lip));
		color = mix(color,vec3(.42,.255,.241),smoothstep(8.9,10.2,lip));
		texture_weight = .128;
	}
	vec2 ripple = clamp(vec2(dFdx(grain), dFdy(grain)),vec2(-.22),vec2(.22));
	NORMAL = normalize(NORMAL + vec3(ripple,0.)*texture_weight);
	float rim = pow(clamp(1.-dot(NORMAL,VIEW),0.,1.),3.);
	float wet = .47 + .68*grain;
	ALBEDO = color;
	ROUGHNESS = .35 - .19*grain;
	SPECULAR = .52;
	EMISSION = color*vec3(.19,.12,.085)+vec3(.29,.64,.87)*rim*(.37+.46*flash)*wet;
}
