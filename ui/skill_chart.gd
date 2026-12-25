class_name SkillChart
extends Control
## 날짜별 Perfect 비율. 등급이 바뀌는 높이에 점선을 긋고 이름을 붙인다.
## 점이나 그 근처를 누르면 그날의 자세한 기록이 나온다. 해 본 날만 차례로 놓는다.

const MOST_DAYS := 14
## 그림이 놓이는 곳. 오른쪽에는 등급의 이름이 들어간다.
const TOP := 130.0
const BOTTOM := 52.0
const LEFT := 70.0
const RIGHT := 150.0
const LINE := Color(0.788, 0.522, 0.153)
const SURFACE := Color(0.02, 0.028, 0.055)

var _days: Array[SkillLog.Day] = []
var _chosen := 0
var _title := Hud.label(40, Hud.PALE)
var _detail := Hud.label(34, Color.WHITE)


func _ready() -> void:
	custom_minimum_size.y = 470
	# 누른 채 넘기면 화면이 넘어가야 하므로 입력을 위로도 보낸다.
	mouse_filter = Control.MOUSE_FILTER_PASS
	_title.text = "날짜별 Perfect"
	for pair: Array in [[_title, Rect2(0, 0, 900, 52)], [_detail, Rect2(0, 52, 960, 48)]]:
		pair[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		pair[0].position = pair[1].position
		pair[0].size = pair[1].size
		add_child(pair[0])


func open(days: Array[SkillLog.Day]) -> void:
	_days = days
	choose(days.size() - 1)


func choose(index: int) -> void:
	_chosen = index
	queue_redraw()
	if _days.is_empty():
		_detail.text = "이기든 지든, 한 판을 끝내면 여기에 남는다"
		return
	var day := _days[index]
	var mean := day.mean_offset_ms()
	_detail.text = "%s · Perfect %d%% · 공격 %d번 · 평균 %dms %s" % [
		_short(day.date), day.percent(), day.attacks(), roundi(absf(mean)), "빠름" if mean < 0.0 else "늦음"]


static func _short(date: String) -> String:
	var parts := date.split("-")
	return "%d월 %d일" % [int(parts[1]), int(parts[2])]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _days.is_empty():
		var nearest := 0
		for i in _days.size():
			if absf(_point(i).x - event.position.x) < absf(_point(nearest).x - event.position.x):
				nearest = i
		choose(nearest)


func _height_of(percent: float) -> float:
	return lerpf(size.y - BOTTOM, TOP, percent / 100.0)


func _point(index: int) -> Vector2:
	var wide := size.x - LEFT - RIGHT
	var along := float(index) / (_days.size() - 1) if _days.size() > 1 else 0.5
	return Vector2(LEFT + 30.0 + (wide - 60.0) * along, _height_of(_days[index].percent()))


func _draw() -> void:
	var font := get_theme_default_font()
	var right := size.x - RIGHT
	for percent: int in [0, 100]:
		var y := _height_of(percent)
		draw_line(Vector2(LEFT, y), Vector2(right, y), Color(Hud.PALE, 0.18), 2.0)
		draw_string(font, Vector2(0, y + 10), "%d%%" % percent, HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 12, 26, Color(Hud.PALE, 0.75))
	for rank in SkillLog.RANKS.slice(1):
		var y := _height_of(rank.from)
		draw_dashed_line(Vector2(LEFT, y), Vector2(right, y), Color(Hud.PALE, 0.38), 2.0, 9.0)
		draw_string(font, Vector2(right + 12, y + 10), "%s %d%%" % [rank.title, rank.from], HORIZONTAL_ALIGNMENT_LEFT, RIGHT, 28, Hud.PALE)
	if _days.is_empty():
		return
	var line := PackedVector2Array()
	for i in _days.size():
		line.append(_point(i))
	if line.size() > 1:
		draw_polyline(line, LINE, 5.0, true)
	for i in line.size():
		var radius := 13.0 if i == _chosen else 8.0
		draw_circle(line[i], radius + 4.0, SURFACE)
		draw_circle(line[i], radius, Hud.GOLD if i == _chosen else LINE)
	# 양 끝의 날짜와, 고른 날의 값만 적는다.
	for i: int in ([0, line.size() - 1] if line.size() > 1 else [0]):
		draw_string(font, Vector2(line[i].x - 80, size.y - 10), _short(_days[i].date), HORIZONTAL_ALIGNMENT_CENTER, 160, 26, Color(Hud.PALE, 0.75))
	var at := line[_chosen] + Vector2(-60, -28 if line[_chosen].y > TOP + 40 else 52)
	draw_string_outline(font, at, "%d%%" % _days[_chosen].percent(), HORIZONTAL_ALIGNMENT_CENTER, 120, 34, 12, SURFACE)
	draw_string(font, at, "%d%%" % _days[_chosen].percent(), HORIZONTAL_ALIGNMENT_CENTER, 120, 34, Color.WHITE)
