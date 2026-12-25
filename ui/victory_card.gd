class_name VictoryCard
extends Control
## 이긴 뒤의 결과. 새로 딴 별이 하나씩 박히고, 그 별이 다음 동료를 부르는 칸을 채운다.

## 새 별이 하나 박힐 때마다. order는 이번 판에서 몇 번째 별인지.
signal star_lit(order: int)

const SIZE := Vector2(780, 890)
const CAPTIONS: Array[String] = ["승리", "무피격", "Perfect %d%%" % RecordBook.STAR_PERFECT]
const FIRST_S := 0.35
const STEP_S := 0.28
const POP_S := 0.22

var _improved := Hud.label(34, Hud.GOLD)
var _title := Hud.label(56, Color.WHITE)
var _captions: Array[Label] = []
var _detail := Hud.label(38, Hud.PALE)
var _history := Hud.label(32, Color(Hud.PALE, 0.7))
var _goal_title := Hud.label(38, Hud.PALE)
var _goal_count := Hud.label(40, Hud.GOLD)

var _owned: Array[bool] = [false, false, false]
var _fresh: Array[bool] = [false, false, false]
var _goal := RecordBook.Goal.new()
var _lit := 0
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	visible = false
	_improved.text = "신기록!"
	Hud.place(_improved, Rect2(0, 18, SIZE.x, 46))
	Hud.place(_title, Rect2(0, 60, SIZE.x, 80))
	for i in CAPTIONS.size():
		var caption := Hud.label(34, Hud.GOLD)
		caption.text = CAPTIONS[i]
		Hud.place(caption, Rect2(_star_at(i).x - 110, 296, 220, 46))
		_captions.append(caption)
	Hud.place(_detail, Rect2(0, 366, SIZE.x, 50))
	Hud.place(_history, Rect2(0, 418, SIZE.x, 44))
	Hud.place(_goal_title, Rect2(0, 516, SIZE.x, 50))
	Hud.place(_goal_count, Rect2(0, 690, SIZE.x, 50))
	for label: Label in [_improved, _title, _detail, _history, _goal_title, _goal_count] + _captions:
		add_child(label)


func open(enemy_name: String, stats: BattleStats, record: RecordBook.Entry, goal: RecordBook.Goal) -> void:
	_title.text = with_object(enemy_name) + " 쓰러뜨렸다"
	_improved.visible = record.improved
	_detail.text = "Perfect %d%%   %s" % [roundi(stats.perfect_ratio() * 100.0), stats.offset_text()]
	_history.text = "최고 공명 %d · 도전 %d번 · 승리 %d번" % [stats.best_resonance, record.tries, record.wins]
	_owned = record.stars()
	_fresh = record.fresh
	for i in _captions.size():
		_captions[i].add_theme_color_override("font_color", Hud.GOLD if _owned[i] else Color(Hud.PALE, 0.6))
	_goal = goal
	_goal_title.text = "다음 동료를 부르는 별" if goal.fighter else "동료가 모두 모였다"
	_lit = 0
	_time = 0.0
	visible = true
	modulate.a = 0.0
	_count_goal()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	modulate.a = minf(_time / 0.25, 1.0)
	while _lit < _fresh.count(true) and _time >= FIRST_S + _lit * STEP_S:
		star_lit.emit(_lit)
		_lit += 1
	_count_goal()
	queue_redraw()


## 아래 칸이 차는 것과 함께 숫자도 올라간다.
func _count_goal() -> void:
	if _goal.fighter == null:
		_goal_count.text = "%d / %d" % [_goal.total, _goal.most]
		return
	var filled := clampi(floori((_time - FIRST_S - POP_S) / STEP_S) + 1, 0, _goal.fresh)
	_goal_count.text = "%d / %d" % [_goal.have - _goal.fresh + filled, _goal.need]


## 이름 뒤에 받침에 맞는 조사를 붙인다.
static func with_object(word: String) -> String:
	var code := word.unicode_at(word.length() - 1) - 0xAC00
	return word + ("을" if code >= 0 and code < 11172 and code % 28 != 0 else "를")


static func _star_at(index: int) -> Vector2:
	return Vector2(SIZE.x / 2.0 + (index - 1) * 210.0, 222)


func _draw() -> void:
	draw_style_box(Hud.card_style(), Rect2(Vector2.ZERO, SIZE))
	var order := 0
	for i in _owned.size():
		if _fresh[i]:
			_draw_fresh(_star_at(i), 60.0, FIRST_S + order * STEP_S)
			order += 1
		else:
			Hud.draw_star(self, _star_at(i), 60.0, _owned[i])
	draw_line(Vector2(60, 488), Vector2(SIZE.x - 60, 488), Color(Hud.PALE, 0.25), 2.0)
	if _goal.fighter == null:
		Hud.draw_star(self, Vector2(SIZE.x / 2.0, 626), 40.0, true)
		return
	for i in _goal.need:
		var center := Vector2(SIZE.x / 2.0 + (i - (_goal.need - 1) / 2.0) * 100.0, 626)
		var earlier := _goal.have - _goal.fresh
		if i >= earlier and i < _goal.have:
			# 위에서 별이 박힌 다음에 아래 칸이 찬다.
			_draw_fresh(center, 34.0, FIRST_S + (i - earlier) * STEP_S + POP_S)
		else:
			Hud.draw_star(self, center, 34.0, i < _goal.have)


## at_s에 튀어나와 박히는 새 별.
func _draw_fresh(center: Vector2, radius: float, at_s: float) -> void:
	var t := (_time - at_s) / POP_S
	Hud.draw_star(self, center, radius, false)
	if t > 0.0:
		Hud.draw_star(self, center, radius * lerpf(1.9, 1.0, ease(minf(t, 1.0), 0.35)), true, 0.6 + 1.4 * exp(-t))
