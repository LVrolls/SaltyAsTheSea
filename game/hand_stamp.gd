extends Node3D
## Turned walnut chart stamp. The origin is the centre of the wet die.

const SIDES := 64
# Vertex alpha selects brass, enamel, rubber or wood on a single mesh.
const BRONZE := Color("83421600")
const BRASS := Color("d28a3200")
const GOLD := Color("ffd27300")
const GILT := Color("ffedac00")
const WALNUT := Color("ffffff")
const GROOVE := Color("652e1d")
const RUBBER := Color("ffffff80")
const ENAMEL := Color("ffffff40")
const FINISH := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D walnut : filter_linear, repeat_enable;
uniform sampler2D motif : filter_linear, repeat_disable, hint_default_transparent;
uniform vec3 ink;
uniform vec2 fit;
varying vec3 p;

void vertex() {
	p = VERTEX;
}

// A small woodcut can contain strokes narrower than a screen pixel.
float leaf(vec2 uv) {
	vec2 u = dFdx(uv)/3.;
	vec2 v = dFdy(uv)/3.;
	float coverage = 0.;
	for (int i = -1; i <= 1; ++i) {
		for (int j = -1; j <= 1; ++j) {
			vec4 texel = texture(motif,uv+u*float(i)+v*float(j));
			coverage += texel.a*texel.r;
		}
	}
	float inside = step(max(abs(uv.x-.5),abs(uv.y-.5)),.5);
	return min(1.,coverage*.127)*inside;
}

void fragment() {
	vec3 reflection = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float pane = smoothstep(.66,.98,cos(reflection.x*7.+reflection.z*3.));
	float shine = pow(max(0.,dot(reflection,normalize(vec3(-.56,.82,-.21)))),9.);
	float radius = length(p.xz);
	vec3 paint = COLOR.rgb;
	vec3 glow = vec3(0.);
	if (COLOR.a < .1) {
		// Reeding on the foot and the rim of the enamel button.
		if ((p.y>10. && p.y<15.) || (p.y>121. && radius>28. && radius<30.)) {
			paint *= .8+.2*cos(64.*atan(p.z,p.x));
		}
		glow = paint*(.21+.39*pane+.65*shine);
		METALLIC = .52;
		ROUGHNESS = .26;
	} else if (COLOR.a < .4) {
		float mark = leaf(.5+p.xz*fit/42.);
		vec3 blue = vec3(.035,.117,.142)+vec3(.038,.09,.095)*(1.-radius/27.);
		vec3 gold = mix(vec3(1.,.77,.34),vec3(1.,.96,.72),.5-p.z/54.);
		paint = mix(blue,gold,mark);
		glow = paint*(.21+.24*mark)+vec3(.06,.09,.1)*shine;
		ROUGHNESS = .54;
	} else if (COLOR.a < .7) {
		paint = ink;
		if (p.y<.1) {
			paint *= .48+.52*leaf(.5+p.xz*fit/67.);
		}
		glow = .15*paint;
		ROUGHNESS = .74;
	} else {
		// Sample along the spindle axis so the grain runs through the turning.
		vec2 cut = vec2(p.y+.34*p.x,p.x*.79+p.z*.51);
		vec3 wood = texture(walnut,vec2(.63,.26)+cut*vec2(.0015,.003)).rgb;
		paint *= wood*vec3(1.33,.98,.73)+vec3(.075,.026,.018);
		glow = .12*paint + vec3(1.,.78,.51)*(.33*shine+.044*pane);
		ROUGHNESS = .31;
	}
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
	EMISSION = OUTPUT_IS_SRGB ? glow : pow(glow,vec3(2.2));
}
"""

var _finish := ShaderMaterial.new()
var _vertex_count := 0


func _init() -> void:
	_finish.shader = Shader.new()
	_finish.shader.code = FINISH
	_finish.set_shader_parameter("walnut", preload("res://art/walnut.png"))


func set_face(icon: Texture2D, ink: Color) -> void:
	var size := icon.get_size().max(Vector2.ONE) if icon else Vector2.ONE
	_finish.set_shader_parameter("fit", Vector2.ONE * maxf(size.x, size.y) / size)
	_finish.set_shader_parameter("motif", icon)
	_finish.set_shader_parameter("ink", Vector3(ink.r, ink.g, ink.b))


func _ready() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Radius, height and the finish of the following strip, working upwards.
	_turn(
		surface,
		[
			[0, 0, RUBBER],
			[41, 0, RUBBER],
			[43, 1, RUBBER],
			[43, 6, GROOVE],
			[46, 6, BRONZE],
			[48, 8, GOLD],
			[48, 10, BRASS],
			[48, 15, GOLD],
			[49, 16, BRASS],
			[49, 18, GILT],
			[47, 20, BRASS],
			[44, 20, BRONZE],
			[43, 19, BRONZE],
			[41, 19, GOLD],
			[40, 21, BRASS],
			[37, 22, BRASS],
			[28, 24, BRONZE],
			[26, 24, GOLD],
			[24, 26, BRASS],
			[21, 27, BRONZE],
			[19, 28, BRASS],
			[19, 33, GOLD],
			[21, 34, BRASS],
			[21, 36, GILT],
			[19, 37, GROOVE],
			[16, 37]
		]
	)
	_turn(
		surface,
		[
			[16, 37, WALNUT],
			[14, 43, WALNUT],
			[13, 49, WALNUT],
			[13.4, 55, WALNUT],
			[15, 62, WALNUT],
			[18, 69, WALNUT],
			[23, 77, WALNUT],
			[31, 87, WALNUT],
			[35, 93, WALNUT],
			[37.5, 99, WALNUT],
			[38, 104, WALNUT],
			[37.5, 109, WALNUT],
			[36, 113, WALNUT],
			[34, 116, WALNUT],
			[31, 119]
		],
		true
	)
	_turn(
		surface,
		[
			[31, 119, GROOVE],
			[30, 119, BRONZE],
			[31, 120, GOLD],
			[31, 121, GILT],
			[30, 122, BRASS],
			[28, 122, GOLD],
			[27, 122.6, GILT],
			[26, 122.6, BRONZE],
			[25.6, 122, ENAMEL],
			[0, 122]
		]
	)
	var stamp := MeshInstance3D.new()
	stamp.name = "Walnut"
	stamp.mesh = surface.commit()
	stamp.material_override = _finish
	add_child(stamp)


func _turn(surface: SurfaceTool, profile: Array, smooth := false) -> void:
	var slopes: Array[Vector2] = []
	for j in profile.size() - 1:
		var a: Array = profile[j]
		var b: Array = profile[j + 1]
		slopes.append(Vector2(b[1] - a[1], a[0] - b[0]).normalized())
	for j in slopes.size():
		var start := _vertex_count
		_vertex_count += 2 * SIDES
		surface.set_color(profile[j][2])
		for i in SIDES:
			var angle := TAU * i / SIDES
			var radial := Vector3(cos(angle), 0, sin(angle))
			for k in 2:
				var row: Array = profile[j + k]
				var normal := slopes[j]
				if smooth and j + k > 0 and j + k < slopes.size():
					normal = (slopes[j + k - 1] + slopes[j + k]).normalized()
				surface.set_normal(radial * normal.x + Vector3.UP * normal.y)
				surface.add_vertex(radial * row[0] + Vector3.UP * row[1])
			var a := start + 2 * i
			var b := start + 2 * ((i + 1) % SIDES)
			if profile[j][0] > 0:
				surface.add_index(a)
				surface.add_index(b)
				surface.add_index(b + 1)
			if profile[j + 1][0] > 0:
				surface.add_index(a)
				surface.add_index(b + 1)
				surface.add_index(a + 1)
