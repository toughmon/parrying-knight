class_name Figure
extends Node2D
## 도형 캐릭터의 공통 그리기.
## 윤곽선은 항상 보이고, 몸통은 빛을 받을 때만 세부가 드러난다.

const RIM_COLOR := Color(0.36, 0.5, 0.78)
const RIM_WIDTH := 9.0

var _rim := Node2D.new()
var _body := Node2D.new()
var _overlay := Node2D.new()

## [PackedVector2Array, Color] 목록. 뒤에 있는 것부터 그린다.
var _shapes: Array[Array] = []


func _ready() -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_rim.material = unshaded
	var additive: CanvasItemMaterial = unshaded.duplicate()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_overlay.material = additive
	for node: Node2D in [_rim, _body, _overlay]:
		add_child(node)
	_rim.draw.connect(_draw_rim)
	_body.draw.connect(_draw_body)
	_overlay.draw.connect(_draw_overlay)


func _redraw(shapes: Array[Array]) -> void:
	_shapes = shapes
	_rim.queue_redraw()
	_body.queue_redraw()
	_overlay.queue_redraw()


func _draw_rim() -> void:
	for shape in _shapes:
		var points: PackedVector2Array = shape[0].duplicate()
		points.append(points[0])
		_rim.draw_polyline(points, RIM_COLOR, RIM_WIDTH, true)


func _draw_body() -> void:
	for shape in _shapes:
		_body.draw_colored_polygon(shape[0], shape[1])


## 하위 클래스가 눈빛, 칼날 궤적처럼 스스로 빛나는 것을 그린다.
func _draw_overlay() -> void:
	pass


static func oval(center: Vector2, radius: Vector2, tilt := 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 24:
		points.append(center + (Vector2.from_angle(TAU * i / 24) * radius).rotated(tilt))
	return points


## 양 끝이 둥근 팔다리.
static func limb(from: Vector2, to: Vector2, from_width: float, to_width: float) -> PackedVector2Array:
	var angle := (to - from).angle() if from.distance_squared_to(to) > 1.0 else 0.0
	var points := PackedVector2Array()
	for i in 7:
		points.append(from + Vector2.from_angle(angle + PI / 2 + PI * i / 6) * from_width * 0.5)
	for i in 7:
		points.append(to + Vector2.from_angle(angle - PI / 2 + PI * i / 6) * to_width * 0.5)
	return points


## 어깨와 손 위치로 팔꿈치를 구한다.
static func joint(from: Vector2, to: Vector2, upper: float, lower: float, side: float) -> Vector2:
	var span := clampf(from.distance_to(to), absf(upper - lower) + 1.0, upper + lower - 1.0)
	var along := (upper * upper - lower * lower + span * span) / (2.0 * span)
	var out := sqrt(maxf(upper * upper - along * along, 0.0))
	var dir := (to - from).normalized()
	return from + dir * along + dir.orthogonal() * out * side


static func offset_all(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, offset) * points
