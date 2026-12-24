class_name Figure
extends Node2D
## 자세 시트로 그리는 캐릭터. 원점은 접점이다.
## 윤곽선은 항상 보이고, 몸통은 빛을 받을 때만 세부가 드러난다.

const BODY_SHADER := preload("res://actors/body.gdshader")
const RIM_SHADER := preload("res://actors/rim.gdshader")
const SHADOW_SHADER := preload("res://actors/shadow.gdshader")

## 달이 성문 뒤 왼쪽 위에 있어 그림자는 화면 앞 오른쪽으로 눕는다. 키 1에 대한 그림자의 끝이다.
const SHADOW_FALL := Vector2(0.34, 0.30)

## 한 순간의 모습. 자세 하나를 발 위치를 기준으로 놓고 기울이고 늘린다.
class View:
	var frame: PoseSheet.Frame
	var foot: Vector2
	var tilt: float
	var stretch: Vector2
	## 시트의 방향에서 한 번 더 뒤집는다. 연타의 짝수 번째 타격에 쓴다.
	var mirror := false
	## 바닥에서 뛰어오른 높이. 그림자는 바닥에 남는다.
	var lift := 0.0

	func _init(p_frame: PoseSheet.Frame, p_foot: Vector2, p_tilt := 0.0, p_stretch := Vector2.ONE) -> void:
		frame = p_frame
		foot = p_foot
		tilt = p_tilt
		stretch = p_stretch

	func lifted(height: float) -> View:
		foot.y -= height
		lift += height
		return self

	func mirrored(on: bool) -> View:
		if on:
			mirror = not mirror
			foot.x = -foot.x
			tilt = -tilt
		return self

var sheet: PoseSheet

var _view: View
var _shadow := Node2D.new()
## 몸 전체의 그림자와, 발바닥이 닿은 곳의 그늘
var _cast := Sprite2D.new()
var _contact := Sprite2D.new()
var _shadow_fade := 1.0
var _pivot := Node2D.new()
var _body := Sprite2D.new()
var _rim := Sprite2D.new()
var _overlay := Node2D.new()


func _ready() -> void:
	var body_material := ShaderMaterial.new()
	body_material.shader = BODY_SHADER
	_body.material = body_material
	var rim_material := ShaderMaterial.new()
	rim_material.shader = RIM_SHADER
	_rim.material = rim_material
	var additive := CanvasItemMaterial.new()
	additive.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_overlay.material = additive
	for sprite: Sprite2D in [_cast, _contact]:
		var material_used := ShaderMaterial.new()
		material_used.shader = SHADOW_SHADER
		material_used.set_shader_parameter(&"channel", Vector2.RIGHT if sprite == _cast else Vector2.DOWN)
		sprite.material = material_used
		sprite.centered = false
		sprite.region_enabled = true
		sprite.offset = -PoseSheet.SHADOW_FOOT / PoseSheet.SHADOW_SHRINK
		_shadow.add_child(sprite)
	add_child(_shadow)
	add_child(_pivot)
	for sprite: Sprite2D in [_body, _rim]:
		sprite.centered = false
		sprite.region_enabled = true
		_pivot.add_child(sprite)
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)


func set_sheet(new_sheet: PoseSheet) -> void:
	sheet = new_sheet
	for sprite: Sprite2D in [_body, _rim]:
		sprite.texture = sheet.texture
	(_body.material as ShaderMaterial).set_shader_parameter(&"gain", sheet.brightness)
	(_rim.material as ShaderMaterial).set_shader_parameter(&"glow", sheet.glow)
	_shadow.visible = sheet.shadow != null
	_cast.texture = sheet.shadow
	_contact.texture = sheet.shadow


## 봉화가 켜지면(1) 주위가 밝아지므로 달빛으로 밝혀 둔 만큼을 되돌린다.
func set_daylight(lit: float) -> void:
	(_body.material as ShaderMaterial).set_shader_parameter(&"lit", lit)


func _show(view: View) -> void:
	_view = view
	_pivot.transform = _transform_of(view)
	var region := sheet.regions[view.frame]
	for sprite: Sprite2D in [_body, _rim]:
		sprite.region_rect = region
		sprite.position = region.position - sheet.feet[view.frame]
		var shader := sprite.material as ShaderMaterial
		shader.set_shader_parameter(&"foot_y", sheet.feet[view.frame].y / sheet.texture.get_height())
		shader.set_shader_parameter(&"side", -1.0 if sheet.flip != view.mirror else 1.0)
	_place_shadow(view)
	_overlay.queue_redraw()


## 그림자는 뛰어올라도 바닥에 남는다. 발바닥의 그늘은 발이 떨어지는 만큼 옅어진다.
func _place_shadow(view: View) -> void:
	if sheet.shadow == null:
		return
	var region := sheet.shadow_region(view.frame)
	_cast.region_rect = region
	_contact.region_rect = region
	var size := view.stretch * sheet.scale * PoseSheet.SHADOW_SHRINK
	var side := -1.0 if sheet.flip != view.mirror else 1.0
	_shadow.position = view.foot + Vector2(0, view.lift)
	_cast.transform = Transform2D(Vector2(side * size.x, 0), -SHADOW_FALL * size.y, SHADOW_FALL * view.lift)
	_contact.transform = Transform2D(Vector2(side * size.x, 0), Vector2(0, size.y), Vector2.ZERO)
	_cast.self_modulate.a = 0.8 * _shadow_fade
	_contact.self_modulate.a = 0.95 * _shadow_fade * (1.0 - clampf(view.lift / 60.0, 0.0, 0.85))


func _transform_of(view: View) -> Transform2D:
	var side := -1.0 if sheet.flip != view.mirror else 1.0
	return Transform2D(view.tilt, view.stretch * sheet.scale * Vector2(side, 1.0), 0.0, view.foot)


## 시트 위의 점이 화면에서 놓이는 곳.
func _place(view: View, point: Vector2) -> Vector2:
	return _transform_of(view) * (point - sheet.feet[view.frame])


## 칼날의 접점이 정확히 원점에 오는 모습.
func _contact_view(tilt := 0.0, grow := 1.0) -> View:
	var view := View.new(sheet.contact_frame, Vector2.ZERO, tilt, Vector2.ONE * grow)
	view.foot = -_place(view, sheet.contact)
	return view


func _blade(view: View, index: int) -> Array[Vector2]:
	var points := sheet.blades[view.frame]
	return [_place(view, points[index * 2]), _place(view, points[index * 2 + 1])]


## 자세가 막 바뀐 순간의 반동. 그림이 툭툭 끊겨 보이지 않게 한다.
static func _pop(since_ms: float, amount := 0.05) -> Vector2:
	var p := amount * exp(-maxf(since_ms, 0.0) / 55.0)
	return Vector2(1.0 + p, 1.0 - p)


## 하위 클래스가 눈빛, 칼날 궤적처럼 스스로 빛나는 것을 그린다.
func _draw_overlay() -> void:
	pass
