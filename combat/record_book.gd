class_name RecordBook
extends RefCounted
## 적마다 도전 횟수와 최고 기록을, 그리고 고른 캐릭터를 기기에 남긴다.

const SAVE_PATH := "user://records.cfg"
## 적의 이름과 겹치지 않는 칸.
const PLAYER := "플레이어"
const KEYS: Array[String] = ["tries", "wins", "best_progress", "best_perfect"]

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


## 지금까지의 기록. 도전한 적이 없으면 모두 0이다.
func look(id: StringName) -> Entry:
	var entry := Entry.new()
	for key: String in KEYS:
		entry.set(key, _file.get_value(id, key, entry.get(key)))
	return entry


## 몇 번째 적까지 도전할 수 있는지. 앞의 적을 이겼거나 이미 도전해 본 적 가운데 가장 뒤다.
func furthest(enemies: Array[EnemyData]) -> int:
	for i in range(enemies.size() - 1, 0, -1):
		if look(enemies[i].id).tries > 0 or look(enemies[i - 1].id).wins > 0:
			return i
	return 0


## 마지막으로 고른 캐릭터. 고른 적이 없으면 빈 이름이다.
func chosen_fighter() -> StringName:
	return _file.get_value(PLAYER, "fighter", &"")


func choose_fighter(id: StringName) -> void:
	_file.set_value(PLAYER, "fighter", id)
	if persist:
		_file.save(SAVE_PATH)


func submit(id: StringName, won: bool, progress: float, perfect_ratio: float) -> Entry:
	var entry := look(id)
	var old_progress := entry.best_progress
	var old_perfect := entry.best_perfect
	entry.tries += 1
	entry.wins += int(won)
	entry.best_progress = maxf(old_progress, progress)
	entry.best_perfect = maxf(old_perfect, perfect_ratio) if won else old_perfect
	entry.improved = entry.tries > 1 and (entry.best_progress > old_progress or entry.best_perfect > old_perfect)
	for key: String in KEYS:
		_file.set_value(id, key, entry.get(key))
	if persist:
		_file.save(SAVE_PATH)
	return entry
