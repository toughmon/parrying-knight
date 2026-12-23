class_name RecordBook
extends RefCounted
## 적마다 도전 횟수와 최고 기록을 기기에 남긴다. 재도전할수록 나아지는지 보는 데 쓴다.

const SAVE_PATH := "user://records.cfg"

## 테스트에서는 꺼서 실제 기록을 건드리지 않는다.
static var persist := true

class Entry:
	var tries := 0
	var wins := 0
	## 균형을 얼마나 무너뜨렸는지. 1이면 승리.
	var best_progress := 0.0
	## 이긴 판의 최고 Perfect 비율.
	var best_perfect := 0.0
	## 이번 판이 이전 최고 기록을 넘었는가. 첫 판은 견줄 기록이 없어 false다.
	var improved := false

var _file := ConfigFile.new()


func _init() -> void:
	if persist:
		_file.load(SAVE_PATH)


func submit(id: StringName, won: bool, progress: float, perfect_ratio: float) -> Entry:
	var entry := Entry.new()
	entry.tries = _file.get_value(id, "tries", 0) + 1
	entry.wins = _file.get_value(id, "wins", 0) + int(won)
	var old_progress: float = _file.get_value(id, "best_progress", 0.0)
	var old_perfect: float = _file.get_value(id, "best_perfect", 0.0)
	entry.best_progress = maxf(old_progress, progress)
	entry.best_perfect = maxf(old_perfect, perfect_ratio) if won else old_perfect
	entry.improved = entry.tries > 1 and (entry.best_progress > old_progress or entry.best_perfect > old_perfect)
	for key: String in ["tries", "wins", "best_progress", "best_perfect"]:
		_file.set_value(id, key, entry.get(key))
	if persist:
		_file.save(SAVE_PATH)
	return entry
