class_name AttackPattern
extends Resource
## 공격 하나의 박자. 새 공격은 이 리소스를 추가해서 만든다.

## FEINT는 휘두르다 멈추는 속임수다. 판정이 없고 섬광도 없다.
enum Kind { STRIKE, FEINT }

const LABELS := {
	&"windup_ms": "준비 → 접점 (ms)",
	&"hold_ms": "든 채 멈춤 (ms)",
	&"glint_lead_ms": "섬광 → 접점 (ms)",
	&"swing_ms": "휘두르는 시간 (ms)",
	&"gap_ms": "연타·페인트 간격 (ms)",
	&"gap_shift_ms": "엇박 (ms)",
	&"recovery_ms": "접점 후 회복 (ms)",
}
## 연타를 예고하는 섬광 사이의 간격. 타격이 많으면 첫 접점 전에 다 세도록 좁힌다.
const GLINT_STEP_MS := 110.0
## 앞의 타격과 이만큼 더 벌어지면 새로 번쩍인다. 앞 타격의 불꽃이 가라앉아 섬광이 보일 만한 틈이다.
const GLINT_ROOM_MS := 200.0

## 조절 패널에 나오는 이름.
@export var title := "정타"
## 순서대로 이어지는 타격. 두 개 이상이면 gap_ms 간격으로 잇는다.
@export var kinds: Array[Kind] = [Kind.STRIKE]
@export_range(400, 2000, 10) var windup_ms := 800.0
## 지연타. 준비 동작은 같고, 무기를 든 채 이만큼 더 기다린다.
@export_range(0, 1500, 10) var hold_ms := 0.0
## 무기마다 고정한다. 단검 320ms, 장검 400ms, 대형 망치 480ms.
## 이어서 싸우는 적끼리는 80ms 넘게 차이 나지 않아야 한다. 앞의 박자로 눌러도 Good은 되게 하기 위해서다.
@export_range(150, 900, 10) var glint_lead_ms := 400.0
@export_range(60, 400, 10) var swing_ms := 140.0
@export_range(280, 900, 10) var gap_ms := 320.0
## 엇박. 짝수 번째 간격이 이만큼 더 길다. 앞의 간격대로 누르면 헛치지만, 경직이 풀린 뒤 진짜 타격을 막을 수 있어야 한다.
@export_range(0, 900, 10) var gap_shift_ms := 0.0
@export_range(250, 1200, 10) var recovery_ms := 450.0


## 공격 시작을 0으로 둔 섬광의 시각. x는 시각, y는 한 묶음에서 몇 번째 섬광인지다.
## 이어지는 타격은 한 묶음으로 미리 번쩍이고, 엇박처럼 간격이 벌어진 타격은 그 직전에 따로 번쩍인다.
func glints_ms() -> Array[Vector2]:
	var times := contacts_ms()
	var groups: Array[PackedFloat32Array] = []
	var before := -INF
	for i in kinds.size():
		if kinds[i] != Kind.STRIKE:
			continue
		if times[i] - before >= glint_lead_ms + GLINT_ROOM_MS:
			groups.append(PackedFloat32Array())
		groups[-1].append(times[i])
		before = times[i]
	var glints: Array[Vector2] = []
	for group in groups:
		var step := minf(GLINT_STEP_MS, glint_lead_ms * 0.8 / maxf(group.size() - 1, 1.0))
		for order in group.size():
			glints.append(Vector2(group[0] - glint_lead_ms + step * order, order))
	return glints


## 공격 시작을 0으로 둔 각 타격의 접점 시각. 페인트는 닿았을 시각이다.
func contacts_ms() -> Array[float]:
	var times: Array[float] = []
	for i in kinds.size():
		times.append(windup_ms + hold_ms + gap_ms * i + gap_shift_ms * floorf(i / 2.0))
	return times
