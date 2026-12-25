class_name TuningPanel
extends CanvasLayer
## 기기에서 바로 수치를 바꾸는 패널. 리소스의 @export_range와 LABELS를 읽어 스스로 만든다.

signal closed
signal enemy_chosen(index: int)

const SAVE_PATH := "user://tuning.cfg"
## 버전 2부터는 기본값과 다른 값만 저장한다. 그래야 data/의 기본값을 고쳤을 때 게임에 반영된다.
const SAVE_VERSION := 2
const SAVE_INFO := "저장"

## 테스트에서는 꺼서 저장된 값이 섞이지 않게 한다.
static var persist := true

## 제목 → Resource
var _sections := {}
var _defaults := {}
var _stats: BattleStats
var _records: RecordBook
var _tuning: CombatTuning
var _list := VBoxContainer.new()
var _offset_label := Label.new()
var _everyone := _button("", _toggle_everyone)
var _margin := MarginContainer.new()
var _rows: Array[Callable] = []
var _grabber := _make_grabber()


func setup(sections: Dictionary, tuning: CombatTuning, stats: BattleStats, enemies: Array[EnemyData], records: RecordBook) -> void:
	_sections = sections
	_tuning = tuning
	_stats = stats
	_records = records
	for title: String in sections:
		_defaults[title] = _read(sections[title])
	_load()
	_build(enemies)
	visible = false


func open() -> void:
	_offset_label.text = "%d판째 · 최근 %d회 %s" % [_stats.rounds, _stats.offsets_ms.size(), _stats.offset_text()]
	_show_everyone()
	visible = true


func close() -> void:
	save()
	visible = false
	closed.emit()


## 고른 적과 바로 싸운다. 뒤쪽 적의 수치를 만질 때 쓴다.
func _choose(index: int) -> void:
	close()
	enemy_chosen.emit(index)


func _toggle_everyone() -> void:
	_records.open_everyone = not _records.open_everyone
	_show_everyone()


func _show_everyone() -> void:
	_everyone.text = "모든 캐릭터 열기: %s" % ("켜짐" if _records.open_everyone else "꺼짐")


func save(path := SAVE_PATH) -> void:
	if not persist:
		return
	var file := ConfigFile.new()
	file.set_value(SAVE_INFO, "version", SAVE_VERSION)
	for title: String in _sections:
		var values := _read(_sections[title])
		for key: StringName in values:
			if not is_equal_approx(values[key], _defaults[title][key]):
				file.set_value(title, key, values[key])
	file.save(path)


func layout(safe_top: float) -> void:
	_margin.add_theme_constant_override("margin_top", roundi(safe_top) + 30)


func _load(path := SAVE_PATH) -> void:
	var file := ConfigFile.new()
	if not persist or file.load(path) != OK:
		return
	var outdated: bool = file.get_value(SAVE_INFO, "version", 1) < SAVE_VERSION
	for title: String in _sections:
		for key: StringName in _defaults[title]:
			if outdated and _is_difficulty(_sections[title], key):
				continue
			_sections[title].set(key, file.get_value(title, key, _defaults[title][key]))


## 버전 1은 만지지 않은 값까지 모두 저장해서, 난이도 수치는 옛 기본값인지 직접 바꾼 값인지 알 수 없다.
## 그래서 새 기본값을 쓴다. 기기마다 다른 입력 지연 보정은 남긴다.
static func _is_difficulty(resource: Resource, key: StringName) -> bool:
	return resource is EnemyData or resource is FighterData or resource is AttackPattern or (resource is CombatTuning and key != &"input_offset_ms")


func _reset() -> void:
	for title: String in _sections:
		for key: StringName in _defaults[title]:
			_sections[title].set(key, _defaults[title][key])
	_refresh()


func _refresh() -> void:
	for row in _rows:
		row.call()


func _copy() -> void:
	var text := ""
	for title: String in _sections:
		text += "[%s]\n" % title
		var values := _read(_sections[title])
		for key: StringName in values:
			var changed: String = "" if is_equal_approx(values[key], _defaults[title][key]) else "   (기본 %s)" % _defaults[title][key]
			text += "%s = %s%s\n" % [key, values[key], changed]
	DisplayServer.clipboard_set(text)


func _apply_offset() -> void:
	# 기록된 오차는 현재 보정값이 적용된 뒤의 값이므로 더해 준다.
	_tuning.input_offset_ms = clampf(_tuning.input_offset_ms + roundf(_stats.mean_offset_ms()), -80.0, 80.0)
	_stats.offsets_ms.clear()
	_refresh()
	open()


static func _format(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 3)


static func _make_grabber() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.88, 0.96])
	gradient.colors = PackedColorArray([Hud.GOLD, Hud.GOLD, Color(Hud.GOLD, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 52
	texture.height = 52
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


static func _labels(resource: Resource) -> Dictionary:
	return resource.get_script().get_script_constant_map()["LABELS"]


static func _read(resource: Resource) -> Dictionary:
	var values := {}
	for key: StringName in _labels(resource):
		values[key] = resource.get(key)
	return values


func _build(enemies: Array[EnemyData]) -> void:
	var back := ColorRect.new()
	back.color = Color(0.03, 0.04, 0.08, 0.96)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, 40)
	add_child(_margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	_margin.add_child(column)

	_offset_label.add_theme_font_size_override("font_size", 38)
	column.add_child(_offset_label)
	column.add_child(_button("평균 오차로 입력 지연 보정", _apply_offset))
	var choices := GridContainer.new()
	choices.columns = 2
	choices.add_theme_constant_override("h_separation", 20)
	choices.add_theme_constant_override("v_separation", 20)
	column.add_child(choices)
	for i in enemies.size():
		choices.add_child(_button(enemies[i].display_name, _choose.bind(i)))
	column.add_child(_everyone)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 14)
	scroll.add_child(_list)
	for title: String in _sections:
		_add_section(title, _sections[title])
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 20)
	column.add_child(buttons)
	buttons.add_child(_button("기본값", _reset))
	buttons.add_child(_button("값 복사", _copy))
	buttons.add_child(_button("닫기", close))


static func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 96
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 42)
	button.pressed.connect(action)
	return button


func _add_section(title: String, resource: Resource) -> void:
	var header := Label.new()
	header.text = "\n" + title
	header.add_theme_font_size_override("font_size", 48)
	header.add_theme_color_override("font_color", Hud.GOLD)
	_list.add_child(header)
	var labels := _labels(resource)
	for property in resource.get_property_list():
		if property.name in labels and property.hint == PROPERTY_HINT_RANGE:
			_add_row(labels[property.name], resource, property)


func _add_row(caption: String, resource: Resource, property: Dictionary) -> void:
	var limits: PackedStringArray = property.hint_string.split(",")
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 84
	line.add_theme_constant_override("separation", 16)
	_list.add_child(line)

	# 왼쪽 이름 부분을 잡고 넘기면 값이 바뀌지 않는다.
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 390
	label.add_theme_font_size_override("font_size", 34)
	line.add_child(label)

	var slider := HSlider.new()
	slider.min_value = float(limits[0])
	slider.max_value = float(limits[1])
	slider.step = float(limits[2])
	slider.focus_mode = Control.FOCUS_NONE
	slider.scrollable = false
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_FILL
	slider.add_theme_icon_override("grabber", _grabber)
	slider.add_theme_icon_override("grabber_highlight", _grabber)
	line.add_child(slider)

	var value := Label.new()
	value.custom_minimum_size.x = 120
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_size_override("font_size", 38)
	value.add_theme_color_override("font_color", Hud.PALE)
	line.add_child(value)

	var refresh := func() -> void:
		slider.set_value_no_signal(resource.get(property.name))
		value.text = _format(slider.value)
	slider.value_changed.connect(func(v: float) -> void:
		resource.set(property.name, v)
		value.text = _format(v))
	_rows.append(refresh)
	refresh.call()
