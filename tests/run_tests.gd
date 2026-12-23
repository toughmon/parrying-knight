extends SceneTree
## 실행: godot --headless --path . -s res://tests/run_tests.gd
## 실패가 있으면 종료 코드 1.

const R := ParryJudge.Result
const FRAME := 1.0 / 60.0

var _failures := 0
var _checks := 0


func _initialize() -> void:
	TuningPanel.persist = false
	seed(1234)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_test_boundaries()
	_test_whiff_lock()
	_test_late_tap()
	_test_offset_correction()
	_test_reacts_on_tap()
	_test_hitstop_keeps_schedule()
	_test_full_round()
	_report_bots()
	print("%d개 확인, 실패 %d개" % [_checks, _failures])
	quit(1 if _failures else 0)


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
		50.0: R.PERFECT, 51.0: R.GOOD, 80.0: R.GOOD, 81.0: R.WHIFF,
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


func _new_battle() -> Battle:
	var battle: Battle = load("res://combat/battle.tscn").instantiate()
	battle.clock.manual = true
	root.add_child(battle)
	battle.set_process(false)
	return battle


## 다음 접점 기준 offset에 맞춰 진행한 뒤 탭한다.
func _advance_and_tap(battle: Battle, offset: float) -> void:
	while not battle._attacking:
		battle._process(FRAME)
	var target := battle._runner.contact_ms + offset
	while battle.clock.now_ms() + FRAME * 1000.0 < target:
		battle._process(FRAME)
	battle.clock.advance(target - battle.clock.now_ms())
	battle.tap()


func _test_reacts_on_tap() -> void:
	var battle := _new_battle()
	_advance_and_tap(battle, -120.0)
	_check(battle.stats.goods == 1, "-120ms는 Good이어야 한다")
	battle._process(0.0)
	var enemy := battle._enemy
	_check(enemy._pose == enemy._contact, "일찍 눌러도 같은 프레임에 무기가 접점에 있어야 한다")
	_check(battle._feedback._sparks._sparks.size() == battle.good.spark_count, "같은 프레임에 불꽃이 나와야 한다")
	_check(battle._feedback._light.energy > 0.0, "같은 프레임에 빛이 켜져야 한다")
	battle.free()


func _test_hitstop_keeps_schedule() -> void:
	var next: Array[float] = []
	for hitstop: float in [0.0, 300.0]:
		seed(5)
		var battle := _new_battle()
		var original := battle.perfect.hitstop_ms
		battle.perfect.hitstop_ms = hitstop
		_advance_and_tap(battle, 0.0)
		next.append(battle._next_attack_ms - battle._runner.contact_ms)
		battle.perfect.hitstop_ms = original
		battle.free()
	_check(is_equal_approx(next[0], next[1]), "화면 정지 길이가 다음 공격 시각을 바꾸면 안 된다: %s" % [next])


func _test_full_round() -> void:
	var battle := _new_battle()
	var needed := ceili(battle.tuning.posture_max / Battle.PERFECT_DAMAGE)
	for i in needed:
		_advance_and_tap(battle, randf_range(-49.0, 49.0))
	_check(battle.stats.perfects == needed and battle.stats.best_resonance == needed, "연속 Perfect와 공명이 같아야 한다")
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
	_check(battle.phase == Battle.Phase.FIGHT and battle.stats.rounds == 2 and battle._stage._lit == 0.0, "탭하면 바로 다음 판이 시작되어야 한다")
	battle.free()


## 난이도 감을 잡기 위한 참고 수치. 통과 여부는 따지지 않는다.
func _report_bots() -> void:
	var count := 4000
	var blocked := 0
	var judge := ParryJudge.new(CombatTuning.new())
	judge.judged.connect(func(result: R, _o: float) -> void: _bot[result] = _bot.get(result, 0) + 1)
	var contact := 0.0
	var tap_at := 0.0
	for i in count:
		contact += randf_range(1450.0, 1950.0)
		judge.add_contact(contact)
		while tap_at < contact + 100.0:
			judge.tap(tap_at)
			tap_at += randf_range(110.0, 170.0)
	blocked = _bot.get(R.PERFECT, 0) + _bot.get(R.GOOD, 0)
	print("연타 봇: 막음 %.0f%% (Perfect %.0f%%)" % [100.0 * blocked / count, 100.0 * _bot.get(R.PERFECT, 0) / count])
	_check(float(blocked) / count < 0.65, "연타만으로 공격의 65% 이상을 막으면 안 된다")

	var tally := {}
	for i in count:
		var result := _judge_at(randfn(0.0, 45.0))
		tally[result] = tally.get(result, 0) + 1
	print("평균 플레이어 봇(표준편차 45ms): Perfect %.0f%%, Good %.0f%%" % [
		100.0 * tally.get(R.PERFECT, 0) / count, 100.0 * tally.get(R.GOOD, 0) / count])


var _bot := {}
