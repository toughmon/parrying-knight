class_name Cleave
extends Node2D
## 처형. 적의 그림을 칼자국을 따라 둘로 나누고, 미끄러지며 서서히 사라지게 한다.

const EDGE_SHADER := preload("res://actors/cut_edge.gdshader")
## 위쪽 조각이 칼자국을 따라 미끄러지는 거리.
const SLIDE := 230.0

## 위쪽 조각, 아래쪽 조각
var halves: Array[Node2D] = []

var _edge_material := ShaderMaterial.new()
var _edges: Array[Polygon2D] = []
var _along := Vector2.RIGHT
var _middle := Vector2.ZERO


func _init(body_material: Material, rim_material: Material) -> void:
	_edge_material.shader = EDGE_SHADER
	for i in 2:
		var half := Node2D.new()
		for material_used: Material in [body_material, rim_material, _edge_material]:
			var layer := Polygon2D.new()
			layer.material = material_used
			half.add_child(layer)
		_edges.append(half.get_child(2))
		halves.append(half)
		add_child(half)
	visible = false


## corners는 화면에 놓인 그림의 네 귀퉁이, to_sheet는 화면 좌표를 시트의 픽셀로 바꾸는 변환이다.
func cut(texture: Texture2D, tint: Color, corners: PackedVector2Array, to_sheet: Transform2D, from: Vector2, to: Vector2) -> void:
	_along = (to - from).normalized()
	_middle = (from + to) / 2.0
	var up := _along.orthogonal() if _along.orthogonal().y < 0.0 else -_along.orthogonal()
	for i in 2:
		var side := up if i == 0 else -up
		var reach := _along * 4000.0
		var half_plane := PackedVector2Array([from - reach, from + reach, from + reach + side * 4000.0, from - reach + side * 4000.0])
		var pieces := Geometry2D.intersect_polygons(corners, half_plane)
		for layer: Polygon2D in halves[i].get_children():
			layer.texture = texture
			layer.polygon = pieces[0] if not pieces.is_empty() else PackedVector2Array()
			layer.uv = to_sheet * layer.polygon
		(halves[i].get_child(0) as Polygon2D).color = tint
	var a := to_sheet * from
	var b := to_sheet * to
	_edge_material.set_shader_parameter(&"cut_point", a)
	_edge_material.set_shader_parameter(&"cut_normal", (b - a).orthogonal().normalized())
	visible = true
	pose(0.0)


## t: 0에서 막 베였고 1에서 완전히 사라진다.
func pose(t: float) -> void:
	# 베이는 순간 확 벌어지고, 그 뒤로는 무게로 천천히 미끄러진다.
	var burst := 1.0 - exp(-8.0 * t)
	var slide := SLIDE * (0.45 * burst + 0.55 * t * t)
	var apart := _along.orthogonal() * (-1.0 if _along.orthogonal().y > 0.0 else 1.0)
	_place(halves[0], _along * slide + apart * 20.0 * burst, 0.05 * burst + 0.12 * t * t)
	_place(halves[1], Vector2(-0.22 * slide, 8.0 * burst), -0.02 * burst - 0.03 * t * t)
	modulate.a = 1.0 - smoothstep(0.15, 1.0, t)
	for edge in _edges:
		edge.self_modulate.a = 1.0 - smoothstep(0.1, 0.75, t)


## 칼자국의 가운데를 축으로 기울인다.
func _place(half: Node2D, move: Vector2, tilt: float) -> void:
	half.transform = Transform2D(tilt, _middle + move) * Transform2D(0.0, -_middle)
