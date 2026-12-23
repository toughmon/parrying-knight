class_name Enemy
extends Figure
## 해골 병사. 원점은 접점이다.
## 자세를 시각의 함수로 계산하므로 화면이 멈춰도 판정과 어긋나지 않는다.

const BONE := Color(0.58, 0.5, 0.39)
const BONE_DARK := Color(0.2, 0.17, 0.15)
const STEEL := Color(0.42, 0.45, 0.53)
const CLOTH := Color(0.36, 0.15, 0.18)
const BLADE := Color(0.72, 0.77, 0.86)
const EYE := Color(0.62, 0.86, 1.0)

const BLADE_LENGTH := 540.0
const PASS_THROUGH_MS := 80.0
const GLINT_MS := 200.0
const KNEEL_MS := 420.0
const DEATH_S := 0.75

class Pose:
	var hands: Vector2
	var angle: float
	var reach := 1.0
	var torso := Vector2.ZERO
	var head := Vector2.ZERO

	func _init(p_hands: Vector2, p_angle_deg: float, p_reach: float, p_torso: Vector2, p_head: Vector2) -> void:
		hands = p_hands
		angle = deg_to_rad(p_angle_deg)
		reach = p_reach
		torso = p_torso
		head = p_head

	func blend(to: Pose, w: float) -> Pose:
		return Pose.new(hands.lerp(to.hands, w), rad_to_deg(lerpf(angle, to.angle, w)),
				lerpf(reach, to.reach, w), torso.lerp(to.torso, w), head.lerp(to.head, w))

var _idle := Pose.new(Vector2(250, -400), -62, 0.95, Vector2.ZERO, Vector2.ZERO)
var _raised := Pose.new(Vector2(225, -690), -66, 0.6, Vector2(-25, -15), Vector2(-15, 5))
var _coiled := Pose.new(Vector2(250, -715), -54, 0.55, Vector2(-45, -25), Vector2(-20, 10))
var _contact := Pose.new(Vector2(235, -270), 131, 1.05, Vector2(45, 70), Vector2(15, 35))
var _through := Pose.new(Vector2(150, -170), 122, 1.15, Vector2(60, 110), Vector2(15, 50))
var _recoiled := Pose.new(Vector2(310, -800), -78, 0.9, Vector2(-70, -70), Vector2(-45, -20))
var _kneeling := Pose.new(Vector2(300, -70), 62, 0.8, Vector2(10, 235), Vector2(20, 80))

var _pattern: AttackPattern
var _contact_ms := INF
var _glint_ms := -INF
var _react_ms := -INF
var _react_from: Pose
var _hitstop_ms := 0.0
var _recoil := 0.0
var _kneel_ms := INF
var _death := 0.0
var _dying := false
var _now := 0.0
var _pose := _idle


func reset() -> void:
	_pattern = null
	_contact_ms = INF
	_react_ms = -INF
	_glint_ms = -INF
	_kneel_ms = INF
	_death = 0.0
	_dying = false
	modulate = Color.WHITE


func begin_attack(pattern: AttackPattern, contact_ms: float) -> void:
	_pattern = pattern
	_contact_ms = contact_ms
	_react_ms = -INF


func glint(now_ms: float) -> void:
	_glint_ms = now_ms


## 막혔다. 무기를 그 즉시 접점으로 옮기고 정지시킨 뒤 튕겨 낸다.
func deflected(now_ms: float, hitstop_ms: float, recoil: float) -> void:
	_react_from = _attack_pose(now_ms - _contact_ms)
	_react_ms = now_ms
	_hitstop_ms = hitstop_ms
	_recoil = recoil


func kneel(at_ms: float) -> void:
	_kneel_ms = at_ms


func die() -> void:
	_dying = true


## now_ms는 판정 시계, dt는 슬로모션이 적용된 화면 시간이다.
func tick(now_ms: float, dt: float) -> void:
	_now = now_ms
	_pose = _pose_at(now_ms)
	if _dying:
		_death = minf(_death + dt / DEATH_S, 1.0)
		modulate.a = 1.0 - smoothstep(0.55, 1.0, _death)
	var shapes := _build(_pose)
	if _dying:
		_scatter(shapes)
	_redraw(shapes)


## 처형: 뼈와 갑옷 조각이 접점에서 바깥으로 튕겨 흩어진다.
func _scatter(shapes: Array[Array]) -> void:
	var t := _death * DEATH_S
	var spread := (1.0 - exp(-4.0 * t)) / 4.0
	for i in shapes.size():
		var points: PackedVector2Array = shapes[i][0]
		var center := Vector2.ZERO
		for point in points:
			center += point / points.size()
		# 조각마다 고정된 값이라 프레임이 바뀌어도 떨리지 않는다.
		var noise := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var dir := (center - Vector2(0, -120)).normalized().rotated((noise - 0.5) * 1.1)
		var move := dir * lerpf(900.0, 2300.0, noise) * spread + Vector2(0, 900.0 * t * t)
		shapes[i][0] = Transform2D((noise - 0.5) * 9.0 * spread * 4.0, center + move) * offset_all(points, -center)


func _pose_at(now: float) -> Pose:
	if now >= _kneel_ms:
		var w := clampf((now - _kneel_ms) / KNEEL_MS, 0.0, 1.0)
		return _reaction_pose(_kneel_ms).blend(_kneeling, ease(w, 3.0) if w < 1.0 else 1.0)
	if _react_ms > -INF:
		return _reaction_pose(now)
	if _pattern:
		return _attack_pose(now - _contact_ms)
	return _breathing(now)


func _breathing(now: float) -> Pose:
	var breath := Vector2(0, sin(now / 420.0) * 7.0)
	return Pose.new(_idle.hands + breath * 1.6, rad_to_deg(_idle.angle), _idle.reach, breath, breath * 0.4)


## t: 접점까지의 시간(ms). 음수면 아직 닿기 전이다.
func _attack_pose(t: float) -> Pose:
	var swing := _pattern.swing_ms
	if t < -swing:
		var raise_ms := (_pattern.windup_ms - swing) * 0.55
		var w := clampf((t + _pattern.windup_ms) / raise_ms, 0.0, 1.0)
		var lifted := _breathing(_contact_ms - _pattern.windup_ms).blend(_raised, 1.0 - pow(1.0 - w, 3.0))
		var coil := clampf(1.0 + (t + swing) / (_pattern.windup_ms - swing - raise_ms), 0.0, 1.0)
		return lifted.blend(_coiled, coil * coil)
	if t < 0.0:
		var p := (t + swing) / swing
		var pose := _coiled.blend(_contact, pow(p, 2.2))
		# 칼이 이쪽을 향해 넘어오는 동안 짧아 보이게 해 원근감을 준다.
		pose.reach *= 1.0 - 0.45 * sin(PI * pow(p, 2.2))
		return pose
	if t < PASS_THROUGH_MS:
		return _contact.blend(_through, t / PASS_THROUGH_MS)
	var back := clampf((t - PASS_THROUGH_MS) / (_pattern.recovery_ms - PASS_THROUGH_MS), 0.0, 1.0)
	return _through.blend(_breathing(_now), smoothstep(0.0, 1.0, back))


func _reaction_pose(now: float) -> Pose:
	var elapsed := now - _react_ms
	if elapsed < _hitstop_ms:
		return _contact
	# 멈춰 있던 시간은 여기서 따라잡는다. 회복이 끝나는 시각은 변하지 않는다.
	var p := clampf((elapsed - _hitstop_ms) / (_pattern.recovery_ms - _hitstop_ms), 0.0, 1.0)
	var peak := _contact.blend(_recoiled, _recoil)
	if p < 0.28:
		return _contact.blend(peak, 1.0 - pow(1.0 - p / 0.28, 3.0))
	return peak.blend(_breathing(now), smoothstep(0.28, 1.0, p))


func _blade_line(pose: Pose) -> Array[Vector2]:
	var dir := Vector2.from_angle(pose.angle)
	return [pose.hands + dir * 40.0, pose.hands + dir * BLADE_LENGTH * pose.reach]


func _build(pose: Pose) -> Array[Array]:
	var chest := Vector2(0, -560) + pose.torso
	var hip := Vector2(0, -330) + pose.torso * 0.9
	var head := Vector2(0, -770) + pose.torso * 1.15 + pose.head
	var shapes: Array[Array] = []

	for side: float in [-1.0, 1.0]:
		var top := hip + Vector2(62 * side, 0)
		var foot := Vector2(135 * side, 40)
		var knee := joint(top, foot, 200, 200, side)
		shapes.append([limb(top, knee, 62, 46), BONE])
		shapes.append([limb(knee, foot, 46, 34), BONE])
		shapes.append([limb(knee + Vector2(0, 40), foot, 60, 70), STEEL])

	shapes.append([PackedVector2Array([
		hip + Vector2(-95, -30), hip + Vector2(95, -30), hip + Vector2(70, 190),
		hip + Vector2(28, 130), hip + Vector2(-8, 215), hip + Vector2(-60, 150),
	]), CLOTH])
	shapes.append([limb(chest + Vector2(0, 40), hip, 74, 64), BONE_DARK])
	shapes.append([PackedVector2Array([
		chest + Vector2(-150, -110), chest + Vector2(150, -110), chest + Vector2(128, 40),
		chest + Vector2(60, 130), chest + Vector2(-60, 130), chest + Vector2(-128, 40),
	]), BONE_DARK])
	for i in 4:
		var y := -78.0 + i * 50.0
		var half := 132.0 - i * 20.0
		for side: float in [-1.0, 1.0]:
			shapes.append([limb(chest + Vector2(12 * side, y + 12), chest + Vector2(half * side, y - 8), 24, 18), BONE])
	shapes.append([limb(chest + Vector2(0, -90), chest + Vector2(0, 90), 26, 20), BONE])

	shapes.append([limb(chest + Vector2(0, -110), head + Vector2(0, 60), 44, 40), BONE_DARK])
	shapes.append([oval(head + Vector2(0, 8), Vector2(68, 82)), BONE])
	shapes.append([PackedVector2Array([
		head + Vector2(-40, 62), head + Vector2(40, 62), head + Vector2(30, 112), head + Vector2(-30, 112),
	]), BONE])
	shapes.append([oval(head + Vector2(-28, 14), Vector2(19, 22)), BONE_DARK])
	shapes.append([oval(head + Vector2(28, 14), Vector2(19, 22)), BONE_DARK])
	shapes.append([PackedVector2Array([
		head + Vector2(-88, -4), head + Vector2(-74, -72), head + Vector2(0, -122), head + Vector2(74, -72),
		head + Vector2(88, -4), head + Vector2(12, -14), head + Vector2(0, 40), head + Vector2(-12, -14),
	]), STEEL])

	var dir := Vector2.from_angle(pose.angle)
	var side_dir := dir.orthogonal()
	var tip := pose.hands + dir * BLADE_LENGTH * pose.reach
	var guard := pose.hands + dir * 40.0
	var blade := PackedVector2Array([
		guard + side_dir * 25, tip - dir * 70 + side_dir * 21, tip, tip - dir * 70 - side_dir * 21, guard - side_dir * 25,
	])
	shapes.append([limb(pose.hands - dir * 95, guard, 24, 24), CLOTH])
	shapes.append([blade, BLADE])
	shapes.append([limb(guard - side_dir * 82, guard + side_dir * 82, 26, 26), STEEL])

	for side: float in [-1.0, 1.0]:
		var shoulder := chest + Vector2(172 * side, -82)
		var hand := pose.hands - dir * (70.0 if side < 0.0 else 8.0)
		var elbow := joint(shoulder, hand, 262, 262, 1.0 if side < 0.0 else -1.0)
		shapes.append([limb(shoulder, elbow, 48, 38), BONE])
		shapes.append([limb(elbow, hand, 42, 34), BONE])
		shapes.append([oval(hand, Vector2(32, 32)), BONE])
		shapes.append([oval(shoulder + Vector2(14 * side, -6), Vector2(82, 58), 0.35 * side), STEEL])
	return shapes


func _draw_overlay() -> void:
	if _dying:
		return
	var head := Vector2(0, -770) + _pose.torso * 1.15 + _pose.head
	for x: float in [-28.0, 28.0]:
		_overlay.draw_circle(head + Vector2(x, 16), 15.0, Color(EYE, 0.25))
		_overlay.draw_circle(head + Vector2(x, 16), 7.0, EYE)
	_draw_trail()
	_draw_glint()


## 칼날이 지나온 자리. 일찍 막아 무기가 순간 이동해도 궤적이 이어져 보인다.
func _draw_trail() -> void:
	if _pattern == null or _now >= _kneel_ms:
		return
	var path: Array[Pose] = []
	var strength := 0.0
	if _react_ms > -INF:
		strength = 1.0 - (_now - _react_ms) / 110.0
		for i in 9:
			path.append(_react_from.blend(_contact, i / 8.0))
	else:
		var t := _now - _contact_ms
		if t > -_pattern.swing_ms and t < PASS_THROUGH_MS:
			strength = 0.7
			for i in 9:
				path.append(_attack_pose(maxf(t - 52.0 + i * 6.5, -_pattern.swing_ms)))
	if strength <= 0.0:
		return
	for i in path.size() - 1:
		var a := _blade_line(path[i])
		var b := _blade_line(path[i + 1])
		if a[1].distance_to(b[1]) < 2.0:
			continue
		var c0 := Color(0.6, 0.75, 1.0, strength * 0.5 * i / 8.0)
		var c1 := Color(0.6, 0.75, 1.0, strength * 0.5 * (i + 1) / 8.0)
		var clear0 := Color(c0, 0.0)
		var clear1 := Color(c1, 0.0)
		_overlay.draw_primitive(PackedVector2Array([a[0], a[1], b[1], b[0]]),
				PackedColorArray([clear0, c0, c1, clear1]), PackedVector2Array())


func _draw_glint() -> void:
	var t := (_now - _glint_ms) / GLINT_MS
	if t < 0.0 or t >= 1.0 or _react_ms > -INF:
		return
	var line := _blade_line(_pose)
	var center := line[0].lerp(line[1], 0.35 + 0.6 * t)
	var size := sin(PI * minf(t * 1.6, 1.0) * 0.5) * (1.0 - t) * 340.0
	for i in 2:
		var along := Vector2.from_angle(_pose.angle + PI / 4 + PI / 2 * i) * size
		var across := along.orthogonal() * 0.07
		if across.length() > 0.5:
			_overlay.draw_colored_polygon(
					offset_all(PackedVector2Array([along, across, -along, -across]), center), Color.WHITE)
	_overlay.draw_circle(center, size * 0.12, Color.WHITE)
	_overlay.draw_line(line[0], line[1], Color(0.8, 0.9, 1.0, 0.75 * (1.0 - t)), 12.0)
