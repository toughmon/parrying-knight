class_name ContactFx
extends Node2D
## 접점에서 터지는 섬광, 충격파, 처형 베기 자국.

const FLARE_HOLD := 0.05
const FLARE_FADE := 0.16
const RING_TIME := 0.32
const SLASH_TIME := 0.5
## 기사가 베는 방향. 처형당한 적도 이 선을 따라 갈라진다.
const SLASH_FROM := Vector2(-430, -695)
const SLASH_TO := Vector2(430, 255)

var glow_texture: Texture2D

var _flare_px := 0.0
var _flare_age := INF
var _flare_angle := 0.0
var _ring_px := 0.0
var _ring_age := INF
var _slash_age := INF


func burst(flare_px: float, ring_px: float) -> void:
	_flare_px = flare_px
	_flare_age = 0.0
	_flare_angle = randf_range(-0.25, 0.25)
	_ring_px = ring_px
	_ring_age = 0.0
	queue_redraw()


func slash() -> void:
	_slash_age = 0.0
	queue_redraw()


func clear() -> void:
	_flare_age = INF
	_ring_age = INF
	_slash_age = INF
	queue_redraw()


func tick(dt: float) -> void:
	_flare_age += dt
	_ring_age += dt
	_slash_age += dt
	queue_redraw()


func _draw() -> void:
	_draw_flare()
	_draw_ring()
	_draw_slash()


func _draw_flare() -> void:
	var fade := clampf(1.0 - (_flare_age - FLARE_HOLD) / FLARE_FADE, 0.0, 1.0)
	if fade <= 0.0 or _flare_px <= 0.0:
		return
	var glow := _flare_px * (0.8 + 0.2 * fade)
	draw_texture_rect(glow_texture, Rect2(-Vector2.ONE * glow, Vector2.ONE * glow * 2.0), false,
			Color(1.0, 0.62, 0.26, 0.55 * fade))
	for i in 4:
		var length := _flare_px * (1.0 if i % 2 == 0 else 0.55) * (0.5 + 0.5 * fade)
		var angle := _flare_angle + PI / 4 * i + PI / 8
		_draw_ray(angle, length, _flare_px * 0.034 * fade, Color(1.0, 0.9, 0.66, fade))
	var core := _flare_px * 0.22
	draw_texture_rect(glow_texture, Rect2(-Vector2.ONE * core, Vector2.ONE * core * 2.0), false,
			Color(1.0, 0.98, 0.92, fade))


func _draw_ray(angle: float, length: float, width: float, color: Color) -> void:
	if width < 0.5:
		return
	var along := Vector2.from_angle(angle) * length
	var side := Vector2.from_angle(angle + PI / 2) * width
	draw_colored_polygon(PackedVector2Array([along, side, -along, -side]), color)


func _draw_ring() -> void:
	var t := _ring_age / RING_TIME
	if t >= 1.0 or _ring_px <= 0.0:
		return
	var radius := _ring_px * (1.0 - pow(1.0 - t, 3.0))
	var fade := pow(1.0 - t, 1.5)
	draw_arc(Vector2.ZERO, maxf(radius, 1.0), 0.0, TAU, 72,
			Color(1.0, 0.78, 0.46, 0.55 * fade), maxf(34.0 * fade, 1.0))


func _draw_slash() -> void:
	var t := _slash_age / SLASH_TIME
	if t >= 1.0:
		return
	var middle := SLASH_FROM.lerp(SLASH_TO, 0.5)
	var side := (SLASH_TO - SLASH_FROM).orthogonal().normalized() * 26.0 * pow(1.0 - t, 2.0)
	if side.length() > 0.5:
		draw_colored_polygon(PackedVector2Array([SLASH_FROM, middle + side, SLASH_TO, middle - side]),
				Color(1.0, 0.95, 0.84, 1.0 - t))
