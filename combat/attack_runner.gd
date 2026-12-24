class_name AttackRunner
extends RefCounted
## 공격 하나를 시간표대로 진행하며 섬광과 휘두르기 시점을 알린다.
##
## 첫 섬광에서 첫 접점까지는 무기마다 고정이고, 연타는 그 사이에 타격 횟수만큼 번쩍인다.
## 섬광의 간격은 타격의 간격을 줄여 놓은 것이다. 엇박이면 섬광도 엇박으로 번쩍인다.
## 페인트는 번쩍이지 않는다.

## order는 이번 공격에서 몇 번째 섬광인지를 뜻한다.
signal glinted(order: int)
signal swung(hit: int)

var pattern: AttackPattern
var begin_ms := 0.0
## 각 타격의 접점 시각.
var contacts: Array[float] = []

var _cues: Array[Dictionary] = []


func begin(new_pattern: AttackPattern, now_ms: float) -> void:
	pattern = new_pattern
	begin_ms = now_ms
	contacts.clear()
	_cues.clear()
	for offset in pattern.contacts_ms():
		contacts.append(now_ms + offset)
	var strikes := strike_indices()
	for order in strikes.size():
		var beat := (contacts[strikes[order]] - contacts[strikes[0]]) / pattern.gap_ms
		var at := contacts[strikes[0]] - pattern.glint_lead_ms + pattern.glint_step_ms() * beat
		_cues.append({at = at, emit = glinted.emit.bind(order), hit = -1})
	for hit in contacts.size():
		_cues.append({at = contacts[hit] - pattern.swing_ms, emit = swung.emit.bind(hit), hit = hit})


## 실제로 막아야 하는 타격의 번호.
func strike_indices() -> Array[int]:
	var indices: Array[int] = []
	for i in pattern.kinds.size():
		if pattern.kinds[i] == AttackPattern.Kind.STRIKE:
			indices.append(i)
	return indices


func last_contact_ms() -> float:
	return contacts[-1]


## 일찍 막은 타격의 휘두르는 소리를 취소한다.
func cancel_swing(hit: int) -> void:
	_cues = _cues.filter(func(cue: Dictionary) -> bool: return cue.hit != hit)


func update(now_ms: float) -> void:
	var due := _cues.filter(func(cue: Dictionary) -> bool: return now_ms >= cue.at)
	if due.is_empty():
		return
	_cues = _cues.filter(func(cue: Dictionary) -> bool: return now_ms < cue.at)
	for cue in due:
		cue.emit.call()
