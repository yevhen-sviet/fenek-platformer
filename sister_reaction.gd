extends RefCounted

const NOTICE_RADIUS := 112.0
const LEAVE_RADIUS := 146.0
const SLEEP_DELAY := 3.0
const GREETING_DURATION := 0.60
const POSE_BLEND_DURATION := 0.18
const SLEEP_ART = preload("res://art/sister-sleep.png")

var sprite: Sprite2D
var previous_pose: Sprite2D
var rest: AtlasTexture
var pointing: AtlasTexture
var sleep: AtlasTexture
var point_time := 0.0
var point_elapsed := 0.0
var greeting_time := 0.0
var pose_blend := 0.0
var seconds := 0.0
var nearby := false
var greeting_height := 4.0
var quiet_time := 0.0
var activity_anchor := Vector2.INF
var turn_pose := 1.0

func _init(actor: Sprite2D, seated: AtlasTexture, point_pose: AtlasTexture, hop_height: float) -> void:
	sprite = actor
	rest = seated
	pointing = point_pose
	greeting_height = hop_height
	sleep = AtlasTexture.new()
	sleep.atlas = SLEEP_ART
	sleep.region = Rect2(367, 44, 860, 933)
	sleep.filter_clip = true

	previous_pose = Sprite2D.new()
	previous_pose.centered = sprite.centered
	previous_pose.z_index = sprite.z_index
	previous_pose.hide()
	var parent := sprite.get_parent()
	parent.add_child(previous_pose)
	parent.move_child(previous_pose, sprite.get_index())
	turn_pose = -1.0 if sprite.flip_h else 1.0

func point(duration: float) -> void:
	point_time = duration
	point_elapsed = 0.0
	greeting_time = 0.0
	quiet_time = 0.0

func update(delta: float, player: Vector2, home: Vector2, released: bool, cue: Vector2) -> void:
	seconds += delta
	var distance := player.distance_to(home)
	if player.distance_to(activity_anchor) > 3.0:
		activity_anchor = player
		quiet_time = 0.0
	else:
		quiet_time += delta
	if not nearby and distance <= NOTICE_RADIUS:
		nearby = true
		quiet_time = 0.0
	elif nearby and distance >= LEAVE_RADIUS:
		nearby = false
		greeting_time = 0.0

	point_time = maxf(point_time - delta, 0.0)
	greeting_time = maxf(greeting_time - delta, 0.0)
	var pointing_now := released and point_time > 0.0
	var sleeping := released and (not nearby or quiet_time >= SLEEP_DELAY) and not pointing_now
	var pose := pointing if pointing_now else (sleep if sleeping else rest)
	if released and nearby and pose == rest and sprite.texture == sleep:
		greeting_time = GREETING_DURATION
	_set_pose(pose, delta)

	var orientation := cue.x - home.x if pointing_now else player.x - home.x
	var turn_target := -1.0 if sprite.flip_h else 1.0
	if not sleeping and absf(orientation) > 9.0:
		turn_target = signf(orientation)
	turn_pose = move_toward(turn_pose, turn_target, delta * 13.0)
	if not is_zero_approx(turn_pose):
		sprite.flip_h = turn_pose < 0.0

	var phase := 1.0 - greeting_time / GREETING_DURATION
	var hop := sin(phase * PI) * (greeting_height if released else 0.0)
	var nod := 0.0
	if pointing_now:
		point_elapsed += delta
		var beat := point_elapsed * 2.4
		nod = pow(sin(fposmod(beat, 1.0) * PI), 2.0) * (1.0 - smoothstep(1.0, 2.0, beat))
	var dimensions := Vector2(76, 48) if pointing_now else (Vector2(39, 43) if sleeping else Vector2(58, 40))
	var breath := sin(seconds * (2.4 if sleeping else 4.5)) * (0.25 if pointing_now else 0.7)
	var size := dimensions + Vector2(0, breath)
	sprite.scale = size / sprite.texture.get_size() * Vector2(0.76 + absf(turn_pose) * 0.24, 1.0)
	var direction := -1.0 if sprite.flip_h else 1.0
	sprite.position = home + Vector2(direction * nod * 2.2, -size.y * 0.5 - hop)
	var tilt := clampf((player.y - home.y) / 260.0, -0.08, 0.07) if nearby and not sleeping and not pointing_now else 0.0
	if greeting_time > 0.0:
		tilt += sin(phase * TAU) * 0.09
	tilt += nod * 0.09
	sprite.rotation = lerp_angle(sprite.rotation, tilt * direction, 1.0 - exp(-delta * 15.0))

func _set_pose(pose: AtlasTexture, delta: float) -> void:
	if sprite.texture != pose:
		previous_pose.texture = sprite.texture
		previous_pose.transform = sprite.transform
		previous_pose.flip_h = sprite.flip_h
		previous_pose.modulate = sprite.modulate
		previous_pose.show()
		pose_blend = POSE_BLEND_DURATION
		sprite.texture = pose

	pose_blend = maxf(pose_blend - delta, 0.0)
	var opacity := smoothstep(0.0, POSE_BLEND_DURATION, pose_blend)
	previous_pose.self_modulate.a = opacity
	previous_pose.visible = pose_blend > 0.0
	sprite.self_modulate.a = 1.0 - opacity
