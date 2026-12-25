class_name RecordBook
extends RefCounted
## 적마다 도전 횟수와 최고 기록을, 그리고 고른 캐릭터와 합류한 캐릭터를 기기에 남긴다.
## 별은 적마다 세 개다. 이기면 하나, 한 번도 맞지 않고 이기면 하나, Perfect 70% 이상으로 이기면 하나.

const SAVE_PATH := "user://records.cfg"
## 적의 이름과 겹치지 않는 칸.
const PLAYER := "플레이어"
const KEYS: Array[String] = ["tries", "wins", "best_progress", "best_perfect", "flawless"]
const STARS := 3
## 별 하나를 주는 Perfect 비율(%). 화면에 보이는 반올림한 숫자로 견준다.
const STAR_PERFECT := 70

## 테스트에서는 꺼서 실제 기록을 건드리지 않는다.
static var persist := true

class Entry:
	var tries := 0
	var wins := 0
	## 균형을 얼마나 무너뜨렸는지. 1이면 승리.
	var best_progress := 0.0
	## 이긴 판의 최고 Perfect 비율.
	var best_perfect := 0.0
	## 한 번도 맞지 않고 이긴 적이 있는가.
	var flawless := false
	## 이번 판이 이전 최고 기록을 넘었는가. 첫 판은 견줄 기록이 없어 false다.
	var improved := false
	## 이번 판에 새로 딴 별.
	var fresh: Array[bool] = [false, false, false]

	## 승리, 무피격, Perfect 순서.
	func stars() -> Array[bool]:
		return [wins > 0, wins > 0 and flawless, wins > 0 and roundi(best_perfect * 100.0) >= STAR_PERFECT]


## 다음 캐릭터가 합류하기까지의 별.
class Goal:
	## 다음에 합류할 캐릭터. 모두 합류했으면 null이다.
	var fighter: FighterData
	## 앞 캐릭터가 합류한 뒤로 모아야 하는 별과 모은 별, 그중 이번 판에 딴 별.
	var need := 0
	var have := 0
	var fresh := 0
	## 지금까지 모은 별과, 모을 수 있는 별.
	var total := 0
	var most := 0

var _file := ConfigFile.new()


func _init() -> void:
	if persist:
		_file.load(SAVE_PATH)


## 지금까지의 기록. 도전한 적이 없으면 모두 0이다.
func look(id: StringName) -> Entry:
	var entry := Entry.new()
	for key: String in KEYS:
		entry.set(key, _file.get_value(id, key, entry.get(key)))
	# 무피격을 적지 않던 때의 기록이라도, 모두 Perfect로 막고 이겼으면 맞은 적이 없다.
	entry.flawless = entry.flawless or entry.best_perfect >= 1.0
	return entry


func total_stars(enemies: Array[EnemyData]) -> int:
	var total := 0
	for enemy in enemies:
		total += look(enemy.id).stars().count(true)
	return total


## 고를 수 있는 캐릭터인가. 한 번 합류했으면 필요한 별이 나중에 늘어도 다시 잠기지 않는다.
func is_open(fighter: FighterData, enemies: Array[EnemyData]) -> bool:
	return open_everyone or has_met(fighter) or fighter.stars <= total_stars(enemies)


## 별은 모였지만 아직 합류하는 장면을 보지 않은 캐릭터. 없으면 null.
func newcomer(fighters: Array[FighterData], enemies: Array[EnemyData]) -> FighterData:
	var total := total_stars(enemies)
	for fighter in fighters:
		if fighter.stars <= total and not has_met(fighter):
			return fighter
	return null


## gained는 이번 판에 새로 딴 별의 수. 그 별로 채워진 칸까지 보여 준다. fighters는 합류하는 순서여야 한다.
func goal(fighters: Array[FighterData], enemies: Array[EnemyData], gained := 0) -> Goal:
	var made := Goal.new()
	made.total = total_stars(enemies)
	made.most = enemies.size() * STARS
	var before := made.total - gained
	var base := 0
	for fighter in fighters:
		if fighter.stars > before and not has_met(fighter):
			made.fighter = fighter
			made.need = fighter.stars - base
			made.have = mini(made.total - base, made.need)
			made.fresh = made.have - (before - base)
			break
		base = mini(fighter.stars, before)
	return made


## 챕터의 마지막 적이 보스다.
static func is_boss(enemies: Array[EnemyData], index: int) -> bool:
	return index + 1 == enemies.size() or enemies[index + 1].chapter != enemies[index].chapter


## 되찾은 왕의 검 조각. 이긴 보스마다 하나다.
func shards(enemies: Array[EnemyData]) -> int:
	var count := 0
	for i in enemies.size():
		count += int(is_boss(enemies, i) and look(enemies[i].id).wins > 0)
	return mini(count, KingSword.SHARDS)


## 조각이 검에 붙는 장면까지 본 수.
var forged: int:
	get:
		return _file.get_value(PLAYER, "forged", 0)
	set(count):
		_write("forged", count)


func has_met(fighter: FighterData) -> bool:
	return fighter.stars == 0 or String(fighter.id) in _met()


func meet(fighter: FighterData) -> void:
	if not has_met(fighter):
		_write("met", _met() + PackedStringArray([fighter.id]))


func _met() -> PackedStringArray:
	return _file.get_value(PLAYER, "met", PackedStringArray())


## 개발용. 별과 상관없이 모든 캐릭터를 고를 수 있게 한다.
var open_everyone: bool:
	get:
		return _file.get_value(PLAYER, "open_everyone", false)
	set(on):
		_write("open_everyone", on)


func _write(key: String, value: Variant) -> void:
	_file.set_value(PLAYER, key, value)
	if persist:
		_file.save(SAVE_PATH)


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
	_write("fighter", id)


func submit(id: StringName, won: bool, progress: float, perfect_ratio: float, flawless := false) -> Entry:
	var entry := look(id)
	var old_stars := entry.stars()
	var old_progress := entry.best_progress
	var old_perfect := entry.best_perfect
	entry.tries += 1
	entry.wins += int(won)
	entry.best_progress = maxf(old_progress, progress)
	entry.best_perfect = maxf(old_perfect, perfect_ratio) if won else old_perfect
	entry.flawless = entry.flawless or (won and flawless)
	var stars := entry.stars()
	for i in stars.size():
		entry.fresh[i] = stars[i] and not old_stars[i]
	entry.improved = entry.tries > 1 and (entry.best_progress > old_progress or entry.best_perfect > old_perfect)
	for key: String in KEYS:
		_file.set_value(id, key, entry.get(key))
	if persist:
		_file.save(SAVE_PATH)
	return entry
