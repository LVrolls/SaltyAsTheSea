shader_type spatial;
uniform sampler2D walnut : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int stage;
varying vec2 mm;

void vertex() {
	mm = VERTEX.xz;
}

float mark(float d, float half_width, float aa) {
	return 1.-smoothstep(half_width-aa,half_width+aa,abs(d));
}

void fragment() {
	vec2 p = abs(mm);
	vec2 edge = vec2(595.,380.)-p;
	float dist = min(edge.x,edge.y);
	float aa = clamp(.40*max(fwidth(mm.x),fwidth(mm.y)),.18,1.5);
	float along = edge.x<edge.y ? p.y : p.x;
	vec2 bias = mat2(vec2(.707,.707),vec2(-.707,.707))*mm;
	float fuzz = texture(walnut,bias/129.).r-.37;
	float bloom = texture(walnut,mm/417.).r-.37;
	float tooth = texture(walnut,bias.yx/66.).r-.37;
	float grain = .27*fuzz+.20*bloom+.25*tooth;
	vec3 skin = stage == 0 ? vec3(.255,.165,.116) :
		(stage == 1 ? vec3(.064,.215,.287) : vec3(.032,.214,.197));
	vec3 color = skin*(1.+grain*1.84) + vec3(.024,.016,.011)*grain;
	color += vec3(.029,.024,.016)*smoothstep(.08,.17,grain);
	float shine = .79 + .15*sin(mm.x*.029+mm.y*.074)+.13*cos(along*.15)+grain;
	vec3 gold = vec3(.922,.658,.305)*shine;
	vec3 flax = vec3(.83,.654,.445)*shine;
	// The double fold is rolled over a cord and hand stitched into the leather.
	color *= 1.-.61*exp(-dist*.49)-.45*mark(dist-5.,1.13,aa);
	color += vec3(.13,.075,.032)*mark(dist-2.1,1.27,aa);
	float pitch = mod(along,8.)-4.;
	float stitch = dist-9.+pitch*.14;
	float thread = mark(stitch,.72,aa)*mark(pitch,2.52,aa);
	float punch = length(vec2(abs(pitch)-2.54,stitch));
	color *= 1.-.38*mark(dist-9.,1.43,aa)-.50*mark(punch,.98,aa);
	flax *= .91 + .12*stitch;
	color = mix(color,flax,thread);
	float rule = mark(dist-14.,stage==0?.49:.98,aa);
	if (stage == 2) {
		rule += mark(dist-17.,.34,aa);
	}
	color = mix(color,gold,rule*(stage==0?.47:1.));
	// A blind-stamped lozenge chain along the top, with gilt dies on the
	// refitted ships. Leave a quiet field along the hand of cards.
	float span = stage == 0 ? 55. : 44.;
	vec2 die = abs(vec2(mod(p.x+.5*span,span)-.5*span,edge.y-29.));
	float lozenge = die.x*.58+die.y;
	float chain = mark(lozenge-6.3,.72,aa) + mark(lozenge,2.25,aa);
	chain += mark(die.y,.60,aa)*smoothstep(11.,15.,die.x);
	if (stage == 2) {
		chain = max(chain,mark(die.x*.19+die.y-3.7,.48,aa));
	}
	float visible = (mm.y<0. ? 1. : smoothstep(378.,416.,p.x)) * (1.-smoothstep(480.,511.,p.x));
	float bevel = mark(lozenge-7.35,.55,aa)+mark(lozenge-2.96,.54,aa);
	color += vec3(.13,.082,.046)*bevel*visible;
	color = mix(color,stage==0?skin*.24:gold,clamp(chain*visible*(stage==2?.88:.67),0.,1.));
	// Narrow strip of contact shade under the parchment and spindles.
	color *= 1.-.54*exp(-max(0.,49.-edge.y)*.21);
	float shaft = length(vec2(p.x-551., max(p.y-334.,0.)));
	color *= 1.-.79*exp(-max(0.,shaft-9.)*.081);
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color,vec3(0.)),vec3(2.2));
	ROUGHNESS = .79+grain;
	SPECULAR = .125;
}
