class_name Duel
extends RefCounted
## 적 하나와의 승부 규칙. 균형, 하트, 공명, 다음 공격의 시각을 정한다.
## 화면을 전혀 모르므로 봇 시뮬레이션도 게임과 똑같은 규칙으로 돌아간다.

signal attack_started
signal judged(verdict: Verdict)
signal ended(won: bool)

const HEARTS := 3
const PERFECT_DAMAGE := 3.0
const GOOD_DAMAGE := 1.0
## 연속 Perfect가 이만큼 쌓일 때마다 기사가 스스로 반격한다.
const COUNTER_EVERY := 5
const COUNTER_DAMAGE := 6.0
const FIRST_ATTACK_DELAY_MS := 900.0
## 페인트가 멈춘 뒤 이 시간까지의 헛침은 속은 것으로 본다.
const FOOLED_AFTER_MS := 200.0

class Verdict:
	var result: ParryJudge.Result
	var offset_ms := NAN
	## 몇 번째 타격인지. 헛침이면 -1.
	var hit := -1
	var counter := false
	var fooled := false

var enemy: EnemyData
var tuning: CombatTuning
var stats: BattleStats
var judge: ParryJudge
var runner := AttackRunner.new()

var hearts := HEARTS
var posture := 0.0
var resonance := 0
var over := false
var attacking := false
var next_attack_ms := 0.0

## 아직 결과가 나오지 않은 타격의 번호.
var _open_hits: Array[int] = []
var _last_pattern: AttackPattern
var _repeats := 0
var _now_ms := 0.0


func _init(new_enemy: EnemyData, new_tuning: CombatTuning, new_stats: BattleStats, now_ms: float) -> void:
	enemy = new_enemy
	tuning = new_tuning
	stats = new_stats
	posture = enemy.posture_max
	next_attack_ms = now_ms + FIRST_ATTACK_DELAY_MS
	judge = ParryJudge.new(tuning)
	judge.judged.connect(_on_judged)


func posture_ratio() -> float:
	return posture / enemy.posture_max


func tap(now_ms: float) -> void:
	if not over:
		_now_ms = now_ms
		judge.tap(now_ms)


func update(now_ms: float) -> void:
	if over:
		return
	_now_ms = now_ms
	if not attacking and now_ms >= next_attack_ms:
		_begin_attack(now_ms)
	if attacking:
		runner.update(now_ms)
	judge.update(now_ms)


func _begin_attack(now_ms: float) -> void:
	attacking = true
	runner.begin(_pick_pattern(), now_ms)
	_open_hits = runner.strike_indices()
	for hit in _open_hits:
		judge.add_contact(runner.contacts[hit])
	attack_started.emit()


## 같은 공격이 세 번 연속으로 나오지 않게 고른다.
func _pick_pattern() -> AttackPattern:
	var pick := enemy.patterns[0]
	if _last_pattern and enemy.patterns.size() > 1:
		var choices := enemy.patterns.filter(func(p: AttackPattern) -> bool: return _repeats < 2 or p != _last_pattern)
		pick = choices[randi() % choices.size()]
	_repeats = _repeats + 1 if pick == _last_pattern else 1
	_last_pattern = pick
	return pick


func _on_judged(result: ParryJudge.Result, offset_ms: float) -> void:
	if over:
		return
	var verdict := Verdict.new()
	verdict.result = result
	verdict.offset_ms = offset_ms
	match result:
		ParryJudge.Result.PERFECT:
			stats.perfects += 1
			resonance += 1
			posture -= PERFECT_DAMAGE
			if resonance % COUNTER_EVERY == 0:
				verdict.counter = true
				posture -= COUNTER_DAMAGE
		ParryJudge.Result.GOOD:
			stats.goods += 1
			resonance = 0
			posture -= GOOD_DAMAGE
		ParryJudge.Result.HIT:
			stats.hits += 1
			resonance = 0
			hearts -= 1
		ParryJudge.Result.WHIFF:
			stats.whiffs += 1
			verdict.fooled = _is_fooled()
	posture = maxf(posture, 0.0)
	stats.best_resonance = maxi(stats.best_resonance, resonance)
	if result != ParryJudge.Result.WHIFF:
		verdict.hit = _open_hits.pop_front()
		if result != ParryJudge.Result.HIT:
			stats.add_offset(offset_ms)
			runner.cancel_swing(verdict.hit)
		if _open_hits.is_empty():
			attacking = false
			next_attack_ms = maxf(_now_ms, runner.last_contact_ms()) + runner.pattern.recovery_ms \
					+ randf_range(tuning.rest_min_ms, maxf(tuning.rest_min_ms, tuning.rest_max_ms))
	over = posture <= 0.0 or hearts <= 0
	judged.emit(verdict)
	if over:
		judge.reset()
		ended.emit(posture <= 0.0)


func _is_fooled() -> bool:
	if not attacking:
		return false
	for hit in runner.contacts.size():
		var since := _now_ms - tuning.input_offset_ms - runner.contacts[hit]
		if runner.pattern.kinds[hit] == AttackPattern.Kind.FEINT \
				and since >= -runner.pattern.swing_ms - tuning.good_early_ms and since <= FOOLED_AFTER_MS:
			return true
	return false
