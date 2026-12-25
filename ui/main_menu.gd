class_name MainMenu
extends CanvasLayer
## 메인 화면. 전투와 같은 무대 위에 제목과 다음 상대를 띄운다.
## 시작을 누르면 글자만 걷히고, 뒤에 서 있던 적이 그대로 걸어 나온다.

signal start_pressed
## 상대를 바꾼다. -1은 앞, 1은 뒤.
signal browsed(step: int)
## 캐릭터를 바꾼다.
signal fighter_browsed(step: int)
signal tune_pressed
signal records_pressed

const FRAME := preload("res://assets/sprites/ui_button.png")
const TITLE_SHADER := preload("res://ui/title.gdshader")
const TITLE := "패링 나이트"
const TITLE_PX := 206
## 갈라진 제목의 아래쪽이 미끄러진 거리.
const TITLE_SLIP := Vector2(12, 9)
const PIP_GAP := 62.0

var _root := Control.new()
var _title: Array[Label] = []
var _tagline := Hud.label(44, Hud.PALE)
var _chapter := Hud.label(42, Hud.PALE)
var _pips := Control.new()
var _name := Hud.label(88, Color.WHITE)
var _stars := Control.new()
var _total := Hud.label(46, Hud.GOLD)
var _total_star := Control.new()
var _previous := _arrow(-1, browsed)
var _next := _arrow(1, browsed)
var _fighter := Hud.label(58, Hud.GOLD)
var _style := Hud.label(36, Hud.PALE)
var _fighter_previous := _arrow(-1, fighter_browsed)
var _fighter_next := _arrow(1, fighter_browsed)
var _start := Button.new()
var _tune := Hud.corner_button("조절")
## 왕의 검이 서 있는 자리. 누르면 기록 화면이 열린다.
var _sword := Button.new()
var _sword_caption := Hud.label(36, Hud.PALE)

## 이 챕터의 적마다 이겼는지, 그중 몇 번째를 보고 있는지, 몇 번째까지 도전할 수 있는지.
var _beaten: Array[bool] = []
## 보고 있는 적에게서 딴 별.
var _earned: Array[bool] = [false, false, false]
## 고른 캐릭터가 아직 합류하지 않았는가.
var _locked := false
var _shards := 0
var _current := 0
var _open_until := 0
var _time := 0.0
var _fade: Tween


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	for side: float in [1.0, -1.0]:
		var half := Hud.label(TITLE_PX, Color.WHITE)
		half.text = TITLE
		half.add_theme_constant_override("outline_size", 26)
		var paint := ShaderMaterial.new()
		paint.shader = TITLE_SHADER
		paint.set_shader_parameter(&"side", side)
		half.material = paint
		_title.append(half)
	_tagline.text = "패링의 불꽃으로 어둠을 밝혀라"
	dress_button(_start, 70)
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start.pressed.connect(start_pressed.emit)
	_tune.pressed.connect(tune_pressed.emit)
	_sword.flat = true
	_sword.focus_mode = Control.FOCUS_NONE
	_sword.pressed.connect(records_pressed.emit)
	_sword.draw.connect(_draw_sword)
	_sword_caption.text = "기록"
	for control: Control in [_pips, _stars, _total_star]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	_stars.draw.connect(_draw_stars)
	_total_star.draw.connect(func() -> void: Hud.draw_star(_total_star, _total_star.size / 2.0, 25.0, true))
	for control: Control in [_sword, _sword_caption, _title[1], _title[0], _tagline, _chapter, _pips, _name, _stars, _total_star, _total, _previous, _next, _fighter, _style, _fighter_previous, _fighter_next, _start, _tune]:
		_root.add_child(control)


## 돌 틀에 금색 글자를 얹은 큰 버튼.
static func dress_button(button: Button, font_size: int) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		button.add_theme_color_override(state, Hud.GOLD)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, _frame(Color(1.7, 1.5, 1.3) if state == "pressed" else Color(1.35, 1.35, 1.35)))


static func _frame(tint: Color) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = FRAME
	box.set_texture_margin_all(46)
	box.modulate_color = tint
	return box


func _arrow(step: int, chosen: Signal) -> Button:
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(chosen.emit.bind(step))
	button.draw.connect(func() -> void:
		var center := button.size / 2.0
		var points := PackedVector2Array([Vector2(-13 * step, -32), Vector2(15 * step, 0), Vector2(-13 * step, 32)])
		for i in points.size():
			points[i] += center
		button.draw_polyline(points, Color(0.02, 0.027, 0.05, 0.85), 22.0, true)
		button.draw_polyline(points, Hud.GOLD if button.button_pressed else Hud.PALE, 10.0, true))
	return button


## feet_y는 뒤에 서 있는 적의 발이 놓인 높이.
func layout(size: Vector2, feet_y: float, safe_top: float) -> void:
	var title := Rect2(0, safe_top + 118, size.x, 250)
	for i in _title.size():
		Hud.place(_title[i], Rect2(title.position + TITLE_SLIP * i, title.size))
		(_title[i].material as ShaderMaterial).set_shader_parameter(&"size", title.size)
	Hud.place(_tagline, Rect2(0, title.end.y - 8, size.x, 60))
	Hud.place(_tune, Rect2(size.x - 160, safe_top + 14, 130, 62))
	Hud.place(_chapter, Rect2(0, feet_y + 22, size.x, 54))
	Hud.place(_name, Rect2(170, feet_y + 74, size.x - 340, 104))
	Hud.place(_stars, Rect2(0, feet_y + 178, size.x, 54))
	Hud.place(_total_star, Rect2(30, safe_top + 14, 62, 62))
	Hud.place(_total, Rect2(102, safe_top + 14, 160, 62))
	Hud.place(_pips, Rect2(0, feet_y + 236, size.x, 44))
	# 상대의 왼쪽 빈자리. 어떤 적의 무기도 여기까지는 오지 않는다.
	Hud.place(_sword, Rect2(24, feet_y - 480, 170, 480))
	Hud.place(_sword_caption, Rect2(24, feet_y - 34, 170, 46))
	Hud.place(_previous, Rect2(20, feet_y + 46, 150, 160))
	Hud.place(_next, Rect2(size.x - 170, feet_y + 46, 150, 160))
	# 고른 캐릭터의 뒷모습이 보이도록 이름과 버튼은 허리 아래에 둔다.
	Hud.place(_fighter, Rect2(0, size.y - 342, size.x, 66))
	Hud.place(_style, Rect2(0, size.y - 278, size.x, 50))
	Hud.place(_fighter_previous, Rect2(20, size.y - 400, 150, 160))
	Hud.place(_fighter_next, Rect2(size.x - 170, size.y - 400, 150, 160))
	Hud.place(_start, Rect2(size.x / 2.0 - 320, size.y - 212, 640, 164))


func open() -> void:
	visible = true
	_set_enabled(true)
	_fade_to(1.0, 0.3)


func close() -> void:
	_set_enabled(false)
	_fade_to(0.0, 0.2)
	_fade.tween_callback(func() -> void: visible = false)


func _fade_to(alpha: float, seconds: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_root, "modulate:a", alpha, seconds)


## 걷히는 동안에는 눌리지 않아야 한다. 이미 싸움이 시작됐다.
func _set_enabled(enabled: bool) -> void:
	for button: Button in [_previous, _next, _fighter_previous, _fighter_next, _start, _tune, _sword]:
		button.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


## 합류하지 않은 캐릭터는 남은 별만 알려 준다. 이름은 바로 다음에 합류할 캐릭터만 보인다.
func show_fighter(fighter: FighterData, is_open: bool, is_next: bool, stars: int) -> void:
	_locked = not is_open
	_start.disabled = _locked
	_fighter.text = fighter.display_name if is_open or is_next else "???"
	_fighter.add_theme_color_override("font_color", Hud.PALE if _locked else Hud.GOLD)
	_style.text = "별 %d개를 더 모으면 합류한다" % (fighter.stars - stars) if _locked else fighter.style
	_start.text = "별 %d / %d" % [stars, fighter.stars] if _locked else "결투 시작"


func show_opponent(enemies: Array[EnemyData], index: int, records: RecordBook) -> void:
	var enemy := enemies[index]
	var furthest := records.furthest(enemies)
	var record := records.look(enemy.id)
	_chapter.text = "%s · %s" % [enemy.chapter.title, enemy.chapter.place]
	_name.text = enemy.display_name
	_earned = record.stars()
	_stars.queue_redraw()
	_total.text = str(records.total_stars(enemies))
	_shards = records.shards(enemies)
	_sword.queue_redraw()
	_beaten.clear()
	for i in enemies.size():
		if enemies[i].chapter != enemy.chapter:
			continue
		if i == index:
			_current = _beaten.size()
		if i <= furthest:
			_open_until = _beaten.size()
		_beaten.append(records.look(enemies[i].id).wins > 0)
	_previous.visible = index > 0
	_next.visible = index < furthest


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_start.self_modulate = Color(0.5, 0.5, 0.55) if _locked else Color.WHITE.darkened(0.12 + 0.12 * sin(_time * 3.0))
	_pips.queue_redraw()


func _draw_sword() -> void:
	var foot := Vector2(_sword.size.x / 2.0, _sword.size.y - 40.0)
	KingSword.draw(_sword, _shards, foot, 420.0, KingSword.STEEL * (1.5 if _sword.button_pressed else 1.0))


func _draw_stars() -> void:
	for i in _earned.size():
		Hud.draw_star(_stars, Vector2(_stars.size.x / 2.0 + (i - 1) * 68.0, _stars.size.y / 2.0), 26.0, _earned[i])


## 챕터의 적을 마름모로 보여 준다. 이긴 적은 금색으로 차고, 아직 만나지 못한 적은 흐리다. 보스는 크다.
func _draw_pips() -> void:
	for i in _beaten.size():
		var center := Vector2(_pips.size.x / 2.0 + (i - (_beaten.size() - 1) / 2.0) * PIP_GAP, _pips.size.y / 2.0)
		var radius := 17.0 if i == _beaten.size() - 1 else 13.0
		var edge := Color(Hud.PALE, 1.0 if i <= _open_until else 0.3)
		Hud.draw_diamond(_pips, center, radius, Hud.GOLD if _beaten[i] else Color(0.02, 0.028, 0.055, 0.8), edge)
		if i == _current:
			Hud.draw_diamond(_pips, center, radius + 9.0, Color.TRANSPARENT, Hud.GOLD)
