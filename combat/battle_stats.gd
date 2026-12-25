class_name BattleStats
extends RefCounted
## 한 판의 기록. offsets_ms는 입력 지연 보정에 쓰이므로 판이 바뀌어도 이어진다.

const OFFSET_HISTORY := 40

var perfects := 0
var goods := 0
var hits := 0
var whiffs := 0
var best_resonance := 0
var rounds := 0
var offsets_ms: Array[float] = []
## 이번 판의 공격을 차례로 적은 것. Perfect는 P, Good은 G, 피격은 H다.
var marks := ""
var round_offsets_ms: Array[float] = []


func next_round() -> void:
	rounds += 1
	perfects = 0
	goods = 0
	hits = 0
	whiffs = 0
	best_resonance = 0
	marks = ""
	round_offsets_ms.clear()


func add_offset(offset_ms: float) -> void:
	round_offsets_ms.append(offset_ms)
	offsets_ms.append(offset_ms)
	if offsets_ms.size() > OFFSET_HISTORY:
		offsets_ms.pop_front()


func perfect_ratio() -> float:
	var total := perfects + goods + hits
	return float(perfects) / total if total > 0 else 0.0


func mean_offset_ms() -> float:
	if offsets_ms.is_empty():
		return 0.0
	var sum := 0.0
	for offset in offsets_ms:
		sum += offset
	return sum / offsets_ms.size()


func offset_text() -> String:
	if offsets_ms.is_empty():
		return "평균 오차 기록 없음"
	var mean := mean_offset_ms()
	return "평균 %dms %s" % [roundi(absf(mean)), "빠름" if mean < 0.0 else "늦음"]
