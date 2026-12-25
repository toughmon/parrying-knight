extends SceneTree
## 실행: godot --headless --path . -s res://tests/run_tests.gd
## 뒤에 "-- play", "-- stars", "-- curve", "-- fighters"를 붙이면 그 부분만 돌린다. 넷을 동시에 돌리면 빨리 끝난다.
## 실패가 있으면 종료 코드 1.

const R := ParryJudge.Result
const FRAME := 1.0 / 60.0

## 싸우는 순서대로 적은 챕터. 마지막 적이 보스다. 챕터를 추가하면 여기에 한 줄을 더한다.
## skill_ms는 그 챕터를 하는 사람의 탭 오차(표준편차)다. 80은 실제 기록(해골 8판 5승, 고블린 10판 4승, 망령 5판 0승)에 맞춘 값이다.
const CHAPTERS: Array[Dictionary] = [
	{skill_ms = 80.0, enemies = ["skeleton", "goblin", "wraith", "ogre"]},
	# 75는 챕터 1을 마치며 조금 늘었다고 가정한 값이다. boss_skill_ms는 보스를 재는 오차로, 실제 기록에 맞췄다
	# (오크 1판 1승, 리자드맨 3판 1승, 늑대인간 6판 2승, 라미아 9판 0승). 앞의 세 적은 아직 기록에 맞추지 않았다.
	{skill_ms = 75.0, boss_skill_ms = 90.0, enemies = ["orc", "lizardman", "werewolf", "lamia"]},
]
## 난이도 곡선의 목표. docs/GDD.md 6.1을 따른다.
const OPENER_RATE := 0.8
const BOSS_RATE_MIN := 0.25
const BOSS_RATE_MAX := 0.45
const MAX_DROP := 0.3
const RELIEF := 0.3
const MAX_LEAD_CHANGE_MS := 80.0
## 캐릭터는 강함이 아니라 싸우는 방식이 달라야 한다. 기사와의 승률 차이가 이보다 벌어지면 안 된다.
const MAX_FIGHTER_GAP := 0.12

var _failures := 0
var _checks := 0


func _initialize() -> void:
	TuningPanel.persist = false
	RecordBook.persist = false
	seed(1234)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var parts := {"play": _test_play, "stars": _test_growth, "curve": _test_curve, "fighters": _test_fighter_balance}
	var chosen := OS.get_cmdline_user_args()
	for part: String in parts:
		if chosen.is_empty() or part in chosen:
			parts[part].call()
	print("%d개 확인, 실패 %d개" % [_checks, _failures])
	quit(1 if _failures or _checks == 0 else 0)


## 판정, 화면, 진행. 빠르다.
func _test_play() -> void:
	_test_boundaries()
	_test_whiff_lock()
	_test_late_tap()
	_test_offset_correction()
	_test_main_menu()
	_test_menu_opponent()
	_test_chapter_stage()
	_test_fighter_poses()
	_test_fighter_rules()
	_test_reacts_on_tap()
	_test_hitstop_keeps_schedule()
	_test_full_round()
	_test_feet_on_ground()
	_test_cleave()
	_test_combo()
	_test_glints()
	_test_delay_keeps_windup()
	_test_feint()
	_test_offbeat()
	_test_counter()
	_test_combo_display()
	_test_boss_phases()
	_test_boss_finale()
	_test_boss_changes_look()
	_test_defeat_and_retry()
	_test_records()
	_test_saved_tuning()


## 별, 캐릭터가 합류하는 순서와 장면.
func _test_growth() -> void:
	_test_stars()
	_test_fighter_order()
	_test_locked_fighters()
	_test_fighter_choice()
	_test_arrival()
	_test_arrival_on_launch()
	_test_victory_card()
	_test_rank()
	_test_skill_days()
	_test_rank_up_notice()
	_test_forging()
	_test_records_screen()


func _test_curve() -> void:
	_test_masher_bot()
	_test_difficulty_curve()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("실패: ", what)


func _judge_at(offset: float) -> R:
	var judge := ParryJudge.new(CombatTuning.new())
	judge.add_contact(1000.0)
	judge.update(1000.0 + offset)
	return judge.tap(1000.0 + offset)


func _test_boundaries() -> void:
	var expected := {
		-131.0: R.WHIFF, -130.0: R.GOOD, -51.0: R.GOOD, -50.0: R.PERFECT, 0.0: R.PERFECT,
		50.0: R.PERFECT, 51.0: R.GOOD, 100.0: R.GOOD, 101.0: R.WHIFF,
	}
	for offset: float in expected:
		_check(_judge_at(offset) == expected[offset], "%+dms 판정이 %s가 아니라 %s" % [
			offset, R.find_key(expected[offset]), R.find_key(_judge_at(offset))])


func _test_whiff_lock() -> void:
	var judge := ParryJudge.new(CombatTuning.new())
	judge.add_contact(1000.0)
	_check(judge.tap(700.0) == R.WHIFF, "이른 탭은 헛침이어야 한다")
	_check(judge.tap(1000.0) == R.LOCKED, "경직 중에는 막을 수 없어야 한다")
	_check(judge.tap(1050.0) == R.PERFECT, "경직이 끝나면 바로 막을 수 있어야 한다")
	judge.add_contact(1300.0)
	_check(judge.tap(1300.0) == R.PERFECT, "성공 뒤에는 경직이 없어야 한다")


func _test_late_tap() -> void:
	var judge := ParryJudge.new(CombatTuning.new())
	var seen: Array = []
	judge.judged.connect(func(result: R, offset: float) -> void: seen.append([result, offset]))
	judge.add_contact(1000.0)
	judge.tap(1120.0)
	_check(seen.size() == 2 and seen[0][0] == R.HIT and seen[1] == [R.WHIFF, 120.0], "늦은 탭은 피격 후 120ms 늦음으로 알려야 한다")


func _test_offset_correction() -> void:
	var tuning := CombatTuning.new()
	tuning.input_offset_ms = 40.0
	var judge := ParryJudge.new(tuning)
	judge.add_contact(1000.0)
	judge.update(1115.0)
	_check(judge.tap(1090.0) == R.PERFECT, "40ms 보정 시 +90ms 탭은 Perfect여야 한다")


## 첫 탭으로 싸움을 시작한 전투.
func _new_battle(enemy_index := 0) -> Battle:
	var battle := _waiting_battle(enemy_index)
	battle.tap()
	return battle


## 게임을 막 켜서 메인 화면이 떠 있는 전투.
func _waiting_battle(enemy_index := 0) -> Battle:
	var battle: Battle = load("res://combat/battle.tscn").instantiate()
	battle.clock.manual = true
	battle.enemy_index = enemy_index
	root.add_child(battle)
	battle.set_process(false)
	return battle


## 이 공격만 쓰는 전투.
func _battle_with(pattern_path: String, enemy_index: int) -> Battle:
	var battle := _new_battle(enemy_index)
	battle.duel.enemy = battle.duel.enemy.duplicate()
	battle.duel.enemy.patterns = [load(pattern_path)] as Array[AttackPattern]
	return battle


func _advance_to(battle: Battle, target: float) -> void:
	while battle.clock.now_ms() + FRAME * 1000.0 < target:
		battle._process(FRAME)
	battle.clock.advance(target - battle.clock.now_ms())


func _wait_attack(battle: Battle) -> void:
	while not battle.duel.attacking:
		battle._process(FRAME)


## 다음 접점 기준 offset에 맞춰 진행한 뒤 탭한다.
func _advance_and_tap(battle: Battle, offset: float) -> void:
	_wait_attack(battle)
	_advance_to(battle, battle.duel.runner.contacts[battle.duel._open_hits[0]] + offset)
	battle.tap()


func _touch(battle: Battle, at: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = at
	battle._input(touch)


func _test_main_menu() -> void:
	var battle := _waiting_battle()
	_check(battle._menu.visible and not battle._hud.visible, "게임을 켜면 메인 화면만 보여야 한다")
	_touch(battle, Vector2(540, 1000))
	_advance_to(battle, 20000.0)
	_check(battle.phase == Battle.Phase.MENU and battle.stats.rounds == 0, "빈 곳을 스쳐도, 오래 두어도 싸움이 시작되면 안 된다")
	_check(battle._enemy.scale.x < 0.8 and battle._knight.position.y > 0.0, "메인 화면에서는 적이 멀리 서 있어야 한다")
	battle._menu.start_pressed.emit()
	_check(battle.phase == Battle.Phase.FIGHT and battle._hud.visible and battle.stats.whiffs == 0, "시작을 누르면 헛침 없이 전투로 넘어가야 한다")
	_wait_attack(battle)
	_check(battle.duel.runner.begin_ms >= 20000.0 + Duel.FIRST_ATTACK_DELAY_MS, "시작하자마자 공격하지 않고 숨을 돌릴 틈을 줘야 한다")
	_check(battle._enemy.transform == Transform2D.IDENTITY and battle._knight.position == Vector2.ZERO, "첫 공격 전에 적이 제자리까지 걸어 나와야 한다")
	_touch(battle, battle._hud._menu.get_global_rect().get_center())
	_check(battle.stats.whiffs == 0, "메인 버튼을 누른 것이 헛침이 되면 안 된다")
	battle._hud.menu_pressed.emit()
	_check(battle.phase == Battle.Phase.MENU and battle.enemy_index == 0 and battle.records.look(&"skeleton").tries == 0, "싸우다 나가면 기록 없이 메인 화면으로 돌아가야 한다")
	_advance_to(battle, 40000.0)
	_check(battle.phase == Battle.Phase.MENU and battle.stats.hits == 0, "나온 뒤에는 하던 싸움이 이어지면 안 된다")
	_check(not battle._go_back(), "메인 화면에서 뒤로 가면 게임을 끝내야 한다")
	battle.tap()
	_check(battle._go_back() and battle.phase == Battle.Phase.MENU, "전투에서 뒤로 가면 메인 화면이 나와야 한다")
	battle._panel.enemy_chosen.emit(2)
	_check(battle.phase == Battle.Phase.FIGHT and battle.enemy_index == 2, "메인 화면에서도 조절 패널에서 고른 적과 바로 싸울 수 있어야 한다")
	battle.free()


## 메인 화면은 도전할 수 있는 가장 뒤의 적에서 시작하고, 아직 만나지 못한 적은 고를 수 없다.
func _test_menu_opponent() -> void:
	var battle := _waiting_battle(-1)
	_check(battle.enemy_index == 0 and not battle._menu._previous.visible and not battle._menu._next.visible, "처음에는 첫 적만 고를 수 있어야 한다")
	battle.browse(1)
	_check(battle.enemy_index == 0, "이기지 못한 적의 다음으로 넘어가면 안 된다")
	battle.records.submit(&"skeleton", true, 1.0, 0.5)
	battle.open_menu()
	_check(battle._stage._lit == 1.0 and battle._menu._next.visible, "이긴 적 뒤에는 봉화가 켜져 있고 다음 적을 고를 수 있어야 한다")
	battle.browse(1)
	_check(battle.enemy_index == 1 and battle._enemy._data == battle.enemies[1] and battle._stage._lit == 0.0, "고른 적이 화면에 서 있어야 한다")
	battle.browse(1)
	_check(battle.enemy_index == 1, "도전한 적 없는 적의 다음으로 넘어가면 안 된다")
	battle.records.submit(&"ogre", false, 0.3, 0.5)
	_check(battle.records.furthest(battle.enemies) == 3, "조절 패널로 먼저 도전한 적도 고를 수 있어야 한다")
	battle.free()


## 무대는 적의 챕터를 따라 바뀐다.
func _test_chapter_stage() -> void:
	var battle := _waiting_battle(3)
	for index in battle.enemies.size():
		var chapter := battle.enemies[index].chapter
		_check(chapter != null and chapter.dark.get_size() == chapter.lit.get_size(), "적마다 챕터가 있고 두 배경의 크기가 같아야 한다")
		battle._panel.enemy_chosen.emit(index)
		_check(battle._stage._gate.texture == chapter.dark, "싸움이 시작되면 그 챕터의 배경이어야 한다")
	for i in CHAPTERS.size():
		var stages := _chapter_enemies(CHAPTERS[i]).map(func(enemy: EnemyData) -> ChapterData: return enemy.chapter)
		_check(stages.count(stages[0]) == stages.size() and stages[0].title == "챕터 %d" % (i + 1), "같은 챕터의 적은 같은 무대에 서야 한다")
	battle.free()


## 앞에서부터 stars개의 별을 딴 기록. 적마다 승리, 무피격, Perfect 순서로 채운다.
func _records_with(stars: int, met := true) -> RecordBook:
	var book := RecordBook.new()
	for enemy in _enemies():
		var here := mini(stars, RecordBook.STARS)
		if here > 0:
			book.submit(enemy.id, true, 1.0, 0.9 if here > 2 else 0.5, here > 1)
		stars -= here
	for id: String in ["warden", "rogue", "valkyrie", "crimson"]:
		var fighter: FighterData = load("res://data/%s.tres" % id)
		if met and fighter.stars <= book.total_stars(_enemies()):
			book.meet(fighter)
	if met:
		book.forged = book.shards(_enemies())
	return book


## 이 기록으로 켠 게임.
func _battle_from(records: RecordBook, enemy_index := -1) -> Battle:
	var battle: Battle = load("res://combat/battle.tscn").instantiate()
	battle.clock.manual = true
	battle.records = records
	battle.enemy_index = enemy_index
	root.add_child(battle)
	battle.set_process(false)
	return battle


func _run_for(battle: Battle, seconds: float) -> void:
	for i in ceili(seconds / FRAME):
		battle._process(FRAME)


## 맞지 않고 모두 Perfect로 이긴 뒤 결과 화면까지 간다.
func _win(battle: Battle) -> void:
	while battle.phase == Battle.Phase.FIGHT:
		_advance_and_tap(battle, 0.0)
	_run_for(battle, 0.7)
	battle.tap()
	_run_for(battle, 3.0)


func _test_stars() -> void:
	var book := RecordBook.new()
	_check(book.submit(&"skeleton", false, 0.9, 1.0, true).stars() == [false, false, false], "지면 별을 주지 않아야 한다")
	var first := book.submit(&"skeleton", true, 1.0, 0.5, false)
	_check(first.stars() == [true, false, false] and first.fresh == [true, false, false], "이기면 별 하나를 줘야 한다")
	var clean := book.submit(&"skeleton", true, 1.0, 0.5, true)
	_check(clean.stars() == [true, true, false] and clean.fresh == [false, true, false], "맞지 않고 이기면 별을 하나 더 주고, 이미 딴 별은 다시 주지 않아야 한다")
	var sharp := book.submit(&"skeleton", true, 1.0, 0.7, false)
	_check(sharp.stars() == [true, true, true] and sharp.fresh == [false, false, true], "Perfect 70%면 별을 주고, 한 번 딴 별은 사라지지 않아야 한다")
	_check(book.submit(&"goblin", true, 1.0, 0.694, true).stars() == [true, true, false], "화면에 69%로 보이면 별을 주지 않아야 한다")
	_check(book.submit(&"goblin", true, 1.0, 0.695, true).stars() == [true, true, true], "화면에 70%로 보이면 별을 줘야 한다")
	_check(book.total_stars(_enemies()) == 6, "적마다 딴 별을 모두 더해야 한다")
	# 별이 없던 때의 기록에는 무피격이 적혀 있지 않다.
	var old := RecordBook.new()
	old._file.set_value("goblin", "wins", 4)
	old._file.set_value("goblin", "best_perfect", 1.0)
	old._file.set_value("ogre", "wins", 1)
	old._file.set_value("ogre", "best_perfect", 0.53)
	_check(old.look(&"goblin").stars() == [true, true, true] and old.look(&"ogre").stars() == [true, false, false], "옛 기록도 별로 인정해야 한다")


## 이기기만 해도 챕터마다 한 명씩 합류한다. 챕터의 적은 넷이고 별은 넷마다 한 명이다.
func _test_fighter_order() -> void:
	var battle := _waiting_battle()
	var needs := battle.fighters.map(func(fighter: FighterData) -> int: return fighter.stars)
	_check(needs == [0, 4, 8, 12, 16], "기사로 시작해 별 넷마다 한 명씩, 합류하는 순서로 놓여야 한다: %s" % [needs])
	_check(needs[-1] <= battle.enemies.size() * RecordBook.STARS, "지금 있는 적만으로 모두 만날 수 있어야 한다")
	var won := RecordBook.new()
	for index in battle.enemies.size():
		won.submit(battle.enemies[index].id, true, 1.0, 0.3)
		var open := battle.fighters.filter(func(fighter: FighterData) -> bool: return won.is_open(fighter, battle.enemies)).size()
		_check(open == 1 + (index + 1) / 4, "이기기만 해도 챕터를 마칠 때 한 명이 합류해야 한다: %d번째 적 뒤에 %d명" % [index + 1, open])
	var goal := won.goal(battle.fighters, battle.enemies, 1)
	_check(goal.fighter.id == &"rogue" and [goal.have, goal.need, goal.fresh] == [4, 4, 1], "막 채운 칸은 꽉 찬 채로 보여야 한다")
	goal = _records_with(7).goal(battle.fighters, battle.enemies)
	_check(goal.fighter.id == &"rogue" and [goal.have, goal.need, goal.fresh, goal.total] == [3, 4, 0, 7], "앞 캐릭터 뒤로 모은 별만 세야 한다")
	_check(_records_with(16).goal(battle.fighters, battle.enemies).fighter == null, "모두 합류하면 다음 목표가 없어야 한다")
	# 나중에 필요한 별을 늘려도 이미 만난 캐릭터는 그대로다.
	var book := _records_with(4)
	var warden: FighterData = battle.fighters[1].duplicate()
	warden.stars = 10
	_check(book.is_open(warden, battle.enemies) and not RecordBook.new().is_open(warden, battle.enemies), "한 번 합류한 캐릭터는 다시 잠기면 안 된다")
	battle.free()


func _test_locked_fighters() -> void:
	var battle := _battle_from(_records_with(6))
	var menu := battle._menu
	_check(battle.fighter_index == 0 and menu._total.text == "6", "모은 별을 보여 줘야 한다")
	battle.browse_fighter(1)
	_check(battle._fighter_open and battle.records.chosen_fighter() == &"warden", "합류한 캐릭터는 고를 수 있어야 한다")
	battle.browse_fighter(1)
	battle._process(FRAME)
	_check(menu._fighter.text == "도적" and menu._start.disabled and menu._start.text == "별 6 / 8" and "2개" in menu._style.text, "다음에 합류할 캐릭터는 이름과 남은 별을 보여 줘야 한다")
	_check(battle._knight.sheet == battle.fighters[2].sheet and battle._knight._body.self_modulate.get_luminance() < 0.05, "잠긴 캐릭터는 윤곽만 보여야 한다")
	battle.tap()
	_check(battle.phase == Battle.Phase.MENU and battle.stats.rounds == 0, "잠긴 캐릭터로는 시작할 수 없어야 한다")
	battle.browse_fighter(1)
	_check(menu._fighter.text == "???" and menu._start.disabled, "그 뒤의 캐릭터는 이름을 숨겨야 한다")
	_check(battle.records.chosen_fighter() == &"warden", "넘겨 본 잠긴 캐릭터를 고른 것으로 남기면 안 된다")
	battle._panel.enemy_chosen.emit(1)
	_check(battle.phase == Battle.Phase.FIGHT and battle.duel.fighter.id == &"warden" and battle._knight.sheet == battle.fighters[1].sheet, "조절 패널로 시작해도 잠긴 캐릭터로 싸우면 안 된다")
	battle.open_menu()
	battle.browse_fighter(1)
	battle._panel.open()
	battle._panel._everyone.pressed.emit()
	battle._panel.close()
	_check(battle._fighter_open and not menu._start.disabled and menu._fighter.text == "도적", "조절 패널에서 모든 캐릭터를 열 수 있어야 한다")
	battle.browse_fighter(0)
	battle._panel._everyone.pressed.emit()
	var again := _battle_from(battle.records)
	_check(battle.records.chosen_fighter() == &"rogue" and again.fighter_index == 0, "고른 캐릭터가 잠겨 있으면 기사로 돌아가야 한다")
	again.free()
	battle.free()


## 별이 차면 결과 화면 다음에 새 동료를 만난다.
func _test_arrival() -> void:
	var battle := _battle_from(_records_with(3), 1)
	battle.tap()
	_win(battle)
	_check(battle.phase == Battle.Phase.CLEAR and battle._hud._card.visible and battle._hud._prompt.text == "탭하여 계속", "이기면 결과 화면이 먼저 나와야 한다")
	battle.tap()
	_check(battle.phase == Battle.Phase.ARRIVAL and battle._arrival.visible and battle._arrival.fighter.id == &"warden", "별 넷을 채우면 파수꾼이 와야 한다")
	_check(not battle._hud.visible and not battle._knight.visible and battle._stage._lit == 1.0, "켜진 봉화 앞에 새 동료만 보여야 한다")
	_run_for(battle, 0.5)
	_check(not battle._arrival.is_revealed() and not battle._arrival._try.visible and not battle.records.has_met(battle.fighters[1]), "처음에는 윤곽만 다가와야 한다")
	_touch(battle, Vector2(540, 1000))
	_check(battle._arrival.is_revealed() and battle._arrival._name.text == "파수꾼" and battle.records.has_met(battle.fighters[1]), "탭하면 바로 모습이 드러나야 한다")
	battle._arrival._try.pressed.emit()
	_check(battle.phase == Battle.Phase.ARRIVAL, "장면을 넘기던 연타가 버튼으로 새면 안 된다")
	_run_for(battle, 0.6)
	_touch(battle, Vector2(540, 1000))
	_check(battle.phase == Battle.Phase.ARRIVAL, "모습이 드러난 뒤에는 버튼으로만 넘어가야 한다")
	battle._arrival._try.pressed.emit()
	_check(battle.phase == Battle.Phase.FIGHT and battle.enemy_index == 1 and battle.duel.fighter.id == &"warden", "바로 써 보기는 방금 이긴 적과 새 캐릭터로 싸워야 한다")
	_check(battle._knight.visible and battle._enemy.visible and battle._hud.visible and not battle._arrival.visible and battle.records.chosen_fighter() == &"warden", "싸움이 시작되면 장면이 걷혀야 한다")
	_win(battle)
	battle.tap()
	_check(battle.phase == Battle.Phase.FIGHT and battle.enemy_index == 2, "이미 만난 동료는 다시 나오지 않고 다음 적으로 가야 한다")
	battle.free()

	battle = _battle_from(_records_with(3), 1)
	battle.tap()
	_win(battle)
	battle.tap()
	_run_for(battle, 2.6)
	_check(battle._arrival.is_revealed(), "그냥 두어도 2.5초 안에 모습이 드러나야 한다")
	battle._arrival._later.pressed.emit()
	_check(battle.phase == Battle.Phase.FIGHT and battle.enemy_index == 2 and battle.duel.fighter.id == &"knight", "다음에를 누르면 쓰던 캐릭터로 다음 적과 싸워야 한다")
	battle.free()

	# 결과 화면에서 메인으로 나가도 동료를 놓치지 않는다.
	battle = _battle_from(_records_with(3), 1)
	battle.tap()
	_win(battle)
	battle.open_menu()
	_check(battle.phase == Battle.Phase.ARRIVAL, "메인으로 나가도 새 동료를 먼저 만나야 한다")
	_check(battle._go_back() and battle._arrival.is_revealed() and battle.phase == Battle.Phase.ARRIVAL, "뒤로 가기는 먼저 모습을 드러내야 한다")
	_check(battle._go_back() and battle.phase == Battle.Phase.MENU and battle._menu.visible and battle._knight.visible and battle._enemy.visible, "한 번 더 뒤로 가면 메인 화면이어야 한다")
	battle.free()


## 별이 없던 때부터 하던 사람은 켜자마자 한 명씩 만난다.
func _test_arrival_on_launch() -> void:
	var battle := _battle_from(_records_with(9, false))
	for id: StringName in [&"warden", &"rogue"]:
		_check(battle.phase == Battle.Phase.ARRIVAL and battle._arrival.fighter.id == id and not battle._menu.visible, "켜면 %s를 만나야 한다" % id)
		_run_for(battle, 2.6)
		battle._arrival._later.pressed.emit()
	_check(battle.phase == Battle.Phase.MENU and battle._menu.visible and battle.fighter_index == 0 and battle.enemy_index == 3, "다 만나면 메인 화면이어야 한다")
	battle.free()
	battle = _battle_from(_records_with(9, false))
	_run_for(battle, 2.6)
	battle._arrival._try.pressed.emit()
	_check(battle.phase == Battle.Phase.FIGHT and battle.enemy_index == 2 and battle.duel.fighter.id == &"warden", "켜자마자 써 보면 마지막으로 이긴 적과 싸워야 한다")
	battle.free()


func _test_victory_card() -> void:
	for pair: Array in [["해골 병사", "해골 병사를"], ["고블린 쌍검꾼", "고블린 쌍검꾼을"], ["늑대인간", "늑대인간을"], ["라미아", "라미아를"]]:
		_check(Korean.with_object(pair[0]) == pair[1], "조사가 받침에 맞아야 한다: %s" % pair[1])
	var battle := _battle_from(_records_with(0), 0)
	battle.tap()
	_win(battle)
	var card := battle._hud._card
	_check(card._title.text == "해골 병사를 쓰러뜨렸다" and card._owned == [true, true, true] and card._fresh == [true, true, true], "딴 별이 결과 화면에 보여야 한다")
	card._count_goal()
	_check(card._goal_count.text == "0 / 4" and card._goal.fresh == 3, "별이 박히기 전에는 숫자가 앞서 나가면 안 된다")
	var lit := [0]
	card.star_lit.connect(func(_order: int) -> void: lit[0] += 1)
	for i in 120:
		card._process(FRAME)
	_check(card._goal_count.text == "3 / 4", "다음 동료까지 모은 별이 보여야 한다")
	_check(lit[0] == 3, "새 별마다 한 번씩 소리가 나야 한다: %d" % lit[0])
	battle.tap()
	_check(battle.phase == Battle.Phase.FIGHT and battle.enemy_index == 1, "별이 모자라면 바로 다음 적으로 가야 한다")
	while battle.phase == Battle.Phase.FIGHT:
		battle._process(FRAME)
	_check(battle._hud._result.text.ends_with("파수꾼까지 별 1개") and not card.visible, "지면 다음 동료까지 남은 별을 알려 줘야 한다")
	battle.free()


## 공격을 차례로 적은 marks로 한 판의 기록을 만든다. 막은 공격은 모두 offset만큼 어긋났다.
func _stats_of(marks: String, offset := 10.0) -> BattleStats:
	var stats := BattleStats.new()
	stats.next_round()
	stats.marks = marks
	stats.perfects = marks.count("P")
	stats.goods = marks.count("G")
	stats.hits = marks.count("H")
	for i in stats.perfects + stats.goods:
		stats.add_offset(offset)
	return stats


func _test_rank() -> void:
	var skill := SkillLog.new()
	_check(not skill.submit(_stats_of("P".repeat(19))) and skill.rank() == SkillLog.UNRANKED, "공격 20번 전에는 등급을 매기지 않아야 한다")
	_check(skill.submit(_stats_of("P")) and skill.rank() == 4, "모두 Perfect면 검성이어야 한다")
	_check(not skill.submit(_stats_of("H".repeat(100))) and skill.rank() == 0 and skill.best_rank() == 4, "실력이 떨어져도 최고 등급은 남아야 한다")
	_check(skill.counted() == SkillLog.RECENT and skill.percent() == 0, "최근 100번만 세야 한다")
	for pair: Array in [[39, 0], [40, 1], [54, 1], [55, 2], [69, 2], [70, 3], [84, 3], [85, 4], [100, 4]]:
		_check(SkillLog.rank_of(pair[0]) == pair[1], "Perfect %d%%의 등급이 틀렸다" % pair[0])
	var fighters := SkillLog.RANKS.map(func(rank: Dictionary) -> String: return rank.title)
	_check(not "기사" in fighters, "등급의 이름이 캐릭터의 이름과 겹치면 안 된다")


func _test_skill_days() -> void:
	var skill := SkillLog.new()
	skill.submit(_stats_of("PPGH", 20.0), "2026-12-24")
	skill.submit(_stats_of("PG", -40.0), "2026-12-25")
	skill.submit(_stats_of("PP", -40.0), "2026-12-25")
	var days := skill.days(14)
	_check(days.size() == 2 and days[0].date == "2026-12-24" and days[1].attacks() == 4, "하루의 기록은 하나로 모여야 한다")
	_check(days[0].percent() == 50 and days[1].percent() == 75 and days[0].mean_offset_ms() == 20.0 and days[1].mean_offset_ms() == -40.0, "날마다 Perfect 비율과 평균 오차를 따로 재야 한다")
	_check(days[0].offset_squares == 1200.0, "오차가 얼마나 퍼졌는지도 구할 수 있어야 한다")
	for i in 70:
		skill.submit(_stats_of("P"), "2027-%02d-%02d" % [1 + i / 28, 1 + i % 28])
	_check(skill.days(1000).size() == SkillLog.KEEP_DAYS and skill.days(14).size() == 14 and skill.days(1)[0].date == "2027-03-14", "오래된 날부터 지우고 최근 날을 보여 줘야 한다")
	var battle := _new_battle()
	_advance_and_tap(battle, 0.0)
	_advance_and_tap(battle, 80.0)
	_check(battle.stats.marks == "PG" and battle.stats.round_offsets_ms.size() == 2, "막은 순서대로 남아야 한다: %s" % battle.stats.marks)
	battle.open_menu()
	_check(battle.skill.counted() == 0, "싸우다 나온 판은 세지 않아야 한다")
	battle.free()


func _test_rank_up_notice() -> void:
	var battle := _battle_from(_records_with(0), 1)
	battle.skill.submit(_stats_of("P".repeat(19)))
	battle.tap()
	_win(battle)
	_check("검성" in battle._hud._card._improved.text and battle._hud._card._improved.visible, "등급이 오르면 결과 화면에서 알려 줘야 한다")
	battle.tap()
	while battle.phase == Battle.Phase.FIGHT:
		battle._process(FRAME)
	_check("실력 등급 %s · 최근 Perfect %d%%" % [SkillLog.title_of(battle.skill.rank()), battle.skill.percent()] in battle._hud._result.text, "져도 지금 등급을 보여 줘야 한다: %s" % battle._hud._result.text)
	battle.free()


func _test_forging() -> void:
	var battle := _battle_from(_records_with(0), 3)
	battle.tap()
	_win(battle)
	_check(battle.phase == Battle.Phase.CLEAR and battle._hud._prompt.text == "탭하여 계속" and battle.records.shards(battle.enemies) == 1, "보스를 이기면 검 조각을 하나 얻어야 한다")
	battle.tap()
	_check(battle.phase == Battle.Phase.FORGING and battle._forging.visible and battle.records.forged == 0 and not battle._hud.visible, "결과 화면 다음에 조각이 붙는 장면이 나와야 한다")
	_run_for(battle, 0.4)
	_touch(battle, Vector2(540, 1000))
	_check(battle._forging.is_joined() and battle.records.forged == 1, "탭하면 바로 붙어야 한다")
	_touch(battle, Vector2(540, 1000))
	_check(battle.phase == Battle.Phase.FORGING, "연타로 장면이 넘어가면 안 된다")
	_run_for(battle, 0.6)
	_touch(battle, Vector2(540, 1000))
	_check(battle.phase == Battle.Phase.FIGHT and battle.enemy_index == 4 and not battle._forging.visible and battle._knight.visible, "한 번 더 탭하면 다음 적으로 가야 한다")
	battle.open_menu()
	_check(battle.phase == Battle.Phase.MENU and battle._menu._shards == 1, "이미 본 조각은 다시 나오지 않고, 메인 화면의 검이 길어져야 한다")
	battle.free()
	# 조각이 없던 때에 두 보스를 이미 이긴 사람은 하나씩 본 다음, 새 동료를 만난다.
	var old := _records_with(0)
	for enemy in _enemies():
		old.submit(enemy.id, true, 1.0, 0.3)
	battle = _battle_from(old)
	for count: int in [1, 2]:
		_check(battle.phase == Battle.Phase.FORGING and battle._forging._shards == count, "켜면 %d번째 조각이 붙어야 한다" % count)
		_check(battle._go_back() and battle._forging.is_joined(), "뒤로 가기는 먼저 조각을 붙여야 한다")
		_run_for(battle, 0.6)
		battle.tap()
	_check(battle.phase == Battle.Phase.ARRIVAL, "검 조각 다음에 새 동료를 만나야 한다")
	battle.free()
	_check(KingSword.TOPS.size() == KingSword.SHARDS + 1 and KingSword.TEXTURE.get_size() == KingSword.CELL * Vector2(KingSword.SHARDS + 1, 1), "검 그림의 칸이 맞아야 한다")


func _test_records_screen() -> void:
	var battle := _battle_from(_records_with(7))
	var screen := battle._records_screen
	battle._menu.records_pressed.emit()
	_check(screen.visible and screen._rank.text == "-" and "20번 더" in screen._rank_detail.text and battle._records_screen._chart._days.is_empty(), "기록이 없어도 열려야 한다")
	battle.tap()
	battle._input(_key(KEY_SPACE))
	_check(battle._go_back() and not screen.visible, "뒤로 가면 닫혀야 한다")
	battle.open_menu()
	battle.skill.submit(_stats_of("P".repeat(47) + "G".repeat(40) + "H".repeat(13), 12.0), "2026-12-24")
	battle.skill.submit(_stats_of("PPPGH", -8.0), "2026-12-25")
	battle.records.submit(&"ogre", true, 1.0, 0.5)
	battle._menu.records_pressed.emit()
	battle._input(_key(KEY_SPACE))
	_check(battle.phase == Battle.Phase.MENU, "기록을 보는 동안 싸움이 시작되면 안 된다")
	_check(screen._rank.text == "검사" and "%d%%" % battle.skill.percent() in screen._rank_detail.text and "숙련까지" in screen._rank_next.text, "등급과 다음 등급까지 남은 비율을 보여 줘야 한다")
	_check(screen._shards == 1 and screen._shard_count.text == "조각 1 / 5", "검 조각을 보여 줘야 한다")
	_check(screen._stars_title.text == "별 8 / 24" and screen._chapters.get_child_count() == 2, "챕터마다 별을 보여 줘야 한다")
	_check("12월 25일" in screen._chart._detail.text and "8ms 빠름" in screen._chart._detail.text, "처음에는 가장 최근 날을 보여 줘야 한다: %s" % screen._chart._detail.text)
	screen._chart.choose(0)
	_check("12월 24일" in screen._chart._detail.text and "공격 100번" in screen._chart._detail.text, "고른 날의 기록을 보여 줘야 한다")
	battle.free()


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


## 고른 캐릭터는 다시 켜도 그대로다.
func _test_fighter_choice() -> void:
	var battle := _battle_from(_records_with(16), 0)
	var count := battle.fighters.size()
	_check(count == 5 and battle.fighters[0].id == &"knight", "기사와 동료 넷이 있어야 한다")
	_check(battle._knight.sheet == battle.fighters[0].sheet, "처음에는 기사여야 한다")
	battle.browse_fighter(-1)
	_check(battle.fighter_index == count - 1 and battle._knight.sheet == battle.fighters[-1].sheet, "앞으로 넘기면 마지막 캐릭터로 이어져야 한다")
	_check(battle._menu._fighter.text == battle.fighters[-1].display_name and battle._menu._style.text == battle.fighters[-1].style, "이름과 싸우는 방식이 보여야 한다")
	battle.browse_fighter(1)
	battle._menu._fighter_next.pressed.emit()
	_check(battle.fighter_index == 1, "화살표로 다음 캐릭터를 골라야 한다")
	var again: Battle = load("res://combat/battle.tscn").instantiate()
	again.records = battle.records
	root.add_child(again)
	_check(again.fighter_index == 1 and again._knight.sheet == battle.fighters[1].sheet, "다시 켜도 고른 캐릭터여야 한다")
	_check(again.enemy_index == again.records.furthest(again.enemies), "캐릭터를 골라도 도전할 수 있는 적은 그대로여야 한다")
	again.free()
	battle.tap()
	_check(battle.duel.fighter == battle.fighters[1] and battle._hud._counter_every == battle.fighters[1].counter_every, "고른 캐릭터의 규칙으로 싸워야 한다")
	battle.browse_fighter(1)
	_check(battle.fighter_index == 1, "싸우는 동안에는 바꿀 수 없어야 한다")
	battle.free()


## 누구를 골라도 탭한 프레임에 무기가 접점에 있고, 자세 하나에 옆 자세가 섞여 나오지 않아야 한다.
func _test_fighter_poses() -> void:
	for index in 5:
		var battle := _waiting_battle()
		battle.records.open_everyone = true
		battle.fighter_index = index
		battle._show_fighter()
		battle.tap()
		var fighter := battle.fighters[index]
		for offset: float in [-120.0, 0.0, 90.0]:
			_advance_and_tap(battle, offset)
			battle._process(0.0)
			_check(battle._knight._view.frame == fighter.sheet.contact_frame, "%s: 탭한 프레임에 막는 자세여야 한다" % fighter.display_name)
			_check(battle._knight._place(battle._knight._view, fighter.sheet.contact).length() < 0.5, "%s: 탭한 프레임에 무기가 접점에 있어야 한다" % fighter.display_name)
		var regions := fighter.sheet.regions
		_check(regions.size() == 6 and fighter.sheet.feet.size() == 6 and fighter.sheet.blades.size() == 6, "%s: 자세가 여섯 개여야 한다" % fighter.display_name)
		_check(regions[fighter.sheet.contact_frame].has_point(fighter.sheet.contact), "%s: 접점이 막는 자세 안에 있어야 한다" % fighter.display_name)
		for i in regions.size():
			for other in range(i + 1, regions.size()):
				_check(not regions[i].intersects(regions[other]), "%s: 자세 %d과 %d의 영역이 겹친다" % [fighter.display_name, i, other])
		battle.free()


func _duel_as(id: String) -> Duel:
	var duel := Duel.new(load("res://data/ogre.tres"), _bot_tuning, BattleStats.new(), 0.0, load("res://data/%s.tres" % id))
	duel.posture = 100.0
	return duel


## 균형을 깎은 양과 쌓인 공명, 반격한 횟수를 돌려준다.
func _strike_as(id: String, results: Array) -> Array:
	var duel := _duel_as(id)
	var counters := [0]
	duel.judged.connect(func(verdict: Duel.Verdict) -> void: counters[0] += int(verdict.counter))
	for result: R in results:
		duel._open_hits = [0, 1] as Array[int]
		duel._on_judged(result, 0.0)
	return [100.0 - duel.posture, duel.resonance, counters[0]]


func _test_fighter_rules() -> void:
	var p := R.PERFECT
	var g := R.GOOD
	var expected := [
		["knight", [p, p, p, p, p], [21.0, 5, 1]], ["knight", [p, p, g, p], [10.0, 1, 0]],
		["crimson", [p, p, p], [15.0, 3, 1]], ["crimson", [p, p, g, p], [9.0, 1, 0]],
		["rogue", [p, p, p, p], [16.0, 4, 2]], ["rogue", [p, g, p], [5.0, 1, 0]],
		["warden", [g, g, p, g, g], [11.0, 5, 1]], ["warden", [g, g, R.HIT, g], [3.0, 1, 0]],
		["valkyrie", [p, p, p, p, p], [18.0, 5, 1]], ["valkyrie", [g, p, g], [6.0, 0, 0]],
	]
	for row: Array in expected:
		var got := _strike_as(row[0], row[1])
		_check(got == row[2], "%s %s: [깎은 균형, 공명, 반격]이 %s여야 하는데 %s" % [row[0], row[1], row[2], got])
	var defaults := FighterData.new()
	var knight: FighterData = load("res://data/knight.tres")
	for key: StringName in FighterData.LABELS:
		_check(knight.get(key) == defaults.get(key), "기사의 규칙이 기본값이어야 한다: %s" % key)


func _test_reacts_on_tap() -> void:
	# 모든 적의 모든 타격에서, 일찍 눌러도 칼날이 정확히 접점에 와야 한다.
	for index in _enemies().size():
		for pattern in _all_patterns(_enemies()[index]):
			var battle := _battle_with(pattern.resource_path, index)
			for i in pattern.kinds.count(AttackPattern.Kind.STRIKE):
				_advance_and_tap(battle, -120.0)
				battle._process(0.0)
				var enemy := battle._enemy
				_check(enemy._view.frame == PoseSheet.Frame.STRIKE, "%s: 탭한 프레임에 베기 자세여야 한다" % pattern.resource_path)
				_check(enemy._place(enemy._view, enemy.sheet.contact).length() < 0.5, "%s: 탭한 프레임에 칼날이 접점에 있어야 한다" % pattern.resource_path)
				_check(battle._knight._place(battle._knight._view, battle._knight.sheet.contact).length() < 0.5, "기사의 칼도 접점에 있어야 한다")
				_check(battle._feedback._sparks._sparks.size() >= battle.good.spark_count, "같은 프레임에 불꽃이 나와야 한다")
				_check(battle._feedback._light.energy > 0.0, "같은 프레임에 빛이 켜져야 한다")
			_check(battle.stats.goods == pattern.kinds.count(AttackPattern.Kind.STRIKE), "-120ms는 Good이어야 한다")
			battle.free()


func _test_hitstop_keeps_schedule() -> void:
	var next: Array[float] = []
	for hitstop: float in [0.0, 300.0]:
		seed(5)
		var battle := _new_battle()
		var original := battle.perfect.hitstop_ms
		battle.perfect.hitstop_ms = hitstop
		_advance_and_tap(battle, 0.0)
		next.append(battle.duel.next_attack_ms - battle.duel.runner.last_contact_ms())
		battle.perfect.hitstop_ms = original
		battle.free()
	_check(is_equal_approx(next[0], next[1]), "화면 정지 길이가 다음 공격 시각을 바꾸면 안 된다: %s" % [next])


func _test_full_round() -> void:
	var battle := _new_battle()
	var joined: Array[StringName] = []
	_check(battle.enemies == _enemies(), "CHAPTERS에 적힌 적과 게임에 나오는 적이 같아야 한다")
	for index in battle.enemies.size():
		_check(battle.duel.enemy == battle.enemies[index], "%d번째 적이 순서대로 나와야 한다" % index)
		while battle.phase == Battle.Phase.FIGHT:
			_advance_and_tap(battle, randf_range(-49.0, 49.0))
		_check(battle.stats.perfects == battle.stats.best_resonance and battle.stats.hits == 0, "연속 Perfect와 공명이 같아야 한다")
		_check(battle.phase == Battle.Phase.BROKEN, "균형이 0이면 무너져야 한다")
		battle.tap()
		_check(battle.phase == Battle.Phase.BROKEN, "무너진 직후의 연타로 처형이 나가면 안 된다")
		for i in 40:
			battle._process(FRAME)
		battle.tap()
		_check(battle.phase == Battle.Phase.EXECUTE, "탭하면 처형이 시작되어야 한다")
		for i in 180:
			battle._process(FRAME)
		_check(battle.phase == Battle.Phase.CLEAR and battle._stage._lit > 0.9, "처형 뒤 봉화가 켜져 있어야 한다")
		battle.tap()
		while battle.phase in [Battle.Phase.FORGING, Battle.Phase.ARRIVAL]:
			if battle.phase == Battle.Phase.FORGING:
				joined.append(&"shard")
				_run_for(battle, 2.6)
				battle.tap()
				continue
			joined.append(battle._arrival.fighter.id)
			_run_for(battle, 2.6)
			battle._arrival._later.pressed.emit()
		if index + 1 < battle.enemies.size():
			_check(battle.phase == Battle.Phase.FIGHT and battle._stage._lit == 0.0, "탭하면 바로 다음 판이 시작되어야 한다")
	_check(battle.phase == Battle.Phase.MENU and battle._stage._lit == 1.0, "마지막 적을 이기면 봉화가 켜진 메인 화면으로 돌아가야 한다")
	_check(joined == [&"warden", &"rogue", &"shard", &"valkyrie", &"crimson", &"shard"], "완벽하게 이기면 동료를 모두 만나고, 보스마다 검 조각을 찾아야 한다: %s" % [joined])
	battle.free()


## 막든 맞든, 공격하는 내내 발이 바닥 근처에 있어야 한다. 뛰어오른 높이는 그림자가 바닥에 남으므로 뺀다.
func _test_feet_on_ground() -> void:
	for index in _enemies().size():
		var battle := _new_battle(index)
		var ground := battle._enemy._ground.y
		var low := INF
		var high := -INF
		var parry := true
		while battle.phase == Battle.Phase.FIGHT:
			battle._process(FRAME)
			var open := battle.duel._open_hits
			if not open.is_empty() and battle.clock.now_ms() >= battle.duel.runner.contacts[open[0]] and parry:
				battle.tap()
				parry = not parry
			elif battle.duel.attacking and battle.clock.now_ms() - battle.duel.runner.begin_ms < 50.0:
				parry = true
			var view := battle._enemy._view
			low = minf(low, view.foot.y + view.lift)
			high = maxf(high, view.foot.y + view.lift)
		var sheet := battle._enemy.sheet
		var shadow := sheet.shadow.get_image()
		for frame: PoseSheet.Frame in PoseSheet.Frame.values():
			var under := 0.0
			var cell := sheet.shadow_region(frame)
			for x in int(cell.size.x):
				for y in range(163, 188):
					under = maxf(under, shadow.get_pixel(int(cell.position.x) + x, int(cell.position.y) + y).g)
			_check(under > 0.8, "%s: 자세 %d의 발밑에 그늘이 없다" % [battle.duel.enemy.display_name, frame])
		battle._enemy._show(Figure.View.new(PoseSheet.Frame.HOLD, Vector2(0, ground)).lifted(80.0))
		_check(is_equal_approx(battle._enemy._shadow.position.y, ground), "뛰어올라도 그림자는 바닥에 남아야 한다")
		_check(low > ground - 45.0 and high < ground + 60.0, "%s: 발이 바닥(%.0f)에서 떨어졌다: %.0f ~ %.0f" % [battle.duel.enemy.display_name, ground, low, high])
		battle.free()


func _test_cleave() -> void:
	for index in _enemies().size():
		var battle := _new_battle(index)
		while battle.phase == Battle.Phase.FIGHT:
			_advance_and_tap(battle, 0.0)
		_advance_to(battle, battle.clock.now_ms() + 600.0)
		battle.tap()
		_advance_to(battle, battle.clock.now_ms() + FeedbackPlayer.EXECUTE_BOOM_MS + 50.0)
		var cleave := battle._enemy._cleave
		var area := 0.0
		for half in cleave.halves:
			var polygon: PackedVector2Array = (half.get_child(0) as Polygon2D).polygon
			for i in range(1, polygon.size() - 1):
				area += absf((polygon[i] - polygon[0]).cross(polygon[i + 1] - polygon[0])) / 2.0
			_check(polygon.size() >= 3, "두 조각이 모두 있어야 한다")
		var region := battle._enemy.sheet.regions[PoseSheet.Frame.KNEEL].size * battle._enemy.sheet.scale
		_check(absf(area / (region.x * region.y) - 1.0) < 0.1, "두 조각을 합치면 원래 그림이어야 한다: %.2f" % (area / (region.x * region.y)))
		_check(cleave.visible and not battle._enemy._pivot.visible, "베인 뒤에는 조각만 보여야 한다")
		var before := cleave.modulate.a
		_advance_to(battle, battle.clock.now_ms() + 900.0)
		var slid := cleave.halves[0].transform * cleave._middle - cleave._middle
		_check(slid.normalized().dot((ContactFx.SLASH_TO - ContactFx.SLASH_FROM).normalized()) > 0.9, "위쪽 조각은 칼을 휘두른 방향으로 미끄러져야 한다")
		_check(cleave.modulate.a < before and cleave.modulate.a > 0.0, "서서히 사라져야 한다")
		while battle.phase == Battle.Phase.EXECUTE:
			battle._process(FRAME)
		_check(cleave.modulate.a == 0.0, "결과가 나오기 전에 완전히 사라져야 한다")
		battle.tap()
		_advance_to(battle, battle.clock.now_ms() + 600.0)
		battle.tap()
		_check(battle._enemy._pivot.visible and not cleave.visible, "다음 적은 온전한 모습이어야 한다")
		battle.free()


func _test_combo() -> void:
	var battle := _battle_with("res://data/goblin_double.tres", 1)
	_advance_and_tap(battle, 0.0)
	_check(battle.duel.attacking, "2연타의 첫 타를 막아도 공격이 이어져야 한다")
	_advance_and_tap(battle, 0.0)
	_check(battle.stats.perfects == 2 and not battle.duel.attacking, "두 타를 모두 막으면 공격이 끝나야 한다")

	_wait_attack(battle)
	_advance_to(battle, battle.duel.runner.contacts[0] + 110.0)
	battle._process(FRAME)
	_check(battle.stats.hits == 1 and battle.duel.attacking, "첫 타를 맞아도 둘째 타는 따로 막을 수 있어야 한다")
	_advance_and_tap(battle, 0.0)
	_check(battle.stats.perfects == 3 and battle.stats.hits == 1, "첫 타를 맞은 뒤 둘째 타를 막을 수 있어야 한다")
	battle.free()


## 공격 하나의 섬광 시각을 첫 접점 기준으로 모은다.
func _glint_times(path: String) -> Array[float]:
	var times: Array[float] = []
	var runner := AttackRunner.new()
	var now := [0.0]
	runner.begin(load(path), 0.0)
	var first := runner.contacts[runner.strike_indices()[0]]
	runner.glinted.connect(func(_order: int) -> void: times.append(now[0] - first))
	while now[0] < runner.last_contact_ms():
		now[0] += 1.0
		runner.update(now[0])
	return times


func _test_glints() -> void:
	var expected := {
		"res://data/skeleton_strike.tres": [-400.0], "res://data/wraith_delay.tres": [-400.0], "res://data/wraith_feint.tres": [-400.0],
		"res://data/goblin_strike.tres": [-320.0], "res://data/goblin_double.tres": [-320.0, -210.0],
		"res://data/ogre_strike.tres": [-480.0], "res://data/ogre_delay.tres": [-480.0], "res://data/ogre_feint.tres": [-480.0],
		"res://data/ogre_triple.tres": [-480.0, -370.0, -260.0], "res://data/ogre_flurry.tres": [-480.0, -403.0, -326.0, -249.0, -172.0, -96.0],
		"res://data/orc_double.tres": [-440.0, -330.0], "res://data/lamia_feint.tres": [-400.0, -290.0],
		# 엇박의 늦은 타격은 직전에 따로 번쩍인다. 세 번째 접점은 첫 접점의 1000ms 뒤다.
		"res://data/lizardman_offbeat.tres": [-400.0, -290.0, 600.0], "res://data/werewolf_offbeat.tres": [-320.0, -210.0, 680.0],
		"res://data/lamia_offbeat.tres": [-400.0, -290.0, 600.0],
	}
	for path: String in expected:
		var times := _glint_times(path)
		_check(times == Array(expected[path], TYPE_FLOAT, "", null), "%s: 섬광 시각이 %s여야 하는데 %s" % [path, expected[path], times])


func _test_delay_keeps_windup() -> void:
	# 지연타는 멈추기 전까지 정타와 똑같이 보여야 한다. 그래야 참는 법을 배운다.
	var delay: AttackPattern = load("res://data/wraith_delay.tres")
	var strike: AttackPattern = load("res://data/skeleton_strike.tres")
	_check(delay.windup_ms == strike.windup_ms and delay.hold_ms >= 300.0, "지연타의 준비 동작은 정타와 같고 멈춤만 더 길어야 한다")
	var battle := _battle_with("res://data/wraith_delay.tres", 2)
	_wait_attack(battle)
	_advance_to(battle, battle.duel.runner.begin_ms + strike.windup_ms)
	battle.tap()
	_check(battle.stats.whiffs == 1, "정타 박자에 누르면 헛쳐야 한다")
	_advance_and_tap(battle, 0.0)
	_check(battle.stats.perfects == 1, "헛친 뒤에도 진짜 공격은 막을 수 있어야 한다")
	battle.free()


func _test_feint() -> void:
	var battle := _battle_with("res://data/wraith_feint.tres", 2)
	var verdicts: Array[Duel.Verdict] = []
	battle.duel.judged.connect(func(verdict: Duel.Verdict) -> void: verdicts.append(verdict))
	_wait_attack(battle)
	_advance_to(battle, battle.duel.runner.contacts[0] + 200.0)
	_check(battle.stats.hits == 0, "페인트에는 맞지 않아야 한다")
	_advance_and_tap(battle, 0.0)
	_check(battle.stats.perfects == 1, "참고 기다리면 진짜 공격을 막을 수 있어야 한다")
	_wait_attack(battle)
	_advance_to(battle, battle.duel.runner.contacts[0])
	battle.tap()
	_check(verdicts[-1].fooled and battle.stats.whiffs == 1, "페인트에 누르면 속은 것으로 알려야 한다")
	_advance_and_tap(battle, 0.0)
	_check(battle.stats.perfects == 2, "속은 뒤에도 경직이 풀려 진짜 공격을 막을 수 있어야 한다")
	battle.free()


func _test_offbeat() -> void:
	var battle := _battle_with("res://data/lizardman_offbeat.tres", 5)
	_wait_attack(battle)
	var runner := battle.duel.runner
	var gap := runner.pattern.gap_ms
	_check(runner.contacts[1] - runner.contacts[0] == gap and runner.contacts[2] - runner.contacts[1] == gap + runner.pattern.gap_shift_ms, "엇박은 둘째 간격만 더 길어야 한다")
	_advance_and_tap(battle, 0.0)
	_advance_and_tap(battle, 0.0)
	_advance_to(battle, runner.contacts[1] + gap)
	battle.tap()
	_check(battle.stats.whiffs == 1, "고른 박자로 누르면 헛쳐야 한다")
	_advance_and_tap(battle, 0.0)
	_check(battle.stats.perfects == 3 and battle.stats.hits == 0, "헛친 뒤에도 경직이 풀려 마지막 타격을 막을 수 있어야 한다")
	battle.free()
	for pair: Array in [["lizardman", 5], ["werewolf", 6], ["lamia", 7]]:
		var seen := _late_glint_ms("res://data/%s_offbeat.tres" % pair[0], pair[1])
		_check(seen >= 190.0, "%s: 늦게 오는 타격의 섬광이 끝까지 보여야 한다: %.0fms" % [pair[0], seen])


## 앞의 두 타격을 막은 뒤, 세 번째 타격을 알리는 섬광이 화면에 보인 시간.
func _late_glint_ms(path: String, enemy_index: int) -> float:
	var battle := _battle_with(path, enemy_index)
	_advance_and_tap(battle, 0.0)
	_advance_and_tap(battle, 0.0)
	var seen := 0.0
	while battle.clock.now_ms() < battle.duel.runner.contacts[2]:
		battle._process(FRAME)
		var enemy := battle._enemy
		var glint := enemy._glints[-1]
		if enemy._glints.size() == 3 and enemy._now - glint.x < Enemy.GLINT_MS and not enemy._is_struck(glint.x):
			seen += FRAME * 1000.0
	battle.free()
	return seen


func _test_counter() -> void:
	var battle := _new_battle(1)
	var maximum := 60.0
	battle.duel.posture = maximum
	for i in 4:
		_advance_and_tap(battle, 0.0)
	_check(battle.duel.posture == maximum - 12.0, "Perfect 4번은 균형을 12 깎아야 한다")
	_advance_and_tap(battle, 0.0)
	_check(battle.duel.posture == maximum - 21.0, "5번째 Perfect는 반격으로 6을 더 깎아야 한다")
	battle.free()


func _test_combo_display() -> void:
	var battle := _battle_with("res://data/goblin_strike.tres", 1)
	var combo: Control = battle._hud._combo
	_advance_and_tap(battle, 0.0)
	_check(combo.modulate.a == 0.0, "Perfect 한 번은 콤보가 아니다")
	_advance_and_tap(battle, 0.0)
	_check(combo.modulate.a == 1.0 and battle._hud._resonance_count == 2, "연속 Perfect부터 콤보가 보여야 한다")
	_advance_and_tap(battle, -100.0)
	_check(battle.stats.goods == 1 and combo.modulate.a == 0.0, "Good이 끼면 콤보가 바로 사라져야 한다")
	_advance_and_tap(battle, 0.0)
	_advance_and_tap(battle, 0.0)
	_check(combo.modulate.a == 1.0 and battle._hud._resonance_count == 2, "끊긴 콤보는 처음부터 다시 세야 한다")
	battle._hud._hide_combo()
	battle._hud.set_resonance(2)
	_check(combo.modulate.a == 0.0, "헛침처럼 횟수가 그대로일 때는 다시 튀어나오면 안 된다")
	battle.free()


func _test_boss_phases() -> void:
	var battle := _new_battle(3)
	var first := battle.duel.enemy
	_check(first.phases().size() == 2, "오우거는 2단계여야 한다")
	_advance_and_tap(battle, 0.0)
	# 연타 도중에 균형이 무너지는 경우를 본다.
	battle.duel.enemy = first.duplicate()
	battle.duel.enemy.patterns = [load("res://data/ogre_triple.tres")] as Array[AttackPattern]
	battle.duel.posture = 3.0
	battle.duel.hearts = 2
	battle._hud.set_hearts(2)
	_advance_and_tap(battle, 0.0)
	var broken_at := battle.clock.now_ms()
	_check(battle.phase == Battle.Phase.FIGHT and battle.duel.enemy == first.next_phase, "1단계가 무너지면 처형 대신 2단계로 넘어가야 한다")
	_check(battle.duel.posture == first.next_phase.posture_max and battle.duel.hearts == 3, "균형이 다시 차고 하트를 하나 되찾아야 한다")
	_check(battle.duel.resonance == 2 and not battle.duel.attacking, "공명은 이어지고 남은 연타는 끊겨야 한다")
	_check(is_equal_approx(battle.duel.progress(), 0.5), "기록에는 전체 단계의 절반으로 남아야 한다")
	_advance_to(battle, broken_at + 600.0)
	battle._process(0.0)
	_check(battle._enemy._view.frame == PoseSheet.Frame.KNEEL and battle._enemy._data == first, "먼저 무릎을 꿇어야 한다")
	_advance_to(battle, broken_at + Enemy.BREAK_MS + 100.0)
	battle._process(0.0)
	_check(battle._enemy._view.frame == PoseSheet.Frame.RECOIL and battle._enemy._data == first.next_phase, "2단계 모습으로 일어나 포효해야 한다")
	_check(battle._hud._hearts_left == 3, "되찾은 하트가 화면에 보여야 한다")
	_check(battle._hud._phases_left == 1 and battle._feedback._profile == battle.roar, "게이지가 다시 차고 포효 연출이 나와야 한다")
	_check(battle.stats.hits == 0, "끊긴 연타에 맞으면 안 된다")
	_wait_attack(battle)
	_check(battle.duel.runner.begin_ms >= broken_at + Enemy.BREAK_MS + Enemy.ROAR_MS, "포효가 끝나기 전에 공격하면 안 된다")
	while battle.phase == Battle.Phase.FIGHT:
		_advance_and_tap(battle, 0.0)
	_check(battle.phase == Battle.Phase.BROKEN and is_equal_approx(battle.duel.progress(), 1.0), "2단계까지 무너뜨려야 처형할 수 있다")
	battle.free()


func _test_boss_finale() -> void:
	var boss: EnemyData = _enemies()[3].next_phase
	var flurries := 0
	for i in 20:
		var duel := Duel.new(boss, _bot_tuning, BattleStats.new(), 0.0)
		for n in 6:
			_check(duel._pick_pattern() != boss.finale, "균형이 넉넉할 때는 난전이 나오면 안 된다")
		duel.posture = boss.finale_below
		_check(duel._pick_pattern() == boss.finale, "막판에 들어서면 바로 난전이 나와야 한다")
		for n in 6:
			flurries += int(duel._pick_pattern() == boss.finale)
	_check(flurries > 10 and flurries < 90, "그 뒤로는 난전이 다른 공격과 섞여야 한다: %d" % flurries)
	_check(boss.finale.kinds.size() >= 6, "난전은 6연타 이상이어야 한다")
	var delay: AttackPattern = load("res://data/ogre_delay.tres")
	_check(delay.windup_ms == load("res://data/ogre_strike.tres").windup_ms and delay.hold_ms >= 300.0, "오우거의 지연타도 준비 동작은 정타와 같아야 한다")


## 라미아는 2단계 그림이 따로 있다.
func _test_boss_changes_look() -> void:
	var battle := _new_battle(7)
	var first := battle.duel.enemy
	_check(first.sheet != first.next_phase.sheet, "라미아의 2단계는 그림이 달라야 한다")
	battle.duel.posture = 3.0
	_advance_and_tap(battle, 0.0)
	var broken_at := battle.clock.now_ms()
	_advance_to(battle, broken_at + 600.0)
	battle._process(0.0)
	_check(battle._enemy.sheet == first.sheet, "무릎을 꿇을 때는 아직 1단계 모습이어야 한다")
	_advance_to(battle, broken_at + Enemy.BREAK_MS + 100.0)
	battle._process(0.0)
	_check(battle._enemy.sheet == first.next_phase.sheet and battle._enemy._body.texture == first.next_phase.sheet.texture, "일어날 때 2단계 그림으로 바뀌어야 한다")
	_advance_and_tap(battle, 0.0)
	battle._process(0.0)
	_check(battle._enemy._place(battle._enemy._view, battle._enemy.sheet.contact).length() < 0.5, "2단계에서도 칼날이 접점에 있어야 한다")
	battle.free()


func _test_defeat_and_retry() -> void:
	var battle := _new_battle(1)
	while battle.phase == Battle.Phase.FIGHT:
		battle._process(FRAME)
	_check(battle.phase == Battle.Phase.DEFEAT and battle.stats.hits == Duel.HEARTS, "하트를 모두 잃으면 져야 한다")
	battle.tap()
	_check(battle.phase == Battle.Phase.DEFEAT, "쓰러진 직후의 연타로 결과가 넘어가면 안 된다")
	for i in 40:
		battle._process(FRAME)
	battle.tap()
	_check(battle.phase == Battle.Phase.FIGHT and battle.enemy_index == 1, "1초 안에 같은 적에게 재도전할 수 있어야 한다")
	_check(battle.duel.hearts == Duel.HEARTS and battle.duel.posture == battle.duel.enemy.posture_max, "재도전하면 처음 상태여야 한다")
	battle.free()


func _test_records() -> void:
	var book := RecordBook.new()
	_check(not book.submit(&"x", false, 0.4, 0.5).improved, "첫 도전은 신기록으로 치지 않는다")
	var second := book.submit(&"x", false, 0.7, 0.2)
	_check(second.improved and second.tries == 2 and second.best_progress == 0.7, "균형을 더 무너뜨리면 신기록이어야 한다")
	var third := book.submit(&"x", true, 1.0, 0.6)
	_check(third.improved and third.wins == 1 and third.best_perfect == 0.6, "이기면 Perfect 비율이 기록되어야 한다")
	_check(not book.submit(&"x", true, 1.0, 0.5).improved, "기록을 넘지 못하면 신기록이 아니다")


## 게임과 같은 규칙(Duel)으로 한 판을 끝까지 돌린다. next_tap(duel, now)은 다음 탭 시각을 주고, 없으면 INF다.
func _play(enemy: EnemyData, next_tap: Callable, fighter: FighterData) -> bool:
	var duel := Duel.new(enemy, _bot_tuning, BattleStats.new(), 0.0, fighter)
	var now := 0.0
	while not duel.over:
		var tap_at: float = next_tap.call(duel, now)
		now = minf(now + 40.0, tap_at)
		duel.update(now)
		if now == tap_at:
			duel.tap(now)
	return duel.posture <= 0.0


func _clear_rate(enemy: EnemyData, count: int, make_bot: Callable, fighter := FighterData.new()) -> float:
	var wins := 0
	for i in count:
		wins += int(_play(enemy, make_bot.call(), fighter))
	return float(wins) / count


func _enemies() -> Array[EnemyData]:
	var all: Array[EnemyData] = []
	for chapter in CHAPTERS:
		all.append_array(_chapter_enemies(chapter))
	return all


func _chapter_enemies(chapter: Dictionary) -> Array[EnemyData]:
	var all: Array[EnemyData] = []
	for id: String in chapter.enemies:
		all.append(load("res://data/%s.tres" % id))
	return all


## 모든 단계의 공격과 난전.
func _all_patterns(enemy: EnemyData) -> Array[AttackPattern]:
	var all: Array[AttackPattern] = []
	for part in enemy.phases():
		all.append_array(part.all_patterns())
	return all


## 쉬지 않고 누르는 봇. 끝까지 가는 비율이 1% 미만이어야 연타가 정답이 되지 않는다.
func _masher() -> Callable:
	return func() -> Callable:
		var plan := {at = 0.0}
		return func(_duel: Duel, now: float) -> float:
			if plan.at <= now:
				plan.at = now + randf_range(110.0, 170.0)
			return plan.at


func _test_masher_bot() -> void:
	for i in CHAPTERS.size():
		var chapter := 1.0
		for enemy in _chapter_enemies(CHAPTERS[i]):
			var rate := _clear_rate(enemy, 1500, _masher())
			chapter *= rate
			print("연타 봇 · %s: 승률 %.1f%%" % [enemy.display_name, rate * 100.0])
		print("연타 봇 · 챕터 %d를 내리 이길 확률: %.3f%%" % [i + 1, chapter * 100.0])
		_check(chapter < 0.01, "연타 봇이 챕터 %d를 내리 이길 확률이 1%% 미만이어야 한다" % (i + 1))


## 사람처럼 틀리는 봇. 페인트와 지연타와 엇박에 가끔 속고, 가끔은 앞의 적에게서 익힌 박자로 누른다.
func _player_bot(skill_ms: float, old_lead_ms: float) -> Callable:
	const FOOLED := 0.3
	const OLD_RHYTHM := 0.1
	return func() -> Callable:
		var plan := {attack = -1.0, taps = []}
		return func(duel: Duel, now: float) -> float:
			var runner := duel.runner
			if duel.attacking and plan.attack != runner.begin_ms:
				plan.attack = runner.begin_ms
				plan.taps = []
				var slip := old_lead_ms - runner.pattern.glint_lead_ms if randf() < OLD_RHYTHM else 0.0
				for hit in runner.contacts.size():
					if runner.pattern.kinds[hit] == AttackPattern.Kind.STRIKE:
						plan.taps.append(runner.contacts[hit] + slip + randfn(0.0, skill_ms))
						slip = 0.0
						if runner.pattern.gap_shift_ms > 0.0 and hit > 0 and hit % 2 == 0 and randf() < FOOLED:
							plan.taps.append(runner.contacts[hit] - runner.pattern.gap_shift_ms + randfn(0.0, skill_ms))
					elif randf() < FOOLED:
						plan.taps.append(runner.contacts[hit] + randfn(0.0, skill_ms))
				if runner.pattern.hold_ms > 0.0 and randf() < FOOLED:
					plan.taps.append(runner.begin_ms + runner.pattern.windup_ms + randfn(0.0, skill_ms))
				plan.taps.sort()
			while not plan.taps.is_empty() and plan.taps[0] <= now:
				plan.taps.pop_front()
			return plan.taps[0] if not plan.taps.is_empty() else INF


## 챕터 안에서는 보스까지 차츰 어려워지고, 보스를 넘기면 다시 쉬워져야 한다.
func _test_difficulty_curve() -> void:
	var old_lead := 0.0
	var last_skill := 0.0
	var last_boss_rate := 0.0
	for i in CHAPTERS.size():
		var skill: float = CHAPTERS[i].skill_ms
		var enemies := _chapter_enemies(CHAPTERS[i])
		var rates: Array[float] = []
		for enemy in enemies:
			var lead := enemy.patterns[0].glint_lead_ms
			_check(_all_patterns(enemy).all(func(p: AttackPattern) -> bool: return p.glint_lead_ms == lead), "%s: 섬광에서 접점까지의 시간은 모든 공격이 같아야 한다" % enemy.display_name)
			if old_lead == 0.0:
				old_lead = lead
			_check(absf(lead - old_lead) <= MAX_LEAD_CHANGE_MS, "%s: 앞의 적보다 박자가 %.0fms 넘게 달라지면 안 된다" % [enemy.display_name, MAX_LEAD_CHANGE_MS])
			if rates.is_empty() and i > 0:
				var relief := _clear_rate(enemy, 2000, _player_bot(last_skill, old_lead))
				_check(relief >= last_boss_rate + RELIEF, "%s: 앞 챕터의 보스(%.0f%%)보다 훨씬 쉬워야 한다: %.0f%%" % [enemy.display_name, last_boss_rate * 100.0, relief * 100.0])
			if enemy == enemies[-1] and CHAPTERS[i].has("boss_skill_ms"):
				# 바로 앞의 적과도 같은 실력으로 견준다.
				skill = CHAPTERS[i].boss_skill_ms
				rates[-1] = _clear_rate(enemies[-2], 2000, _player_bot(skill, enemies[-3].patterns[0].glint_lead_ms))
				print("챕터 %d 오차 %.0fms · %s: 승률 %.0f%%" % [i + 1, skill, enemies[-2].display_name, rates[-1] * 100.0])
			rates.append(_clear_rate(enemy, 2000, _player_bot(skill, old_lead)))
			print("챕터 %d 플레이어 봇 · %s: 승률 %.0f%%" % [i + 1, enemy.display_name, rates[-1] * 100.0])
			old_lead = lead
		_check(rates[0] >= OPENER_RATE, "챕터 %d의 첫 적은 숨을 돌릴 만큼 쉬워야 한다: %.2f" % [i + 1, rates[0]])
		_check(rates[-1] >= BOSS_RATE_MIN and rates[-1] <= BOSS_RATE_MAX, "챕터 %d의 보스는 서너 번 안에 이길 만해야 한다: %.2f" % [i + 1, rates[-1]])
		for n in range(1, rates.size()):
			var drop := rates[n - 1] - rates[n]
			_check(drop > 0.0 and drop <= MAX_DROP, "챕터 %d는 갑자기 어려워지는 곳 없이 차츰 어려워져야 한다: %s" % [i + 1, rates])
		last_skill = skill
		last_boss_rate = rates[-1]


## 캐릭터를 바꿔도 난이도 곡선이 그대로여야 하고, 연타로 이기는 캐릭터가 있어도 안 된다.
func _test_fighter_balance() -> void:
	var others: Array[FighterData] = []
	for id: String in ["crimson", "rogue", "warden", "valkyrie"]:
		others.append(load("res://data/%s.tres" % id))
	var old_lead := 0.0
	var widest := {}
	for chapter in CHAPTERS:
		var mashed := {}
		for enemy in _chapter_enemies(chapter):
			var lead := enemy.patterns[0].glint_lead_ms
			var skill: float = chapter.get("boss_skill_ms", chapter.skill_ms) if enemy.id == chapter.enemies[-1] else chapter.skill_ms
			var bot := _player_bot(skill, lead if old_lead == 0.0 else old_lead)
			var knight := _clear_rate(enemy, 1000, bot)
			for fighter in others:
				var rate := _clear_rate(enemy, 1000, bot, fighter)
				_check(absf(rate - knight) <= MAX_FIGHTER_GAP, "%s · %s: 승률 %.0f%%가 기사의 %.0f%%와 너무 다르다" % [fighter.display_name, enemy.display_name, rate * 100.0, knight * 100.0])
				if absf(rate - knight) > absf(widest.get(fighter.display_name, 0.0)):
					widest[fighter.display_name] = rate - knight
				mashed[fighter] = mashed.get(fighter, 1.0) * _clear_rate(enemy, 300, _masher(), fighter)
			old_lead = lead
		for fighter: FighterData in mashed:
			_check(mashed[fighter] < 0.01, "%s: 연타로 챕터를 깨면 안 된다: %.3f" % [fighter.display_name, mashed[fighter]])
	for name: String in widest:
		print("캐릭터 · %s: 기사와 승률 차이 최대 %+.0f%%p" % [name, widest[name] * 100.0])


## 기본값을 고치면 조절 패널을 써 본 기기에서도 반영되어야 한다.
func _test_saved_tuning() -> void:
	const PATH := "user://test_tuning.cfg"
	var battle := _new_battle()
	var panel := battle._panel
	var ogre := battle.enemies[3]
	var posture := ogre.posture_max
	var late := battle.tuning.good_late_ms
	TuningPanel.persist = true

	ogre.posture_max = posture + 3.0
	panel.save(PATH)
	var file := ConfigFile.new()
	file.load(PATH)
	_check(file.get_sections().size() == 2 and file.get_section_keys(ogre.display_name) == PackedStringArray(["posture_max"]), "바꾼 값만 저장해야 한다: %s" % file.get_sections())
	panel._reset()
	panel._load(PATH)
	_check(ogre.posture_max == posture + 3.0, "바꾼 값은 다시 불러와야 한다")
	panel._reset()

	var old := ConfigFile.new()
	old.set_value(ogre.display_name, "posture_max", 36.0)
	old.set_value("판정", "good_late_ms", 80.0)
	old.set_value("판정", "input_offset_ms", 20.0)
	old.set_value("설정", "shake", 0.5)
	old.save(PATH)
	panel._load(PATH)
	_check(ogre.posture_max == posture and battle.tuning.good_late_ms == late, "옛 버전이 저장한 난이도가 새 기본값을 덮으면 안 된다")
	_check(battle.tuning.input_offset_ms == 20.0 and battle.options.shake == 0.5, "기기에 맞춘 값은 옛 파일에서도 가져와야 한다")

	panel._reset()
	TuningPanel.persist = false
	DirAccess.remove_absolute(PATH)
	battle.free()


var _bot_tuning := CombatTuning.new()
