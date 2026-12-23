class_name FeedbackPlayer
extends Node2D
## FeedbackProfile을 받아 섬광, 불꽃, 빛, 흔들림, 진동, 소리를 재생한다.
## 접점(월드 원점)에 놓이며, 화면이 멈춘 동안에도 스스로 계속 움직인다.

## 공명 단계별로 올라가는 음(반음). 5음계라 어떤 순서로 울려도 어울린다.
const RESONANCE_SEMITONES := [0, 2, 4, 7, 9, 12]
const EXECUTE_BOOM_MS := 200.0
const EXECUTE_SLOWMO := 0.3
const EXECUTE_SLOWMO_MS := 900.0

var options: FeedbackOptions
var sfx: Sfx
## 흔들림과 확대를 적용할 노드. 원점이 접점이라 확대 중심도 접점이 된다.
var world: Node2D
var world_origin := Vector2.ZERO

var _sparks := Sparks.new()
var _contact := ContactFx.new()
var _light := PointLight2D.new()

var _profile: FeedbackProfile
var _age_ms := 0.0
var _shake_delay_ms := 0.0
var _light_age_ms := INF
var _slowmo_ms := 0.0
var _queue: Array[Dictionary] = []


func _ready() -> void:
	var glow := make_glow_texture()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	additive.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_contact.glow_texture = glow
	for node: Node2D in [_contact, _sparks]:
		node.material = additive
		add_child(node)
	_light.texture = glow
	_light.energy = 0.0
	add_child(_light)


static func make_glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 0.8, 1.0])
	gradient.colors = PackedColorArray([
		Color(1, 1, 1, 1), Color(1, 1, 1, 0.66), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func play_parry(profile: FeedbackProfile, perfect: bool, resonance: int) -> void:
	_start(profile, profile.hitstop_ms)
	_burst(profile)
	if perfect:
		var step := mini(maxi(resonance - 1, 0), RESONANCE_SEMITONES.size() - 1)
		var octave: float = RESONANCE_SEMITONES[step] / 12.0
		sfx.play(&"perfect", profile.sound_db, pow(2.0, octave * 0.3))
		sfx.play(&"ring", profile.sound_db - 9.0 + step, pow(2.0, octave))
		sfx.duck_ambient(18.0, 0.7)
		_later(profile.hitstop_ms, func() -> void: sfx.play(&"thump", profile.sound_db - 6.0))
	else:
		sfx.play(&"good", profile.sound_db)


## 공명 반격. 패링의 정지가 풀린 뒤 기사가 되받아 벤다.
func play_counter(profile: FeedbackProfile, delay_ms: float) -> void:
	_later(delay_ms, func() -> void:
		_contact.slash()
		_sparks.burst(profile.spark_count, profile.spark_speed * 1.2)
		sfx.play(&"execute", profile.sound_db - 7.0, 1.35))


## 보스가 다음 단계로 넘어가며 포효한다.
func play_roar(profile: FeedbackProfile) -> void:
	_start(profile, 0.0)
	sfx.play(&"stagger", profile.sound_db, 0.55)
	sfx.play(&"thump", profile.sound_db, 0.7)
	sfx.duck_ambient(18.0, 1.2)


func play_hurt(profile: FeedbackProfile) -> void:
	_start(profile, 0.0)
	sfx.play(&"hurt", profile.sound_db)
	sfx.duck_ambient(10.0, 0.5)


## 0ms 베기 자국과 정지 → 200ms 폭발. 그 사이는 완전한 무음이다.
func play_execute(profile: FeedbackProfile) -> void:
	_start(profile, EXECUTE_BOOM_MS)
	_light_age_ms = INF
	_contact.slash()
	sfx.silence()
	sfx.duck_ambient(60.0, 2.5)
	_later(EXECUTE_BOOM_MS, func() -> void:
		_light_age_ms = 0.0
		_burst(profile)
		_slowmo_ms = EXECUTE_SLOWMO_MS
		sfx.play(&"execute", profile.sound_db))


func reset() -> void:
	_queue.clear()
	_sparks.clear()
	_contact.clear()
	_profile = null
	_slowmo_ms = 0.0
	_light.energy = 0.0
	world.transform = Transform2D(0.0, world_origin)


## 한 프레임 진행하고, 슬로모션이 적용된 시간(초)을 돌려준다.
func tick(delta: float) -> float:
	var ms := delta * 1000.0
	_age_ms += ms
	_light_age_ms += ms
	var due := _queue.filter(func(e: Dictionary) -> bool: return e.at <= _age_ms)
	_queue = _queue.filter(func(e: Dictionary) -> bool: return e.at > _age_ms)
	for event in due:
		event.action.call()

	var scale_now := 1.0
	if _slowmo_ms > 0.0:
		scale_now = lerpf(1.0, EXECUTE_SLOWMO, clampf(_slowmo_ms / 300.0, 0.0, 1.0))
		_slowmo_ms -= ms
	_sparks.tick(delta * scale_now)
	_contact.tick(delta)
	_update_light()
	_update_shake()
	return delta * scale_now


func _start(profile: FeedbackProfile, shake_delay_ms: float) -> void:
	# 앞선 타격의 예약(저음 등)이 남아 있으면 지금 처리해 잃어버리지 않는다.
	for event in _queue:
		event.action.call()
	_queue.clear()
	_profile = profile
	_age_ms = 0.0
	_light_age_ms = 0.0
	_shake_delay_ms = shake_delay_ms
	if OS.has_feature("mobile") and options.vibration > 0.0 and profile.vibrate_ms > 0:
		Input.vibrate_handheld(profile.vibrate_ms, profile.vibrate_amplitude * options.vibration)


func _later(delay_ms: float, action: Callable) -> void:
	_queue.append({at = _age_ms + delay_ms, action = action})


func _burst(profile: FeedbackProfile) -> void:
	_sparks.burst(profile.spark_count, profile.spark_speed)
	_contact.burst(profile.flare_px * lerpf(0.4, 1.0, options.flash), profile.ring_px)


func _update_light() -> void:
	if _profile == null:
		return
	var fade := clampf(1.0 - (_light_age_ms - _profile.light_hold_ms) / _profile.light_fade_ms, 0.0, 1.0)
	if _light_age_ms == INF:
		fade = 0.0
	_light.color = _profile.light_color
	_light.texture_scale = _profile.light_radius / 128.0
	_light.energy = _profile.light_energy * fade * fade * lerpf(0.35, 1.0, options.flash)


func _update_shake() -> void:
	if _profile == null:
		return
	var t := (_age_ms - _shake_delay_ms) / _profile.shake_ms
	if t < 0.0 or t >= 1.0:
		world.transform = Transform2D(0.0, world_origin)
		return
	var power := pow(1.0 - t, 2.0) * options.shake
	var s := _age_ms / 1000.0
	var offset := Vector2(sin(s * 97.0) * 0.8, cos(s * 113.0)) * _profile.shake_px * power
	var zoom := 1.0 + _profile.zoom * power
	world.position = world_origin + offset
	world.scale = Vector2.ONE * zoom
	world.rotation = sin(s * 71.0) * _profile.shake_px * 0.0004 * power
