class_name Duel
extends RefCounted
## 적 하나와의 승부 규칙. 균형, 하트, 공명, 다음 공격의 시각을 정한다.
## 화면을 전혀 모르므로 봇 시뮬레이션도 게임과 똑같은 규칙으로 돌아간다.

signal attack_started
signal judged(verdict: Verdict)
signal ended(won: bool)
## 보스의 균형이 무너져 다음 단계로 넘어갔다. enemy는 이미 새 단계의 것이다.
signal phase_changed

const HEARTS := 3
const FIRST_ATTACK_DELAY_MS := 900.0
## 단계가 바뀔 때 무릎을 꿇었다 일어나 포효하는 시간. 이 동안은 공격하지 않는다.
const PHASE_BREAK_MS := 2300.0
## 단계를 넘기면 되찾는 하트.
const PHASE_HEAL := 1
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
var fighter: FighterData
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
var _finale_shown := false
## 지금까지 넘긴 단계의 균형과 전체 단계의 균형.
var _broken_posture := 0.0
var _total_posture := 0.0
var _repeats := 0
var _now_ms := 0.0


func _init(new_enemy: EnemyData, new_tuning: CombatTuning, new_stats: BattleStats, now_ms: float, new_fighter := FighterData.new()) -> void:
	enemy = new_enemy
	fighter = new_fighter
	tuning = new_tuning
	stats = new_stats
	posture = enemy.posture_max
	for part in enemy.phases():
		_total_posture += part.posture_max
	next_attack_ms = now_ms + FIRST_ATTACK_DELAY_MS
	judge = ParryJudge.new(tuning)
	judge.judged.connect(_on_judged)


func posture_ratio() -> float:
	return posture / enemy.posture_max


## 모든 단계를 통틀어 균형을 얼마나 무너뜨렸는지. 1이면 승리.
func progress() -> float:
	return (_broken_posture + enemy.posture_max - posture) / _total_posture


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
	var in_finale := enemy.finale != null and posture <= enemy.finale_below
	if in_finale and not _finale_shown:
		_finale_shown = true
		pick = enemy.finale
	elif _last_pattern and enemy.patterns.size() > 1:
		var pool := enemy.all_patterns() if in_finale else enemy.patterns
		var choices := pool.filter(func(p: AttackPattern) -> bool: return _repeats < 2 or p != _last_pattern)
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
			stats.marks += "P"
			posture -= fighter.perfect_damage
			_resonate(verdict)
		ParryJudge.Result.GOOD:
			stats.goods += 1
			stats.marks += "G"
			posture -= fighter.good_damage
			if fighter.good_resonates:
				_resonate(verdict)
			else:
				resonance = 0
		ParryJudge.Result.HIT:
			stats.hits += 1
			stats.marks += "H"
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
	over = hearts <= 0 or (posture <= 0.0 and enemy.next_phase == null)
	judged.emit(verdict)
	if over:
		judge.reset()
		ended.emit(posture <= 0.0)
	elif posture <= 0.0:
		_enter_next_phase()


## 공명을 하나 쌓는다. 다 차면 스스로 반격한다.
func _resonate(verdict: Verdict) -> void:
	resonance += 1
	if resonance % fighter.counter_every == 0:
		verdict.counter = true
		posture -= fighter.counter_damage


## 이어지던 연타는 끊긴다.
func _enter_next_phase() -> void:
	_broken_posture += enemy.posture_max
	enemy = enemy.next_phase
	posture = enemy.posture_max
	hearts = mini(hearts + PHASE_HEAL, HEARTS)
	judge.reset()
	_open_hits.clear()
	attacking = false
	_last_pattern = null
	_repeats = 0
	next_attack_ms = _now_ms + PHASE_BREAK_MS
	phase_changed.emit()


func _is_fooled() -> bool:
	if not attacking:
		return false
	for hit in runner.contacts.size():
		var since := _now_ms - tuning.input_offset_ms - runner.contacts[hit]
		if runner.pattern.kinds[hit] == AttackPattern.Kind.FEINT \
				and since >= -runner.pattern.swing_ms - tuning.good_early_ms and since <= FOOLED_AFTER_MS:
			return true
	return false
