extends Node2D

const RESOLUTION := Vector2i(320, 240)

var viewport: SubViewport
var rig: Node3D
var torso: Node3D
var head: Node3D
var tail: Node3D
var ears: Array[Node3D] = []
var legs: Array[Node3D] = []
var hocks: Array[Node3D] = []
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
	_build_model()

	var render := Sprite2D.new()
	render.centered = false
	render.texture = viewport.get_texture()
	render.scale = Vector2.ONE * 0.40
	render.position = Vector2(-64, -76)
	add_child(render)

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
	var fur := _material("#b85524")
	var highlight := _material("#cc7235")
	var cream := _material("#f1dbc0")
	var dark := _material("#55302c")
	var pink := _material("#ba7365")
	var black := _material("#1d1413")
	torso = _joint(rig, "Body", Vector3.ZERO)
	_ellipsoid(torso, fur, Vector3(-0.15, 0.56, 0), Vector3(1.02, 0.43, 0.45))
	_ellipsoid(torso, highlight, Vector3(-0.46, 0.54, 0), Vector3(0.43, 0.42, 0.45))
	_ellipsoid(torso, cream, Vector3(0.30, 0.58, 0), Vector3(0.34, 0.49, 0.38), -0.22)
	_ellipsoid(torso, fur, Vector3(0.27, 0.73, 0), Vector3(0.35, 0.40, 0.34), -0.41)

	head = _joint(torso, "Head", Vector3(0.37, 0.81, 0))
	_ellipsoid(head, highlight, Vector3(0.08, 0.10, 0), Vector3(0.39, 0.32, 0.35))
	_ellipsoid(head, cream, Vector3(0.23, 0.032, 0), Vector3(0.34, 0.145, 0.23))
	_ellipsoid(head, black, Vector3(0.393, 0.073, 0), Vector3(0.075, 0.059, 0.105))
	for side in [-1.0, 1.0]:
		var ear := _joint(head, "Ear", Vector3(0.025 + side * 0.055, 0.20, side * 0.103))
		ear.rotation.x = side * 0.22
		if side < 0.0:
			ear.scale = Vector3.ONE * 0.91
		_ellipsoid(ear, fur, Vector3(-0.065, 0.235, 0), Vector3(0.22, 0.56, 0.15), 0.22)
		_ellipsoid(ear, pink, Vector3(-0.052, 0.251, side * 0.043), Vector3(0.148, 0.43, 0.075), 0.22)
		ears.append(ear)
		_ellipsoid(head, dark, Vector3(0.178, 0.124, side * 0.144), Vector3(0.096, 0.066, 0.054))
		_ellipsoid(head, black, Vector3(0.19, 0.127, side * 0.164), Vector3(0.058, 0.054, 0.030))
		_ellipsoid(head, cream, Vector3(0.201, 0.144, side * 0.176), Vector3.ONE * 0.017)

	tail = _joint(torso, "Tail", Vector3(-0.55, 0.60, 0))
	_ellipsoid(tail, fur, Vector3(-0.36, -0.085, 0), Vector3(0.85, 0.27, 0.29), 0.25)
	_ellipsoid(tail, cream, Vector3(-0.70, -0.15, 0), Vector3(0.32, 0.224, 0.24), 0.08)

	for side in [-1.0, 1.0]:
		for joint_x in [0.24, -0.47]:
			var is_front: bool = joint_x > 0.0
			var leg := _joint(torso, "FrontLeg" if is_front else "HindLeg", Vector3(joint_x, 0.47, side * 0.143))
			_ellipsoid(leg, fur, Vector3(0, -0.13, 0), Vector3(0.105 if is_front else 0.18, 0.29, 0.117), 0.07 if is_front else -0.14)
			var hock := _joint(leg, "Hock", Vector3(0, -0.254, 0))
			_ellipsoid(hock, highlight, Vector3(0, -0.076, 0), Vector3(0.066, 0.17, 0.079))
			_ellipsoid(hock, dark, Vector3(0.035, -0.172, 0), Vector3(0.147, 0.078, 0.102))
			legs.append(leg)
			hocks.append(hock)

func animate(delta: float, motion: Vector2, grounded: bool, landing: bool, facing: float) -> void:
	seconds += delta
	var speed := absf(motion.x)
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
