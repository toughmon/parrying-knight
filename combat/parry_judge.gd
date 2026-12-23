class_name ParryJudge
extends RefCounted
## 탭 시각을 판정으로 바꾸는 순수 로직. 화면이나 노드를 전혀 모른다.
## 오차 = 탭 시각 - 접점 시각. 음수면 빨랐고 양수면 늦었다.

signal judged(result: Result, offset_ms: float)

enum Result { PERFECT, GOOD, WHIFF, HIT, LOCKED }

## 헛친 탭을 이만큼 가까운 공격과 비교해 빠름/늦음을 알려 준다.
const EXPLAIN_RANGE_MS := 600.0

var tuning: CombatTuning

var _contacts: Array[float] = []
var _lock_until_ms := -INF
var _last_missed_ms := -INF


func _init(new_tuning: CombatTuning) -> void:
	tuning = new_tuning


func reset() -> void:
	_contacts.clear()
	_lock_until_ms = -INF
	_last_missed_ms = -INF


## 시간 순서대로 추가한다.
func add_contact(contact_ms: float) -> void:
	_contacts.append(contact_ms)


func is_locked(now_ms: float) -> bool:
	return now_ms - tuning.input_offset_ms < _lock_until_ms


func tap(now_ms: float) -> Result:
	var at := now_ms - tuning.input_offset_ms
	if at < _lock_until_ms:
		return Result.LOCKED
	# 이 탭보다 먼저 끝난 공격이 있으면 피격을 먼저 확정한다.
	_resolve_missed(at)

	if not _contacts.is_empty():
		var offset := at - _contacts[0]
		if offset >= -tuning.good_early_ms:
			_contacts.pop_front()
			var result := Result.PERFECT if absf(offset) <= tuning.perfect_ms else Result.GOOD
			judged.emit(result, offset)
			return result

	_lock_until_ms = at + tuning.whiff_lock_ms
	judged.emit(Result.WHIFF, _nearest_offset(at))
	return Result.WHIFF


## 매 프레임 호출한다. 막지 못한 공격을 피격으로 확정한다.
func update(now_ms: float) -> void:
	_resolve_missed(now_ms - tuning.input_offset_ms)


func _resolve_missed(at: float) -> void:
	while not _contacts.is_empty() and at - _contacts[0] > tuning.good_late_ms:
		_last_missed_ms = _contacts.pop_front()
		judged.emit(Result.HIT, NAN)


func _nearest_offset(at: float) -> float:
	var late := at - _last_missed_ms
	var early := at - _contacts[0] if not _contacts.is_empty() else -INF
	var nearest := late if late < -early else early
	return nearest if absf(nearest) <= EXPLAIN_RANGE_MS else NAN
