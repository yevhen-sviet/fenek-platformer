extends Node2D

const RESOLUTION := Vector2i(320, 240)
const VIEW_HEIGHT := 2.18
const RENDER_SCALE := 0.40
const PIXELS_PER_UNIT := RESOLUTION.y * RENDER_SCALE / VIEW_HEIGHT
const Profile = preload("res://profile_mesh.gd")
const FUR_ALBEDO = preload("res://art/fennec-fur-albedo.png")
const FUR_NORMAL = preload("res://art/fennec-fur-normal.png")
const OCHRE := Color("#ba592a")
const RUSSET := Color("#8d3e25")
const PALE := Color("#f0dbc2")
const CHEST := Color("#f6e8d5")
const UPPER_LEG := 0.254
const LOWER_LEG := 0.181
const FOOT_HEIGHT := 0.040
const AIR_KICK_DURATION := 0.19
const FOOT_PHASE := [0.0, 0.49, 0.085, 0.59]
const HEAD_ORIGIN := Vector3(0.37, 0.81, 0)

var viewport: SubViewport
var rig: Node3D
var torso: Node3D
var head: Node3D
var tail: Node3D
var tongue: MeshInstance3D
var ears: Array[Node3D] = []
var legs: Array[Node3D] = []
var hocks: Array[Node3D] = []
var fur_material: StandardMaterial3D
var contact_shadow: Sprite2D
var stride := 0.0
var seconds := 0.0
var airborne_time := 0.0
var previous_vertical := 0.0
var landing_weight := 0.0
var run_mix := 0.0
var pose_initialized := false
var feet: Array[Vector2] = []
var floor_grade := 0.0
var air_kick_time := 0.0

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
	render.scale = Vector2.ONE * RENDER_SCALE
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
	camera.size = VIEW_HEIGHT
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
		_ring(Vector3(-0.65, 0.69, 0), Vector2(0.031, 0.044), RUSSET, OCHRE),
		_ring(Vector3(-0.49, 0.55, 0), Vector2(0.219, 0.207), OCHRE, PALE),
		_ring(Vector3(-0.28, 0.57, 0), Vector2(0.195, 0.197), OCHRE, PALE),
		_ring(Vector3(-0.02, 0.58, 0), Vector2(0.183, 0.158), OCHRE, PALE),
		_ring(Vector3(0.19, 0.60, 0), Vector2(0.218, 0.175), OCHRE, CHEST),
		_ring(Vector3(0.34, 0.71, 0), Vector2(0.205, 0.135), OCHRE, CHEST),
		_ring(Vector3(0.42, 0.84, 0), Vector2(0.095, 0.098), OCHRE, PALE)
	], Vector3(0.35, -0.93, 0.0), 0.055)

	head = _joint(torso, "Head", HEAD_ORIGIN)
	_form(head, "Skull and muzzle", [
		_ring(Vector3(-0.16, 0.082, 0), Vector2(0.035, 0.044), RUSSET, OCHRE),
		_ring(Vector3(-0.065, 0.108, 0), Vector2(0.143, 0.165), OCHRE, PALE),
		_ring(Vector3(0.082, 0.108, 0), Vector2(0.153, 0.163), OCHRE, PALE),
		_ring(Vector3(0.207, 0.078, 0), Vector2(0.108, 0.125), OCHRE, CHEST),
		_ring(Vector3(0.304, 0.071, 0), Vector2(0.061, 0.076), OCHRE, CHEST),
		_ring(Vector3(0.389, 0.072, 0), Vector2(0.028, 0.045), PALE, CHEST)
	], Vector3.DOWN, 0.035)
	_ellipsoid(head, black, Vector3(0.393, 0.073, 0), Vector3(0.075, 0.059, 0.105))
	tongue = _ellipsoid(head, _material("#b86151"), Vector3(0.362, 0.017, 0), Vector3(0.15, 0.034, 0.078), -0.22)
	tongue.hide()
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

	tail = _joint(torso, "Tail", Vector3(-0.57, 0.712, 0))
	_form(tail, "Continuous brush tail", [
		_ring(Vector3(0.092, -0.013, 0), Vector2(0.083, 0.079), OCHRE, PALE),
		_ring(Vector3(-0.092, -0.022, 0), Vector2(0.102, 0.096), OCHRE, PALE),
		_ring(Vector3(-0.29, -0.081, 0.015), Vector2(0.162, 0.149), OCHRE, PALE),
		_ring(Vector3(-0.51, -0.144, 0.040), Vector2(0.178, 0.149), OCHRE, PALE),
		_ring(Vector3(-0.71, -0.168, 0.062), Vector2(0.126, 0.116), PALE, CHEST),
		_ring(Vector3(-0.85, -0.128, 0.085), Vector2(0.004, 0.006), PALE, CHEST)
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
			var hock := _joint(leg, "Hock", Vector3(0, -UPPER_LEG, 0))
			_form(hock, "Tapered lower leg", [
				_ring(Vector3(0, 0.036, 0), Vector2(0.039, 0.046), OCHRE, PALE),
				_ring(Vector3(-0.018, -0.061, 0), Vector2(0.031, 0.033), OCHRE, PALE),
				_ring(Vector3(0.012, -0.173, 0), Vector2(0.043, 0.048), RUSSET, PALE)
			], Vector3.FORWARD * side, 0.03)
			_ellipsoid(hock, dark, Vector3(0.042, -0.178, 0), Vector3(0.134, 0.072, 0.095))
			legs.append(leg)
			hocks.append(hock)

func animate(delta: float, motion: Vector2, grounded: bool, landing: bool, facing: float,
		floor_normal: Vector2, air_jump_started: bool, idle_action := -1, idle_phase := 0.0, crouch := 0.0, alert := 0.0, wall_brace := 0.0) -> void:
	seconds += delta
	var speed := absf(motion.x)
	contact_shadow.visible = grounded
	var moving := grounded and speed > 30.0 and not landing

	run_mix = lerpf(run_mix, smoothstep(12.0, 255.0, speed) if moving else 0.0, 1.0 - exp(-delta * 17.0))
	stride = fposmod(stride + speed * delta * TAU / 109.0, TAU) if moving else stride
	var turn := 0.0 if facing > 0.0 else PI
	rig.rotation.y = lerp_angle(rig.rotation.y, turn, minf(delta * 23.0, 1.0))
	landing_weight = move_toward(landing_weight, 1.0 if landing else 0.0, delta * (18.0 if landing else 8.0))
	airborne_time = 0.0 if grounded or motion.y < previous_vertical - 160.0 else airborne_time + delta
	previous_vertical = motion.y
	var grade_target := floor_normal.x / floor_normal.y * cos(rig.rotation.y) if grounded else 0.0
	floor_grade = lerpf(floor_grade, clampf(grade_target, -0.5, 0.5), 1.0 - exp(-delta * 20.0))
	if grounded:
		air_kick_time = 0.0
	elif air_jump_started:
		air_kick_time = AIR_KICK_DURATION
	else:
		air_kick_time = maxf(0.0, air_kick_time - delta)
	var kick_progress := 1.0 - air_kick_time / AIR_KICK_DURATION
	var tuck := (1.0 - smoothstep(0.13, 0.56, kick_progress)) * smoothstep(0.0, 0.13, kick_progress)
	var push := smoothstep(0.15, 0.5, kick_progress) * (1.0 - smoothstep(0.5, 1.0, kick_progress))
	var gather := 1.0 - clampf(absf(motion.y) / 300.0, 0.0, 1.0)
	var pelvis := -0.054 * run_mix + cos(stride) * 0.035 * run_mix - landing_weight * 0.12
	var pitch := sin(stride + 0.4) * 0.113 * run_mix - landing_weight * 0.10 + atan(floor_grade) * 0.72
	if not grounded:
		pitch = clampf(-motion.y / 1380.0, -0.31, 0.35) - tuck * 0.30 + push * 0.10
		pelvis = gather * 0.028
		pitch = lerpf(pitch, 0.43, wall_brace)
	var weight := smoothstep(0.0, 0.19, idle_phase) * (1.0 - smoothstep(0.77, 1.0, idle_phase)) if idle_action >= 0 else 0.0
	tongue.visible = idle_action == 1 and weight > 0.57 and sin(idle_phase * TAU * 5.0) > -0.12
	tongue.scale.x = 0.125 + 0.046 * absf(sin(idle_phase * TAU * 5.0))
	var groom_pitch := -0.34 if idle_action == 0 else 0.24 if idle_action == 1 else 0.40
	var groom_drop := -0.10 if idle_action == 0 else -0.20
	var blend := 1.0 - exp(-delta * 27.0) if pose_initialized else 1.0
	torso.position.y = lerpf(torso.position.y, pelvis + groom_drop * weight - crouch * 0.23, blend)
	torso.rotation.z = lerpf(torso.rotation.z, pitch + groom_pitch * weight - crouch * 0.13, blend)
	var head_shift := 0.04 if idle_action == 0 else -0.17 if idle_action == 2 else -0.045
	head.position = head.position.lerp(HEAD_ORIGIN + Vector3(-0.15, 0.09, 0.0) * wall_brace + Vector3(0.06, -0.07, 0.0) * crouch + Vector3(head_shift, -0.18 if idle_action == 0 else -0.073, 0) * weight, blend)
	var gesture := -0.78 if idle_action == 0 else -0.89 if idle_action == 1 else 0.18
	head.rotation.z = lerpf(head.rotation.z, -pitch * 0.55 + sin(stride + 0.6) * 0.05 * run_mix + (gesture + sin(idle_phase * TAU * 5.0) * 0.085) * weight, blend)
	head.rotation.y = -0.22 * weight if idle_action == 2 else 0.10 * weight * sin(idle_phase * TAU * 2.0)
	tongue.visible = idle_action == 1 and weight > 0.85 and sin(idle_phase * TAU * 5.0) > 0.24
	tail.rotation.z = lerpf(tail.rotation.z, sin(seconds * 3.1 + stride - 0.65) * (0.06 + run_mix * 0.15) - pitch * 0.42 + weight * 0.17, blend * 0.55)
	tail.rotation.y = sin(seconds * 2.1) * (0.095 + 0.055 * run_mix)
	for index in ears.size():
		ears[index].rotation.z = 0.25 * run_mix + (0.12 if not grounded else 0.0) + maxf(crouch * 0.73, alert * 1.03) + sin(seconds * 3.0 + index * 0.7) * 0.032
	for index in legs.size():
		var front := index % 2 == 0
		var hip := Vector3(0.24 if front else -0.47, 0.47, -0.143 if index < 2 else 0.143)
		var planted := Vector2(hip.x + (0.037 if front else 0.021), FOOT_HEIGHT)
		if idle_action == 2 and index == 3:
			hip += Vector3(0.25, 0.18, 0.16) * weight
		legs[index].position = hip
		var foot := planted
		if not grounded:
			var reaching := smoothstep(20.0, 280.0, motion.y)
			var release := (1.0 - smoothstep(0.0, 0.25, airborne_time)) if motion.y < 0.0 else 0.0
			var x_offset := (0.18 * release + 0.21 * reaching - 0.14 * gather) if front else (-0.23 * release - 0.12 * reaching + 0.17 * gather)
			foot += Vector2(x_offset, 0.115 + gather * 0.15 - reaching * 0.08)
		elif landing:
			foot.x += (0.13 if front else -0.11) * landing_weight
		elif moving:
			foot += _gallop_foot(fposmod(stride / TAU + FOOT_PHASE[index], 1.0)) * run_mix
		elif idle_action == 1 and index == 2:
			foot = planted.lerp(Vector2(0.52, 0.44 + sin(idle_phase * TAU * 5.0) * 0.025), weight)
		elif idle_action == 2 and index == 3:
			foot = planted.lerp(Vector2(-0.11, 0.57 + sin(idle_phase * TAU * 8.0) * 0.066), weight)
		if grounded:
			foot.y += _support_height(foot.x)
		else:
			var kick_x := -0.08 * tuck + 0.08 * push if front else 0.25 * tuck - 0.18 * push
			foot += Vector2(kick_x, tuck * 0.17 - push * 0.08)
			foot = foot.lerp(Vector2(0.51, 0.43) if front else Vector2(-0.15, 0.37), wall_brace)
		if not pose_initialized:
			feet.append(foot)
		feet[index] = feet[index].lerp(foot, blend)
		_solve_leg(index, feet[index], front)
	pose_initialized = true

func _support_height(foot_x: float) -> float:
	var actor := get_parent() as CharacterBody2D
	var foot_world := actor.global_position + Vector2(foot_x * cos(rig.rotation.y) * PIXELS_PER_UNIT, 0)
	var probe := PhysicsRayQueryParameters2D.create(
		foot_world + Vector2(0, -12), foot_world + Vector2(0, 18), actor.collision_mask, [actor.get_rid()])
	var hit := actor.get_world_2d().direct_space_state.intersect_ray(probe)
	if hit.is_empty():
		# Lift unsupported paws a little when the body still stands on the lip.
		return 0.09
	var normal: Vector2 = hit.normal
	if normal.y > -0.65:
		return 0.09
	var contact: Vector2 = hit.position
	return clampf((foot_world.y - contact.y) / PIXELS_PER_UNIT, -0.18, 0.18)

func _gallop_foot(phase: float) -> Vector2:
	const STANCE := 0.51
	if phase < STANCE:
		return Vector2(lerpf(0.23, -0.24, phase / STANCE), 0.0)
	var swing := (phase - STANCE) / (1.0 - STANCE)
	return Vector2(lerpf(-0.24, 0.23, smoothstep(0.0, 1.0, swing)), pow(sin(swing * PI), 1.2) * 0.135)

func _solve_leg(index: int, foot: Vector2, front: bool) -> void:
	var local := torso.transform.affine_inverse() * Vector3(foot.x, foot.y, legs[index].position.z)
	var target := Vector2(local.x - legs[index].position.x, local.y - legs[index].position.y)
	var distance := clampf(target.length(), absf(UPPER_LEG - LOWER_LEG) + 0.002, UPPER_LEG + LOWER_LEG - 0.004)
	var bend := 1.0 if front else -1.0
	var knee := bend * acos((distance * distance - UPPER_LEG * UPPER_LEG - LOWER_LEG * LOWER_LEG) / (2.0 * UPPER_LEG * LOWER_LEG))
	legs[index].rotation.z = atan2(target.x, -target.y) - atan2(LOWER_LEG * sin(knee), UPPER_LEG + LOWER_LEG * cos(knee))
	hocks[index].rotation.z = knee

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

func _ellipsoid(parent: Node3D, material: StandardMaterial3D, at: Vector3, dimensions: Vector3, tilt := 0.0) -> MeshInstance3D:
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
	return instance

func _material(hex_color: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex_color)
	material.roughness = 0.9
	return material
