class_name Knight
extends Figure
## 플레이어의 뒷모습. 기사 말고 다른 캐릭터도 같은 동작을 자기 자세 시트로 보여 준다.
## 자세마다 하는 일: WINDUP은 무기를 접점에 대는 순간, HOLD는 맞고 밀려난 모습, RECOIL은 막은 뒤, STRIKE는 반격과 헛침.

const GROUND := Vector2(-70, 1175)
const FOLLOW_MS := 130.0
const COUNTER_DELAY_MS := 60.0
const COUNTER_MS := 230.0
const HURT_MS := 380.0
const LEAP := Vector2(-40, 960)

enum Action { IDLE, PARRY, WHIFF, HURT, EXECUTE, FALL }

var _action := Action.IDLE
var _since_ms := 0.0
var _hitstop_ms := 0.0
var _lock_ms := 0.0
var _counter := false
var _ember := Color.TRANSPARENT


func setup(fighter: FighterData) -> void:
	set_sheet(fighter.sheet)
	_ember = fighter.ember
	reset()


## 메인 화면에서 몸을 비추는 불빛. 윤곽선은 그대로 둔다.
func set_torch(light: Color) -> void:
	_body.self_modulate = Color(light, 1.0)


func reset() -> void:
	_action = Action.IDLE


## 원점에 발을 딛고 서 있는 모습. 합류하는 장면에 쓴다.
func stand(now_ms: float, stretch: Vector2) -> void:
	var view := _idle(now_ms)
	view.foot = Vector2.ZERO
	view.stretch *= stretch
	_show(view)


func parry(now_ms: float, hitstop_ms: float, counter: bool) -> void:
	_start(Action.PARRY, now_ms)
	_hitstop_ms = hitstop_ms
	_counter = counter


func whiff(now_ms: float, lock_ms: float) -> void:
	_start(Action.WHIFF, now_ms)
	_lock_ms = maxf(lock_ms, 1.0)


func hurt(now_ms: float) -> void:
	_start(Action.HURT, now_ms)


func execute(now_ms: float) -> void:
	_start(Action.EXECUTE, now_ms)


## 하트를 모두 잃고 무릎을 꿇는다.
func fall(now_ms: float) -> void:
	_start(Action.FALL, now_ms)


func _start(action: Action, now_ms: float) -> void:
	_action = action
	_since_ms = now_ms


func tick(now_ms: float) -> void:
	_show(_view_at(now_ms))


func _view_at(now: float) -> View:
	var t := now - _since_ms
	match _action:
		Action.PARRY:
			if t < _hitstop_ms:
				return _contact_view()
			t -= _hitstop_ms
			if _counter:
				if t < COUNTER_DELAY_MS:
					return _contact_view()
				t -= COUNTER_DELAY_MS
				if t < COUNTER_MS:
					return View.new(PoseSheet.Frame.STRIKE, LEAP.lerp(GROUND, t / COUNTER_MS * 0.4), 0.06, _pop(t, -0.08))
				t -= COUNTER_MS
			elif t < FOLLOW_MS:
				var push := 1.0 - t / FOLLOW_MS
				# 막은 자리에서 가운데로 돌아온다. 방패처럼 몸이 옆으로 비켜 선 캐릭터도 화면을 벗어나지 않는다.
				var from := _contact_view().foot
				return View.new(PoseSheet.Frame.RECOIL, Vector2(from.x * 0.25 - 63.0, from.y + 42.0 - 40.0 * push), 0.03 * push, _pop(t, -0.05))
			else:
				t -= FOLLOW_MS
			return _settle(now, t, Vector2(-85, 1040))
		Action.WHIFF:
			# 휘두른 뒤 자세가 무너져 있는 동안이 곧 경직 시간이다.
			if t < _lock_ms * 0.8:
				var slump := smoothstep(0.0, _lock_ms * 0.6, t)
				return View.new(PoseSheet.Frame.STRIKE, Vector2(-40, 1075.0 + 70.0 * slump), 0.10 - 0.04 * slump, _pop(t, -0.07))
			return _settle(now, t - _lock_ms * 0.8, Vector2(-60, 1160))
		Action.HURT:
			if t < HURT_MS * 0.7:
				var blow := exp(-t / 90.0)
				return View.new(PoseSheet.Frame.HOLD, GROUND + Vector2(-46.0 * blow, 80.0 * blow - 120.0), -0.14 * blow, _pop(t, 0.08))
			return _settle(now, t - HURT_MS * 0.7, GROUND + Vector2(0, 60))
		Action.EXECUTE:
			if t < FeedbackPlayer.EXECUTE_BOOM_MS:
				return View.new(PoseSheet.Frame.RECOIL, LEAP + Vector2(0, -90), 0.05)
			if t < 1000.0:
				return View.new(PoseSheet.Frame.STRIKE, LEAP, 0.04, _pop(t - FeedbackPlayer.EXECUTE_BOOM_MS, -0.08))
			return _settle(now, t - 1000.0, LEAP + Vector2(0, 60))
		Action.FALL:
			var drop := minf(t / 300.0, 1.0)
			return View.new(PoseSheet.Frame.KNEEL, Vector2(-90, 1030.0 + 90.0 * drop * drop), 0.0, _pop(t - 280.0, 0.05) if drop >= 0.95 else Vector2.ONE)
	return _idle(now)


## 대기 자세로 돌아오며 제자리에 선다.
func _settle(now: float, t: float, from: Vector2) -> View:
	var view := _idle(now)
	view.foot = from.lerp(view.foot, 1.0 - exp(-t / 70.0))
	view.stretch *= _pop(t, 0.04)
	return view


func _idle(now: float) -> View:
	var breath := sin(now / 500.0)
	return View.new(PoseSheet.Frame.IDLE, GROUND, 0.0, Vector2(1.0, 1.0 + 0.006 * breath))


## 부러진 칼끝에 남은 불씨.
func _draw_overlay() -> void:
	if _view == null or _ember.a == 0.0:
		return
	var tip := _blade(_view, 0)[1]
	_overlay.draw_circle(tip, 26.0, Color(_ember, 0.14))
	_overlay.draw_circle(tip, 9.0, Color(_ember, 0.75))
