class_name RecordsScreen
extends CanvasLayer
## 기록 화면. 왕의 검과 실력 등급, 날짜별 Perfect, 적마다 딴 별을 한 장에 보여 준다.

const MARGIN := 60.0
const STAR_ROW := 92.0

var _back := ColorRect.new()
var _title := Hud.label(64, Hud.GOLD)
var _scroll := ScrollContainer.new()
var _page := VBoxContainer.new()
var _close := Button.new()

var _summary := Control.new()
var _shard_count := _line(60, Hud.GOLD)
var _shard_hint := _line(34, Hud.PALE)
var _rank := _line(120, Hud.GOLD)
var _rank_detail := _line(36, Color.WHITE)
var _rank_next := _line(34, Hud.PALE)
var _best := _line(34, Hud.PALE)
var _chart := SkillChart.new()
var _stars_title := _line(40, Hud.PALE)
var _chapters := GridContainer.new()

var _shards := 0


func _ready() -> void:
	_back.color = Color(0.02, 0.028, 0.055)
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	_title.text = "기록"
	add_child(_title)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# 막대가 별을 가린다. 짧은 화면에서는 손으로 넘긴다.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 26)
	_scroll.add_child(_page)
	add_child(_scroll)
	MainMenu.dress_button(_close, 58)
	_close.text = "닫기"
	_close.pressed.connect(close)
	add_child(_close)

	_summary.custom_minimum_size.y = 584
	_summary.draw.connect(_draw_summary)
	var captions := [["왕의 검", 0], ["실력 등급", 236]]
	for caption: Array in captions:
		_put(_line(38, Hud.PALE, caption[0]), caption[1], 50)
	_put(_shard_count, 48, 76)
	_put(_shard_hint, 126, 48)
	_put(_rank, 282, 144)
	_put(_rank_detail, 430, 50)
	_put(_rank_next, 482, 46)
	_put(_best, 530, 46)
	_page.add_child(_summary)
	_page.add_child(_chart)
	_stars_title.custom_minimum_size.y = 56
	_page.add_child(_stars_title)
	_chapters.columns = 2
	_chapters.add_theme_constant_override("h_separation", 50)
	_chapters.add_theme_constant_override("v_separation", 30)
	_page.add_child(_chapters)
	for control: Control in [_summary, _chapters, _page]:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	visible = false


static func _line(font_size: int, color: Color, text := "") -> Label:
	var label := Hud.label(font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.text = text
	return label


## 검의 오른쪽에 놓인 글 한 줄.
func _put(label: Label, y: float, height: float) -> void:
	label.position = Vector2(330, y)
	label.size = Vector2(620, height)
	_summary.add_child(label)


func layout(size: Vector2, safe_top: float) -> void:
	Hud.place(_title, Rect2(0, safe_top + 20, size.x, 90))
	Hud.place(_close, Rect2(size.x / 2.0 - 230, size.y - 150, 460, 124))
	_scroll.position = Vector2(MARGIN, safe_top + 126)
	_scroll.size = Vector2(size.x - MARGIN * 2.0, size.y - 170 - _scroll.position.y)


func open(records: RecordBook, skill: SkillLog, enemies: Array[EnemyData]) -> void:
	_show_sword(records, enemies)
	_show_rank(skill)
	_chart.open(skill.days(SkillChart.MOST_DAYS))
	_show_stars(records, enemies)
	_scroll.scroll_vertical = 0
	visible = true


func close() -> void:
	visible = false


func _show_sword(records: RecordBook, enemies: Array[EnemyData]) -> void:
	_shards = records.shards(enemies)
	_shard_count.text = "조각 %d / %d" % [_shards, KingSword.SHARDS]
	_shard_hint.text = "남은 조각은 아직 어둠 속에 있다" if _shards < KingSword.SHARDS else "검이 온전해졌다"
	for i in enemies.size():
		if RecordBook.is_boss(enemies, i) and records.look(enemies[i].id).wins == 0:
			var known := i <= records.furthest(enemies)
			_shard_hint.text = "%s 다음 조각을 쥐고 있다" % (Korean.with_subject(enemies[i].display_name) if known else "챕터의 보스가")
			break
	_summary.queue_redraw()


func _show_rank(skill: SkillLog) -> void:
	var rank := skill.rank()
	_rank.text = SkillLog.title_of(rank)
	_best.visible = skill.best_rank() > rank and rank != SkillLog.UNRANKED
	_best.text = "최고 등급 %s" % SkillLog.title_of(skill.best_rank())
	if rank == SkillLog.UNRANKED:
		_rank_detail.text = "공격을 %d번 더 받아 내면 매긴다" % (SkillLog.ENOUGH - skill.counted())
		_rank_next.text = "끝까지 싸운 판만 센다"
		return
	_rank_detail.text = "최근 공격 %d번 중 Perfect %d%%" % [skill.counted(), skill.percent()]
	if rank + 1 < SkillLog.RANKS.size():
		var next := SkillLog.RANKS[rank + 1]
		_rank_next.text = "%s까지 %d%%p" % [next.title, next.from - skill.percent()]
	else:
		_rank_next.text = "더 오를 곳이 없다"


func _show_stars(records: RecordBook, enemies: Array[EnemyData]) -> void:
	_stars_title.text = "별 %d / %d" % [records.total_stars(enemies), enemies.size() * RecordBook.STARS]
	for old in _chapters.get_children():
		old.free()
	var furthest := records.furthest(enemies)
	var from := 0
	for i in enemies.size():
		if RecordBook.is_boss(enemies, i):
			_chapters.add_child(_chapter_list(records, enemies, from, i, furthest))
			from = i + 1


## 챕터 하나의 적과 별. 아직 만나지 못한 적은 이름을 숨긴다.
func _chapter_list(records: RecordBook, enemies: Array[EnemyData], from: int, to: int, furthest: int) -> Control:
	var list := Control.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.custom_minimum_size.y = 56 + (to - from + 1) * STAR_ROW
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	var header := _line(34, Color(Hud.PALE, 0.75), enemies[from].chapter.title)
	header.size = Vector2(440, 48)
	list.add_child(header)
	for i in range(from, to + 1):
		var y := 56 + (i - from) * STAR_ROW
		var entry := records.look(enemies[i].id)
		var known := i <= furthest
		var name_label := _line(36, Color.WHITE if known else Color(Hud.PALE, 0.5), enemies[i].display_name if known else "???")
		name_label.position = Vector2(0, y)
		name_label.size = Vector2(300, 46)
		list.add_child(name_label)
		var tally := _line(28, Color(Hud.PALE, 0.75), "%d전 %d승" % [entry.tries, entry.wins] if entry.tries > 0 else "")
		tally.position = Vector2(0, y + 42)
		tally.size = Vector2(300, 36)
		list.add_child(tally)
	list.draw.connect(func() -> void:
		for i in range(from, to + 1):
			var earned := records.look(enemies[i].id).stars()
			for n in earned.size():
				Hud.draw_star(list, Vector2(list.size.x - 118 + n * 50, 56 + (i - from) * STAR_ROW + 40), 21.0, earned[n]))
	return list


func _draw_summary() -> void:
	KingSword.draw(_summary, _shards, Vector2(140, 576), 570.0)
	_summary.draw_line(Vector2(330, 206), Vector2(_summary.size.x, 206), Color(Hud.PALE, 0.22), 2.0)
