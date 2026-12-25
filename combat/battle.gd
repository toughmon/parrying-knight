class_name Battle
extends Node2D
## 전투 진행: 승부(Duel)의 결과를 화면과 소리로 옮기고, 메인 화면 → 전투 → 처형 → 봉화 → (검 조각, 새 동료) → 다음 적으로 잇는다.

enum Phase { MENU, FIGHT, BROKEN, EXECUTE, CLEAR, FORGING, ARRIVAL, DEFEAT }

## 접점은 화면 높이의 이 비율에 고정된다.
const CONTACT_HEIGHT := 0.585
## 균형이 무너진 직후의 연타가 처형으로 새지 않게 막는 시간.
const EXECUTE_GUARD_MS := 380.0
const IGNITE_DELAY_MS := 950.0
const RESULT_DELAY_MS := 2000.0
## 결과 화면을 연타로 넘기지 않게 막는 시간. 재도전은 1초 안에 되어야 한다.
const RETRY_GUARD_MS := 500.0
## 배경의 소실선 높이. 메인 화면에서 적은 이 점을 향해 물러나 작게 서 있다.
const VANISH_HEIGHT := 0.35
const FEET_HEIGHT := 0.65
const AFAR := 0.68
## 메인 화면에서 기사가 내려가 있는 거리. 상대의 이름과 기록을 가리지 않는다.
const KNIGHT_LOW := 120.0
## 시작을 누르면 적이 걸어 나오는 시간. 첫 공격보다 짧아야 한다.
const APPROACH_S := 0.6
## 메인 화면에서 고른 캐릭터를 비추는 불빛. 바꾼 순간에는 더 밝다.
const TORCH := Color(4.4, 3.2, 2.0)
const TORCH_FLASH := 1.2

@export var tuning: CombatTuning
@export var enemies: Array[EnemyData] = []
@export var fighters: Array[FighterData] = []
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
var skill := SkillLog.new()
var phase := Phase.MENU
## 미리 정해 두지 않으면, 켤 때 도전할 수 있는 가장 뒤의 적이 된다.
var enemy_index := -1
var fighter_index := 0
## 검 조각이나 새 동료의 장면이 끝난 뒤 다음 적으로 이어 갈지. 아니면 메인 화면으로 간다.
var _scene_after_win := false

var _phase_ms := 0.0
var _roar_ms := INF
var _ignited := false
var _paused := false
## 적이 다가온 정도. 메인 화면에서는 0, 싸울 때는 1이다.
var _near := 0.0
var _torch_flash := 0.0
var _fighter_open := true
## 방금 끝난 판에서 최고 실력 등급이 올랐는가.
var _rank_up := false

@onready var _world: Node2D = $World
@onready var _stage: Stage = $World/Stage
@onready var _enemy: Enemy = $World/Enemy
@onready var _knight: Knight = $World/Knight
@onready var _feedback: FeedbackPlayer = $World/Feedback
@onready var _sfx: Sfx = $Sfx
@onready var _hud: Hud = $Hud
@onready var _menu: MainMenu = $MainMenu
@onready var _arrival: Arrival = $Arrival
@onready var _forging: Forging = $Forging
@onready var _records_screen: RecordsScreen = $RecordsScreen
@onready var _panel: TuningPanel = $TuningPanel


func _ready() -> void:
	# 터치를 프레임 끝까지 모으지 않고 들어오는 즉시 받는다.
	Input.use_accumulated_input = false
	_sfx.options = options
	_feedback.options = options
	_feedback.sfx = _sfx
	_feedback.world = _world
	_panel.setup(_tunable_sections(), tuning, stats, enemies, records)
	_panel.closed.connect(func() -> void:
		_set_paused(false)
		if phase == Phase.MENU:
			_show_fighter())
	_panel.enemy_chosen.connect(func(index: int) -> void:
		enemy_index = index
		start_round())
	_hud.tune_pressed.connect(_open_panel)
	_hud.menu_pressed.connect(open_menu)
	# 별이 하나씩 박힐 때마다 소리가 한 음씩 올라간다.
	_hud.star_lit.connect(func(order: int) -> void: _sfx.play(&"ring", -7.0, pow(2.0, order * 4.0 / 12.0)))
	_arrival.revealed.connect(_on_revealed)
	_arrival.chosen.connect(_on_companion_chosen)
	_forging.joined.connect(_on_joined)
	_forging.finished.connect(_after_scene)
	_menu.tune_pressed.connect(_open_panel)
	_menu.start_pressed.connect(tap)
	_menu.records_pressed.connect(func() -> void:
		_sfx.play(&"glint", -12.0, 0.7)
		_records_screen.open(records, skill, enemies))
	_menu.browsed.connect(browse)
	_menu.fighter_browsed.connect(browse_fighter)
	get_viewport().size_changed.connect(_layout)
	if enemy_index < 0:
		enemy_index = records.furthest(enemies)
	_restore_fighter()
	open_menu()
	_layout()


func _tunable_sections() -> Dictionary:
	var sections := {"판정": tuning}
	for fighter in fighters:
		sections[fighter.display_name] = fighter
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
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if not _go_back():
				get_tree().quit()


## 안드로이드의 뒤로 가기와 키보드의 Esc. 더 돌아갈 곳이 없으면 false.
func _go_back() -> bool:
	if _panel.visible:
		_panel.close()
	elif _records_screen.visible:
		_records_screen.close()
	elif phase == Phase.FORGING and not _forging.is_joined():
		_forging.skip()
	elif phase == Phase.ARRIVAL and not _arrival.is_revealed():
		_arrival.skip()
	elif phase != Phase.MENU:
		open_menu()
	else:
		return false
	return true


func _open_panel() -> void:
	_set_paused(true)
	_panel.open()


## 메인 화면. 도전할 적이 뒤쪽에 서서 기다린다. 이미 이긴 적이면 봉화가 켜져 있다.
## 아직 보지 못한 검 조각이나 새 동료가 있으면 먼저 보여 준다.
func open_menu() -> void:
	if _begin_scene(false):
		return
	phase = Phase.MENU
	_roar_ms = INF
	_near = 0.0
	_feedback.reset()
	_knight.reset()
	_knight.visible = true
	_enemy.visible = true
	_arrival.close()
	_forging.close()
	_hud.visible = false
	_show_opponent()
	_show_fighter()
	_menu.open()


func browse(step: int) -> void:
	var index := clampi(enemy_index + step, 0, records.furthest(enemies))
	if phase != Phase.MENU or index == enemy_index:
		return
	enemy_index = index
	_sfx.play(&"swing", -9.0, enemies[index].weapon_pitch)
	_show_opponent()


func _show_opponent() -> void:
	var enemy := enemies[enemy_index]
	_stage.set_chapter(enemy.chapter)
	_stage.reset(records.look(enemy.id).wins > 0)
	_enemy.setup(enemy)
	_menu.show_opponent(enemies, enemy_index, records)


## 끝에서 처음으로 이어진다. 아직 합류하지 않은 캐릭터도 넘겨 볼 수 있지만 싸울 수는 없고, 고른 것으로 남기지 않는다.
func browse_fighter(step: int) -> void:
	if phase != Phase.MENU:
		return
	fighter_index = posmod(fighter_index + step, fighters.size())
	_show_fighter()
	if _fighter_open:
		records.choose_fighter(fighters[fighter_index].id)
	_sfx.play(&"glint", -12.0, 0.8 if _fighter_open else 0.5)
	_torch_flash = 1.0


func _show_fighter() -> void:
	var fighter := fighters[fighter_index]
	_fighter_open = records.is_open(fighter, enemies)
	_knight.setup(fighter)
	_menu.show_fighter(fighter, _fighter_open, records.goal(fighters, enemies).fighter == fighter, records.total_stars(enemies))


## 마지막으로 고른 캐릭터로 되돌린다. 고른 적이 없거나 잠겨 있으면 기사다.
func _restore_fighter() -> void:
	fighter_index = 0
	for i in fighters.size():
		if fighters[i].id == records.chosen_fighter() and records.is_open(fighters[i], enemies):
			fighter_index = i
	_show_fighter()


## 이기고 나서 보여 줄 장면이 남아 있는가.
func _has_scene() -> bool:
	return records.forged < records.shards(enemies) or records.newcomer(fighters, enemies) != null


## 켜진 봉화 앞에서, 검 조각이 붙거나 새 동료가 다가온다. 남은 장면이 없으면 false.
func _begin_scene(after_win: bool) -> bool:
	if not _has_scene():
		return false
	_scene_after_win = after_win
	_roar_ms = INF
	_feedback.reset()
	_stage.set_chapter(enemies[_last_beaten()].chapter)
	_stage.reset(true)
	# 켜자마자 만나는 때에는 아직 적을 불러오지 않았다.
	_enemy.setup(enemies[enemy_index])
	_enemy.visible = false
	_knight.visible = false
	_hud.visible = false
	_menu.visible = false
	_arrival.close()
	_forging.close()
	_sfx.play(&"swing", -14.0, 0.6)
	if records.forged < records.shards(enemies):
		phase = Phase.FORGING
		_forging.open(records.forged + 1)
	else:
		phase = Phase.ARRIVAL
		_arrival.open(records.newcomer(fighters, enemies))
	return true


func _on_joined() -> void:
	records.forged += 1
	_sfx.play(&"execute", -7.0, 1.25)
	_sfx.play(&"ring", -5.0, 0.8)


func _after_scene() -> void:
	if _scene_after_win:
		_move_on()
	else:
		open_menu()


func _on_revealed() -> void:
	records.meet(_arrival.fighter)
	_sfx.play(&"ignite", -3.0)
	_sfx.play(&"ring", -6.0)


## 새 캐릭터는 방금 이긴 적과 써 본다. 박자를 아는 상대라야 무엇이 다른지 느껴진다.
func _on_companion_chosen(try_now: bool) -> void:
	if try_now:
		enemy_index = _last_beaten()
		fighter_index = fighters.find(_arrival.fighter)
		records.choose_fighter(_arrival.fighter.id)
		_show_fighter()
		start_round()
		_hud.appear()
	else:
		_after_scene()


## 지금 적이나 그 앞에서, 마지막으로 이긴 적.
func _last_beaten() -> int:
	for i in range(enemy_index, 0, -1):
		if records.look(enemies[i].id).wins > 0:
			return i
	return 0


## 이긴 뒤에 이어질 곳. 검 조각, 새 동료, 다음 적, 메인 화면 순서로 찾는다.
func _move_on() -> void:
	if _begin_scene(true):
		return
	if enemy_index + 1 < enemies.size():
		enemy_index += 1
		start_round()
	else:
		open_menu()


func start_round() -> void:
	# 조절 패널에서는 잠긴 캐릭터를 보던 중에도 싸움을 시작할 수 있다.
	if not _fighter_open:
		_restore_fighter()
	var enemy := enemies[enemy_index]
	stats.next_round()
	duel = Duel.new(enemy, tuning, stats, clock.now_ms(), fighters[fighter_index])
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
	_stage.set_chapter(enemy.chapter)
	_stage.reset()
	_enemy.setup(enemy)
	_knight.reset()
	_knight.visible = true
	_enemy.visible = true
	_menu.close()
	_arrival.close()
	_forging.close()
	_hud.visible = true
	_hud.reset(enemy.display_name, Duel.HEARTS, enemy.phases().size(), duel.fighter.counter_every)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_go_back()
	if _paused or _records_screen.visible:
		return
	# 메인 화면에서는 버튼만 듣는다. 빈 곳을 스쳤다고 싸움이 시작되면 안 된다.
	if event is InputEventScreenTouch and event.pressed and phase != Phase.MENU and not _hud.owns_touch(event.position):
		tap()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				if phase == Phase.ARRIVAL and _arrival.is_revealed():
					_arrival.choose(true)
				else:
					tap()
			KEY_LEFT:
				browse(-1)
			KEY_RIGHT:
				browse(1)
			KEY_UP:
				browse_fighter(-1)
			KEY_DOWN:
				browse_fighter(1)


func tap() -> void:
	var now := clock.now_ms()
	match phase:
		Phase.MENU:
			if not _fighter_open:
				return
			_sfx.play(&"glint", -6.0)
			start_round()
			_hud.appear()
			_hud.set_prompt("칼이 맞닿는 순간 탭!")
		Phase.FIGHT:
			duel.tap(now)
		Phase.BROKEN:
			if now - _phase_ms > EXECUTE_GUARD_MS:
				_begin_execute(now)
		Phase.CLEAR:
			if now - _phase_ms > RETRY_GUARD_MS:
				_move_on()
		Phase.FORGING:
			_forging.skip()
		Phase.ARRIVAL:
			_arrival.skip()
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
	_near = move_toward(_near, 0.0 if phase == Phase.MENU else 1.0, delta / APPROACH_S)
	_torch_flash = move_toward(_torch_flash, 0.0, delta * 3.0)
	_place_figures()
	_arrival.tick(delta)
	_forging.tick(delta)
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
	var record := _submit_record(false)
	_hud.show_defeat(stats, duel.progress(), record, records.goal(fighters, enemies), skill, _rank_up)
	_hud.set_prompt("탭하여 다시")


func _submit_record(won: bool) -> RecordBook.Entry:
	_rank_up = skill.submit(stats)
	return records.submit(enemies[enemy_index].id, won, duel.progress(), stats.perfect_ratio(), stats.hits == 0)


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
		var record := _submit_record(true)
		_hud.show_victory(enemies[enemy_index].display_name, stats, record, records.goal(fighters, enemies, record.fresh.count(true)),
				SkillLog.title_of(skill.rank()) if _rank_up else "")
		if _has_scene():
			_hud.set_prompt("탭하여 계속")
		else:
			_hud.set_prompt("탭하여 다음 적" if enemy_index + 1 < enemies.size() else "탭하여 메인으로")


func _set_paused(paused: bool) -> void:
	_paused = paused
	if paused:
		clock.pause()
	else:
		clock.resume()


## 물러나 있을 때는 소실선 쪽으로 줄여, 발이 바닥을 딛은 채 멀리 서 있게 한다.
func _place_figures() -> void:
	var near := smoothstep(0.0, 1.0, _near)
	var grow := lerpf(AFAR, 1.0, near)
	var vanish := Vector2(0, get_viewport_rect().size.y * (VANISH_HEIGHT - CONTACT_HEIGHT))
	_enemy.scale = Vector2.ONE * grow
	_enemy.position = vanish * (1.0 - grow)
	_knight.position.y = KNIGHT_LOW * (1.0 - near)
	# 어두운 무대에서도 누구를 골랐는지 보여야 한다. 봉화가 켜져 있으면 그만큼 덜 비춘다.
	var torch := Color.WHITE.lerp(TORCH, 1.0 - 0.9 * _stage.daylight()) * (1.0 + TORCH_FLASH * _torch_flash)
	_knight.set_torch(Color.WHITE.lerp(torch, 1.0 - near) if _fighter_open else Arrival.SILHOUETTE)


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
	_menu.layout(size, size.y * lerpf(VANISH_HEIGHT, FEET_HEIGHT, AFAR), safe_top)
	_arrival.layout(size, safe_top)
	_forging.layout(size, safe_top)
	_records_screen.layout(size, safe_top)
	_panel.layout(safe_top)
