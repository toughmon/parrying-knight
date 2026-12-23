class_name Hud
extends CanvasLayer
## 균형 게이지, 공명, 판정 글자, 결과 화면.

signal tune_pressed

const GOLD := Color(1.0, 0.82, 0.48)
const ORANGE := Color(1.0, 0.6, 0.24)
const PALE := Color(0.72, 0.8, 0.95)
const RED := Color(0.95, 0.36, 0.38)

var _root := Control.new()
var _name := _label(46, PALE)
var _bar := Control.new()
var _judgement := _label(64, GOLD)
var _resonance := _label(120, GOLD)
var _resonance_caption := _label(34, PALE)
var _prompt := _label(58, GOLD)
var _result := _label(50, PALE)
var _tune := Button.new()

var _posture := 1.0
var _posture_shown := 1.0
var _bar_flash := 0.0
var _time := 0.0
var _judgement_tween: Tween


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_name.text = "해골 병사"
	_resonance_caption.text = "공명"
	_tune.text = "조절"
	_tune.add_theme_font_size_override("font_size", 38)
	_tune.focus_mode = Control.FOCUS_NONE
	_tune.pressed.connect(tune_pressed.emit)
	_bar.draw.connect(_draw_bar)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for control: Control in [_name, _bar, _judgement, _resonance, _resonance_caption, _prompt, _result, _tune]:
		_root.add_child(control)
	reset()


static func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.027, 0.05, 0.85))
	label.add_theme_constant_override("outline_size", 14)
	return label


func layout(size: Vector2, contact_y: float, safe_top: float) -> void:
	_place(_name, Rect2(200, safe_top + 28, size.x - 400, 56))
	_place(_bar, Rect2(140, safe_top + 96, size.x - 280, 26))
	_place(_tune, Rect2(size.x - 160, safe_top + 22, 130, 66))
	_place(_judgement, Rect2(20, contact_y + 60, 380, 90))
	_place(_prompt, Rect2(240, size.y - 170, size.x - 480, 90))
	_place(_resonance_caption, Rect2(20, size.y - 250, 240, 44))
	_place(_resonance, Rect2(20, size.y - 215, 240, 130))
	_place(_result, Rect2(80, contact_y - 560, size.x - 160, 520))


static func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
	control.pivot_offset = rect.size / 2.0


## 이 위치의 터치는 패링이 아니라 버튼 입력이다.
func owns_touch(at: Vector2) -> bool:
	return _tune.get_global_rect().grow(20).has_point(at)


func reset() -> void:
	_posture = 1.0
	_posture_shown = 1.0
	_judgement.modulate.a = 0.0
	_result.visible = false
	_name.visible = true
	_bar.visible = true
	set_resonance(0)
	set_prompt("")


func set_posture(ratio: float) -> void:
	_posture = clampf(ratio, 0.0, 1.0)
	_bar_flash = 1.0


func set_resonance(count: int) -> void:
	_resonance.visible = count > 0
	_resonance_caption.visible = count > 0
	_resonance.text = str(count)
	if count > 0:
		_resonance.scale = Vector2.ONE * minf(1.35 + count * 0.03, 1.7)
		create_tween().tween_property(_resonance, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func set_prompt(text: String) -> void:
	_prompt.text = text


func show_judgement(result: ParryJudge.Result, offset_ms: float) -> void:
	var direction := "빨랐다" if offset_ms < 0.0 else "늦었다"
	var detail := "" if is_nan(offset_ms) else "%dms %s" % [roundi(absf(offset_ms)), direction]
	match result:
		ParryJudge.Result.PERFECT:
			_pop("PERFECT", GOLD, 64)
		ParryJudge.Result.GOOD:
			_pop("GOOD\n" + detail, PALE, 46)
		ParryJudge.Result.WHIFF:
			_pop(detail if detail else "헛침", ORANGE, 46)
		ParryJudge.Result.HIT:
			_pop("피격", RED, 60)


func _pop(text: String, color: Color, font_size: int) -> void:
	if _judgement_tween:
		_judgement_tween.kill()
	_judgement.text = text
	_judgement.add_theme_color_override("font_color", color)
	_judgement.add_theme_font_size_override("font_size", font_size)
	_judgement.modulate.a = 1.0
	_judgement.scale = Vector2.ONE * 1.25
	_judgement_tween = create_tween()
	_judgement_tween.tween_property(_judgement, "scale", Vector2.ONE, 0.12)
	_judgement_tween.tween_interval(0.45)
	_judgement_tween.tween_property(_judgement, "modulate:a", 0.0, 0.25)


func show_result(stats: BattleStats) -> void:
	_name.visible = false
	_bar.visible = false
	set_resonance(0)
	_result.visible = true
	_result.text = "봉화가 켜졌다\n\nPerfect %d%%   최고 공명 %d\n피격 %d   헛침 %d\n%s" % [
		roundi(stats.perfect_ratio() * 100.0), stats.best_resonance, stats.hits, stats.whiffs, stats.offset_text(),
	]
	_result.modulate.a = 0.0
	create_tween().tween_property(_result, "modulate:a", 1.0, 0.4)


func _process(delta: float) -> void:
	_time += delta
	_posture_shown = move_toward(_posture_shown, _posture, delta * 0.7)
	_bar_flash = move_toward(_bar_flash, 0.0, delta * 4.0)
	_prompt.modulate.a = 0.65 + 0.35 * sin(_time * 7.0)
	_bar.queue_redraw()


func _draw_bar() -> void:
	var size := _bar.size
	_bar.draw_rect(Rect2(Vector2.ZERO, size).grow(5), Color(0.3, 0.38, 0.55))
	_bar.draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.08))
	_draw_centered(_posture_shown, Color(1.0, 0.95, 0.85))
	_draw_centered(_posture, PALE.lerp(Color.WHITE, _bar_flash))


func _draw_centered(ratio: float, color: Color) -> void:
	var width := _bar.size.x * ratio
	_bar.draw_rect(Rect2((_bar.size.x - width) / 2.0, 0, width, _bar.size.y), color)
