class_name CombatTuning
extends Resource
## 판정과 전투 흐름 수치. 조절 패널에서 실시간으로 바뀐다.

const LABELS := {
	&"perfect_ms": "Perfect 폭 (±ms)",
	&"good_early_ms": "Good 빠른 쪽 (ms)",
	&"good_late_ms": "Good 늦은 쪽 (ms)",
	&"whiff_lock_ms": "헛침 경직 (ms)",
	&"input_offset_ms": "입력 지연 보정 (ms)",
	&"posture_max": "적 균형",
	&"rest_min_ms": "공격 사이 최소 (ms)",
	&"rest_max_ms": "공격 사이 최대 (ms)",
}

@export_range(10, 120, 1) var perfect_ms := 50.0
@export_range(40, 250, 5) var good_early_ms := 130.0
@export_range(40, 200, 5) var good_late_ms := 80.0
@export_range(0, 800, 10) var whiff_lock_ms := 350.0
## 기기 지연으로 탭이 늦게 기록되는 만큼 빼 준다.
@export_range(-80, 80, 1) var input_offset_ms := 0.0
@export_range(3, 60, 3) var posture_max := 24.0
@export_range(0, 1500, 50) var rest_min_ms := 200.0
@export_range(0, 2500, 50) var rest_max_ms := 700.0
