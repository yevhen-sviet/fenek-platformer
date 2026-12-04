extends RefCounted

const NOTICE_RADIUS := 112.0
const LEAVE_RADIUS := 146.0
const SLEEP_ART = preload("res://art/sister-sleep.png")

var sprite: Sprite2D
var rest: AtlasTexture
var pointing: AtlasTexture
var point_time := 0.0
var greeting_time := 0.0
var seconds := 0.0
var nearby := false
var greeting_height := 4.0
var sleep: AtlasTexture
var quiet_time := 0.0
var last_player := Vector2.INF

func _init(actor: Sprite2D, seated: AtlasTexture, point_pose: AtlasTexture, hop_height: float) -> void:
	sprite = actor
	rest = seated
	pointing = point_pose
	greeting_height = hop_height
	sleep = AtlasTexture.new()
	sleep.atlas = SLEEP_ART
	sleep.region = Rect2(367, 44, 860, 933)
	sleep.filter_clip = true

func point(duration: float) -> void:
	point_time = duration
	greeting_time = 0.0
	quiet_time = 0.0

func update(delta: float, player: Vector2, home: Vector2, released: bool, cue: Vector2) -> void:
	seconds += delta
	var distance := player.distance_to(home)
	if player.distance_to(last_player) > 0.55:
		if released and nearby and quiet_time >= 3.0:
			greeting_time = 0.60
		quiet_time = 0.0
	else:
		quiet_time += delta
	last_player = player
	if not nearby and distance <= NOTICE_RADIUS:
		nearby = true
		if released and point_time <= 0.0:
			greeting_time = 0.60
	elif nearby and distance >= LEAVE_RADIUS:
		nearby = false
		greeting_time = 0.0
	point_time = maxf(point_time - delta, 0.0)
	greeting_time = maxf(greeting_time - delta, 0.0)

	var pointing_now := released and point_time > 0.0
	var sleeping := released and (not nearby or quiet_time >= 3.0) and not pointing_now
	var orientation := cue.x - home.x if pointing_now or not nearby else player.x - home.x
	if absf(orientation) > 5.0:
		sprite.flip_h = orientation < 0.0
	sprite.texture = pointing if pointing_now else (sleep if sleeping else rest)
	var dimensions := Vector2(76, 48) if pointing_now else (Vector2(39, 43) if sleeping else Vector2(58, 40))
	var phase := 1.0 - greeting_time / 0.60
	var hop := sin(phase * PI) * (greeting_height if released else 0.0)
	var breath := sin(seconds * (4.5 if nearby else 2.4)) * (0.7 if not pointing_now else 0.25)
	sprite.scale = (dimensions + Vector2(0, breath)) / sprite.texture.get_size()
	sprite.position = home + Vector2(0, -0.5 * (dimensions.y + breath) - hop)
	var tilt := clampf((player.y - home.y) / 260.0, -0.08, 0.07) if nearby and not pointing_now else 0.0
	if greeting_time > 0.0:
		tilt += sin(phase * TAU) * 0.09
	sprite.rotation = lerp_angle(sprite.rotation, tilt * (-1.0 if sprite.flip_h else 1.0), minf(delta * 11.0, 1.0))
