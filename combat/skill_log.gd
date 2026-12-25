class_name SkillLog
extends RefCounted
## 막은 공격을 하나씩 남겨 실력 등급을 매기고, 날마다의 기록을 모은다.
## 끝까지 싸운 판만 남는다. 이 기록은 난이도를 실제 실력에 맞출 때도 쓴다.

const SAVE_PATH := "user://skill.cfg"
const MAIN := "실력"
const DAYS := "날짜"
## 등급은 최근 공격 이만큼으로 정하고, 적어도 ENOUGH번은 있어야 매긴다.
const RECENT := 100
const ENOUGH := 20
const KEEP_DAYS := 60
## from은 이 등급이 되는 Perfect 비율(%). 화면에 보이는 반올림한 숫자로 견준다.
const RANKS: Array[Dictionary] = [
	{title = "견습", from = 0},
	{title = "검사", from = 40},
	{title = "숙련", from = 55},
	{title = "달인", from = 70},
	{title = "검성", from = 85},
]
const UNRANKED := -1

## 하루 동안 막거나 맞은 공격.
class Day:
	## 2026-12-25 꼴.
	var date := ""
	var perfects := 0
	var goods := 0
	var hits := 0
	## 막은 탭의 오차 합과 제곱의 합. 평균과 퍼진 정도를 여기서 구한다.
	var offset_sum := 0.0
	var offset_squares := 0.0

	func attacks() -> int:
		return perfects + goods + hits

	func percent() -> int:
		return roundi(100.0 * perfects / maxi(attacks(), 1))

	func mean_offset_ms() -> float:
		return offset_sum / maxi(perfects + goods, 1)

var _file := ConfigFile.new()


func _init() -> void:
	if RecordBook.persist:
		_file.load(SAVE_PATH)


## 한 판을 마칠 때마다 남긴다. 최고 등급이 올랐으면 true.
func submit(stats: BattleStats, date := Time.get_date_string_from_system()) -> bool:
	if stats.marks.is_empty():
		return false
	_file.set_value(MAIN, "recent", (_recent() + stats.marks).right(RECENT))
	var day := _day(date)
	day.perfects += stats.perfects
	day.goods += stats.goods
	day.hits += stats.hits
	for offset in stats.round_offsets_ms:
		day.offset_sum += offset
		day.offset_squares += offset * offset
	_file.set_value(DAYS, date, [day.perfects, day.goods, day.hits, day.offset_sum, day.offset_squares])
	var dates := _dates()
	for old in dates.slice(0, maxi(dates.size() - KEEP_DAYS, 0)):
		_file.erase_section_key(DAYS, old)
	var raised := rank() > best_rank()
	if raised:
		_file.set_value(MAIN, "best", rank())
	if RecordBook.persist:
		_file.save(SAVE_PATH)
	return raised


## 등급을 매기는 데 쓰인 공격의 수.
func counted() -> int:
	return _recent().length()


func percent() -> int:
	return roundi(100.0 * _recent().count("P") / maxi(counted(), 1))


## RANKS의 몇 번째인지. 아직 매길 수 없으면 UNRANKED.
func rank() -> int:
	return rank_of(percent()) if counted() >= ENOUGH else UNRANKED


## 실력이 떨어져도 가장 높았던 등급은 남는다.
func best_rank() -> int:
	return _file.get_value(MAIN, "best", UNRANKED)


static func rank_of(perfect_percent: int) -> int:
	var found := 0
	for i in RANKS.size():
		if perfect_percent >= RANKS[i].from:
			found = i
	return found


static func title_of(index: int) -> String:
	return "-" if index == UNRANKED else RANKS[index].title


## 해 본 날만, 오래된 날부터. 가장 최근 most일까지.
func days(most: int) -> Array[Day]:
	var found: Array[Day] = []
	var dates := _dates()
	for date in dates.slice(maxi(dates.size() - most, 0)):
		found.append(_day(date))
	return found


func _recent() -> String:
	return _file.get_value(MAIN, "recent", "")


func _dates() -> PackedStringArray:
	if not _file.has_section(DAYS):
		return PackedStringArray()
	var dates := _file.get_section_keys(DAYS)
	dates.sort()
	return dates


func _day(date: String) -> Day:
	var saved: Array = _file.get_value(DAYS, date, [0, 0, 0, 0.0, 0.0])
	var day := Day.new()
	day.date = date
	day.perfects = saved[0]
	day.goods = saved[1]
	day.hits = saved[2]
	day.offset_sum = saved[3]
	day.offset_squares = saved[4]
	return day
