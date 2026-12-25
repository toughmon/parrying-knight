class_name Arrival
extends CanvasLayer
## 새 동료가 합류하는 장면. 켜진 봉화 앞으로 윤곽이 다가오고, 불꽃이 튀며 모습이 드러난다.
## 시간은 Battle이 tick으로 흘려보낸다.

signal revealed
## 방금 이긴 적과 바로 써 보면 true, 다음에 쓰면 false.
signal chosen(try_now: bool)

const REVEAL_S := 1.7
## 장면을 넘기려던 연타가 버튼으로 새지 않게 막는 시간.
const BUTTON_GUARD_S := 0.5
const SILHOUETTE := Color(0.02, 0.02, 0.03)
## 봉화의 따뜻한 빛을 받은 색.
const REVEALED := Color(1.5, 1.27, 1.02)
const GLOW := Color(1.0, 0.55, 0.2)
const AFAR := 0.6

var fighter: FighterData

var _time := 0.0
var _screen := Vector2(1080, 1920)
var _feet := Vector2.ZERO
var _fit := 1.0
var _safe_top := 0.0
var _shade := ColorRect.new()
var _glow := Sprite2D.new()
var _hero := Knight.new()
var _embers := make_embers(Vector2(230, 420))
var _root := Control.new()
var _who := Hud.label(50, Hud.PALE)
var _caption := Hud.label(44, Hud.PALE)
var _name := Hud.label(150, Hud.GOLD)
var _style := Hud.label(44, Color.WHITE)
var _try := Button.new()
var _later := Button.new()


func _ready() -> void:
	_shade.color = Color(0.01, 0.015, 0.03, 0.66)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.texture = FeedbackPlayer.make_glow_texture()
	_glow.material = additive
	add_child(_glow)
	add_child(_hero)
	add_child(_embers)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_who.text = "봉화를 보고 누군가 다가온다"
	_caption.text = "새 동료"
	MainMenu.dress_button(_try, 66)
	_try.text = "바로 써 보기"
	_later.text = "다음에"
	_later.flat = true
	_later.focus_mode = Control.FOCUS_NONE
	_later.add_theme_font_size_override("font_size", 46)
	_later.add_theme_color_override("font_color", Hud.PALE)
	_try.pressed.connect(choose.bind(true))
	_later.pressed.connect(choose.bind(false))
	for control: Control in [_who, _caption, _name, _style, _try, _later]:
		_root.add_child(control)
	visible = false


## 한 번 솟았다 사라지는 불티.
static func make_embers(extents: Vector2) -> CPUParticles2D:
	var embers := CPUParticles2D.new()
	embers.emitting = false
	embers.one_shot = true
	embers.amount = 70
	embers.lifetime = 1.8
	embers.explosiveness = 0.75
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	embers.material = additive
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = extents
	embers.direction = Vector2.UP
	embers.spread = 60.0
	embers.gravity = Vector2(0, -160)
	embers.initial_velocity_min = 60.0
	embers.initial_velocity_max = 420.0
	embers.scale_amount_min = 3.0
	embers.scale_amount_max = 9.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(1.0, 0.86, 0.55), Color(1.0, 0.56, 0.2, 0.8), Color(1.0, 0.35, 0.1, 0.0)])
	embers.color_ramp = fade
	return embers


func layout(size: Vector2, safe_top: float) -> void:
	_screen = size
	_safe_top = safe_top
	_feet = Vector2(size.x / 2.0, size.y - 466)
	Hud.place(_who, Rect2(0, safe_top + 250, size.x, 70))
	Hud.place(_caption, Rect2(0, safe_top + 130, size.x, 60))
	Hud.place(_name, Rect2(0, safe_top + 186, size.x, 190))
	Hud.place(_style, Rect2(0, size.y - 434, size.x, 60))
	Hud.place(_try, Rect2(size.x / 2.0 - 320, size.y - 344, 640, 164))
	Hud.place(_later, Rect2(size.x / 2.0 - 200, size.y - 164, 400, 100))
	_embers.position = _feet - Vector2(0, 430)
	_fit_hero()


## 키가 큰 캐릭터도 이름을 가리지 않게 줄인다.
func _fit_hero() -> void:
	if fighter == null:
		return
	var sheet := fighter.sheet
	var height := (sheet.feet[PoseSheet.Frame.IDLE].y - sheet.regions[PoseSheet.Frame.IDLE].position.y) * sheet.scale
	_fit = minf(1.0, (_feet.y - _safe_top - 400.0) / height)


func open(newcomer: FighterData) -> void:
	fighter = newcomer
	_time = 0.0
	_hero.setup(fighter)
	_hero.set_daylight(1.0)
	_name.text = fighter.display_name
	_style.text = fighter.style
	_fit_hero()
	visible = true
	tick(0.0)


func close() -> void:
	visible = false
	_embers.emitting = false


func is_revealed() -> bool:
	return _time >= REVEAL_S


## 다가오는 동안 탭하면 바로 모습이 드러난다.
func skip() -> void:
	if visible and not is_revealed():
		tick(REVEAL_S - _time)


func choose(try_now: bool) -> void:
	if visible and _time >= REVEAL_S + BUTTON_GUARD_S:
		chosen.emit(try_now)


func tick(delta: float) -> void:
	if not visible:
		return
	var hidden := not is_revealed()
	_time += delta
	if hidden and is_revealed():
		_embers.restart()
		revealed.emit()
	_pose()


func _pose() -> void:
	var walk := minf(_time / REVEAL_S, 1.0)
	var near := smoothstep(0.0, 1.0, walk)
	var after := maxf(_time - REVEAL_S, 0.0)
	var shown := is_revealed()
	# 발이 바닥을 딛은 채 소실선 쪽에서 걸어 나온다.
	_hero.scale = Vector2.ONE * _fit * lerpf(AFAR, 1.0, near)
	_hero.position = Vector2(_feet.x, lerpf(_screen.y * 0.56, _feet.y, near) - 16.0 * absf(sin(walk * PI * 4.0)))
	_hero.stand(_time * 1000.0, Figure._pop(after * 1000.0, -0.05) if shown else Vector2.ONE)
	# 드러나는 순간 가장 밝고 곧 가라앉는다.
	var flash := exp(-after * 3.5) if shown else 0.0
	_hero.set_torch(REVEALED * (1.0 + 0.9 * flash) if shown else SILHOUETTE)
	_glow.position = _feet - Vector2(0, 480)
	_glow.scale = Vector2.ONE * (10.0 + 3.0 * flash)
	_glow.modulate = Color(GLOW, 0.55 + 0.45 * flash if shown else 0.38 * near)
	_who.visible = not shown
	_who.modulate.a = minf(_time / 0.4, 1.0)
	for control: Control in [_caption, _name, _style, _try, _later]:
		control.visible = shown
	_name.scale = Vector2.ONE * (1.0 + 0.35 * exp(-after * 9.0))
	_caption.modulate.a = minf(after / 0.2, 1.0)
	_style.modulate.a = clampf((after - 0.25) / 0.25, 0.0, 1.0)
	_try.modulate.a = clampf((after - BUTTON_GUARD_S + 0.15) / 0.3, 0.0, 1.0)
	_later.modulate.a = _try.modulate.a
