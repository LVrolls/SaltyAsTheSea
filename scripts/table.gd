class_name VoyageTable
extends SubViewportContainer
const Chart = preload("res://scripts/chart.gd")
var camera: Camera3D
var ship: Node3D
var chart: PlayerChart
var chart_view: SubViewport
var world_view: SubViewport
var flame: OmniLight3D
var tween: Tween
var clock := 0.0
var ship_base := Vector3.ZERO
var last_position := Vector2(145,390)
var busy := false
func _ready() -> void:
	stretch=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	world_view=SubViewport.new()
	world_view.size=Vector2i(size)
	world_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(world_view)
	var world:=Node3D.new()
	world_view.add_child(world)
	var envnode:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("171d1d")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dfd3b6")
	env.ambient_light_energy=0.65
	envnode.environment=env
	world.add_child(envnode)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=8.8
	camera.position=Vector3(0,13,7)
	world.add_child(camera)
	camera.look_at(Vector3.ZERO)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-65,-25,0)
	light.light_energy=1.1
	light.shadow_enabled=true
	world.add_child(light)
	for i in range(11):
		var plank:=BoxMesh.new()
		plank.size=Vector3(1.49,0.2,12)
		mesh(world,plank,Vector3(-7.5+i*1.5,-0.20,0),Color("342b25").lightened((i%3)*0.025))
	var mat:=BoxMesh.new()
	mat.size=Vector3(12.3,0.06,8.1)
	mesh(world,mat,Vector3(0,-0.04,0),Color("614b36"))
	chart_view=SubViewport.new()
	chart_view.size=Vector2i(1000,650)
	chart_view.disable_3d=true
	chart_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	world_view.add_child(chart_view)
	chart=Chart.new()
	chart_view.add_child(chart)
	var paper:=PlaneMesh.new()
	paper.size=Vector2(12,7.8)
	var sheet:=mesh(world,paper,Vector3.ZERO,Color.WHITE)
	var material:=StandardMaterial3D.new()
	material.albedo_texture=chart_view.get_texture()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	sheet.material_override=material
	# Brass compass, pencil, candle and coins are physical desk props.
	var torus:=TorusMesh.new()
	torus.inner_radius=0.42
	torus.outer_radius=0.53
	mesh(world,torus,Vector3(-6.8,0.05,2.9),Color("ad8950"))
	var needle:=PrismMesh.new()
	needle.size=Vector3(0.15,0.08,0.8)
	mesh(world,needle,Vector3(-6.8,0.1,2.9),Color("b5513c")).rotation.y=0.5
	var pen:=CylinderMesh.new()
	pen.top_radius=0.055
	pen.bottom_radius=0.055
	pen.height=2.6
	var pen_node:=mesh(world,pen,Vector3(-6.5,0.06,-0.9),Color("b5a277"))
	pen_node.rotation.z=PI/2
	pen_node.rotation.y=-1.3
	var wax:=CylinderMesh.new()
	wax.top_radius=0.17
	wax.bottom_radius=0.22
	wax.height=0.8
	mesh(world,wax,Vector3(6.7,0.3,-2.8),Color("e5cea0"))
	var flame_shape:=SphereMesh.new()
	flame_shape.radius=0.085
	flame_shape.height=0.28
	var flame_mesh:=mesh(world,flame_shape,Vector3(6.7,0.84,-2.8),Color("ffbf56"))
	var glow:=StandardMaterial3D.new()
	glow.albedo_color=Color("ffc56d")
	glow.emission_enabled=true
	glow.emission=Color("ff9e3d")
	flame_mesh.material_override=glow
	flame=OmniLight3D.new()
	flame.position=Vector3(6.7,1.0,-2.8)
	flame.light_color=Color("ffae62")
	flame.omni_range=6
	world.add_child(flame)
	for i in range(4):
		var coin:=CylinderMesh.new()
		coin.top_radius=0.17
		coin.bottom_radius=0.17
		coin.height=0.04
		mesh(world,coin,Vector3(6.7+(i%2)*0.22,0.02+i*0.02,2.6+(i%3)*0.15),Color("ad8950"))
	ship=Node3D.new()
	world.add_child(ship)
	var hull:=PrismMesh.new()
	hull.size=Vector3(0.26,0.20,0.60)
	mesh(ship,hull,Vector3(0,0.16,0),Color("8c482c"))
	for i in range(2):
		var mast:=CylinderMesh.new()
		mast.top_radius=0.014
		mast.bottom_radius=0.022
		mast.height=0.45
		mesh(ship,mast,Vector3(0,0.4,-0.12+i*0.24),Color("d1a960"))
		var sail:=BoxMesh.new()
		sail.size=Vector3(0.025,0.25,0.18)
		mesh(ship,sail,Vector3(0,0.47,-0.1+i*0.24),Color("ede0b8"))
	ship_base=to_world(last_position)
	ship.position=ship_base
func mesh(parent: Node,shape: Mesh,pos: Vector3,color: Color) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=shape
	node.position=pos
	var material:=StandardMaterial3D.new()
	material.albedo_color=color
	material.roughness=0.7
	node.material_override=material
	parent.add_child(node)
	return node
func to_world(p: Vector2) -> Vector3:
	return Vector3((p.x/1000.0-0.5)*12,0.02,(p.y/650.0-0.5)*7.8)
func show_data(data: Dictionary,instant: bool=false) -> void:
	var destination: Vector2=data.estimate
	chart.data=data.duplicate(true)
	if last_position.distance_to(destination)>0.5 and not instant:
		if tween and tween.is_running(): tween.kill()
		busy=true
		var from:=last_position
		var heading: Vector3=to_world(destination)-ship_base
		if heading.length()>0.01: ship.rotation.y=atan2(heading.x,heading.z)
		tween=create_tween()
		tween.tween_method(func(t: float):
			var p:=from.lerp(destination,t)
			ship_base=to_world(p)
			chart.data.estimate=p
			chart.queue_redraw(),0.0,1.0,0.65).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(func(): busy=false)
	else:
		ship_base=to_world(destination)
		chart.queue_redraw()
	last_position=destination
func _process(delta: float) -> void:
	clock+=delta
	if ship:
		ship.position=ship_base+Vector3(0,sin(clock*2.2)*0.015,0)
		ship.rotation.z=sin(clock*1.6)*0.025
	if flame: flame.light_energy=1.3+sin(clock*8)*0.12+sin(clock*13)*0.07
func pick(screen_pos: Vector2) -> Vector2:
	var local:=screen_pos-global_position
	var hit=Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(local),camera.project_ray_normal(local))
	if hit==null: return Vector2(-100,-100)
	return Vector2((hit.x/12+0.5)*1000,(hit.z/7.8+0.5)*650)
func screen_point(p: Vector2) -> Vector2:
	return global_position+camera.unproject_position(to_world(p))
