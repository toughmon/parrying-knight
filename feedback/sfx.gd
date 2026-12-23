class_name Sfx
extends Node
## 효과음 재생. 같은 소리가 연달아 나오지 않게 고르고 음높이를 조금씩 흔든다.

const VOICES := 14
const PITCH_JITTER := 0.03
const AMBIENT_DB := -20.0

const STREAMS := {
	&"perfect": [
		preload("res://assets/audio/perfect_1.wav"),
		preload("res://assets/audio/perfect_2.wav"),
		preload("res://assets/audio/perfect_3.wav"),
		preload("res://assets/audio/perfect_4.wav"),
	],
	&"good": [
		preload("res://assets/audio/good_1.wav"),
		preload("res://assets/audio/good_2.wav"),
		preload("res://assets/audio/good_3.wav"),
	],
	&"swing": [
		preload("res://assets/audio/swing_1.wav"),
		preload("res://assets/audio/swing_2.wav"),
		preload("res://assets/audio/swing_3.wav"),
	],
	&"whiff": [
		preload("res://assets/audio/whiff_1.wav"),
		preload("res://assets/audio/whiff_2.wav"),
	],
	&"ring": [preload("res://assets/audio/ring.wav")],
	&"thump": [preload("res://assets/audio/thump.wav")],
	&"glint": [preload("res://assets/audio/glint.wav")],
	&"hurt": [preload("res://assets/audio/hurt.wav")],
	&"stagger": [preload("res://assets/audio/stagger.wav")],
	&"execute": [preload("res://assets/audio/execute.wav")],
	&"ignite": [preload("res://assets/audio/ignite.wav")],
}

var options: FeedbackOptions

var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _last_pick := {}
var _ambient := AudioStreamPlayer.new()
var _ambient_tween: Tween


func _ready() -> void:
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	var wind: AudioStreamWAV = preload("res://assets/audio/wind_loop.wav").duplicate()
	wind.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wind.loop_end = roundi(wind.get_length() * wind.mix_rate)
	_ambient.stream = wind
	_ambient.volume_db = AMBIENT_DB
	add_child(_ambient)
	_ambient.play()


func _process(_delta: float) -> void:
	AudioServer.set_bus_volume_linear(0, options.sound if options else 1.0)


func play(key: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	var choices: Array = STREAMS[key]
	var pick := randi() % choices.size()
	if choices.size() > 1 and pick == _last_pick.get(key, -1):
		pick = (pick + 1) % choices.size()
	_last_pick[key] = pick

	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = choices[pick]
	voice.volume_db = volume_db
	voice.pitch_scale = pitch * randf_range(1.0 - PITCH_JITTER, 1.0 + PITCH_JITTER)
	voice.play()


## 주변음을 순간적으로 낮췄다가 되돌려 타격음을 돋보이게 한다.
func duck_ambient(depth_db: float, recover_s: float) -> void:
	if _ambient_tween:
		_ambient_tween.kill()
	_ambient.volume_db = AMBIENT_DB - depth_db
	_ambient_tween = create_tween()
	_ambient_tween.tween_property(_ambient, "volume_db", AMBIENT_DB, recover_s)


func silence() -> void:
	for voice in _voices:
		voice.stop()
