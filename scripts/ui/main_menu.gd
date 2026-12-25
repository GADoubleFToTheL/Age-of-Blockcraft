class_name MainMenu
extends Control
## Startbildschirm: drei Speicherplätze (weiterspielen oder neues Spiel mit Wahl von Spielmodus, Schwierigkeitsgrad und Klasse),
## Einstellungen und Beenden.
## Die Wahl geht über GameSession an die Welt.

const WORLD_SCENE: String = "res://scenes/world.tscn"
const SMALLEST_WINDOW := Vector2i(960, 540)  ## dort ist die Schrift noch 12 Bildpunkte hoch
const DIMMED: float = 0.45  ## so hell ist das Dorf hinter dem Ladebild noch
const CARD_SIZE := Vector2i(190, 190)  ## Bild einer Klasse; fünf nebeneinander passen in die kleinste Bildbreite

var _modes: Dictionary
var _difficulties: Dictionary
var _classes: Dictionary
var _block_names: Array
var _cloth: Color  ## Volksfarbe des Spielers
var _stage: MenuStage  ## das Dorf dahinter, es bewegt sich nur auf der ersten Seite; null ohne Bildschirm (Tests)
var _panel: WindowFrame
var _slots_box: VBoxContainer  ## Seite 1: die Speicherplätze
var _mode_box: VBoxContainer  ## Seite 2 bis 4: Spielmodus, Schwierigkeitsgrad, dann Klasse wählen
var _status: Label
var _keys: bool = false  ## zuletzt kam eine Taste, nicht die Maus: Dann zeigt der erste Knopf einer neuen Seite gleich seinen hellen Rand


func _ready() -> void:
	Program.start(get_tree())
	Program.note("Startbildschirm")
	Options.start(get_tree())
	get_tree().auto_accept_quit = false  # siehe _notification
	get_window().min_size = SMALLEST_WINDOW
	get_viewport().size_changed.connect(_fit_stages)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # aus dem Spiel kommend ist die Maus noch gefangen
	Sounds.start_music()
	Sounds.surround("")
	theme = WindowFrame.look()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modes = GameData.load_json(GameData.MODES_PATH)
	_difficulties = GameData.load_json(GameData.DIFFICULTIES_PATH)
	_classes = GameData.load_json(GameData.CLASSES_PATH).get("classes", {})
	_block_names = WorldAccess.block_names(GameData.load_json(GameData.BLOCKS_PATH))
	_cloth = Color.html(String(GameData.load_json(GameData.PLAYER_PATH).get("cloth", "#ffffff")))
	add_child(backdrop())
	if MenuStage.on:
		_stage = MenuStage.new()
		add_child(_stage)
	_panel = WindowFrame.open_in(self, "")
	_panel.shade.hide()
	_panel.visibility_changed.connect(func() -> void:
		_run_stage(_panel.is_visible_in_tree())
		if _panel.is_visible_in_tree():
			_focus_first(_panel))  # zurück aus den Einstellungen
	var box: VBoxContainer = _panel.body
	box.add_child(title())
	_slots_box = VBoxContainer.new()
	box.add_child(_slots_box)
	_mode_box = VBoxContainer.new()
	_mode_box.add_theme_constant_override("separation", 10)
	box.add_child(_mode_box)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # ein ganzer Pfad (_open_report) macht das Fenster sonst breiter
	box.add_child(_status)
	_say("")
	_show_slots()


func _input(event: InputEvent) -> void:
	_keys = not event is InputEventMouse


## Ab dem ersten Knopf der Seite gehen Pfeiltasten und Enter.
func _focus_first(page: Node) -> void:
	(page.find_children("*", "Button", true, false)[0] as Button).grab_focus(not _keys)


func _run_stage(on: bool) -> void:
	if _stage != null:
		_stage.running = on


## Hintergrund und Schriftzug, auch für das Ladebild. Dahinter bleibt das letzte Bild der Bühne abgedunkelt stehen; hat sie noch keines,
## ist es ein dunkler Verlauf.
static func backdrop() -> Control:
	var background := TextureRect.new()
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.texture = MenuStage.picture()
	if background.texture != null:
		background.modulate = Color(DIMMED, DIMMED, DIMMED)
		return background
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = [Color("#3b2c22"), Color("#120c08")]
	fade.fill_to = Vector2(0.0, 1.0)
	background.texture = fade
	return background


static func title() -> Label:
	var label := Label.new()
	label.text = "Age of Blockcraft"
	label.theme_type_variation = &"TitleLabel"
	label.add_theme_font_size_override("font_size", 44)  # größer passt die vollste Seite nicht ins kleinste Bild
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true


## Fenster schließen (X oder Alt+F4): wie „Beenden“.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Program.quit(get_tree())


## Zeile eines Speicherplatzes, z. B. „Platz 1 – Normal · Gegner: Mittel · Magier, Stufe 3 · 42 min · 17.12.2026 14:03“.
## problem: warum er nicht geladen werden kann (SaveGame.problem), leer = er kann.
static func slot_text(slot: int, header: Dictionary, modes: Dictionary, problem: String, classes: Dictionary = {},
		difficulties: Dictionary = {}) -> String:
	if problem == SaveGame.NO_SAVE:
		return "Platz %d – leer" % slot
	return "Platz %d – %s" % [slot, save_text(header, modes, classes, difficulties, problem)]


## Stehen zwei Stände desselben Spiels da: In welchem fehlt etwas, seit eine ältere Fassung ihn geladen hat (World._branch)?
static func _incomplete(header: Dictionary, beside: Dictionary) -> String:
	return " · unvollständig" if header.get("branch", 0) != 0 and header["game"] == beside.get("game") else ""


## Was in einem Spielstand steckt oder warum er nicht lädt: die Zeile oben ohne den Platz.
static func save_text(header: Dictionary, modes: Dictionary, classes: Dictionary, difficulties: Dictionary, problem: String = "") -> String:
	if not problem.is_empty():
		return "nicht ladbar: " + problem
	var mode: Dictionary = modes[header["mode"]]
	var difficulty: Dictionary = difficulties.get(header.get("difficulty", GameSession.DEFAULT_DIFFICULTY), {}) if _has_enemy(mode) else {}
	var hero: Dictionary = classes.get(header.get("class", ""), {})
	return "%s%s%s · %s · %s" % [String(mode.get("name", header["mode"])),
		"" if difficulty.is_empty() else " · Gegner: %s" % String(difficulty.get("name", "?")),
		"" if hero.is_empty() else " · %s, Stufe %d" % [String(hero.get("name", "?")), int(header.get("level", 1))],
		SaveGame.play_time_text(float(header.get("play_time", 0.0))), String(header.get("saved_at", ""))]


## Was der Startbildschirm hier nicht mehr zeigt, sobald dieses Spiel gespeichert ist (game: seine Kopfdaten, {} = ein neues): eine
## Zeile je Stand, "" = nichts.
static func displaced_text(slot: int, game: Dictionary, block_names: Array, modes: Dictionary, classes: Dictionary, difficulties: Dictionary) -> String:
	var lines: PackedStringArray = []
	for which: int in SaveGame.displaced(slot, game):
		var problem: String = SaveGame.slot_problem(slot, block_names, modes, which)
		if problem != SaveGame.NO_SAVE and (which == SaveGame.OTHER_GAME or _shows_previous(slot, block_names, modes)):
			lines.append(("Voriges Spiel – " if which == SaveGame.OTHER_GAME else "Voriger Stand – ")
				+ save_text(SaveGame.read_header(slot, which), modes, classes, difficulties, problem))
	return "\n".join(lines)


## Der vorige Stand steht nur da, wenn der letzte nicht lädt und er nicht schon als voriges Spiel darunter steht.
static func _shows_previous(slot: int, block_names: Array, modes: Dictionary) -> bool:
	return not SaveGame.slot_problem(slot, block_names, modes).is_empty() \
		and SaveGame.slot_problem(slot, block_names, modes, SaveGame.PREVIOUS).is_empty() \
		and not SaveGame.supersedes(SaveGame.read_header(slot, SaveGame.OTHER_GAME), SaveGame.read_header(slot, SaveGame.PREVIOUS))


func _show_slots() -> void:
	_run_stage(true)
	_clear(_mode_box)
	_clear(_slots_box)
	for slot: int in range(1, SaveGame.SLOTS + 1):
		var problem: String = SaveGame.slot_problem(slot, _block_names, _modes)
		var which: int = SaveGame.LAST
		if not problem.is_empty() and _shows_previous(slot, _block_names, _modes):
			which = SaveGame.PREVIOUS
			# Ein heiler letzter wird sonst zum vorigen Spiel (SaveGame.take). Liegt dort schon eins, bleibt nur seine Datei.
			var gone: bool = problem != SaveGame.BROKEN \
				and SaveGame.slot_problem(slot, _block_names, _modes, SaveGame.OTHER_GAME) != SaveGame.NO_SAVE
			var warning := Label.new()
			warning.text = "Platz %d – %s. %s:" % [slot, "Der letzte Spielstand ist beschädigt oder fehlt" \
				if problem == SaveGame.BROKEN else "Der letzte Spielstand ist nicht ladbar: " + problem,
				"Er steht nicht mehr hier, sobald du den vorigen lädst" if gone else "Der vorige ist noch da"]
			warning.add_theme_color_override("font_color", WindowFrame.MISSING)
			_slots_box.add_child(warning)
			problem = ""
		var header: Dictionary = SaveGame.read_header(slot, which)
		var other: Dictionary = SaveGame.read_header(slot, SaveGame.OTHER_GAME)
		var row: HBoxContainer = _add_slot(slot_text(slot, header, _modes, problem, _classes, _difficulties) + _incomplete(header, other))
		if problem.is_empty():
			_add_button(row, "Weiterspielen" if which == SaveGame.LAST else "Vorigen Stand laden", _play.bind(slot, which, header))
		_add_button(row, "Neues Spiel", _show_modes.bind(slot))
		problem = SaveGame.slot_problem(slot, _block_names, _modes, SaveGame.OTHER_GAME)
		if problem != SaveGame.NO_SAVE:
			row = _add_slot("Platz %d, voriges Spiel – %s" % [slot, save_text(other, _modes, _classes, _difficulties, problem) + _incomplete(other, header)])
			if problem.is_empty():
				_add_button(row, "Voriges Spiel laden", _play.bind(slot, SaveGame.OTHER_GAME, other))
	if not Program.crash_report.is_empty():
		var gap := Control.new()  # sonst sieht der Hinweis aus, als gehöre er zu Platz 3
		gap.custom_minimum_size.y = 8.0
		_slots_box.add_child(gap)
		for line: String in ["Das Spiel wurde beim letzten Mal nicht normal beendet (oder es läuft noch in einem zweiten Fenster).",
				"Was zuletzt geschah, steht in einem Bericht auf deinem PC. Schick ihn mit, wenn du den Fehler meldest."]:
			var hint := Label.new()
			hint.text = line
			hint.add_theme_color_override("font_color", WindowFrame.MISSING)
			_slots_box.add_child(hint)
		_add_wide_button(_slots_box, "Bericht-Ordner öffnen", _open_report)
	_add_wide_button(_slots_box, "Einstellungen", func() -> void:
		SettingsWindow.open_over(self, _panel)
		_focus_first(get_child(-1)))
	_add_wide_button(_slots_box, "Beenden", func() -> void: Program.quit(get_tree()))
	var version := Label.new()
	version.text = "Version %s" % Program.version()
	version.modulate.a = 0.7
	version.top_level = true  # unten rechts im Fenster statt in der Liste, aber nur auf dieser Seite: Die mit den Klassen reicht bis dorthin
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_slots_box.add_child(version)
	_slots_box.add_theme_constant_override("separation", 3 if _slots_box.get_child_count() > 10 else 10)  # die vollste Seite passt sonst nicht ins kleinste Bild
	_focus_first(_panel)


## Zeile eines Stands: links der Text, rechts ist Platz für Knöpfe.
func _add_slot(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_slots_box.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 420
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


## Lädt einen Stand des Platzes, so wie er dastand (header): Ein zweites Fenster kann den Platz inzwischen geändert haben. Der vorige
## Stand und das vorige Spiel rücken dafür an die Stelle des letzten. Ohne Klasse (von früher) wird sie vorher gewählt.
func _play(slot: int, which: int, header: Dictionary) -> void:
	var unchanged: bool = SaveGame.read_header(slot, which) == header \
		and (which != SaveGame.PREVIOUS or _shows_previous(slot, _block_names, _modes))
	if not unchanged or which != SaveGame.LAST and not SaveGame.take(slot, which):
		_show_slots()
		_say("Das hat nicht geklappt. Starte den PC neu und versuch es noch einmal." if unchanged
			else "Auf dem Platz hat sich gerade etwas geändert. Oben steht, was jetzt da ist.")
		return
	var class_id: String = String(header.get("class", ""))
	if _classes.has(class_id):
		_start(slot, String(header["mode"]), true, class_id)
	else:
		_show_classes(slot, String(header["mode"]), true)


## Die Zeile ganz unten; leer nimmt sie keinen Platz weg.
func _say(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


## Öffnet den Ordner im Explorer, der Bericht vom letzten Mal ist dort schon ausgewählt.
func _open_report() -> void:
	var file_path: String = ProjectSettings.globalize_path(Program.crash_report)
	var opened: bool = OS.shell_show_in_file_manager(file_path) == OK
	_say("Der Bericht vom letzten Mal: %s" % (file_path.get_file() if opened else file_path))


func _show_modes(slot: int) -> void:
	_run_stage(false)
	_clear(_slots_box)
	_clear(_mode_box)
	_say("")
	var title := Label.new()
	title.text = "Neues Spiel auf Platz %d – wähle einen Spielmodus" % slot
	_mode_box.add_child(title)
	SaveGame.remember(slot)  # von genau diesem Stand ist jetzt die Rede, vor jedem späteren fragt das Spiel beim Speichern
	var displaced: String = displaced_text(slot, {}, _block_names, _modes, _classes, _difficulties)
	if not displaced.is_empty():
		var warning := Label.new()
		warning.text = "Achtung: Auf einen Platz passen zwei Spiele. Sobald das neue gespeichert ist, steht nicht mehr auf dem Startbildschirm:\n" + displaced
		warning.add_theme_color_override("font_color", WindowFrame.MISSING)
		_mode_box.add_child(warning)
	elif [SaveGame.LAST, SaveGame.PREVIOUS, SaveGame.OTHER_GAME].any(func(which: int) -> bool: return not SaveGame.read_header(slot, which).is_empty()):
		var hint := Label.new()
		hint.text = "Das Spiel, das hier schon liegt, bleibt erhalten: Es steht dann als „voriges Spiel“ auf dem Startbildschirm."
		_mode_box.add_child(hint)
	for mode_id: String in _modes:
		_add_choice(String(_modes[mode_id].get("name", mode_id)), String(_modes[mode_id].get("description", "")),
			_show_difficulties.bind(slot, mode_id) if _has_enemy(_modes[mode_id]) else _show_classes.bind(slot, mode_id, false))
	_add_wide_button(_mode_box, "Zurück", _show_slots)
	_focus_first(_panel)


## Schwierigkeitsgrad wählen (nur in Modi mit Gegner).
func _show_difficulties(slot: int, mode_id: String) -> void:
	_clear(_mode_box)
	for line: String in ["Neues Spiel auf Platz %d, Modus „%s“ – wähle den Schwierigkeitsgrad" % [slot, String(_modes[mode_id].get("name", mode_id))],
			"Er ändert nur den Gegner, nicht dein eigenes Dorf. Umstellen kannst du ihn auch später im Menü (Esc)."]:
		var label := Label.new()
		label.text = line
		_mode_box.add_child(label)
	for id: String in _difficulties:
		_add_choice(String(_difficulties[id].get("name", id)), GameMode.difficulty_text(mode_id, id), _show_classes.bind(slot, mode_id, false, id))
	_add_wide_button(_mode_box, "Zurück", _show_modes.bind(slot))
	_focus_first(_panel)


## Eine Wahl: links der Knopf, rechts die Beschreibung.
func _add_choice(text: String, description: String, action: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_mode_box.add_child(row)
	var button: Button = _add_button(row, text, action)
	button.custom_minimum_size.x = 230
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := Label.new()
	label.text = Controls.fill(description)
	label.custom_minimum_size.x = 520
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)


## Klasse wählen: bei einem neuen Spiel als Letztes, sonst einmalig beim Weiterspielen eines Stands ohne Klasse.
func _show_classes(slot: int, mode_id: String, load_save: bool, difficulty_id: String = GameSession.DEFAULT_DIFFICULTY) -> void:
	_run_stage(false)
	_clear(_slots_box)
	_clear(_mode_box)
	var title := Label.new()
	title.text = ("Dieser Spielstand hat noch keine Klasse. " if load_save else "") + "Wähle deine Klasse – sie bleibt für die ganze Partie."
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_mode_box.add_child(row)
	for class_id: String in _classes:
		var card := VBoxContainer.new()
		row.add_child(card)
		card.add_child(_figure_view(_classes[class_id]))
		_add_button(card, String(_classes[class_id].get("name", class_id)), _start.bind(slot, mode_id, load_save, class_id, difficulty_id))
		_add_text(card, String(_classes[class_id].get("description", "")))
		if bool(_classes[class_id].get("combat", false)) and not _has_enemy(_modes[mode_id]):
			_add_text(card, "Ohne Gegner bringt diese Klasse wenig.").add_theme_color_override("font_color", WindowFrame.MISSING)
	var back: Callable = _show_difficulties.bind(slot, mode_id) if _has_enemy(_modes[mode_id]) else _show_modes.bind(slot)
	_add_wide_button(_mode_box, "Zurück", _show_slots if load_save else back)
	_focus_first(_panel)
	_fit_stages()


## Die Bühnen der Klassen so fein wie der Bildschirm, sonst sind ihre Bilder auf einem großen unscharf.
func _fit_stages() -> void:
	for stage: SubViewport in _mode_box.find_children("*", "SubViewport", true, false):
		stage.size = Vector2(CARD_SIZE) * get_viewport().get_stretch_transform().get_scale()


static func _has_enemy(mode: Dictionary) -> bool:
	return bool(mode.get("enemy", true))


## Die Figur einer Klasse auf einer eigenen kleinen Bühne, von vorn und in Bewegung.
func _figure_view(entry: Dictionary) -> TextureRect:
	var stage := SubViewport.new()
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_4X
	var figure: Figure = Figure.create(String(entry.get("model", "")), Player.BODY_HEIGHT, _cloth)
	if figure != null:
		figure.rotation_degrees.y = 20.0
		stage.add_child(figure)
		figure.hold(String(entry.get("weapon", "")), Color.TRANSPARENT, true)
		figure.play(Figure.animation_for(false, false, false, figure.is_armed()))
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.position = Vector3(0.0, 1.23, -3.3)  # Platz für Hut und Helmbusch
	camera.rotation_degrees = Vector3(-3.0, 180.0, 0.0)  # die Figur schaut nach -Z
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = 0.5
	stage.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35.0, 150.0, 0.0)
	stage.add_child(light)
	var view := TextureRect.new()
	view.custom_minimum_size = CARD_SIZE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture = stage.get_texture()
	view.add_child(stage)
	return view


func _add_text(card: Control, content: String) -> Label:
	var text := Label.new()
	text.text = Controls.fill(content)
	text.custom_minimum_size.x = CARD_SIZE.x
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(text)
	return text


## Beim Weiterspielen (load_save) holt sich die Welt den Schwierigkeitsgrad aus dem Spielstand.
func _start(slot: int, mode_id: String, load_save: bool, class_id: String, difficulty_id: String = GameSession.DEFAULT_DIFFICULTY) -> void:
	GameSession.slot = slot
	GameSession.mode_id = mode_id
	GameSession.difficulty_id = difficulty_id
	GameSession.class_id = class_id
	GameSession.load_save = load_save
	Program.crash_report = ""  # nach der Partie ist „beim letzten Mal“ eine andere
	_clear(_slots_box)  # Enter auf dem Knopf darf nicht noch einmal starten
	_clear(_mode_box)
	Program.note("Die Welt wird geladen …")
	LoadingScreen.open(self, String((_modes.get(mode_id, {}) as Dictionary).get("goal_text", "")))
	await get_tree().process_frame  # erst das Ladebild zeigen, das Aufbauen hält das Bild kurz an
	await get_tree().process_frame
	LoadingScreen.outlive_menu()
	get_tree().change_scene_to_file(WORLD_SCENE)


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


## Knopf in einer eigenen Zeile.
func _add_wide_button(parent: Control, text: String, action: Callable) -> void:
	var button: Button = _add_button(parent, text, action)
	button.custom_minimum_size.x = PauseMenu.BUTTON_WIDTH
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _clear(box: Control) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()
