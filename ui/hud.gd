class_name Hud
extends CanvasLayer
## 균형 게이지, 하트, 공명, 판정 글자, 콤보, 결과 화면.

signal tune_pressed
signal menu_pressed
## 이긴 뒤 결과 화면에 별이 하나 박힐 때마다.
signal star_lit(order: int)

const GAUGE := preload("res://assets/sprites/ui_gauge.png")
const RING := preload("res://assets/sprites/ui_ring.png")
const HEART := preload("res://assets/sprites/ui_heart.png")
## 게이지 그림에서 차오르는 부분.
const GAUGE_FILL := Rect2(75, 40, 608, 68)
const HEART_PX := 88.0
const RING_PX := 190.0
## 연속 Perfect가 이만큼 이어지면 화면 가운데에 콤보를 크게 띄운다.
const COMBO_FROM := 2

const GOLD := Color(1.0, 0.82, 0.48)
const ORANGE := Color(1.0, 0.6, 0.24)
const PALE := Color(0.72, 0.8, 0.95)
const RED := Color(0.95, 0.36, 0.38)

var _root := Control.new()
var _name := label(46, PALE)
var _bar := Control.new()
var _hearts := Control.new()
var _ring := Control.new()
var _judgement := label(64, GOLD)
var _combo := Control.new()
var _resonance := label(92, GOLD)
var _resonance_caption := label(34, PALE)
var _prompt := label(58, GOLD)
var _result := label(50, PALE)
var _card := VictoryCard.new()
var _tune := corner_button("조절")
var _menu := corner_button("메인")

var _posture := 1.0
var _posture_shown := 1.0
## 이 적의 단계 수와, 지금 단계를 포함해 남은 단계 수.
var _phases := 1
var _phases_left := 1
var _bar_flash := 0.0
var _hearts_left := 0
var _hearts_max := 0
var _heart_flash := 0.0
## 방금 잃었거나 되찾아 반짝이는 칸.
var _flashing_heart := 0
var _resonance_count := 0
## 공명이 이만큼 쌓이면 반격한다. 캐릭터마다 다르다.
var _counter_every := 5
var _time := 0.0
var _judgement_tween: Tween
var _combo_tween: Tween
var _result_center := Vector2.ZERO
var _prompt_rest := Rect2()


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_resonance_caption.text = "공명"
	_result.add_theme_stylebox_override("normal", card_style())
	_card.star_lit.connect(star_lit.emit)
	_tune.pressed.connect(tune_pressed.emit)
	_menu.pressed.connect(menu_pressed.emit)
	_bar.draw.connect(_draw_bar)
	_hearts.draw.connect(_draw_hearts)
	_ring.draw.connect(_draw_ring)
	_combo.draw.connect(_draw_combo)
	for control: Control in [_bar, _hearts, _ring, _combo]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for control: Control in [_bar, _name, _hearts, _ring, _judgement, _combo, _resonance, _resonance_caption, _result, _card, _prompt, _tune, _menu]:
		_root.add_child(control)


## 결과 화면의 어두운 판.
static func card_style() -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.02, 0.027, 0.05, 0.78)
	panel.set_corner_radius_all(18)
	panel.set_content_margin_all(44)
	return panel


static func label(font_size: int, color: Color) -> Label:
	var made := Label.new()
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_font_size_override("font_size", font_size)
	made.add_theme_color_override("font_color", color)
	made.add_theme_color_override("font_outline_color", Color(0.02, 0.027, 0.05, 0.85))
	made.add_theme_constant_override("outline_size", 14)
	return made


## 화면 위쪽 구석의 작은 버튼.
static func corner_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 38)
	button.focus_mode = Control.FOCUS_NONE
	return button


func layout(size: Vector2, contact_y: float, safe_top: float) -> void:
	place(_name, Rect2(200, safe_top + 20, size.x - 400, 56))
	place(_bar, Rect2(130, safe_top + 78, size.x - 260, 104))
	place(_tune, Rect2(size.x - 160, safe_top + 14, 130, 62))
	place(_menu, Rect2(30, safe_top + 14, 130, 62))
	place(_judgement, Rect2(20, contact_y + 60, 380, 90))
	# 무기의 섬광보다 아래, 접점의 불꽃보다 위. 다음 공격의 신호를 가리지 않는다.
	place(_combo, Rect2(0, contact_y - 560, size.x, 380))
	_prompt_rest = Rect2(240, size.y - 170, size.x - 480, 90)
	var ring := Rect2(34, size.y - RING_PX - 50, RING_PX, RING_PX)
	place(_ring, ring)
	place(_resonance, ring)
	place(_resonance_caption, Rect2(34, ring.position.y - 46, RING_PX, 44))
	place(_hearts, Rect2(size.x - 34 - HEART_PX * Duel.HEARTS, size.y - 160, HEART_PX * Duel.HEARTS, HEART_PX))
	_result_center = Vector2(size.x / 2.0, contact_y - 400)
	# 위쪽 구석의 버튼을 덮지 않는다.
	var card_top := maxf(contact_y - 350.0 - VictoryCard.SIZE.y / 2.0, safe_top + 96.0)
	_card.position = Vector2((size.x - VictoryCard.SIZE.x) / 2.0, card_top)
	_place_prompt()


## 이긴 뒤에는 결과 화면 안에, 그 밖에는 화면 아래에 둔다.
func _place_prompt() -> void:
	place(_prompt, Rect2(_card.position + Vector2(0, 770), Vector2(VictoryCard.SIZE.x, 90)) if _card.visible else _prompt_rest)


static func place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
	control.pivot_offset = rect.size / 2.0


## 이 위치의 터치는 패링이 아니라 버튼 입력이다.
func owns_touch(at: Vector2) -> bool:
	return _tune.get_global_rect().grow(20).has_point(at) or _menu.get_global_rect().grow(20).has_point(at)


func reset(enemy_name: String, hearts: int, phases: int, counter_every: int) -> void:
	_counter_every = counter_every
	_phases = phases
	_phases_left = phases
	_name.text = enemy_name
	_posture = 1.0
	_posture_shown = 1.0
	_hearts_left = hearts
	_hearts_max = hearts
	_heart_flash = 0.0
	_judgement.modulate.a = 0.0
	_result.visible = false
	_card.visible = false
	_place_prompt()
	for control: Control in [_name, _bar, _hearts, _ring, _resonance_caption]:
		control.visible = true
	set_resonance(0)
	set_prompt("")


## 메인 화면의 글자가 걷히는 동안 서서히 나타난다.
func appear() -> void:
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.45)


func set_posture(ratio: float) -> void:
	_posture = clampf(ratio, 0.0, 1.0)
	_bar_flash = 1.0


## 보스가 다음 단계로 넘어가 게이지가 다시 차오른다.
func begin_phase(left: int) -> void:
	_phases_left = left
	_posture = 1.0
	_posture_shown = 0.0


func set_hearts(count: int) -> void:
	if count == _hearts_left:
		return
	_flashing_heart = mini(count, _hearts_left)
	_hearts_left = count
	_heart_flash = 1.0


func set_resonance(count: int) -> void:
	if count == 0:
		_hide_combo()
	elif count > _resonance_count and count >= COMBO_FROM:
		_pop_combo(count)
	_resonance_count = count
	_resonance.visible = count > 0
	_resonance.text = str(count)
	if count > 0:
		_resonance.scale = Vector2.ONE * minf(1.35 + count * 0.03, 1.7)
		create_tween().tween_property(_resonance, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## 길게 이어질수록 크게 튀어나온다. 반격이 나가는 순간에는 한 번 더 크다.
## 적의 몸 위에 뜨므로 잠깐만 또렷하고 곧 옅어진다.
func _pop_combo(count: int) -> void:
	_hide_combo()
	_combo.modulate.a = 1.0
	_combo.scale = Vector2.ONE * (1.7 if count % _counter_every == 0 else 1.4)
	_combo_tween = create_tween()
	_combo_tween.tween_property(_combo, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_combo_tween.tween_interval(0.2)
	_combo_tween.tween_property(_combo, "modulate:a", 0.0, 0.45)
	_combo.queue_redraw()


func _hide_combo() -> void:
	if _combo_tween:
		_combo_tween.kill()
	_combo.modulate.a = 0.0


func set_prompt(text: String) -> void:
	_prompt.text = text


func show_verdict(verdict: Duel.Verdict) -> void:
	var direction := "빨랐다" if verdict.offset_ms < 0.0 else "늦었다"
	var detail := "" if is_nan(verdict.offset_ms) else "%dms %s" % [roundi(absf(verdict.offset_ms)), direction]
	match verdict.result:
		ParryJudge.Result.PERFECT:
			_pop("공명 반격!" if verdict.counter else "PERFECT", GOLD, 64)
		ParryJudge.Result.GOOD:
			_pop("공명 반격!" if verdict.counter else "GOOD\n" + detail, GOLD if verdict.counter else PALE, 64 if verdict.counter else 46)
		ParryJudge.Result.WHIFF:
			if verdict.fooled:
				_pop("속았다!\n섬광을 기다려라", ORANGE, 46)
			else:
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


func show_victory(enemy_name: String, stats: BattleStats, record: RecordBook.Entry, goal: RecordBook.Goal, new_rank := "") -> void:
	_hide_fight()
	_card.open(enemy_name, stats, record, goal, new_rank)
	_place_prompt()


func show_defeat(stats: BattleStats, progress: float, record: RecordBook.Entry, goal: RecordBook.Goal, skill: SkillLog, rank_up := false) -> void:
	_hide_fight()
	_result.visible = true
	_result.text = "쓰러졌다%s\n\n무너뜨린 균형 %d%%   (최고 %d%%)\nPerfect %d%%   최고 공명 %d\n%s\n도전 %d번%s%s" % [
		"\n신기록!" if record.improved else "", roundi(progress * 100.0), roundi(record.best_progress * 100.0),
		roundi(stats.perfect_ratio() * 100.0), stats.best_resonance, stats.offset_text(), record.tries,
		_rank_line(skill, rank_up),
		"\n\n%s까지 별 %d개" % [goal.fighter.display_name, goal.need - goal.have] if goal.fighter else "",
	]
	_result.reset_size()
	_result.position = _result_center - _result.size / 2.0
	_result.modulate.a = 0.0
	create_tween().tween_property(_result, "modulate:a", 1.0, 0.25)


## 져도 실력이 어디쯤인지는 남는다.
func _rank_line(skill: SkillLog, rank_up: bool) -> String:
	if skill.rank() == SkillLog.UNRANKED:
		return ""
	return "\n\n%s %s · 최근 Perfect %d%%" % ["실력 등급 상승!" if rank_up else "실력 등급", SkillLog.title_of(skill.rank()), skill.percent()]


func _hide_fight() -> void:
	for control: Control in [_name, _bar, _hearts, _ring, _resonance, _resonance_caption]:
		control.visible = false


func _process(delta: float) -> void:
	_time += delta
	_posture_shown = move_toward(_posture_shown, _posture, delta * (0.7 if _posture_shown > _posture else 1.4))
	_bar_flash = move_toward(_bar_flash, 0.0, delta * 4.0)
	_heart_flash = move_toward(_heart_flash, 0.0, delta * 2.5)
	_prompt.modulate.a = 0.65 + 0.35 * sin(_time * 7.0)
	for control: Control in [_bar, _hearts, _ring]:
		control.queue_redraw()


## 그림에는 가득 찬 게이지가 그려져 있다. 깎인 만큼 양쪽 끝에서 어둡게 덮는다.
func _draw_bar() -> void:
	var fit := _bar.size / GAUGE.get_size()
	_bar.draw_texture_rect(GAUGE, Rect2(Vector2.ZERO, _bar.size), false)
	var fill := Rect2(GAUGE_FILL.position * fit, GAUGE_FILL.size * fit)
	_draw_drained(fill, _posture, Color(1.0, 0.95, 0.85))
	_draw_drained(fill, _posture_shown, Color(0.02, 0.028, 0.055))
	if _bar_flash > 0.0:
		var width := fill.size.x * _posture
		_bar.draw_rect(Rect2(fill.get_center().x - width / 2.0, fill.position.y, width, fill.size.y), Color(1, 1, 1, 0.7 * _bar_flash))
	_draw_phases()


## 보스는 남은 단계를 게이지 아래 마름모로 보여 준다. 넘긴 단계는 테두리만 남는다.
func _draw_phases() -> void:
	if _phases < 2:
		return
	for i in _phases:
		var center := Vector2(_bar.size.x / 2.0 + (i - (_phases - 1) / 2.0) * 46.0, _bar.size.y + 10.0)
		draw_diamond(_bar, center, 15.0, PALE if i < _phases_left else Color(0.02, 0.028, 0.055), Color(PALE, 0.8))


static func draw_diamond(on: Control, center: Vector2, radius: float, fill: Color, edge: Color) -> void:
	var points := PackedVector2Array()
	for corner: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		points.append(center + corner * radius)
	if fill.a > 0.0:
		on.draw_colored_polygon(points.slice(0, 4), fill)
	on.draw_polyline(points, edge, 3.0, true)


## 딴 별은 금색으로 차고, 아직 못 딴 별은 테두리만 보인다. glow는 막 딴 별의 빛.
static func draw_star(on: Control, center: Vector2, radius: float, full: bool, glow := 0.0) -> void:
	if glow > 0.0:
		on.draw_circle(center, radius * 1.7, Color(GOLD, minf(0.14 * glow, 1.0)))
		on.draw_circle(center, radius * 1.3, Color(GOLD, minf(0.18 * glow, 1.0)))
	var points := PackedVector2Array()
	for i in 11:
		points.append(center + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * radius * (1.0 if i % 2 == 0 else 0.45))
	on.draw_colored_polygon(points.slice(0, 10), GOLD if full else Color(0.02, 0.028, 0.055, 0.75))
	on.draw_polyline(points, GOLD if full else Color(PALE, 0.55), 3.0, true)


func _draw_drained(fill: Rect2, ratio: float, color: Color) -> void:
	var gap := fill.size.x * (1.0 - ratio) / 2.0
	if gap > 0.0:
		_bar.draw_rect(Rect2(fill.position, Vector2(gap, fill.size.y)), color)
		_bar.draw_rect(Rect2(fill.end.x - gap, fill.position.y, gap, fill.size.y), color)


## 잃은 하트는 어두워지고 작아진다. 색만으로 구분하지 않는다.
func _draw_hearts() -> void:
	for i in _hearts_max:
		var alive := i < _hearts_left
		var flashing := i == _flashing_heart and _heart_flash > 0.0
		var size := HEART_PX * (1.0 if alive else 0.62)
		var tint := Color.WHITE if alive else Color(0.28, 0.32, 0.42)
		if flashing:
			size = lerpf(size, HEART_PX * 1.5, _heart_flash)
			tint = tint.lerp(Color(2.0, 1.6, 1.6), _heart_flash)
		var center := Vector2((i + 0.5) * HEART_PX, HEART_PX / 2.0)
		_hearts.draw_texture_rect(HEART, Rect2(center - Vector2.ONE * size / 2.0, Vector2.ONE * size), false, tint)


## 큰 숫자 아래에 COMBO를 놓는다.
## 숫자가 커질 때마다 글자를 새로 만들지 않도록, 글자 크기는 그대로 두고 늘려 그린다.
func _draw_combo() -> void:
	var center := _combo.size / 2.0
	if _resonance_count < COMBO_FROM:
		# 보이지 않을 때 숫자를 모두 그려 두어, 첫 콤보에서 큰 글자를 만드느라 멈칫하지 않게 한다.
		_draw_centered("0123456789", center, 260, 1.0, GOLD)
		return
	_draw_centered(str(_resonance_count), center + Vector2(0, 50), 260, 0.85 + 0.035 * mini(_resonance_count, 10), GOLD)
	_draw_centered("COMBO", center + Vector2(0, 140), 76, 1.0, ORANGE)


## at은 글자 밑줄의 가운데.
func _draw_centered(text: String, at: Vector2, font_size: int, grow: float, color: Color) -> void:
	var font := _judgement.get_theme_font(&"font")
	var start := Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0, 0)
	_combo.draw_set_transform(at, 0.0, Vector2.ONE * grow)
	_combo.draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 22, Color(0.02, 0.027, 0.05, 0.85))
	_combo.draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## 고리는 다음 반격까지 남은 공명을 보여 준다.
func _draw_ring() -> void:
	var tint := Color.WHITE if _resonance_count > 0 else Color(0.5, 0.55, 0.65)
	_ring.draw_texture_rect(RING, Rect2(Vector2.ZERO, _ring.size), false, tint)
	if _resonance_count == 0:
		return
	var filled := (_resonance_count - 1) % _counter_every + 1
	var step := TAU / _counter_every
	for i in filled:
		_ring.draw_arc(_ring.size / 2.0, RING_PX * 0.415, -PI / 2 + step * i + 0.07, -PI / 2 + step * (i + 1) - 0.07, 16,
				GOLD if filled == _counter_every else ORANGE, 13.0, true)
