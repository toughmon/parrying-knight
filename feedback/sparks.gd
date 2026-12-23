class_name Sparks
extends Node2D
## 속도 방향으로 늘어나는 불꽃. 화면이 멈춘 동안에도 계속 움직인다.

const GRAVITY := 2200.0
const DRAG := 5.0
const MAX_SPARKS := 400

class Spark:
	var pos: Vector2
	var vel: Vector2
	var age := 0.0
	var life: float
	var width: float

var _sparks: Array[Spark] = []


func burst(count: int, speed: float) -> void:
	for i in count:
		var spark := Spark.new()
		# 두 칼날이 만드는 X자 방향으로 더 많이 튄다.
		var angle := randf() * TAU
		if randf() < 0.6:
			angle = PI / 4 + PI / 2 * (randi() % 4) + randfn(0.0, 0.28)
		spark.vel = Vector2.from_angle(angle) * speed * randf_range(0.25, 1.0)
		spark.vel.y -= speed * 0.18
		spark.pos = spark.vel * 0.012
		spark.life = randf_range(0.3, 0.85)
		spark.width = randf_range(4.0, 11.0)
		_sparks.append(spark)
	if _sparks.size() > MAX_SPARKS:
		_sparks = _sparks.slice(_sparks.size() - MAX_SPARKS)


func clear() -> void:
	_sparks.clear()
	queue_redraw()


func tick(dt: float) -> void:
	if _sparks.is_empty():
		return
	for spark in _sparks:
		spark.age += dt
		spark.vel *= exp(-DRAG * dt)
		spark.vel.y += GRAVITY * dt
		spark.pos += spark.vel * dt
	_sparks = _sparks.filter(func(s: Spark) -> bool: return s.age < s.life)
	queue_redraw()


func _draw() -> void:
	for spark in _sparks:
		var t := spark.age / spark.life
		var color := Color(1.0, 0.96, 0.82).lerp(Color(1.0, 0.6, 0.24), minf(t * 2.2, 1.0))
		color.a = 1.0 - t * t
		var tail := spark.pos - spark.vel * 0.034
		draw_line(tail, spark.pos, Color(color, color.a * 0.45), spark.width * (1.0 - t * 0.5))
		draw_line(tail.lerp(spark.pos, 0.55), spark.pos, color, spark.width * (1.0 - t * 0.6))
