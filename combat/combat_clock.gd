class_name CombatClock
extends RefCounted
## 판정용 시계(ms). 타격 연출로 화면이 멈춰도 계속 흐른다.
## 멈추는 것은 일시정지와 앱 전환뿐이다.

## true면 실제 시간 대신 advance()로만 흐른다. 테스트와 영상 녹화용.
var manual := false

var _manual_ms := 0.0
var _origin_usec := Time.get_ticks_usec()
var _paused_at_usec := -1


func now_ms() -> float:
	if manual:
		return _manual_ms
	var now := _paused_at_usec if _paused_at_usec >= 0 else Time.get_ticks_usec()
	return (now - _origin_usec) / 1000.0


func advance(ms: float) -> void:
	_manual_ms += ms


func pause() -> void:
	if _paused_at_usec < 0:
		_paused_at_usec = Time.get_ticks_usec()


func resume() -> void:
	if _paused_at_usec >= 0:
		_origin_usec += Time.get_ticks_usec() - _paused_at_usec
		_paused_at_usec = -1
