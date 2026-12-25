class_name Enemy
extends Figure
## 적. 자세를 판정 시계의 함수로 계산하므로 화면이 멈춰도 판정과 어긋나지 않는다.

## 막지 못한 칼이 기사에게 닿기까지의 시간. 늦은 Good의 끝과 같다.
const PASS_THROUGH_MS := 100.0
const GLINT_MS := 210.0
const TRAIL_MS := 120.0
const KNEEL_MS := 380.0
const DEATH_S := 1.0
## 보스가 단계를 넘길 때 무릎을 꿇고 있는 시간과, 일어나 포효하는 시간.
const BREAK_MS := 1100.0
const ROAR_MS := 800.0
## 베느라 옆으로 나간 몸이 제자리로 돌아오는 빠르기.
const RETURN_MS := 70.0
## 베는 순간 바닥에서 앞으로 내딛는 거리.
const STEP := 22.0
## 덮쳐 올 때 뛰어오르는 높이.
const LEAP := 26.0
## 베는 순간 앞으로 나오며 커지는 정도.
const LUNGE := 1.1
## 휘두르는 동안 이 지점까지는 정지 자세로 덮쳐 오고, 그 뒤로 베기 자세가 된다.
const STRIKE_FROM := 0.4

class Hit:
	var at_ms: float
	var feint: bool
	## 연타는 좌우를 번갈아 친다.
	var mirror: bool
	var parried_ms := INF
	var hitstop_ms := 0.0
	var recoil := 0.0

	func resolved_ms() -> float:
		return parried_ms if parried_ms < INF else at_ms

var _data: EnemyData
## 평소 발이 놓이는 곳. 베는 자세의 발 위치에서 구하므로 공격할 때 바닥에서 뜨지 않는다.
var _ground := Vector2.ZERO
var _pattern: AttackPattern
var _begin_ms := 0.0
var _hits: Array[Hit] = []
## [번쩍인 시각, 칼날 번호]
var _glints: Array[Vector2] = []
var _kneel_ms := INF
var _rise_ms := -INF
var _next_data: EnemyData
var _dying := false
var _death := 0.0
var _now := 0.0
var _cleave: Cleave


func _ready() -> void:
	super()
	_cleave = Cleave.new(_body.material, _rim.material)
	add_child(_cleave)


func setup(data: EnemyData) -> void:
	_dress(data)
	_rise_ms = -INF
	_next_data = null
	_hits.clear()
	_glints.clear()
	_pattern = null
	_kneel_ms = INF
	_dying = false
	_death = 0.0
	_pivot.visible = true
	_cleave.visible = false
	_shadow_fade = 1.0


## 이 단계의 그림으로 갈아입는다.
func _dress(data: EnemyData) -> void:
	_data = data
	set_sheet(data.sheet)
	_ground = Vector2(0, _contact_view(0.0, LUNGE).foot.y - STEP)
	_pivot.modulate = data.tint


func begin_attack(runner: AttackRunner) -> void:
	_pattern = runner.pattern
	_begin_ms = runner.begin_ms
	_hits.clear()
	_glints.clear()
	for i in runner.contacts.size():
		var hit := Hit.new()
		hit.at_ms = runner.contacts[i]
		hit.feint = _pattern.kinds[i] == AttackPattern.Kind.FEINT
		hit.mirror = runner.strike_indices().find(i) % 2 == 1
		_hits.append(hit)


## 쌍검은 왼쪽과 오른쪽이 번갈아 번쩍인다.
func glint(now_ms: float, order: int) -> void:
	_glints.append(Vector2(now_ms, order % sheet.blade_count()))


## 막혔다. 무기를 그 즉시 접점으로 옮기고 정지시킨 뒤 튕겨 낸다.
func deflected(now_ms: float, index: int, hitstop_ms: float, recoil: float) -> void:
	var hit := _hits[index]
	hit.parried_ms = now_ms
	hit.hitstop_ms = hitstop_ms
	hit.recoil = recoil


func kneel(at_ms: float) -> void:
	_kneel_ms = at_ms


## 균형이 무너졌지만 끝나지 않았다. rise_ms에 다음 단계의 모습으로 일어난다.
func break_phase(at_ms: float, rise_ms: float, next: EnemyData) -> void:
	_kneel_ms = at_ms
	_rise_ms = rise_ms
	_next_data = next


## 처형. 칼자국을 따라 둘로 갈라진다.
func die() -> void:
	if _dying:
		return
	_dying = true
	_pivot.visible = false
	var region := sheet.regions[_view.frame]
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		corners.append(_place(_view, region.position + region.size * corner))
	var to_sheet := Transform2D(0.0, sheet.feet[_view.frame]) * _transform_of(_view).affine_inverse()
	_cleave.cut(sheet.texture, _data.tint, corners, to_sheet, ContactFx.SLASH_FROM, ContactFx.SLASH_TO)


## now_ms는 판정 시계, dt는 슬로모션이 적용된 화면 시간이다.
func tick(now_ms: float, dt: float) -> void:
	_now = now_ms
	if _next_data and now_ms >= _rise_ms:
		_dress(_next_data)
		_next_data = null
		_kneel_ms = INF
		_hits.clear()
		_glints.clear()
	if _dying:
		_death = minf(_death + dt / DEATH_S, 1.0)
		_cleave.pose(_death)
		_shadow_fade = _cleave.modulate.a
	_show(_view_at(now_ms))


func _view_at(now: float) -> View:
	if now >= _kneel_ms:
		return _kneel_view(now - _kneel_ms)
	if now - _rise_ms < ROAR_MS:
		return _roar_view(now - _rise_ms)
	var last := -1
	for i in _hits.size():
		if _hits[i].resolved_ms() <= now:
			last = i
	var next := last + 1
	if next < _hits.size():
		var left := _hits[next].at_ms - now
		if left <= _pattern.swing_ms:
			return _swing_view(next, 1.0 - left / _pattern.swing_ms)
		if last < 0:
			return _windup_view(now)
	if last >= 0:
		return _after_view(last, now)
	return _idle_view(now)


func _idle_view(now: float) -> View:
	var breath := sin(now / 420.0)
	return View.new(PoseSheet.Frame.IDLE, _ground, 0.0, Vector2(1.0 - 0.004 * breath, 1.0 + 0.01 * breath))


func _windup_view(now: float) -> View:
	var t := now - _begin_ms
	var raise := _pattern.windup_ms - _pattern.swing_ms
	var u := t / raise
	if u < 0.13:
		return View.new(PoseSheet.Frame.IDLE, _ground, 0.0, Vector2(1.0 + 0.2 * u, 1.0 - 0.3 * u))
	if u < 0.55:
		return View.new(PoseSheet.Frame.WINDUP, _ground, 0.0, _pop(t - raise * 0.13, -0.05))
	return _hold_view(now, t - raise * 0.55)


## 힘을 모은 채 멈춘 모습. 오래 멈출수록 떨림이 커진다. 발은 바닥에 붙이고 몸만 떤다.
func _hold_view(now: float, since_ms: float) -> View:
	var strain := minf(since_ms / 500.0, 1.0)
	var shiver := Vector2(0.0, 0.004 * cos(now * 0.13)) * strain
	return View.new(PoseSheet.Frame.HOLD, _ground, 0.004 * sin(now * 0.11) * strain,
			_pop(since_ms, -0.05) * (1.0 - 0.02 * strain) + shiver)


## p: 0에서 휘두르기 시작해 1에서 접점에 닿는다.
func _swing_view(index: int, p: float) -> View:
	var hit := _hits[index]
	var strike := _contact_view(0.0, LUNGE)
	if hit.feint or p < STRIKE_FROM:
		# 진짜와 똑같이 덮쳐 오다가, 페인트는 여기서 멈춘다.
		return _lunge_view(minf(p / STRIKE_FROM, 1.0), strike).mirrored(hit.mirror)
	var q := pow((p - STRIKE_FROM) / (1.0 - STRIKE_FROM), 1.6)
	var view := _contact_view(0.0, lerpf(1.0, LUNGE, q))
	return view.lifted(LEAP * (1.0 - q)).mirrored(hit.mirror)


func _lunge_view(w: float, strike: View) -> View:
	return View.new(PoseSheet.Frame.HOLD, _ground.lerp(strike.foot, 0.45 * w * w), 0.0,
			Vector2.ONE * lerpf(0.98, 1.06, w * w)).lifted(LEAP * w * w)


func _after_view(index: int, now: float) -> View:
	var hit := _hits[index]
	var elapsed := now - hit.resolved_ms()
	var combo := index + 1 < _hits.size()
	# 이 타격의 뒷동작이 끝나는 시각. 화면 정지 길이와 무관하다.
	var until := hit.at_ms + _pattern.recovery_ms
	if combo:
		until = _hits[index + 1].at_ms - _pattern.swing_ms
	var strike := _contact_view(0.0, LUNGE)

	if hit.feint:
		var back := 1.0 - minf(elapsed / 130.0, 1.0)
		return _lunge_view(back, strike) if back > 0.0 else _hold_view(now, elapsed)
	if hit.parried_ms < INF:
		if elapsed < hit.hitstop_ms:
			return strike.mirrored(hit.mirror)
		# 멈춰 있던 시간은 여기서 따라잡는다.
		var since := elapsed - hit.hitstop_ms
		var free := maxf(until - hit.resolved_ms() - hit.hitstop_ms, 1.0)
		if since < free * (0.62 if combo else 0.7):
			var kick := hit.recoil * (1.0 - exp(-since / 40.0)) * (1.0 - 0.6 * since / free)
			var foot := _ground + Vector2(26, -26) * kick + Vector2(strike.foot.x * exp(-since / RETURN_MS), 0)
			return View.new(PoseSheet.Frame.RECOIL, foot, 0.07 * kick,
					_pop(since, 0.07) * (1.0 - 0.04 * kick)).mirrored(hit.mirror)
		return _hold_view(now, since - free * 0.62) if combo else _idle_view(now)
	# 막지 못한 칼은 접점을 지나 기사에게 닿는다.
	var follow := maxf(PASS_THROUGH_MS, (until - hit.at_ms) * 0.55)
	if elapsed < follow:
		var w := minf(elapsed / PASS_THROUGH_MS, 1.0)
		var view := _contact_view(0.0, LUNGE + 0.07 * w)
		view.foot += Vector2(0, 20.0 * w)
		return view.mirrored(hit.mirror)
	var next := _hold_view(now, 0.0) if combo else _idle_view(now)
	next.foot.x += strike.foot.x * (-1.0 if hit.mirror else 1.0) * exp(-(elapsed - follow) / RETURN_MS)
	return next


func _kneel_view(since_ms: float) -> View:
	var fall := minf(since_ms / KNEEL_MS, 1.0)
	return View.new(PoseSheet.Frame.KNEEL, _ground, 0.0,
			_pop(since_ms - KNEEL_MS * 0.9, 0.05) if fall >= 0.9 else Vector2.ONE).lifted(50.0 * (1.0 - fall * fall))


## 무릎을 꿇었던 보스가 일어나 무기를 치켜들고 포효한다.
func _roar_view(since_ms: float) -> View:
	var t := since_ms / ROAR_MS
	var swell := sin(PI * minf(t * 1.15, 1.0))
	var shake := 0.012 * sin(since_ms * 0.09) * swell
	return View.new(PoseSheet.Frame.RECOIL, _ground, shake, _pop(since_ms, -0.12) * (1.0 + 0.05 * swell))


func _draw_overlay() -> void:
	if _dying or _view == null:
		return
	for eye in sheet.eyes[_view.frame]:
		var at := _place(_view, eye)
		_overlay.draw_circle(at, 15.0, Color(_data.eye_color, 0.16))
		_overlay.draw_circle(at, 5.0, Color(_data.eye_color, 0.75))
	_draw_trail()
	_draw_glints()


## 칼날이 지나온 자리. 일찍 막아 무기가 순간 이동해도 궤적이 이어져 보인다.
func _draw_trail() -> void:
	if _now >= _kneel_ms:
		return
	for i in _hits.size():
		var hit := _hits[i]
		if hit.feint:
			continue
		var p := 1.0 - (hit.at_ms - _now) / _pattern.swing_ms
		var since := _now - hit.resolved_ms()
		if since >= 0.0:
			p = 1.0
		if p < STRIKE_FROM or since > TRAIL_MS:
			continue
		var strength := 0.6 * (1.0 - maxf(since, 0.0) / TRAIL_MS)
		var from := View.new(PoseSheet.Frame.HOLD, _ground).mirrored(hit.mirror)
		var to := _contact_view(0.0, LUNGE).mirrored(hit.mirror)
		for blade in sheet.blade_count():
			_draw_sweep(_blade(from, blade), _blade(to, blade), lerpf(0.7, 1.0, p), strength)


func _draw_sweep(from: Array[Vector2], to: Array[Vector2], head: float, strength: float) -> void:
	const STEPS := 14
	# 칼끝은 몸 바깥쪽으로 부풀며 돈다.
	var bulge := (to[1] - from[1]).orthogonal() * 0.28
	if bulge.dot((from[1] + to[1]) * 0.5 - Vector2(0, -420)) < 0.0:
		bulge = -bulge
	var before: Array[Vector2] = []
	for i in STEPS + 1:
		var u := i / float(STEPS)
		var w := head * u
		var tip := from[1].lerp(to[1], w) + bulge * 4.0 * w * (1.0 - w)
		var root := from[0].lerp(to[0], w).lerp(tip, 0.35)
		if not before.is_empty() and tip.distance_to(before[1]) > 1.0:
			var bright := Color(0.6, 0.75, 1.0, strength * u * u)
			var clear := Color(bright, 0.0)
			_overlay.draw_primitive(PackedVector2Array([before[0], before[1], tip, root]),
					PackedColorArray([clear, bright, bright, clear]), PackedVector2Array())
		before = [root, tip]


func _draw_glints() -> void:
	for entry in _glints:
		var t := (_now - entry.x) / GLINT_MS
		if t < 0.0 or t >= 1.0 or _is_struck(entry.x):
			continue
		var line := _blade(_view, int(entry.y))
		var center := line[0].lerp(line[1], 0.35 + 0.6 * t)
		var size := sin(PI * minf(t * 1.6, 1.0) * 0.5) * (1.0 - t) * 340.0
		var angle := (line[1] - line[0]).angle()
		for i in 2:
			var along := Vector2.from_angle(angle + PI / 4 + PI / 2 * i) * size
			var across := along.orthogonal() * 0.07
			if across.length() > 0.5:
				_overlay.draw_colored_polygon(Transform2D(0.0, center)
						* PackedVector2Array([along, across, -along, -across]), Color.WHITE)
		_overlay.draw_circle(center, size * 0.12, Color.WHITE)
		_overlay.draw_line(line[0], line[1], Color(0.8, 0.9, 1.0, 0.75 * (1.0 - t)), 12.0)


## 이 섬광이 알리던 타격을 이미 막았는가. 앞서 끝난 타격은 따지지 않는다.
func _is_struck(glint_ms: float) -> bool:
	return _hits.any(func(hit: Hit) -> bool: return hit.parried_ms <= _now and hit.at_ms >= glint_ms)
