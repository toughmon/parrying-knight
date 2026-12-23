class_name AttackRunner
extends RefCounted
## 공격 하나를 시간표대로 진행하며 섬광과 휘두르기 시점을 알린다.

signal glinted
signal swung

var pattern: AttackPattern
var contact_ms := 0.0

var _glint_pending := false
var _swing_pending := false


func begin(new_pattern: AttackPattern, now_ms: float) -> void:
	pattern = new_pattern
	contact_ms = now_ms + pattern.windup_ms
	_glint_pending = true
	_swing_pending = true


## 일찍 막았을 때 남은 예고를 취소한다.
func cancel_cues() -> void:
	_glint_pending = false
	_swing_pending = false


func update(now_ms: float) -> void:
	if _glint_pending and now_ms >= contact_ms - pattern.glint_lead_ms:
		_glint_pending = false
		glinted.emit()
	if _swing_pending and now_ms >= contact_ms - pattern.swing_ms:
		_swing_pending = false
		swung.emit()
