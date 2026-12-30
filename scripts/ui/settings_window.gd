class_name SettingsWindow
extends Control
## Einstellungen: ein Fenster für alles, aus Startbildschirm und Esc-Menü (open_over). Jede Änderung geht gleich an Options und wirkt
## sofort. Was gilt, kommt von dort zurück (_refresh), auch nach F11.

const HINT_HEIGHT: float = 44.0  ## Platz für zwei Zeilen Text: „… liegt jetzt auf …, … dafür auf …“
const LABEL_WIDTH: float = 197.0
const ROW_HEIGHT: float = 48.0  ## Platz für zwei Zeilen Text
const WORDS_WIDTH: float = 440.0  ## … auf der Seite „Grafik“: Dort steht unter jedem Namen ein ganzer Satz
const ACTION_WIDTH: float = 180.0  ## Seite „Steuerung“: So passen drei Spalten nebeneinander und 14 Zeilen untereinander, ohne Rollen
const KEY_SIZE := Vector2(158, 27)
const KEY_GAP := Vector2i(16, 2)

## Seite -> Name, Aufbau, Abschnitte für „Vorgabe wiederherstellen“, Hinweis unten
var _pages: Dictionary = {
	"general": ["Allgemein", _build_general, ["display", "mouse", "volume"], "Alles wirkt sofort."],
	"graphics": ["Grafik", _build_graphics, ["graphics"], "Alles wirkt sofort. Mehr Sichtweite baut sich beim Weiterspielen auf."],
	"controls": ["Steuerung", _build_controls, ["keys"], "Taste anklicken, neue drücken, fertig. Was ohne Knopf steht, ist fest."],
}
var _shown: String = "general"
var _page := VBoxContainer.new()
var _frame: WindowFrame
var _updates: Array[Callable] = []  ## zeigen je Regler und Knopfreihe der offenen Seite, was gilt (settings aus GameData.load_game)
var _in_menu: bool = false  ## im Startbildschirm, nicht im Spiel
var _waiting: String = ""  ## diese Eingabe wartet auf ihre neue Taste (Seite „Steuerung“); "" = keine


## panel: das eigene Fenster des Menüs, es ist so lange ausgeblendet.
static func open_over(menu: Control, panel: Control) -> void:
	Program.note("Fenster: SettingsWindow")
	var window := SettingsWindow.new()
	window._in_menu = menu is MainMenu
	panel.hide()
	window.tree_exited.connect(panel.show)
	menu.add_child(window)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = WindowFrame.open_in(self, "Einstellungen")
	_frame.shade.hide()  # das Menü dahinter hat schon einen dunklen Grund
	_frame.custom_minimum_size = ResearchTree.WINDOW  # für alle Seiten gleich, sonst springen die Knöpfe beim Blättern
	var names: Dictionary = {}
	for id: String in _pages:
		names[id] = _pages[id][0]
	_frame.show_tabs(names, _show_page, true)
	_frame.first = _frame.tabs[_shown]
	_frame.keeps_choice = _in_menu
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frame.body.add_child(_page)
	_add_button(_frame.actions, "Vorgabe wiederherstellen", _reset, 230.0).theme_type_variation = &"QuietButton"
	_frame.foot.custom_minimum_size.y = HINT_HEIGHT
	_frame.foot.font_size = 16
	_frame.foot.ink = WindowFrame.TEXT
	_show_page(_shown)
	Options.start(get_tree()).changed.connect(_refresh)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not _waiting.is_empty():
		_wait_for("")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):
		get_viewport().set_input_as_handled()  # sonst schlösse sich das Esc-Menü gleich mit
		Sounds.ui("book_close")
		queue_free()


## Solange eine Taste wartet, gehört ihr die nächste, auch Esc und F11. Ein Klick daneben bricht ab und wirkt dann wie immer.
## Strg, Umschalt und Alt zählen erst beim Loslassen: Bei Alt+Tab läge sonst Alt auf der Eingabe.
func _input(event: InputEvent) -> void:
	var code: int = Controls.code_in(event)
	if _waiting.is_empty() or not (event is InputEventKey or event is InputEventMouseButton) or event.is_echo() \
			or event.is_pressed() == (code in [KEY_CTRL, KEY_SHIFT, KEY_ALT]):
		return
	var click := event as InputEventMouseButton
	if code == MOUSE_BUTTON_LEFT and not (_page.find_child(_waiting, true, false) as Control).get_global_rect().has_point(click.position):
		_wait_for("")
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("release_mouse"):
		_wait_for("")
		Sounds.ui("click")
	elif click == null or not click.double_click:  # ein Doppelklick auf den Knopf legte sonst die linke Maustaste darauf
		var action: String = _waiting
		var answer: String = Controls.rebind(action, code)
		var worked: bool = Controls.code_of(action) == code
		if worked:
			_wait_for("")
		_frame.show_help(answer, "Zurück")
		Sounds.ui("click" if worked else "denied")


func _reset() -> void:
	_pages[_shown][2].map(Options.reset)
	if _shown == "controls":
		_frame.show_help("Alle Tasten sind wieder wie am Anfang.", "Zurück")


func _show_page(id: String) -> void:
	_shown = id
	_frame.choose_tab(id)
	for child: Node in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	_updates.clear()
	_page.add_theme_constant_override("separation", 26 if id == "graphics" else 14)  # wenige Zeilen füllen die Seite auch
	_pages[id][1].call()
	_frame.show_help(_pages[id][3], "Zurück")
	_refresh(GameData.load_game(GameData.SETTINGS_PATH))


func _refresh(settings: Dictionary) -> void:
	for update: Callable in _updates:
		update.call(settings)


func _build_general() -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)  # mit mehr wäre diese Seite breiter als die anderen, und die Reiter sprängen
	_page.add_child(columns)
	var left: VBoxContainer = _add_column(columns, 10)
	var language: HBoxContainer = _choice("language", "locale", ["Deutsch", "English"])
	_add_row(left, "Sprache / Language", language, "" if _in_menu else "Umstellen im Startbildschirm")
	for button: Button in [] if _in_menu else language.get_children():  # die Welt hat ihre Texte schon beim Laden übersetzt
		button.mouse_filter = MOUSE_FILTER_IGNORE
		button.focus_mode = FOCUS_NONE
		button.modulate.a = 0.55
	_add_heading(left, "Bild")
	_add_row(left, "Vollbild", _choice("display", "fullscreen", ["An", "Aus"]), "auch mit F11")
	_add_row(left, "Größe der Oberfläche", _choice("display", "ui_scale", ["80 %", "90 %", "100 %", "110 %"]))
	_add_row(left, "Blickfeld", _slider("display", "fov", "%d°"))
	_add_heading(left, "Maus")
	_add_row(left, "Empfindlichkeit", _slider("mouse", "sensitivity", "%d %%", 100.0))
	_add_row(left, "Hoch und runter umkehren", _choice("mouse", "invert", ["An", "Aus"]))
	var right: VBoxContainer = _add_column(columns, 10)
	_add_heading(right, "Ton")
	for entry: Array in [["Gesamt", "master"], ["Geräusche", "effects"], ["Musik", "music"]]:
		_add_row(right, entry[0], _slider("volume", entry[1], "%d %%", 100.0))
	_add_heading(right, "Nacht")
	_add_row(right, "Helligkeit", _slider("display", "night_brightness", "%d %%", 100.0), "auch unter der Erde")
	_add_heading(right, "Hilfe")
	_add_row(right, "Nächsten Schritt anzeigen", _choice("display", "guide", ["An", "Aus"]))


func _build_graphics() -> void:
	var presets := HBoxContainer.new()
	var data: Dictionary = GameData.load_json(GameData.SETTINGS_PATH)["graphics_presets"]
	for id: String in data:
		var button: Button = _add_button(presets, data[id]["name"], Options.set_preset.bind(id), 64.0, true)
		_updates.append(func(settings: Dictionary) -> void: button.set_pressed_no_signal(settings["graphics"]["preset"] == id))
	var advice: Label = _add_row(_page, "Voreinstellung", presets, "", WORDS_WIDTH)
	advice.show()
	_updates.append(func(settings: Dictionary) -> void:
		advice.text = "Eigene Werte" if settings["graphics"]["preset"] == "" else "Ruckelt das Spiel, nimm Niedrig.")
	_page.add_child(HSeparator.new())
	for entry: Array in [
			["Sichtweite", "view_distance", ["96", "128", "160", "192"], "In Blöcken. Doppelt so weit ist viermal so viel Gelände."],
			["Schatten", "shadows", ["Aus", "Einfach", "Schön"], "Kosten viel Rechenzeit. Einfach: gröber und nur in der Nähe."],
			["Kantenglättung", "smooth", ["Aus", "An"], "Schräge Kanten ohne Treppen."],
			["Auflösung der Welt", "resolution", ["50 %", "75 %", "100 %"], "Weniger ist schneller, aber unscharf. Schrift bleibt scharf."],
			["Bilder pro Sekunde", "max_fps", ["30", "60", "120", "Wie der Bildschirm", "Ohne Grenze"],
				"Weniger Bilder: leiser Lüfter, weniger Strom."]]:
		_add_row(_page, entry[0], _choice("graphics", entry[1], entry[2]), entry[3], WORDS_WIDTH)


## Alle Eingaben aus data/controls.json: die Figur in zwei Spalten, darunter ihre Schnellleiste, rechts daneben Karte und Leute.
func _build_controls() -> void:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", KEY_GAP.x)
	_page.add_child(page)
	var figure: VBoxContainer = _add_column(page, KEY_GAP.y)
	_add_heading(figure, "Figur", 28.0)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", KEY_GAP.x)
	figure.add_child(halves)
	for group: String in ["figure", "windows"]:
		_add_keys(_add_column(halves, KEY_GAP.y), group)
	var bar: HBoxContainer = _add_key_row(figure, "Schnellleiste")
	for action: String in _actions_in("hotbar"):
		_add_key(bar, action, true)
	var others: VBoxContainer = _add_column(page, KEY_GAP.y)
	_add_heading(others, "Karte", 28.0)
	_add_keys(others, "map")
	_add_heading(others, "Leute befehligen")
	_add_keys(others, "units")


func _actions_in(group: String) -> Array:
	return Controls.actions().keys().filter(func(action: String) -> bool: return Controls.actions()[action]["group"] == group)


func _add_keys(column: VBoxContainer, group: String) -> void:
	for action: String in _actions_in(group):
		_add_key(_add_key_row(column, Controls.actions()[action]["name"]), action).custom_minimum_size.x = KEY_SIZE.x


func _add_key_row(column: VBoxContainer, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = KEY_SIZE.y
	column.add_child(row)
	_add_label(row, text).custom_minimum_size.x = ACTION_WIDTH
	return row


## Ein Knopf zum Umlegen, was fest ist, nur als Schrift. small: neun in einer Zeile.
func _add_key(row: HBoxContainer, action: String, small: bool = false) -> Control:
	if Controls.is_fixed(action):
		var text: Label = _add_label(row, Controls.text_of(action))
		text.name = action
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.modulate.a = 0.7
		return text
	var key: Button = _add_button(row, "", _wait_for.bind(action), 0.0, true)
	key.name = action
	key.theme_type_variation = &"KeyButton"
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small else Control.SIZE_FILL
	_updates.append(func(_settings: Dictionary) -> void:
		var waits: bool = action == _waiting
		var double: String = "" if not Controls.is_double(action) else " !" if small else GameData.say(" (doppelt)")
		key.text = ("…" if small else "Taste drücken …") if waits \
			else Controls.text_of(action, "short" if small or not double.is_empty() else "name") + double
		key.set_pressed_no_signal(waits)
		key.modulate.a = 1.0 if waits or _waiting.is_empty() else 0.55)
	return key


func _wait_for(action: String) -> void:
	_waiting = action
	_frame.show_help(_pages["controls"][3] if action.is_empty() else "Neue Taste oder Maustaste drücken. {release_mouse} oder ein Klick daneben: abbrechen.", "Zurück")
	_refresh({})


## Eine Zeile: links der Name, klein darunter ein Satz dazu, rechts daneben bis zum Rand, womit man es einstellt. Ergebnis: der Satz.
func _add_row(box: VBoxContainer, text: String, control: Control, note: String = "", width: float = LABEL_WIDTH) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.custom_minimum_size.y = ROW_HEIGHT
	box.add_child(row)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.custom_minimum_size.x = width
	row.add_child(words)
	_add_label(words, text)
	var label: Label = _add_label(words, note)
	label.theme_type_variation = &"QuietLabel"
	label.visible = not note.is_empty()
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return label


## Knöpfe nebeneinander, der gewählte ist blau, die anderen sind dunkel. names: Beschriftungen in der Reihenfolge von Options.CHOICES.
func _choice(section: String, key: String, names: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	for i: int in names.size():
		var value: Variant = Options.CHOICES[section][key][i]
		var button: Button = _add_button(row, names[i], Options.set_value.bind(section, key, value), 64.0, true)
		_updates.append(func(settings: Dictionary) -> void: button.set_pressed_no_signal(settings[section][key] == value))
	return row


## Regler mit Zahl. factor: so viel zeigt er für 1.
func _slider(section: String, key: String, format: String, factor: float = 1.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	var slider := HSlider.new()
	slider.name = key
	slider.min_value = Options.CHOICES[section][key]["from"] * factor
	slider.max_value = Options.CHOICES[section][key]["to"] * factor
	slider.step = 5.0
	slider.custom_minimum_size.x = 220.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: Options.set_value(section, key, value / factor))
	if key in ["master", "effects"]:  # so laut ist es jetzt; im Esc-Menü ist es sonst still
		slider.drag_ended.connect(func(_moved: bool) -> void: Sounds.ui("click"))
	row.add_child(slider)
	var number: Label = _add_label(row, "")
	number.custom_minimum_size.x = 56.0
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_updates.append(func(settings: Dictionary) -> void:
		var value: float = settings["sound" if section == "volume" else section][key] * factor
		slider.set_value_no_signal(value)
		number.text = GameData.say(format) % roundi(value))
	return row


func _add_column(parent: HBoxContainer, separation: int = 14) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", separation)
	parent.add_child(column)
	return column


## Überschrift, näher an den Zeilen darunter als an denen darüber.
func _add_heading(column: VBoxContainer, text: String, height: float = 40.0) -> void:
	var heading: Label = _add_label(column, text)
	heading.theme_type_variation = &"ColumnLabel"
	heading.custom_minimum_size.y = height
	heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


func _add_label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	return label


## choice: bleibt gedrückt und ist dann blau (Thema: ChoiceButton); alle einer Zeile sind gleich breit.
func _add_button(parent: Control, text: String, action: Callable, width: float = 0.0, choice: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.x = width
	button.toggle_mode = choice
	if choice:
		button.theme_type_variation = &"ChoiceButton"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button
