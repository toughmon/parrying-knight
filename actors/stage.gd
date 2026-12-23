class_name Stage
extends Node2D
## 무너진 성문과 봉화. 처형에 성공하면 봉화가 켜지고 밝은 상태로 남는다.

const GATE_OFF := preload("res://assets/sprites/gate_off.webp")
const GATE_ON := preload("res://assets/sprites/gate_on.webp")
const GATE_SHADER := preload("res://actors/gate.gdshader")
const MIST_SHADER := preload("res://actors/mist.gdshader")

const DARK := Color(0.075, 0.095, 0.17)
const LIT := Color(0.42, 0.37, 0.37)
const FOG := Color(0.016, 0.026, 0.06)
## 그림 위에서 봉화 불꽃의 위치.
const BEACON := Vector2(579, 82)
const IGNITE_S := 0.9
## 화면이 흔들려도 가장자리가 드러나지 않게 남기는 여유.
const MARGIN := 40.0

var _ambient := CanvasModulate.new()
var _gate := Sprite2D.new()
var _gate_material := ShaderMaterial.new()
var _light := PointLight2D.new()
var _fog := Sprite2D.new()
var _mist := Sprite2D.new()
var _lit := 0.0
var _burning := false
var _time := 0.0


func _ready() -> void:
	_ambient.color = DARK
	add_child(_ambient)
	_gate_material.shader = GATE_SHADER
	_gate_material.set_shader_parameter(&"lit_texture", GATE_ON)
	_gate.texture = GATE_OFF
	_gate.centered = false
	_gate.material = _gate_material
	add_child(_gate)
	_light.texture = FeedbackPlayer.make_glow_texture()
	_light.texture_scale = 1900.0 / 128.0
	_light.color = Color(1.0, 0.68, 0.36)
	_light.energy = 0.0
	add_child(_light)
	# 적의 발목을 스치는 옅은 안개. 적과 배경이 같은 공기 속에 있어 보이게 한다.
	_mist.texture = _make_mist()
	_mist.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_mist.centered = false
	_mist.z_index = 1
	_mist.material = ShaderMaterial.new()
	(_mist.material as ShaderMaterial).shader = MIST_SHADER
	add_child(_mist)
	_fog.texture = _make_fog()
	_fog.centered = false
	# 화면 아래쪽을 가라앉혀 하트와 공명이 잘 보이게 한다. 기사보다는 뒤에 있다.
	_fog.z_index = 1
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_fog.material = unshaded
	add_child(_fog)


static func _make_mist() -> ImageTexture:
	var source := FastNoiseLite.new()
	source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	source.frequency = 0.016
	source.fractal_octaves = 4
	return ImageTexture.create_from_image(source.get_seamless_image(256, 256))


static func _make_fog() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.75, 1.0])
	gradient.colors = PackedColorArray([Color(FOG, 0.0), Color(FOG, 0.0), Color(FOG, 0.7), Color(FOG, 0.85)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4
	texture.height = 256
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2(0, 1)
	return texture


## 원점이 접점이므로 화면 크기와 접점의 화면 위치로 배경을 맞춘다.
func layout(size: Vector2, origin: Vector2) -> void:
	var picture := _gate.texture.get_size()
	var fit := maxf((size.x + MARGIN * 2.0) / picture.x, (size.y + MARGIN * 2.0) / picture.y)
	_gate.scale = Vector2.ONE * fit
	_gate.position = Vector2(-picture.x * fit / 2.0, -origin.y - MARGIN)
	_light.position = _gate.position + BEACON * fit
	_mist.position = Vector2(-size.x / 2.0 - MARGIN, -130)
	_mist.scale = Vector2(size.x + MARGIN * 2.0, 560) / 256.0
	_fog.position = Vector2(-size.x / 2.0 - MARGIN, 20)
	_fog.scale = Vector2((size.x + MARGIN * 2.0) / 4.0, (size.y - origin.y + MARGIN) / 256.0)


## 봉화가 켜진 정도. 0에서 1까지.
func daylight() -> float:
	return 1.0 - pow(1.0 - _lit, 3.0)


func reset() -> void:
	_burning = false
	_lit = 0.0


func ignite() -> void:
	_burning = true


func tick(dt: float) -> void:
	_time += dt
	if _burning:
		_lit = minf(_lit + dt / IGNITE_S, 1.0)
	var glow := daylight()
	_ambient.color = DARK.lerp(LIT, glow)
	_gate_material.set_shader_parameter(&"lit", glow)
	(_mist.material as ShaderMaterial).set_shader_parameter(&"lit", glow)
	_light.energy = glow * (0.55 + 0.06 * sin(_time * 11.0) + 0.04 * sin(_time * 17.3))
