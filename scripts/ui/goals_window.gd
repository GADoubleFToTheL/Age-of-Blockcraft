class_name GoalsWindow
extends Control
## Seite „Ziele“, der vierte Reiter neben Forschung, Magie und Klasse: oben, was im laufenden Zeitalter neu ist ("news" in data/ages.json),
## darunter je Gruppe eine Spalte mit den Zielen aus data/milestones.json, was sie bringen und wie weit man ist. Hier ist nichts abzuholen,
## die Punkte kommen von selbst (Research.notice). Eine eigene Taste hat die Seite nicht: Nur Esc schließt sie.

signal page_chosen(id: String)  ## Klick auf einen anderen Reiter (ResearchTree.PAGES)

const COLUMN: float = 328.0
const FIELD: int = 11  ## so weit reicht das dunkle Feld einer Spalte links und rechts über sie hinaus
const GAP: int = 27  ## zwischen den Spalten: So stehen die Felder genau da, wo sie auf den anderen drei Seiten stehen
const ROW: float = 37.0  ## je Ziel: Zehn passen unter die Zeilen zum Zeitalter
const LOOSE_ROW: float = 43.0  ## … und so hoch in der Steinzeit, die keine hat
const BOX := Vector2(24, 24)  ## Kästchen für den Haken

var _village: Village
var _goals: Dictionary = {}  ## milestones.json ohne das, was es in dieser Welt nicht gibt
var _frame: WindowFrame
var _total: Label  ## „9 von 25 erreicht“
var _news: VBoxContainer
var _news_age: int = 0  ## dieses Zeitalter steht oben da
var _checks: Dictionary[String, TextureRect] = {}  ## Haken im Kästchen; zu sehen, wenn das Ziel erreicht ist
var _counts: Dictionary[String, Label] = {}  ## Stand eines gezählten Ziels, z. B. „12/50“
var _points: Dictionary[String, Label] = {}


## goals: milestones.json mit den Punkten dieses Spielmodus (GameData.load_game).
func setup(village: Village, goals: Dictionary, has_class: bool) -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_village = village
	_frame = WindowFrame.open_in(self, ResearchTree.PAGES["goals"])
	_frame.custom_minimum_size = ResearchTree.WINDOW
	ResearchTree.tabs(_frame, "goals", has_class, page_chosen.emit)
	_total = _add_text(_frame.head, &"")
	_news = VBoxContainer.new()
	_news.add_theme_constant_override("separation", 0)
	_frame.body.add_child(_news)
	_frame.body.add_theme_constant_override("separation", 5)  # sonst passen zehn Ziele mit den Zeilen zum Zeitalter nicht darunter
	var groups: HBoxContainer = _add_row(_frame.body)
	groups.size_flags_vertical = Control.SIZE_EXPAND_FILL
	groups.add_theme_constant_override("separation", GAP - 2 * FIELD)
	var columns: Dictionary[String, VBoxContainer] = {}
	for id: String in goals:
		if goals[id].get("enemy", false) and village.enemies.is_empty():
			continue  # in der friedlichen Welt ist niemand zu besiegen
		if goals[id]["trigger"]["type"] == "find" and GameSession.world_seed == 0:
			continue  # in der Welt von früher gibt es nichts zu entdecken
		_goals[id] = goals[id]
		var group: String = goals[id].get("group", "")
		if not columns.has(group):
			columns[group] = VBoxContainer.new()
			columns[group].custom_minimum_size.x = COLUMN
			columns[group].size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			columns[group].add_theme_constant_override("separation", 0)
			var field := PanelContainer.new()
			field.theme_type_variation = &"Slot"
			field.custom_minimum_size.x = COLUMN + 2 * FIELD
			groups.add_child(field)
			field.add_child(columns[group])
			_add_text(columns[group], &"ColumnLabel").text = group
		_add_goal(columns[group], id)
	village.changed.connect(_refresh)
	village.research.changed.connect(_refresh)


func open() -> void:
	visible = true
	_frame.show_help("{release_mouse}: schließen")
	_frame.foot.custom_minimum_size.y = ResearchTree.EXPLAIN  # sonst springt das Fenster beim Wechsel der Reiter
	_refresh()


func close() -> void:
	visible = false


## Kästchen, Name, Stand und Punkte, darunter leise, was zu tun ist.
func _add_goal(column: VBoxContainer, id: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	var box := Panel.new()
	box.theme_type_variation = &"Slot"
	box.custom_minimum_size = BOX
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(box)
	_checks[id] = WindowFrame.image(load("res://assets/ui/check.png"), 0.0)
	_checks[id].visible = false
	box.add_child(_checks[id])
	_checks[id].set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", -4)
	row.add_child(lines)
	var first := HBoxContainer.new()
	lines.add_child(first)
	var title: Label = _add_text(first, &"")
	title.text = _goals[id]["name"]
	title.add_theme_font_size_override("font_size", 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counts[id] = _add_text(first, &"HelpLabel")
	first.add_child(WindowFrame.image(load("res://assets/ui/points.png"), 16.0))
	_points[id] = _add_text(first, &"")
	_points[id].text = "+%d" % ceili(float(_goals[id]["points"]))  # aufgerundet wie bei der Gutschrift (Research.notice)
	_points[id].add_theme_font_size_override("font_size", 16)
	_points[id].custom_minimum_size.x = 34.0  # sonst stehen die Bilder davor nicht untereinander
	_points[id].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_add_text(lines, &"HelpLabel").text = _goals[id]["description"]


func _refresh() -> void:
	if not visible:
		return
	var reached: int = 0
	for id: String in _goals:
		var done: bool = _village.research.reached.has(id)
		reached += int(done)
		_counts[id].text = "" if done else _count_text(_goals[id]["trigger"])
		if done and not _checks[id].visible:  # einmal erreicht bleibt erreicht
			_checks[id].visible = true
			(_checks[id].get_parent() as Panel).add_theme_stylebox_override("panel", get_theme_stylebox("disabled", "DoneTile"))
			_points[id].add_theme_color_override("font_color", WindowFrame.DONE)
	_total.text = GameData.say("%d von %d erreicht") % [reached, _goals.size()]
	if _news_age != _village.research.age:
		_news_age = _village.research.age
		_show_news()


## Wie weit ein gezähltes Ziel ist, z. B. „12/50“; "" bei allen, die man mit einem Mal schafft.
func _count_text(trigger: Dictionary) -> String:
	var type: String = trigger["type"]
	if not type in ["people", "block", "enemy"] or not trigger.has("count"):
		return ""
	var there: int = _village.head_count() if type == "people" else int(_village.counts.get(type, 0))
	return "%d/%d" % [mini(there, int(trigger["count"])), int(trigger["count"])]


## Dieselben Zeilen wie auf dem Banner zum neuen Zeitalter, hier nebeneinander. Die Steinzeit hat keine.
func _show_news() -> void:
	for child: Node in _news.get_children():
		child.free()
	var age: Dictionary = _village.research.age_data(_news_age)
	_news.visible = age.has("news")
	for check: TextureRect in _checks.values():
		(check.get_parent().get_parent() as HBoxContainer).custom_minimum_size.y = ROW if _news.visible else LOOSE_ROW
	if not _news.visible:
		return
	var head: Label = _add_text(_news, &"QuietLabel")
	head.text = GameData.say("%s – das ist neu:") % age["name"]
	head.add_theme_color_override("font_color", WindowFrame.GOLD)
	var row: HBoxContainer = _add_row(_news)
	for entry: Dictionary in age["news"]:
		var line: HBoxContainer = AgeBanner.news_line(entry)
		line.custom_minimum_size.x = COLUMN
		row.add_child(line)
		var text: Label = line.get_child(1)
		text.add_theme_font_size_override("font_size", 14)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _add_row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	parent.add_child(row)
	return row


func _add_text(parent: Control, type: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = type
	parent.add_child(label)
	return label
