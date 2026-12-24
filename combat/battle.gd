class_name Battle
extends Node2D
## 전투 진행: 승부(Duel)의 결과를 화면과 소리로 옮기고, 처형 → 봉화 → 다음 적으로 잇는다.

enum Phase { READY, FIGHT, BROKEN, EXECUTE, CLEAR, DEFEAT }

## 접점은 화면 높이의 이 비율에 고정된다.
const CONTACT_HEIGHT := 0.585
## 균형이 무너진 직후의 연타가 처형으로 새지 않게 막는 시간.
const EXECUTE_GUARD_MS := 380.0
const IGNITE_DELAY_MS := 950.0
const RESULT_DELAY_MS := 2000.0
## 결과 화면을 연타로 넘기지 않게 막는 시간. 재도전은 1초 안에 되어야 한다.
const RETRY_GUARD_MS := 500.0

@export var tuning: CombatTuning
@export var enemies: Array[EnemyData] = []
@export var options: FeedbackOptions
@export_group("Feedback")
@export var good: FeedbackProfile
@export var perfect: FeedbackProfile
@export var execute: FeedbackProfile
@export var hurt: FeedbackProfile
@export var roar: FeedbackProfile

var clock := CombatClock.new()
var duel: Duel
var stats := BattleStats.new()
var records := RecordBook.new()
var phase := Phase.READY
var enemy_index := 0

var _phase_ms := 0.0
var _roar_ms := INF
var _ignited := false
var _paused := false

@onready var _world: Node2D = $World
@onready var _stage: Stage = $World/Stage
@onready var _enemy: Enemy = $World/Enemy
@onready var _knight: Knight = $World/Knight
@onready var _feedback: FeedbackPlayer = $World/Feedback
@onready var _sfx: Sfx = $Sfx
@onready var _hud: Hud = $Hud
@onready var _panel: TuningPanel = $TuningPanel


func _ready() -> void:
	# 터치를 프레임 끝까지 모으지 않고 들어오는 즉시 받는다.
	Input.use_accumulated_input = false
	_sfx.options = options
	_feedback.options = options
	_feedback.sfx = _sfx
	_feedback.world = _world
	_panel.setup(_tunable_sections(), tuning, stats, enemies)
	_panel.closed.connect(_set_paused.bind(false))
	_panel.enemy_chosen.connect(func(index: int) -> void:
		enemy_index = index
		start_round())
	_hud.tune_pressed.connect(func() -> void:
		_set_paused(true)
		_panel.open())
	get_viewport().size_changed.connect(_layout)
	_layout()
	start_round()
	_wait_for_first_tap()


func _tunable_sections() -> Dictionary:
	var sections := {"판정": tuning}
	for enemy in enemies:
		var parts := enemy.phases()
		for i in parts.size():
			var title := enemy.display_name if i == 0 else "%s %d단계" % [enemy.display_name, i + 1]
			sections[title] = parts[i]
			for pattern in parts[i].all_patterns():
				sections["%s · %s" % [title, pattern.title]] = pattern
	sections.merge({"Perfect": perfect, "Good": good, "처형": execute, "피격": hurt, "포효": roar, "설정": options})
	return sections


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			clock.pause()
		NOTIFICATION_APPLICATION_RESUMED:
			if not _paused:
				clock.resume()


func start_round() -> void:
	var enemy := enemies[enemy_index]
	stats.next_round()
	duel = Duel.new(enemy, tuning, stats, clock.now_ms())
	duel.attack_started.connect(func() -> void: _enemy.begin_attack(duel.runner))
	duel.runner.glinted.connect(_on_glinted)
	duel.runner.swung.connect(func(_hit: int) -> void: _sfx.play(&"swing", -5.0, duel.enemy.weapon_pitch))
	duel.judged.connect(_on_judged)
	duel.ended.connect(_on_ended)
	duel.phase_changed.connect(_on_phase_changed)
	phase = Phase.FIGHT
	_roar_ms = INF
	_ignited = false
	_feedback.reset()
	_stage.reset()
	_enemy.setup(enemy)
	_knight.reset()
	_hud.reset(enemy.display_name, Duel.HEARTS, enemy.phases().size())


## 게임을 켠 직후에는 탭할 때까지 적이 공격하지 않는다.
## 안드로이드가 처음 실행할 때 띄우는 전체 화면 안내에 가려진 채로 맞지 않게 한다.
func _wait_for_first_tap() -> void:
	phase = Phase.READY
	_hud.set_prompt("탭하여 시작")


func _begin_fight(now: float) -> void:
	phase = Phase.FIGHT
	duel.next_attack_ms = now + Duel.FIRST_ATTACK_DELAY_MS
	_hud.set_prompt("칼이 맞닿는 순간 탭!")


func _input(event: InputEvent) -> void:
	if _paused:
		return
	if event is InputEventScreenTouch and event.pressed and not _hud.owns_touch(event.position):
		tap()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		tap()


func tap() -> void:
	var now := clock.now_ms()
	match phase:
		Phase.READY:
			_begin_fight(now)
		Phase.FIGHT:
			duel.tap(now)
		Phase.BROKEN:
			if now - _phase_ms > EXECUTE_GUARD_MS:
				_begin_execute(now)
		Phase.CLEAR:
			if now - _phase_ms > RETRY_GUARD_MS:
				enemy_index = (enemy_index + 1) % enemies.size()
				start_round()
		Phase.DEFEAT:
			if now - _phase_ms > RETRY_GUARD_MS:
				start_round()


func _process(delta: float) -> void:
	if _paused:
		return
	if clock.manual:
		clock.advance(delta * 1000.0)
	var now := clock.now_ms()
	match phase:
		Phase.FIGHT:
			duel.update(now)
			if now >= _roar_ms:
				_roar_ms = INF
				_feedback.play_roar(roar)
				_hud.begin_phase(duel.enemy.phases().size())
				_hud.set_hearts(duel.hearts)
		Phase.EXECUTE:
			_update_execute(now)
	var visual_dt := _feedback.tick(delta)
	_stage.tick(visual_dt)
	for figure: Figure in [_enemy, _knight]:
		figure.set_daylight(_stage.daylight())
	_enemy.tick(now, visual_dt)
	_knight.tick(now)


func _on_glinted(order: int) -> void:
	_enemy.glint(clock.now_ms(), order)
	# 연타를 예고하는 소리는 한 음씩 올라가 횟수를 귀로도 셀 수 있다.
	_sfx.play(&"glint", -9.0, duel.enemy.weapon_pitch * pow(2.0, order * 3.0 / 12.0))


func _on_judged(verdict: Duel.Verdict) -> void:
	var now := clock.now_ms()
	_hud.show_verdict(verdict)
	_hud.set_resonance(duel.resonance)
	match verdict.result:
		ParryJudge.Result.PERFECT:
			_parried(now, perfect, verdict)
		ParryJudge.Result.GOOD:
			_parried(now, good, verdict)
		ParryJudge.Result.WHIFF:
			_knight.whiff(now, tuning.whiff_lock_ms)
			_sfx.play(&"whiff", -2.0)
		ParryJudge.Result.HIT:
			_knight.hurt(now)
			_feedback.play_hurt(hurt)
			_hud.set_hearts(duel.hearts)


func _parried(now: float, profile: FeedbackProfile, verdict: Duel.Verdict) -> void:
	_hud.set_prompt("")
	_hud.set_posture(duel.posture_ratio())
	_enemy.deflected(now, verdict.hit, profile.hitstop_ms, profile.recoil * (1.5 if verdict.counter else 1.0))
	_knight.parry(now, profile.hitstop_ms, verdict.counter)
	_feedback.play_parry(profile, profile == perfect, duel.resonance)
	if verdict.counter:
		_feedback.play_counter(profile, profile.hitstop_ms + Knight.COUNTER_DELAY_MS)


## 보스는 한 번 무릎을 꿇었다가 포효하며 일어난다.
func _on_phase_changed() -> void:
	var now := clock.now_ms()
	_roar_ms = now + Enemy.BREAK_MS
	_enemy.break_phase(now + perfect.hitstop_ms + 60.0, _roar_ms, duel.enemy)
	_sfx.play(&"stagger", -3.0, 0.8)


func _on_ended(won: bool) -> void:
	var now := clock.now_ms()
	_phase_ms = now
	if won:
		phase = Phase.BROKEN
		_enemy.kneel(now + perfect.hitstop_ms + 90.0)
		_sfx.play(&"stagger", -3.0)
		_hud.set_prompt("탭하여 처형")
		return
	phase = Phase.DEFEAT
	_knight.fall(now)
	_sfx.play(&"stagger", -6.0, 0.8)
	_hud.show_defeat(stats, duel.progress(), _submit_record(false))
	_hud.set_prompt("탭하여 다시")


func _submit_record(won: bool) -> RecordBook.Entry:
	return records.submit(enemies[enemy_index].id, won, duel.progress(), stats.perfect_ratio())


func _begin_execute(now: float) -> void:
	phase = Phase.EXECUTE
	_phase_ms = now
	_hud.set_prompt("")
	_knight.execute(now)
	_feedback.play_execute(execute)


func _update_execute(now: float) -> void:
	var elapsed := now - _phase_ms
	if elapsed >= FeedbackPlayer.EXECUTE_BOOM_MS:
		_enemy.die()
	if elapsed >= IGNITE_DELAY_MS and not _ignited:
		_ignited = true
		_stage.ignite()
		_sfx.play(&"ignite", -2.0)
	if elapsed >= RESULT_DELAY_MS:
		phase = Phase.CLEAR
		_phase_ms = now
		_hud.show_victory(stats, _submit_record(true))
		_hud.set_prompt("탭하여 다음 적" if enemy_index + 1 < enemies.size() else "탭하여 처음부터")


func _set_paused(paused: bool) -> void:
	_paused = paused
	if paused:
		clock.pause()
	else:
		clock.resume()


func _layout() -> void:
	var size := get_viewport_rect().size
	var origin := Vector2(size.x / 2.0, size.y * CONTACT_HEIGHT)
	_feedback.world_origin = origin
	_world.position = origin
	_stage.layout(size, origin)
	var safe_top := 0.0
	if OS.has_feature("mobile"):
		safe_top = DisplayServer.get_display_safe_area().position.y * size.y / DisplayServer.window_get_size().y
	_hud.layout(size, origin.y, safe_top)
	_panel.layout(safe_top)
