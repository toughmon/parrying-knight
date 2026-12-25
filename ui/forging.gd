class_name Forging
extends CanvasLayer
## 보스를 이긴 뒤, 봉화에서 내려온 조각이 왕의 검에 붙는 장면. 시간은 Battle이 tick으로 흘려보낸다.

## 조각이 붙는 순간.
signal joined
signal finished

const JOIN_S := 1.4
## 장면을 넘기려던 연타가 새지 않게 막는 시간.
const GUARD_S := 0.5
const DROP := 620.0
const HOT := Color(3.4, 2.2, 1.2)

var _shards := 1
var _time := 0.0
var _foot := Vector2.ZERO
var _height := 1000.0
var _shade := ColorRect.new()
var _glow := Sprite2D.new()
var _sword := Control.new()
var _embers := Arrival.make_embers(Vector2(60, 200))
var _root := Control.new()
var _found := Hud.label(50, Hud.PALE)
var _title := Hud.label(110, Hud.GOLD)
var _count := Hud.label(52, Color.WHITE)
var _prompt := Hud.label(58, Hud.GOLD)


func _ready() -> void:
	_shade.color = Color(0.01, 0.015, 0.03, 0.72)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.texture = FeedbackPlayer.make_glow_texture()
	_glow.material = additive
	add_child(_glow)
	for control: Control in [_sword, _root]:
		control.set_anchors_preset(Control.PRESET_FULL_RECT)
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sword.draw.connect(_draw_sword)
	add_child(_sword)
	add_child(_embers)
	add_child(_root)
	_found.text = "봉화 속에서 검 조각을 찾았다"
	_prompt.text = "탭하여 계속"
	for label: Label in [_found, _title, _count, _prompt]:
		_root.add_child(label)
	visible = false


func layout(size: Vector2, safe_top: float) -> void:
	Hud.place(_found, Rect2(0, safe_top + 170, size.x, 70))
	Hud.place(_title, Rect2(0, safe_top + 110, size.x, 140))
	Hud.place(_count, Rect2(0, size.y - 330, size.x, 70))
	Hud.place(_prompt, Rect2(0, size.y - 190, size.x, 90))
	_foot = Vector2(size.x / 2.0, size.y - 380)
	_height = minf(1060.0, _foot.y - safe_top - 300.0)


## shards는 이 조각까지 더한 수.
func open(shards: int) -> void:
	_shards = shards
	_time = 0.0
	_title.text = "왕의 검"
	_count.text = "왕의 검이 온전해졌다" if shards == KingSword.SHARDS else "조각 %d / %d" % [shards, KingSword.SHARDS]
	visible = true
	tick(0.0)


func close() -> void:
	visible = false
	_embers.emitting = false


func is_joined() -> bool:
	return _time >= JOIN_S


## 붙기 전에 탭하면 바로 붙고, 붙은 뒤에 탭하면 넘어간다.
func skip() -> void:
	if not visible:
		return
	if not is_joined():
		tick(JOIN_S - _time)
	elif _time >= JOIN_S + GUARD_S:
		finished.emit()


func tick(delta: float) -> void:
	if not visible:
		return
	var apart := not is_joined()
	_time += delta
	if apart and is_joined():
		_embers.position = _tip()
		_embers.restart()
		joined.emit()
	_pose()


## 이번 조각이 붙은 자리.
func _tip() -> Vector2:
	return _foot + Vector2(0, (KingSword.TOPS[_shards - 1] - KingSword.CELL.y) * _height / KingSword.CELL.y)


func _pose() -> void:
	var after := maxf(_time - JOIN_S, 0.0)
	var flash := exp(-after * 3.0) if is_joined() else 0.0
	_glow.position = _tip() - Vector2(0, 0.0 if is_joined() else _fall())
	_glow.scale = Vector2.ONE * (4.0 + 7.0 * flash)
	_glow.modulate = Color(Arrival.GLOW, 0.5 + 0.5 * flash)
	_found.visible = not is_joined()
	_found.modulate.a = minf(_time / 0.4, 1.0)
	_title.visible = is_joined()
	_title.scale = Vector2.ONE * (1.0 + 0.3 * exp(-after * 9.0))
	_count.visible = is_joined()
	_count.modulate.a = clampf((after - 0.2) / 0.25, 0.0, 1.0)
	_prompt.modulate.a = clampf((after - GUARD_S) / 0.3, 0.0, 1.0) * (0.75 + 0.25 * sin(_time * 7.0))
	_sword.queue_redraw()


## 조각이 아직 떠 있는 높이. 천천히 내려오다 끝에서 빨라진다.
func _fall() -> float:
	return DROP * (1.0 - pow(minf(_time / JOIN_S, 1.0), 2.4))


func _draw_sword() -> void:
	if is_joined():
		var heat := exp(-(_time - JOIN_S) * 3.5)
		KingSword.draw(_sword, _shards, _foot, _height, KingSword.STEEL.lerp(HOT, heat))
		return
	KingSword.draw(_sword, _shards - 1, _foot, _height, Color(KingSword.STEEL, minf(_time / 0.4, 1.0)))
	KingSword.draw_shard(_sword, _shards, _foot - Vector2(0, _fall()), _height, Color(HOT, minf(_time / 0.5, 1.0)))
