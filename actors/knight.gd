class_name Knight
extends Figure
## 부러진 검을 든 기사의 뒷모습. 원점은 접점이다.

const ARMOR := Color(0.36, 0.4, 0.5)
const ARMOR_DARK := Color(0.22, 0.25, 0.33)
const CAPE := Color(0.2, 0.27, 0.42)
const BLADE := Color(0.78, 0.82, 0.9)
const EMBER := Color(1.0, 0.6, 0.24)

const BLADE_LENGTH := 285.0
const RETURN_MS := 260.0
const HURT_MS := 380.0

enum Action { IDLE, PARRY, WHIFF, HURT, EXECUTE }

## 손 위치, 칼 각도(도), 몸 이동
const IDLE_POSE := [Vector2(235, 430), -78.0, Vector2.ZERO]
const PARRY_POSE := [Vector2(128, 158), -129.0, Vector2(12, -26)]
const FOLLOW_POSE := [Vector2(60, 60), -150.0, Vector2(20, -46)]
const WHIFF_POSE := [Vector2(-60, 150), -172.0, Vector2(-26, -14)]
const DROOP_POSE := [Vector2(255, 560), 32.0, Vector2(-30, 42)]
const HURT_POSE := [Vector2(300, 520), -30.0, Vector2(-34, 90)]
const EXECUTE_POSE := [Vector2(170, -120), -48.0, Vector2(24, -170)]

var _action := Action.IDLE
var _since_ms := 0.0
var _hitstop_ms := 0.0
var _lock_ms := 0.0
var _hands := Vector2.ZERO
var _angle := 0.0


func reset() -> void:
	_action = Action.IDLE


func parry(now_ms: float, hitstop_ms: float) -> void:
	_start(Action.PARRY, now_ms)
	_hitstop_ms = hitstop_ms


func whiff(now_ms: float, lock_ms: float) -> void:
	_start(Action.WHIFF, now_ms)
	_lock_ms = maxf(lock_ms, 1.0)


func hurt(now_ms: float) -> void:
	_start(Action.HURT, now_ms)


func execute(now_ms: float) -> void:
	_start(Action.EXECUTE, now_ms)


func _start(action: Action, now_ms: float) -> void:
	_action = action
	_since_ms = now_ms


func tick(now_ms: float) -> void:
	var pose := _pose_at(now_ms)
	_hands = pose[0]
	_angle = deg_to_rad(pose[1])
	_redraw(_build(pose[2]))


func _pose_at(now: float) -> Array:
	var t := now - _since_ms
	var idle := [IDLE_POSE[0] + Vector2(0, sin(now / 500.0) * 6.0), IDLE_POSE[1], Vector2(0, sin(now / 500.0) * 4.0)]
	match _action:
		Action.PARRY:
			if t < _hitstop_ms:
				return PARRY_POSE
			t -= _hitstop_ms
			if t < 60.0:
				return _mix(PARRY_POSE, FOLLOW_POSE, sqrt(t / 60.0))
			return _mix(FOLLOW_POSE, idle, smoothstep(0.0, 1.0, (t - 60.0) / RETURN_MS))
		Action.WHIFF:
			# 휘두른 뒤 자세가 무너져 있는 동안이 곧 경직 시간이다.
			if t < 50.0:
				return _mix(PARRY_POSE, WHIFF_POSE, sqrt(t / 50.0))
			if t < _lock_ms * 0.7:
				return _mix(WHIFF_POSE, DROOP_POSE, smoothstep(50.0, _lock_ms * 0.45, t))
			return _mix(DROOP_POSE, idle, smoothstep(_lock_ms * 0.7, _lock_ms, t))
		Action.HURT:
			if t < 60.0:
				return _mix(idle, HURT_POSE, sqrt(t / 60.0))
			return _mix(HURT_POSE, idle, smoothstep(60.0, HURT_MS, t))
		Action.EXECUTE:
			if t < 900.0:
				return EXECUTE_POSE
			return _mix(EXECUTE_POSE, idle, smoothstep(900.0, 1500.0, t))
	return idle


static func _mix(a: Array, b: Array, w: float) -> Array:
	w = clampf(w, 0.0, 1.0)
	return [a[0].lerp(b[0], w), lerpf(a[1], b[1], w), a[2].lerp(b[2], w)]


func _build(body: Vector2) -> Array[Array]:
	var neck := Vector2(-25, 330) + body
	var helm := Vector2(-20, 236) + body * 1.2
	var shapes: Array[Array] = []

	shapes.append([PackedVector2Array([
		neck + Vector2(-128, 10), neck + Vector2(128, 10), neck + Vector2(112, 230),
		neck + Vector2(190, 1100), neck + Vector2(-190, 1100), neck + Vector2(-112, 230),
	]), ARMOR_DARK])

	var left := neck + Vector2(-150, 44)
	shapes.append([limb(left, left + Vector2(-62, 150), 74, 58), ARMOR])
	shapes.append([limb(left + Vector2(-62, 150), left + Vector2(-30, 290), 58, 46), ARMOR])

	shapes.append([PackedVector2Array([
		neck + Vector2(-120, -8), neck + Vector2(120, -8), neck + Vector2(150, 170), neck + Vector2(104, 268),
		neck + Vector2(70, 214), neck + Vector2(22, 300), neck + Vector2(-34, 226), neck + Vector2(-88, 286),
		neck + Vector2(-146, 180),
	]), CAPE])

	var dir := Vector2.from_angle(_angle)
	var side := dir.orthogonal()
	var guard := _hands + dir * 26.0
	var tip := _hands + dir * BLADE_LENGTH
	shapes.append([limb(_hands - dir * 58, guard, 20, 20), ARMOR_DARK])
	# 끝이 비스듬히 부러진 칼날
	shapes.append([PackedVector2Array([
		guard + side * 23, tip - dir * 12 + side * 23, tip - dir * 38 + side * 7,
		tip, tip - dir * 58 - side * 23, guard - side * 23,
	]), BLADE])
	shapes.append([limb(guard - side * 62, guard + side * 62, 22, 22), ARMOR])

	var right := neck + Vector2(150, 44)
	var elbow := joint(right, _hands, 175, 175, -1.0)
	shapes.append([limb(right, elbow, 74, 58), ARMOR])
	shapes.append([limb(elbow, _hands, 58, 46), ARMOR])
	shapes.append([oval(_hands, Vector2(33, 33)), ARMOR_DARK])
	for shoulder: Vector2 in [left, right]:
		shapes.append([oval(shoulder + Vector2(0, -8), Vector2(74, 58)), ARMOR])

	shapes.append([oval(helm, Vector2(80, 92)), ARMOR])
	shapes.append([limb(helm + Vector2(0, -88), helm + Vector2(0, 60), 14, 20), ARMOR_DARK])
	shapes.append([limb(helm + Vector2(-74, 62), helm + Vector2(74, 62), 28, 28), ARMOR_DARK])
	return shapes


func _draw_overlay() -> void:
	var dir := Vector2.from_angle(_angle)
	var tip := _hands + dir * (BLADE_LENGTH - 28.0)
	_overlay.draw_circle(tip, 26.0, Color(EMBER, 0.14))
	_overlay.draw_circle(tip, 9.0, Color(EMBER, 0.75))
