class_name Battle
extends Node2D
## 전투 진행: 공격 예약 → 판정 → 균형 붕괴 → 처형 → 봉화 점화 → 다시.

enum Phase { FIGHT, BROKEN, EXECUTE, CLEAR }

## 접점은 화면 높이의 이 비율에 고정된다.
const CONTACT_HEIGHT := 0.585
const FIRST_ATTACK_DELAY_MS := 900.0
const PERFECT_DAMAGE := 3.0
const GOOD_DAMAGE := 1.0
## 균형이 무너진 직후의 연타가 처형으로 새지 않게 막는 시간.
const EXECUTE_GUARD_MS := 380.0
const IGNITE_DELAY_MS := 950.0
const RESULT_DELAY_MS := 2000.0
const RETRY_GUARD_MS := 500.0

@export var tuning: CombatTuning
@export var pattern: AttackPattern
@export var options: FeedbackOptions
@export_group("Feedback")
@export var good: FeedbackProfile
@export var perfect: FeedbackProfile
@export var execute: FeedbackProfile
@export var hurt: FeedbackProfile

var clock := CombatClock.new()
var judge: ParryJudge
var stats := BattleStats.new()
var phase := Phase.FIGHT
var resonance := 0
var posture := 0.0

var _runner := AttackRunner.new()
var _attacking := false
var _next_attack_ms := 0.0
var _phase_ms := 0.0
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
	judge = ParryJudge.new(tuning)
	judge.judged.connect(_on_judged)
	_runner.glinted.connect(_on_glinted)
	_runner.swung.connect(func() -> void: _sfx.play(&"swing", -5.0))
	_sfx.options = options
	_feedback.options = options
	_feedback.sfx = _sfx
	_feedback.world = _world
	_panel.setup({
		"판정": tuning, "공격 박자": pattern, "Perfect": perfect, "Good": good,
		"처형": execute, "피격": hurt, "설정": options,
	}, tuning, stats)
	_panel.closed.connect(_set_paused.bind(false))
	_hud.tune_pressed.connect(func() -> void:
		_set_paused(true)
		_panel.open())
	get_viewport().size_changed.connect(_layout)
	_layout()
	start_round()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			clock.pause()
		NOTIFICATION_APPLICATION_RESUMED:
			if not _paused:
				clock.resume()


func start_round() -> void:
	judge.reset()
	stats.next_round()
	phase = Phase.FIGHT
	posture = tuning.posture_max
	resonance = 0
	_attacking = false
	_next_attack_ms = clock.now_ms() + FIRST_ATTACK_DELAY_MS
	_ignited = false
	_feedback.reset()
	_stage.reset()
	_enemy.reset()
	_knight.reset()
	_hud.reset()
	if stats.rounds == 1:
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
		Phase.FIGHT:
			judge.tap(now)
		Phase.BROKEN:
			if now - _phase_ms > EXECUTE_GUARD_MS:
				_begin_execute(now)
		Phase.CLEAR:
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
			_update_fight(now)
		Phase.EXECUTE:
			_update_execute(now)
	var visual_dt := _feedback.tick(delta)
	_stage.tick(visual_dt)
	_enemy.tick(now, visual_dt)
	_knight.tick(now)


func _update_fight(now: float) -> void:
	if not _attacking and now >= _next_attack_ms:
		_attacking = true
		_runner.begin(pattern, now)
		judge.add_contact(_runner.contact_ms)
		_enemy.begin_attack(pattern, _runner.contact_ms)
	if _attacking:
		_runner.update(now)
	judge.update(now)


func _on_glinted() -> void:
	_enemy.glint(clock.now_ms())
	_sfx.play(&"glint", -9.0)


func _on_judged(result: ParryJudge.Result, offset_ms: float) -> void:
	var now := clock.now_ms()
	_hud.show_judgement(result, offset_ms)
	match result:
		ParryJudge.Result.PERFECT:
			stats.perfects += 1
			resonance += 1
			_parried(now, perfect, PERFECT_DAMAGE, offset_ms)
		ParryJudge.Result.GOOD:
			stats.goods += 1
			resonance = 0
			_parried(now, good, GOOD_DAMAGE, offset_ms)
		ParryJudge.Result.WHIFF:
			stats.whiffs += 1
			_knight.whiff(now, tuning.whiff_lock_ms)
			_sfx.play(&"whiff", -2.0)
		ParryJudge.Result.HIT:
			stats.hits += 1
			resonance = 0
			_knight.hurt(now)
			_feedback.play_hurt(hurt)
			_schedule_next(now)
	stats.best_resonance = maxi(stats.best_resonance, resonance)
	_hud.set_resonance(resonance)


func _parried(now: float, profile: FeedbackProfile, damage: float, offset_ms: float) -> void:
	stats.add_offset(offset_ms)
	_runner.cancel_cues()
	_hud.set_prompt("")
	_enemy.deflected(now, profile.hitstop_ms, profile.recoil)
	_knight.parry(now, profile.hitstop_ms)
	_feedback.play_parry(profile, profile == perfect, resonance)
	posture = maxf(posture - damage, 0.0)
	_hud.set_posture(posture / tuning.posture_max)
	if posture > 0.0:
		_schedule_next(now)
		return
	phase = Phase.BROKEN
	_phase_ms = now
	_enemy.kneel(now + profile.hitstop_ms + 90.0)
	_sfx.play(&"stagger", -3.0)
	_hud.set_prompt("탭하여 처형")


func _schedule_next(now: float) -> void:
	_attacking = false
	_next_attack_ms = maxf(now, _runner.contact_ms) + pattern.recovery_ms \
			+ randf_range(tuning.rest_min_ms, maxf(tuning.rest_min_ms, tuning.rest_max_ms))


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
		_hud.show_result(stats)
		_hud.set_prompt("탭하여 다시")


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
	var safe_top := 0.0
	if OS.has_feature("mobile"):
		safe_top = DisplayServer.get_display_safe_area().position.y * size.y / DisplayServer.window_get_size().y
	_hud.layout(size, origin.y, safe_top)
	_panel.layout(safe_top)
