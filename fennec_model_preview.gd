extends Node2D

const RESOLUTION := Vector2i(320, 240)
const Profile = preload("res://profile_mesh.gd")
const FUR_ALBEDO = preload("res://art/fennec-fur-albedo.png")
const FUR_NORMAL = preload("res://art/fennec-fur-normal.png")
const OCHRE := Color("#ba592a")
const RUSSET := Color("#8d3e25")
const PALE := Color("#f0dbc2")
const CHEST := Color("#f6e8d5")

var viewport: SubViewport
var rig: Node3D
var torso: Node3D
var head: Node3D
var tail: Node3D
var ears: Array[Node3D] = []
var legs: Array[Node3D] = []
var hocks: Array[Node3D] = []
var fur_material: StandardMaterial3D
var contact_shadow: Sprite2D
var stride := 0.0
var seconds := 0.0

func _ready() -> void:
	viewport = SubViewport.new()
	viewport.size = RESOLUTION
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	_build_lighting()

	rig = Node3D.new()
	rig.name = "Fennec"
	viewport.add_child(rig)
	fur_material = _material("#ffffff")
	fur_material.vertex_color_use_as_albedo = true
	fur_material.vertex_color_is_srgb = true
	fur_material.albedo_texture = FUR_ALBEDO
	fur_material.normal_enabled = true
	fur_material.normal_texture = FUR_NORMAL
	fur_material.normal_scale = 0.63
	_build_model()
	_build_contact_shadow()

	var render := Sprite2D.new()
	render.centered = false
	render.texture = viewport.get_texture()
	render.scale = Vector2.ONE * 0.40
	render.position = Vector2(-64, -76)
	add_child(render)

func _build_contact_shadow() -> void:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.047, 0.027, 0.02, 0.58), Color(0.047, 0.027, 0.02, 0)])
	var oval := GradientTexture2D.new()
	oval.width = 64
	oval.height = 32
	oval.fill = GradientTexture2D.FILL_RADIAL
	oval.fill_from = Vector2(0.5, 0.5)
	oval.fill_to = Vector2(0.5, 0)
	oval.gradient = ramp
	contact_shadow = Sprite2D.new()
	contact_shadow.texture = oval
	contact_shadow.position = Vector2(-4, 0)
	contact_shadow.scale = Vector2(1.0, 0.26)
	add_child(contact_shadow)

func _build_lighting() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#cbdceb")
	environment.ambient_light_energy = 0.7
	world.environment = environment
	viewport.add_child(world)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.18
	camera.position = Vector3(0.13, 0.90, 4)
	camera.look_at(Vector3(0, 0.65, 0))
	camera.make_current()
	_light(Color("#ffdfbf"), 1.24, Vector3(-34, -30, -10))
	_light(Color("#a4ddff"), 1.05, Vector3(-25, 148, 14))

func _light(color: Color, energy: float, angles: Vector3) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.rotation_degrees = angles
	viewport.add_child(lamp)

func _build_model() -> void:
	var cream := _material("#f1dbc0")
	var dark := _material("#51312b")
	var black := _material("#1d1413")
	torso = _joint(rig, "Body", Vector3.ZERO)
	_form(torso, "Torso and bib", [
		_ring(Vector3(-0.63, 0.56, 0), Vector2(0.014, 0.038), RUSSET, OCHRE),
		_ring(Vector3(-0.49, 0.55, 0), Vector2(0.219, 0.207), OCHRE, PALE),
		_ring(Vector3(-0.28, 0.57, 0), Vector2(0.195, 0.197), OCHRE, PALE),
		_ring(Vector3(-0.02, 0.58, 0), Vector2(0.183, 0.158), OCHRE, PALE),
		_ring(Vector3(0.19, 0.60, 0), Vector2(0.218, 0.175), OCHRE, CHEST),
		_ring(Vector3(0.34, 0.71, 0), Vector2(0.205, 0.135), OCHRE, CHEST),
		_ring(Vector3(0.42, 0.84, 0), Vector2(0.095, 0.098), OCHRE, PALE)
	], Vector3(0.35, -0.93, 0.0), 0.055)

	head = _joint(torso, "Head", Vector3(0.37, 0.81, 0))
	_form(head, "Skull and muzzle", [
		_ring(Vector3(-0.16, 0.082, 0), Vector2(0.035, 0.044), RUSSET, OCHRE),
		_ring(Vector3(-0.065, 0.108, 0), Vector2(0.143, 0.165), OCHRE, PALE),
		_ring(Vector3(0.082, 0.108, 0), Vector2(0.153, 0.163), OCHRE, PALE),
		_ring(Vector3(0.207, 0.078, 0), Vector2(0.108, 0.125), OCHRE, CHEST),
		_ring(Vector3(0.304, 0.071, 0), Vector2(0.061, 0.076), OCHRE, CHEST),
		_ring(Vector3(0.389, 0.072, 0), Vector2(0.028, 0.045), PALE, CHEST)
	], Vector3.DOWN, 0.035)
	_ellipsoid(head, black, Vector3(0.393, 0.073, 0), Vector3(0.075, 0.059, 0.105))
	for side in [-1.0, 1.0]:
		var ear := _joint(head, "Ear", Vector3(0.025 + side * 0.055, 0.20, side * 0.103))
		ear.rotation.x = side * 0.22
		if side < 0.0:
			ear.scale = Vector3.ONE * 0.91
		_form(ear, "Tapered ear", [
			_ring(Vector3.ZERO, Vector2(0.062, 0.055), RUSSET, PALE),
			_ring(Vector3(-0.027, 0.11, 0), Vector2(0.093, 0.052), OCHRE, Color("#c48572")),
			_ring(Vector3(-0.075, 0.29, -0.004), Vector2(0.083, 0.032), OCHRE, Color("#ac6b65")),
			_ring(Vector3(-0.133, 0.48, -0.019), Vector2(0.034, 0.018), OCHRE, PALE),
			_ring(Vector3(-0.166, 0.545, -0.027), Vector2(0.001, 0.003), RUSSET, PALE)
		], Vector3(0.14, 0.0, 0.99), 0.04)
		ears.append(ear)
		_ellipsoid(head, dark, Vector3(0.178, 0.124, side * 0.144), Vector3(0.096, 0.066, 0.054))
		_ellipsoid(head, black, Vector3(0.19, 0.127, side * 0.164), Vector3(0.058, 0.054, 0.030))
		_ellipsoid(head, cream, Vector3(0.201, 0.144, side * 0.176), Vector3.ONE * 0.017)

	tail = _joint(torso, "Tail", Vector3(-0.55, 0.60, 0))
	_form(tail, "Continuous brush tail", [
		_ring(Vector3(0.045, 0, 0), Vector2(0.079, 0.074), RUSSET, PALE),
		_ring(Vector3(-0.17, -0.09, 0), Vector2(0.114, 0.105), OCHRE, PALE),
		_ring(Vector3(-0.37, -0.16, 0.01), Vector2(0.166, 0.145), OCHRE, PALE),
		_ring(Vector3(-0.58, -0.183, 0.025), Vector2(0.144, 0.125), OCHRE, PALE),
		_ring(Vector3(-0.76, -0.157, 0.051), Vector2(0.095, 0.085), PALE, CHEST),
		_ring(Vector3(-0.86, -0.11, 0.08), Vector2(0.004, 0.006), PALE, CHEST)
	], Vector3.DOWN, 0.11)

	for side in [-1.0, 1.0]:
		for joint_x in [0.24, -0.47]:
			var is_front: bool = joint_x > 0.0
			var leg := _joint(torso, "FrontLeg" if is_front else "HindLeg", Vector3(joint_x, 0.47, side * 0.143))
			_form(leg, "Tapered upper leg", [
				_ring(Vector3(0, 0.085, 0), Vector2(0.067 if is_front else 0.118, 0.078), OCHRE, PALE),
				_ring(Vector3(-0.009 if is_front else 0.061, -0.081, 0), Vector2(0.056 if is_front else 0.103, 0.066), OCHRE, PALE),
				_ring(Vector3(0, -0.254, 0), Vector2(0.035, 0.045), OCHRE, PALE)
			], Vector3.FORWARD * side, 0.04)
			var hock := _joint(leg, "Hock", Vector3(0, -0.254, 0))
			_form(hock, "Tapered lower leg", [
				_ring(Vector3(0, 0.036, 0), Vector2(0.039, 0.046), OCHRE, PALE),
				_ring(Vector3(-0.018, -0.061, 0), Vector2(0.031, 0.033), OCHRE, PALE),
				_ring(Vector3(0.012, -0.173, 0), Vector2(0.043, 0.048), RUSSET, PALE)
			], Vector3.FORWARD * side, 0.03)
			_ellipsoid(hock, dark, Vector3(0.042, -0.178, 0), Vector3(0.134, 0.072, 0.095))
			legs.append(leg)
			hocks.append(hock)

func animate(delta: float, motion: Vector2, grounded: bool, landing: bool, facing: float) -> void:
	seconds += delta
	var speed := absf(motion.x)
	contact_shadow.visible = grounded
	var moving := grounded and speed > 30.0 and not landing
	var run_mix := clampf(speed / 255.0, 0.0, 1.0) if moving else 0.0
	stride = fposmod(stride + speed * delta * 0.085, TAU) if moving else 0.0
	var turn := 0.0 if facing > 0.0 else PI
	rig.rotation.y = lerp_angle(rig.rotation.y, turn, minf(delta * 19.0, 1.0))
	torso.position.y = -0.075 if landing else 0.018 * sin(seconds * 3.4) + absf(sin(stride)) * 0.055 * run_mix
	torso.rotation.z = 0.0 if grounded else clampf(-motion.y / 2200.0, -0.22, 0.24)
	head.rotation.z = sin(stride + 0.7) * 0.08 * run_mix - torso.rotation.z * 0.45
	tail.rotation.z = sin(seconds * 3.2 + stride) * (0.09 + 0.12 * run_mix)
	tail.rotation.y = sin(seconds * 2.1) * 0.16
	for index in ears.size():
		ears[index].rotation.z = 0.16 * run_mix + sin(seconds * 3.0 + index * 0.7) * 0.025
	for index in legs.size():
		var wave := sin(stride + (0.0 if index in [0, 3] else PI))
		var front := index % 2 == 0
		if not grounded:
			legs[index].rotation.z = 0.54 if front else -0.47 if motion.y < 0.0 else 0.15
			hocks[index].rotation.z = -0.60 if motion.y < 0.0 else -0.19
		elif landing:
			legs[index].rotation.z = 0.30 if front else -0.42
			hocks[index].rotation.z = -0.42
		else:
			legs[index].rotation.z = wave * 0.70 * run_mix
			hocks[index].rotation.z = -maxf(0.0, -wave) * 0.56 * run_mix

func _joint(parent: Node3D, label: String, at: Vector3) -> Node3D:
	var part := Node3D.new()
	part.name = label
	part.position = at
	parent.add_child(part, true)
	return part

func _ring(center: Vector3, radii: Vector2, base: Color, accent: Color) -> Dictionary:
	return Profile.ring(center, radii, base, accent)

func _form(parent: Node3D, label: String, profile: Array, accent: Vector3, texture_variation: float) -> void:
	var form := MeshInstance3D.new()
	form.name = label
	form.mesh = Profile.mesh_from_profile(profile, 32, texture_variation, accent)
	form.material_override = fur_material
	parent.add_child(form, true)

func _ellipsoid(parent: Node3D, material: StandardMaterial3D, at: Vector3, dimensions: Vector3, tilt := 0.0) -> void:
	var instance := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 24
	mesh.rings = 12
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.scale = dimensions
	instance.rotation.z = tilt
	parent.add_child(instance, true)

func _material(hex_color: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex_color)
	material.roughness = 0.9
	return material
