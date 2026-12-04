extends Node2D

const Profile = preload("res://profile_mesh.gd")
const SURFACE = preload("res://woodland_volume.gdshader")
const LICHEN = preload("res://art/woodland-soil.png")
const PIXELS_PER_METER := 90.0
const COVER := Vector2i(960, 540)
const BARK := Color(0.20, 0.135, 0.086)
const MOSS := Color(0.15, 0.19, 0.105)
const STONE := Color(0.12, 0.16, 0.148)
const PALE_ROCK := Color(0.21, 0.26, 0.229)

var viewport: SubViewport
var stage: Node3D
var view: Camera3D
var plate: Sprite2D
var snail: Node3D
var bark: ShaderMaterial
var stone: ShaderMaterial
var enabled := true
var world_aligned := false

func build(flooded: bool, playable_trees := false, add_scattered_props := true) -> void:
	world_aligned = playable_trees
	if DisplayServer.get_name() == "headless":
		return
	z_index = -1 if world_aligned else -11
	enabled = bool(get_tree().get_meta("woodland_volume_enabled", true))
	viewport = SubViewport.new()
	viewport.size = COVER
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	stage = Node3D.new()
	viewport.add_child(stage)
	_build_lights(flooded)

	bark = _surface(true)
	stone = _surface(false)
	if flooded:
		_rock_cluster(Vector2(350, 468), 1.10, 0.52)
		_root_stump(Vector2(708, 483), 1.07, -0.61)
		_rock_cluster(Vector2(1290, 494), 1.18, 0.39)
		_root_stump(Vector2(1810, 470), 1.18, 0.31)
		_rock_cluster(Vector2(2240, 422), 0.92, -0.36)
		_build_snail()
	elif add_scattered_props:
		_rock_cluster(Vector2(139, 470), 0.75, -0.43)
		_root_stump(Vector2(519, 470), 0.86, 0.35)
		_rock_cluster(Vector2(974, 461), 1.04, -0.66)
		_root_stump(Vector2(1270, 515), 1.05, 0.44)
		_rock_cluster(Vector2(1870, 490), 1.20, -0.45)
		_root_stump(Vector2(2456, 457), 0.78, -0.72)

	plate = Sprite2D.new()
	plate.texture = viewport.get_texture()
	add_child(plate)
	_set_enabled(enabled)

func build_playable_trunk(foot: Vector2, height: float, width: float) -> void:
	if stage == null:
		return
	var trunk := _group(foot, 1.0, 0.0)
	var h := height / PIXELS_PER_METER
	var w := width / PIXELS_PER_METER
	_form(trunk, [
		_ring(Vector3(0, -0.15, 0), Vector2(w * 1.65, w * 1.12), BARK, MOSS),
		_ring(Vector3(0, h * 0.10, 0), Vector2(w, w * 0.86), BARK, MOSS),
		_ring(Vector3(0.13, h * 0.45, -0.06), Vector2(w * 0.78, w * 0.71), BARK, MOSS),
		_ring(Vector3(-0.09, h * 0.75, 0.14), Vector2(w * 0.64, w * 0.59), BARK, MOSS),
		_ring(Vector3(0.09, h, 0.08), Vector2(w * 0.49, w * 0.49), BARK, MOSS)
	], bark, 0.19)
	_root_stump(foot + Vector2(0, 5), width / 29.0, 0.4)

func tint_timber(tint: Vector3) -> void:
	if bark != null:
		bark.set_shader_parameter("timber_tint", tint)

func build_root_support(foot: Vector2, width: float, top: Vector2) -> void:
	if stage == null:
		return
	var root := _group(foot, 1.0, 0.0)
	var crown := Vector3((top.x - foot.x) / PIXELS_PER_METER,
		(foot.y - top.y) / PIXELS_PER_METER, 0.13)
	var spread := width / PIXELS_PER_METER
	_form(root, [
		_ring(Vector3(0, -0.22, 0), Vector2(spread * 1.23, spread), BARK, MOSS),
		_ring(crown * 0.27 + Vector3(0.10, 0.0, 0.0), Vector2(spread * 0.88, spread * 0.76), BARK, MOSS),
		_ring(crown * 0.62 + Vector3(0.16, 0.0, 0.06), Vector2(spread * 0.63, spread * 0.62), BARK, MOSS),
		_ring(crown, Vector2(spread * 0.50, spread * 0.46), BARK, MOSS),
		_ring(crown + Vector3(0.17, 0.35, -0.13), Vector2(0.012, 0.019), BARK, MOSS)
	], bark, 0.23)

func build_playable_branch(rect: Rect2, root_on_right: bool) -> void:
	if stage == null:
		return
	var root_x := rect.end.x if root_on_right else rect.position.x
	var side := -1.0 if root_on_right else 1.0
	var reach := rect.size.x / PIXELS_PER_METER
	var branch := _group(Vector2(root_x, rect.position.y), 1.0, 0.0)
	var profile: Array = []
	for section in 5:
		var ratio := float(section) / 4.0
		var radius := lerpf(0.24, 0.10, ratio)
		var center := Vector3(side * (reach * ratio - 0.12), -radius, 0.19 + sin(ratio * PI) * 0.17)
		profile.append(_ring(center, Vector2(radius, radius * 1.31), BARK, MOSS))
	profile.append(_ring(Vector3(side * (reach + 0.08), -0.075, 0.2), Vector2(0.007, 0.012), BARK, MOSS))
	_form(branch, profile, bark, 0.15)
	_form(branch, [
		_ring(Vector3(side * reach * 0.46, -0.22, 0.19), Vector2(0.10, 0.12), BARK, MOSS),
		_ring(Vector3(side * reach * 0.62, -0.32, 0.30), Vector2(0.07, 0.08), BARK, MOSS),
		_ring(Vector3(side * reach * 0.79, -0.44, 0.25), Vector2(0.008, 0.015), BARK, MOSS)
	], bark, 0.13)

func _build_lights(flooded: bool) -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#99c7c7") if flooded else Color("#86aeb7")
	environment.ambient_light_energy = 0.58
	world.environment = environment
	viewport.add_child(world)
	view = Camera3D.new()
	view.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.size = COVER.y / PIXELS_PER_METER
	view.position = Vector3(480.0 / PIXELS_PER_METER, 3, 19.0)
	viewport.add_child(view)
	view.make_current()
	_light(Color("#c2e0d6"), 1.05, Vector3(-39.0, -31.0, -13.0), true)
	_light(Color("#e1b987"), 0.38, Vector3(-38.0, 119.0, 3.0), false)

func _light(color: Color, strength: float, angles: Vector3, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = strength
	light.shadow_enabled = shadows
	light.rotation_degrees = angles
	viewport.add_child(light)

func _surface(is_bark: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("bark", is_bark)
	material.set_shader_parameter("playable_timber", world_aligned)
	material.set_shader_parameter("lichen_texture", LICHEN)
	return material

func _group(at: Vector2, width: float, angle: float) -> Node3D:
	var scenery := Node3D.new()
	scenery.position = Vector3(at.x / PIXELS_PER_METER, (540.0 - at.y) / PIXELS_PER_METER, 0.0)
	scenery.scale = Vector3.ONE * width
	scenery.rotation.y = angle
	stage.add_child(scenery)
	return scenery

func _root_stump(at: Vector2, width: float, angle: float) -> void:
	var roots := _group(at, width, angle)
	_form(roots, [
		_ring(Vector3(0.02, -0.18, 0), Vector2(0.49, 0.47), BARK, MOSS),
		_ring(Vector3.ZERO, Vector2(0.46, 0.42), BARK, MOSS),
		_ring(Vector3(0.09, 0.37, 0), Vector2(0.32, 0.30), BARK, MOSS),
		_ring(Vector3(0.06, 0.76, 0.09), Vector2(0.19, 0.23), BARK, MOSS),
		_ring(Vector3(0.20, 1.04, 0.06), Vector2(0.135, 0.15), BARK, MOSS),
		_ring(Vector3(0.16, 1.19, 0.04), Vector2(0.012, 0.009), MOSS, BARK),
	], bark, 0.15)
	for index in 5:
		var azimuth := index * TAU / 5.0 + 0.23
		var axis := Vector3(cos(azimuth), 0.0, sin(azimuth))
		var reach := 0.90 + 0.31 * sin(index * 3.1)
		_form(roots, [
			_ring(Vector3(0, 0.36, 0) + axis * 0.14, Vector2(0.21, 0.18), BARK, MOSS),
			_ring(Vector3(0, 0.09, 0) + axis * 0.53, Vector2(0.135, 0.148), BARK, MOSS),
			_ring(Vector3(0, -0.035, 0) + axis * reach, Vector2(0.050, 0.069), BARK, MOSS),
			_ring(Vector3(0, -0.10, 0) + axis * (reach + 0.23), Vector2(0.003, 0.01), BARK, MOSS),
		], bark, 0.13)

func _rock_cluster(at: Vector2, width: float, angle: float) -> void:
	var cluster := _group(at, width, angle)
	for index in 3:
		var base := Vector3(-0.74 + 0.69 * index, -0.14, sin(index * 3.89) * 0.44)
		var height := 0.57 + sin(index * 2.2 + 0.5) * 0.26
		var spread := 0.49 + 0.19 * cos(index * 2.8)
		_form(cluster, [
			_ring(base, Vector2(spread * 0.86, 0.49), STONE, MOSS),
			_ring(base + Vector3(-0.03, height * 0.36, 0), Vector2(spread, 0.46), STONE, PALE_ROCK),
			_ring(base + Vector3(0.06, height * 0.80, 0.03), Vector2(spread * 0.74, 0.40), STONE, PALE_ROCK),
			_ring(base + Vector3(0.15, height * 1.05, -0.06), Vector2(spread * 0.36, 0.22), MOSS, PALE_ROCK),
			_ring(base + Vector3(0.18, height * 1.10, -0.07), Vector2(0.012, 0.012), MOSS, PALE_ROCK),
		], stone, 0.22)

func _build_snail() -> void:
	snail = Node3D.new()
	snail.name = "Snail"
	snail.hide()
	stage.add_child(snail)
	var skin := Color(0.28, 0.33, 0.18)
	var warm_skin := Color(0.38, 0.35, 0.15)
	var shell := Color(0.39, 0.22, 0.10)
	var shell_lip := Color(0.49, 0.35, 0.17)
	_form(snail, [
		_ring(Vector3(-0.385, 0.035, 0), Vector2(0.009, 0.018), skin, warm_skin),
		_ring(Vector3(-0.21, 0.061, 0), Vector2(0.051, 0.105), skin, warm_skin),
		_ring(Vector3(0.04, 0.075, 0), Vector2(0.062, 0.12), skin, warm_skin),
		_ring(Vector3(0.23, 0.111, 0), Vector2(0.081, 0.090), skin, warm_skin),
		_ring(Vector3(0.37, 0.112, 0), Vector2(0.012, 0.028), skin, warm_skin)
	], stone, 0.09)
	_form(snail, [
		_ring(Vector3(-0.10, 0.199, -0.16), Vector2(0.033, 0.033), shell, shell_lip),
		_ring(Vector3(-0.11, 0.215, -0.107), Vector2(0.168, 0.158), shell, shell_lip),
		_ring(Vector3(-0.112, 0.214, 0.011), Vector2(0.193, 0.179), shell, shell_lip),
		_ring(Vector3(-0.112, 0.220, 0.106), Vector2(0.147, 0.141), shell, shell_lip),
		_ring(Vector3(-0.112, 0.224, 0.157), Vector2(0.040, 0.035), shell, shell_lip)
	], stone, 0.09)
	var ridge: Array = []
	for index in 26:
		var phase := float(index) / 25.0
		var angle := phase * TAU * 1.65 + 1.6
		var radius := 0.012 + phase * 0.141
		var center := Vector3(-0.111 + cos(angle) * radius, 0.224 + sin(angle) * radius, 0.071 + 0.089 * sqrt(1.0 - phase))
		ridge.append(_ring(center, Vector2.ONE * (0.008 + phase * 0.015), shell_lip, shell))
	_form(snail, ridge, bark, 0.08)
	for z in [-0.049, 0.049]:
		_form(snail, [
			_ring(Vector3(0.273, 0.157, z), Vector2(0.017, 0.014), skin, warm_skin),
			_ring(Vector3(0.310, 0.214, z * 1.3), Vector2(0.012, 0.012), skin, warm_skin),
			_ring(Vector3(0.341, 0.282, z * 1.5), Vector2(0.021, 0.020), skin, warm_skin),
			_ring(Vector3(0.348, 0.294, z * 1.5), Vector2(0.004, 0.004), Color(0.08, 0.12, 0.057), skin)
		], stone, 0.05)

func _ring(center: Vector3, radius: Vector2, base: Color, accent: Color) -> Dictionary:
	return Profile.ring(center, radius, base, accent)

func _form(parent: Node3D, profile: Array, material: ShaderMaterial, variation: float) -> void:
	var part := MeshInstance3D.new()
	part.mesh = Profile.mesh_from_profile(profile, 20, variation, Vector3(0.2, 0.50, 0.84))
	part.material_override = material
	parent.add_child(part)

func follow(camera_position: Vector2) -> void:
	if view == null or not enabled:
		return
	plate.position = camera_position
	var track := 1.0 if world_aligned else 0.82
	var focus := Vector2(480, 270).lerp(camera_position, track)
	view.position.x = focus.x / PIXELS_PER_METER
	view.position.y = (540.0 - focus.y) / PIXELS_PER_METER

func follow_snail(feet: Vector2, facing: float, elapsed: float, active: bool) -> bool:
	if snail == null:
		return false
	snail.visible = enabled and active
	if snail.visible:
		var offset := Vector2(view.position.x * PIXELS_PER_METER, 540.0 - view.position.y * PIXELS_PER_METER) - plate.position
		var graphic := feet + offset
		snail.position = Vector3(graphic.x / PIXELS_PER_METER, (540.0 - graphic.y) / PIXELS_PER_METER, 1.2)
		snail.rotation.y = (-0.11 if facing > 0 else PI + 0.11) + sin(elapsed * 2.4) * 0.045
		snail.scale.y = 1.0 + sin(elapsed * 4.3) * 0.035
	return enabled

func _unhandled_input(event: InputEvent) -> void:
	if viewport != null and event.is_action_pressed("toggle_world_volume") and not event.is_echo():
		_set_enabled(not enabled)

func _set_enabled(value: bool) -> void:
	enabled = value
	plate.visible = value
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if value else SubViewport.UPDATE_DISABLED
	get_tree().set_meta("woodland_volume_enabled", value)
