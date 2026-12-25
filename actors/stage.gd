class_name Stage
extends Node2D
## 챕터의 배경과 봉화. 처형에 성공하면 봉화가 켜지고 밝은 상태로 남는다.

const GATE_SHADER := preload("res://actors/gate.gdshader")
const MIST_SHADER := preload("res://actors/mist.gdshader")

const DARK := Color(0.075, 0.095, 0.17)
const LIT := Color(0.42, 0.37, 0.37)
const FOG := Color(0.016, 0.026, 0.06)
const IGNITE_S := 0.9
## 화면이 흔들려도 가장자리가 드러나지 않게 남기는 여유.
const MARGIN := 40.0

var _chapter: ChapterData
var _screen := Vector2.ZERO
var _origin := Vector2.ZERO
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
	_screen = size
	_origin = origin
	_fit_picture()
	_mist.position = Vector2(-size.x / 2.0 - MARGIN, -130)
	_mist.scale = Vector2(size.x + MARGIN * 2.0, 560) / 256.0
	_fog.position = Vector2(-size.x / 2.0 - MARGIN, 20)
	_fog.scale = Vector2((size.x + MARGIN * 2.0) / 4.0, (size.y - origin.y + MARGIN) / 256.0)


func set_chapter(chapter: ChapterData) -> void:
	if chapter == _chapter:
		return
	_chapter = chapter
	_gate.texture = chapter.dark
	_gate_material.set_shader_parameter(&"lit_texture", chapter.lit)
	var picture := chapter.dark.get_size()
	var from := chapter.flame.position / picture
	var to := chapter.flame.end / picture
	_gate_material.set_shader_parameter(&"flame_box", Vector4(from.x, from.y, to.x, to.y))
	_fit_picture()


func _fit_picture() -> void:
	if _chapter == null:
		return
	var picture := _chapter.dark.get_size()
	var fit := maxf((_screen.x + MARGIN * 2.0) / picture.x, (_screen.y + MARGIN * 2.0) / picture.y)
	_gate.scale = Vector2.ONE * fit
	_gate.position = Vector2(-picture.x * fit / 2.0, -_origin.y - MARGIN)
	_light.position = _gate.position + _chapter.beacon * fit


## 봉화가 켜진 정도. 0에서 1까지.
func daylight() -> float:
	return 1.0 - pow(1.0 - _lit, 3.0)


## 봉화를 바로 끄거나, 이미 켜져 있던 것으로 둔다.
func reset(burning := false) -> void:
	_burning = burning
	_lit = 1.0 if burning else 0.0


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
