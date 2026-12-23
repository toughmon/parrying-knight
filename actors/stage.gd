class_name Stage
extends Node2D
## 무너진 성문과 봉화. 처형에 성공하면 봉화가 켜지고 밝은 상태로 남는다.

const DARK := Color(0.055, 0.07, 0.13)
const LIT := Color(0.42, 0.36, 0.36)
const STONE := Color(0.33, 0.36, 0.46)
const STONE_DARK := Color(0.2, 0.22, 0.3)
const GROUND := Color(0.24, 0.26, 0.34)
const VOID := Color(0.05, 0.06, 0.1)
const BEACON := Vector2(-385, -880)
const IGNITE_S := 0.9

var _ambient := CanvasModulate.new()
var _light := PointLight2D.new()
var _flame := Node2D.new()
var _lit := 0.0
var _burning := false
var _time := 0.0


func _ready() -> void:
	_ambient.color = DARK
	add_child(_ambient)
	_light.texture = FeedbackPlayer.make_glow_texture()
	_light.texture_scale = 1900.0 / 128.0
	_light.color = Color(1.0, 0.68, 0.36)
	_light.energy = 0.0
	_light.position = BEACON
	add_child(_light)
	var glow := CanvasItemMaterial.new()
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flame.material = glow
	_flame.position = BEACON + Vector2(0, -34)
	_flame.draw.connect(_draw_flame)
	add_child(_flame)


func reset() -> void:
	_burning = false
	_lit = 0.0


func ignite() -> void:
	_burning = true


func tick(dt: float) -> void:
	_time += dt
	if _burning:
		_lit = minf(_lit + dt / IGNITE_S, 1.0)
	var glow := 1.0 - pow(1.0 - _lit, 3.0)
	_ambient.color = DARK.lerp(LIT, glow)
	_light.energy = glow * (1.5 + 0.12 * sin(_time * 11.0) + 0.08 * sin(_time * 17.3))
	_flame.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-1400, -2200, 2800, 4400), VOID)
	# 양쪽 탑
	for side: float in [-1.0, 1.0]:
		var x := 385.0 * side
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 175, 130), Vector2(x - 150, -800), Vector2(x + 150, -800), Vector2(x + 175, 130),
		]), STONE)
		for i in 9:
			var y := -740.0 + i * 95.0
			draw_line(Vector2(x - 152, y), Vector2(x + 152, y), STONE_DARK, 5.0)
			var shift := 40.0 if i % 2 == 0 else -40.0
			for column: float in [-70.0, 30.0, 110.0]:
				draw_line(Vector2(x + column + shift, y), Vector2(x + column + shift, y + 95), STONE_DARK, 4.0)
	# 오른쪽 탑은 무너져 있다
	draw_colored_polygon(PackedVector2Array([
		Vector2(210, -830), Vector2(330, -640), Vector2(400, -720), Vector2(470, -560), Vector2(700, -650), Vector2(700, -900),
	]), VOID)
	for i in 4:
		draw_rect(Rect2(-545 + i * 88, -850, 56, 60), STONE)
	# 성문 아치와 부서진 창살
	draw_colored_polygon(PackedVector2Array([
		Vector2(-240, 120), Vector2(-240, -560), Vector2(0, -700), Vector2(240, -560), Vector2(240, 120),
	]), STONE_DARK)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-200, 120), Vector2(-200, -520), Vector2(0, -640), Vector2(200, -520), Vector2(200, 120),
	]), VOID)
	for i in 5:
		var length: float = [420.0, 250.0, 330.0, 170.0, 380.0][i]
		draw_line(Vector2(-150 + i * 75, -610), Vector2(-150 + i * 75, -610 + length), STONE_DARK, 16.0)
	# 바닥
	draw_colored_polygon(PackedVector2Array([
		Vector2(-1400, 60), Vector2(1400, 60), Vector2(1400, 2200), Vector2(-1400, 2200),
	]), GROUND)
	for i in 6:
		var y := 60.0 + pow(i, 1.7) * 42.0
		draw_line(Vector2(-1400, y), Vector2(1400, y), STONE_DARK, 4.0 + i)
	for i in 9:
		var x := (i - 4) * 150.0
		draw_line(Vector2(x, 60), Vector2(x * 3.4, 1400), STONE_DARK, 5.0)
	# 봉화대
	draw_colored_polygon(PackedVector2Array([
		BEACON + Vector2(-85, -30), BEACON + Vector2(85, -30), BEACON + Vector2(48, 60), BEACON + Vector2(-48, 60),
	]), STONE)


func _draw_flame() -> void:
	if _lit <= 0.0:
		return
	var grow := 1.0 - pow(1.0 - _lit, 2.0)
	for layer: Array in [[1.0, Color(1.0, 0.45, 0.14, 0.75)], [0.66, Color(1.0, 0.72, 0.32, 0.85)], [0.34, Color(1.0, 0.95, 0.75)]]:
		var size: float = layer[0] * grow
		var points := PackedVector2Array()
		for i in 13:
			var u := i / 12.0
			var width := sin(PI * u) * 78.0 * size
			var sway := sin(_time * 9.0 + i * 0.9) * 13.0 * size
			points.append(Vector2(lerpf(-70, 70, u) * size + sway, -width * 2.0 * (0.55 + 0.45 * absf(sin(_time * 7.0 + i * 1.7)))))
		points.append(Vector2(0, 14))
		if size > 0.05:
			for i in points.size() - 2:
				_flame.draw_primitive(PackedVector2Array([points[i], points[i + 1], Vector2(0, 14)]),
						PackedColorArray([layer[1], layer[1], layer[1]]), PackedVector2Array())
