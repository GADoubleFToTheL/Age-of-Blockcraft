class_name MainMenu
extends Control
## Startbildschirm: vor dem Dorf (MenuStage) wenige Knöpfe, „Weiterspielen“ nimmt den jüngsten Stand. Alles Weitere ist eine Seite im
## Fenster: Spielstände, neues Spiel (Spielmodus, Schwierigkeitsgrad, Klasse), Löschen, Mitwirkende.
## Die Wahl geht über GameSession an die Welt.

const WORLD_SCENE: String = "res://scenes/world.tscn"
const SMALLEST_WINDOW := Vector2i(960, 540)  ## dort ist die Schrift noch 12 Bildpunkte hoch
const DIMMED: float = 0.45  ## so hell ist das Dorf hinter dem Ladebild noch
const LICENSES: Dictionary[String, String] = {"de": "res://assets/lizenzen.txt", "en": "res://assets/texte/lizenzen_en.txt"}
const LEFT: float = 56.0  ## dort beginnen Schriftzug und Knöpfe der ersten Seite
const LETTERING := Vector2(440, 96)  ## größer wird der Schriftzug nicht
const BUTTON := Vector2(440, 44)  ## so breit wie Schriftzug und Zierseil
const ASIDE_GAP: float = 14.0  ## Luft vor „Mitwirkende“ und „Beenden“
const PORTRAIT: float = 44.0  ## Bild der Klasse unter „Weiterspielen“ …
const ABOUT_GAP: float = 10.0  ## … und so weit daneben, was in dem Stand steckt
const FRESH: int = 400  ## Millisekunden: So lange nimmt eine eben aufgegangene Seite weder Klick noch Enter an, sonst trifft sie der zweite, der noch der alten galt
const MODE_PICTURE := Vector2(184, 104)  ## Bild eines Spielmodus; fünf Kacheln passen in die kleinste Bildbreite
const GRADE_PICTURE := Vector2(300, 169)  ## … eines Schwierigkeitsgrads
const CLASS_PICTURE := Vector2(184, 242)  ## … einer Klasse …
const CLASS_LOW := Vector2(184, 200)  ## … und so viel davon, wenn darüber noch steht, was auf dem Platz liegt
const RIBBON: float = 21.0  ## so viel vom Fähnchen „Empfohlen“ ist Tuch, darunter liegt nur sein Schatten
const CARD_WIDTH: float = 968.0  ## Karte eines Speicherplatzes mit drei Knöpfen
const QUESTION_WIDTH: float = 700.0  ## … ohne Knöpfe, in der Frage vor dem Löschen und Überschreiben
const FAILED: String = "Das hat nicht geklappt. Starte den PC neu und versuch es noch einmal."
const CHANGED: String = "Auf dem Platz hat sich gerade etwas geändert. Oben steht, was jetzt da ist."

var _language: String  ## in dieser Sprache sind sie gelesen:
var _modes: Dictionary
var _difficulties: Dictionary
var _classes: Dictionary
var _block_names: Array
var _cloth: Color  ## Volksfarbe des Spielers
var _stage: MenuStage  ## das Dorf dahinter, es bewegt sich nur auf der ersten Seite; null ohne Bildschirm (Tests)
var _home := Control.new()  ## die erste Seite
var _panel: WindowFrame  ## alle anderen …
var _page := VBoxContainer.new()  ## … und ihr Inhalt
var _back: Callable  ## dorthin führen „Zurück“ und Esc; leer auf der ersten Seite
var _came_from: Callable = _show_home  ## von dort kam, wer gerade ein neues Spiel anlegt oder eine Klasse nachholt: erste Seite oder Liste
var _number: String = ""  ## „Zahl der Welt“, wie sie im Feld steht: Sie bleibt beim Blättern stehen
var _chosen: String = ""  ## Kennung der gewählten Kachel (_add_choices)
var _picks: Dictionary[String, String] = {}  ## Titel einer Seite -> was dort zuletzt gewählt war: So findet man es beim Blättern wieder, bis zur ersten Seite
var _below: Array[Control] = []  ## was unter den Kacheln steht: „hoch“ führt von dort zur gewählten, sonst wählte es eine andere; „runter“ zum letzten
var _keys: bool = false  ## zuletzt kam eine Taste, nicht die Maus: Dann zeigt der erste Knopf einer neuen Seite gleich seinen goldenen Rand
var _unseen: int = 0  ## so viele Bilder, bis die neue Seite wirklich zu sehen ist
var _open_from: int = 0  ## ab dieser Uhrzeit in Millisekunden nimmt sie Klicks an


func _ready() -> void:
	Program.start(get_tree())
	Program.note("Startbildschirm")
	GameSession.nation = GameSession.DEFAULT_NATION  # wer im nächsten Spiel nebenan wohnt, weiß noch niemand; die Eberleute kommen am frühesten
	Options.start(get_tree())
	get_tree().auto_accept_quit = false  # siehe _notification
	get_window().min_size = SMALLEST_WINDOW
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # aus dem Spiel kommend ist die Maus noch gefangen
	Sounds.start_music()
	Sounds.surround("")
	theme = WindowFrame.look()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_read_data()
	_block_names = WorldAccess.block_names(GameData.load_json(GameData.BLOCKS_PATH))
	_cloth = Color.html(String(GameData.load_json(GameData.PLAYER_PATH).get("cloth", "#ffffff")))
	add_child(backdrop())
	if MenuStage.on:
		_stage = MenuStage.new()
		add_child(_stage)
	_home.set_anchors_preset(Control.PRESET_FULL_RECT)
	_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home.hide()
	add_child(_home)
	_panel = WindowFrame.open_in(self, "")
	_panel.keeps_choice = true
	_panel.cross.tooltip_text = "Zurück"  # genau das tut es hier auf jeder Seite
	_page.add_theme_constant_override("separation", 10)
	_panel.body.add_child(_page)
	_home.visibility_changed.connect(func() -> void:  # auch durch die Einstellungen
		var open: bool = _home.is_visible_in_tree()
		if _stage != null:
			_stage.running = open
		_panel.shade.visible = not open
		if open and _language != TranslationServer.get_locale():
			_read_data()
			_show_home()
		elif open:
			_focus_first(_home))
	_show_home()
	# „Noch eine Partie“ im Siegfenster: gleich zur Klasse, auf dem ersten leeren Platz, sonst auf dem der letzten Partie. Gewählt ist, was eben gespielt wurde.
	var next: Dictionary = GameSession.next
	GameSession.next = {}
	var slot: int = _empty_slot(GameSession.slot)
	if not next.is_empty() and slot > 0:
		_picks = {"Spielmodus": next["mode"], "Schwierigkeitsgrad": next["difficulty"], "Klasse": GameSession.class_id}
		_show_classes(slot, next["mode"], false, next["difficulty"], true)


## Was von den Daten auf den Seiten steht, in der Sprache, die gerade gilt.
func _read_data() -> void:
	_language = TranslationServer.get_locale()
	_modes = GameData.load_json(GameData.MODES_PATH)
	_difficulties = GameData.load_json(GameData.DIFFICULTIES_PATH)
	_classes = GameData.load_json(GameData.CLASSES_PATH).get("classes", {})


func _input(event: InputEvent) -> void:
	if not event is InputEventAction:  # die kommt vom Kreuz oder von „Zurück“ (WindowFrame), nicht von einer Taste
		_keys = not event is InputEventMouse
	if (event is InputEventMouseButton or event.is_action("ui_accept")) and event.is_pressed() and _is_fresh():
		get_viewport().set_input_as_handled()


func _is_fresh() -> bool:
	return _unseen > 0 or Time.get_ticks_msec() < _open_from


## Die Zeit zählt erst, wenn die neue Seite einmal gezeichnet ist: Das allein kann bei den Figuren der Klassen länger dauern als FRESH.
func _process(_delta: float) -> void:
	if _unseen > 0:
		_unseen -= 1
		_open_from = Time.get_ticks_msec() + FRESH


## Eine neue Seite ist da: Ab ihrem blauen Knopf oder der gewählten Kachel, sonst ab dem ersten, gehen Pfeiltasten und Enter. Hat sie
## keinen, ist „Zurück“ gewählt.
func _focus_first(page: Node) -> void:
	_unseen = 2
	var buttons: Array = page.find_children("*", "Button", true, false) + [_panel.back]
	var best: Array = buttons.filter(func(button: Button) -> bool: return button.theme_type_variation in [&"BlueButton", &"ChosenTile"])
	((best + buttons)[0] as Button).grab_focus(not _keys)


## Esc führt dorthin, wohin auch „Zurück“ führt. Die Einstellungen schließen sich selbst. Lange Texte rollen mit Pfeilen, Bild auf und ab,
## Pos1 und Ende; „Zurück“ bleibt dabei gewählt.
func _unhandled_input(event: InputEvent) -> void:
	if _back.is_valid() and event.is_action_pressed("release_mouse"):
		get_viewport().set_input_as_handled()
		Sounds.ui("book_close")
		_back.call()
		return
	for text: RichTextLabel in _page.find_children("*", "RichTextLabel", true, false):
		var bar: VScrollBar = text.get_v_scroll_bar()
		var ways: Dictionary = {"ui_up": -bar.page / 8.0, "ui_down": bar.page / 8.0, "ui_page_up": -bar.page, "ui_page_down": bar.page,
			"ui_home": -bar.max_value, "ui_end": bar.max_value}  # ein Achtel: so viel wie das Mausrad
		for action: String in ways:
			if event.is_action_pressed(action, true):
				bar.value += ways[action]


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
	label.text = Program.title()
	label.theme_type_variation = &"TitleLabel"
	label.add_theme_font_size_override("font_size", 44)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true


## Fenster schließen (X oder Alt+F4): wie „Beenden“.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Program.quit(get_tree())


## Stehen zwei Stände desselben Spiels da: In welchem fehlt etwas, seit eine ältere Fassung ihn geladen hat (World._branch)?
static func _incomplete(header: Dictionary, beside: Dictionary) -> String:
	return GameData.say(" · unvollständig") if header.get("branch", 0) != 0 and header["game"] == beside.get("game") else ""


## Was in einem Spielstand steckt oder warum er nicht lädt, in einer Zeile: „Normal · Gegner: Mittel · Magier, Stufe 3 · 42 min · 17.12.2026 14:03“.
static func save_text(header: Dictionary, modes: Dictionary, classes: Dictionary, difficulties: Dictionary, problem: String = "") -> String:
	if not problem.is_empty():
		return GameData.say("nicht ladbar: %s") % GameData.say(problem)
	return " · ".join(Array(SaveCard.facts(header, modes, classes, difficulties)).filter(func(part: String) -> bool: return not part.is_empty()))


## Was der Startbildschirm hier nicht mehr zeigt, sobald dieses Spiel gespeichert ist (game: seine Kopfdaten, {} = ein neues): eine
## Zeile je Stand, "" = nichts.
static func displaced_text(slot: int, game: Dictionary, block_names: Array, modes: Dictionary, classes: Dictionary, difficulties: Dictionary) -> String:
	var lines: PackedStringArray = []
	for which: int in SaveGame.displaced(slot, game):
		var problem: String = SaveGame.slot_problem(slot, block_names, modes, which)
		if problem != SaveGame.NO_SAVE and (which == SaveGame.OTHER_GAME or _shows_previous(slot, block_names, modes)):
			lines.append(GameData.say("Voriges Spiel – %s" if which == SaveGame.OTHER_GAME else "Voriger Stand – %s")
				% save_text(SaveGame.read_header(slot, which), modes, classes, difficulties, problem))
	return "\n".join(lines)


## Der vorige Stand steht nur da, wenn der letzte nicht lädt und er nicht schon als voriges Spiel darunter steht.
static func _shows_previous(slot: int, block_names: Array, modes: Dictionary) -> bool:
	return not SaveGame.slot_problem(slot, block_names, modes).is_empty() \
		and SaveGame.slot_problem(slot, block_names, modes, SaveGame.PREVIOUS).is_empty() \
		and not SaveGame.supersedes(SaveGame.read_header(slot, SaveGame.OTHER_GAME), SaveGame.read_header(slot, SaveGame.PREVIOUS))


## Die erste Seite: links Schriftzug und Knöpfe, unten rechts Siege und Version, oben rechts der Hinweis nach einem Absturz.
func _show_home() -> void:
	_back = Callable()
	_came_from = _show_home
	_picks.clear()
	_panel.hide()
	_clear(_page)
	_clear(_home)
	var dark := TextureRect.new()  # darauf ist alles lesbar, egal was die Bühne dort zeigt; rechts davon hat das Dorf seine vollen Farben
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	fade.gradient.offsets = [0.0, 0.54, 0.77, 1.0]  # bis zum Rand der Knöpfe dunkel genug für die leise Zeile, dann schnell weg
	fade.gradient.colors = [Color("#1c140ecc"), Color("#1c140ead"), Color("#1c140e57"), Color("#1c140e00")]
	dark.texture = fade
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home.add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	dark.offset_right = 560.0
	var name_of: Label = title()
	_home.add_child(name_of)
	var extent: Vector2 = name_of.get_theme_font("font").get_string_size(name_of.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100)
	name_of.add_theme_font_size_override("font_size", floori(100.0 * minf(LETTERING.x / extent.x, LETTERING.y / extent.y)))
	name_of.add_theme_constant_override("outline_size", 10)
	name_of.add_theme_color_override("font_outline_color", Color("#140d08"))
	name_of.add_theme_constant_override("shadow_offset_x", 0)
	name_of.add_theme_constant_override("shadow_offset_y", 5)
	name_of.add_theme_constant_override("shadow_outline_size", 10)
	name_of.add_theme_color_override("font_shadow_color", Color("#140d08"))
	name_of.position = Vector2(LEFT, 40)
	var ornament := WindowFrame.image(load("res://assets/ui/ornament.png"), 0.0)
	_home.add_child(ornament)
	ornament.position = Vector2(LEFT, 138)
	ornament.size = Vector2(LETTERING.x, 28)
	var column := VBoxContainer.new()
	column.position = Vector2(LEFT, 176)
	column.add_theme_constant_override("separation", 8)
	_home.add_child(column)
	if Program.demo:
		_add_demo_sign(ornament, column)
	var slot: int = _newest()
	if slot > 0:
		var header: Dictionary = SaveGame.read_header(slot)
		var pair := VBoxContainer.new()  # was darin steckt, steht dicht unter dem Knopf, aber nicht unter dessen goldenem Rand
		pair.add_theme_constant_override("separation", 4)
		column.add_child(pair)
		_add_home_button(pair, "Weiterspielen", _play.bind(slot, SaveGame.LAST, header))
		var facts: PackedStringArray = SaveCard.facts(header, _modes, _classes, _difficulties)
		var about := HBoxContainer.new()
		about.add_theme_constant_override("separation", int(ABOUT_GAP))
		pair.add_child(about)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 0)
		if not facts[1].is_empty():  # ein Stand von früher hat keine Klasse
			about.add_child(WindowFrame.image(ItemSlot.icon_of(_classes[header["class"]]), PORTRAIT))
			_add_note(lines, facts[1], WindowFrame.TEXT)
		about.add_child(lines)
		_add_note(lines, _in_lines(" · ".join([facts[0], facts[2], facts[3]])), WindowFrame.QUIET)
	_add_home_button(column, "Neues Spiel", _new_game)
	_add_home_button(column, "Spielstände", _show_slots)
	_add_home_button(column, "Einstellungen", func() -> void:
		SettingsWindow.open_over(self, _home)
		_focus_first((get_child(-1) as SettingsWindow)._frame.head))
	(column.find_children("*", "Button", true, false)[0] as Button).theme_type_variation = &"MainButton"
	WindowFrame.mix_boards(column)
	var gap := Control.new()
	gap.custom_minimum_size.y = ASIDE_GAP
	column.add_child(gap)
	var aside := HBoxContainer.new()  # was man selten braucht: kleiner, dunkler und nebeneinander
	aside.add_theme_constant_override("separation", 8)
	column.add_child(aside)
	for way: Array in [["Mitwirkende", _show_credits], ["Beenden", func() -> void: Program.quit(get_tree())]]:
		var button: Button = _add_button(aside, way[0], way[1])
		button.theme_type_variation = &"QuietButton"
		button.custom_minimum_size.y = 36.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var broken: Array = range(1, SaveGame.SLOTS + 1).filter(func(which: int) -> bool:
		return not SaveGame.slot_problem(which, _block_names, _modes) in ["", SaveGame.NO_SAVE])
	if not broken.is_empty():
		_add_note(column, GameData.say("Platz %s: Der letzte Spielstand lädt nicht. Mehr unter „Spielstände“.") % ", ".join(broken), WindowFrame.MISSING)
	var corner := VBoxContainer.new()
	_home.add_child(corner)
	_add_wins(corner)
	var version := Label.new()
	version.text = GameData.say("Version %s") % Program.shown_version()
	version.theme_type_variation = &"HudLabel"
	version.add_theme_font_size_override("font_size", 13)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	corner.add_child(version)
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	if not Program.crash_report.is_empty():
		_add_crash_hint()
	_home.show()
	_focus_first(_home)


## Probefassung: ein Fähnchen in der Mitte des Zierseils, und über den Knöpfen steht, was drin ist.
func _add_demo_sign(ornament: Control, column: Control) -> void:
	var ribbon := Label.new()
	ribbon.text = "Probefassung"
	ribbon.theme_type_variation = &"Ribbon"
	ribbon.add_theme_font_size_override("font_size", 20)
	ornament.add_child(ribbon)
	ribbon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ribbon.position.y += 2.0  # sonst schaut darunter die Sonne des Zierseils hervor
	var ages: Array = []
	for age: Dictionary in GameData.load_json(GameData.AGES_PATH).values():
		ages.append(age["name"])
		if age.get("demo_ends", false):
			break
	_add_note(column, GameData.say("Mit dabei: %s.\nDeine Spielstände laufen im vollen Spiel weiter.") % Research.listed(ages), WindowFrame.TEXT)


func _add_home_button(column: Control, text: String, action: Callable) -> void:
	var button: Button = _add_button(column, text, action)
	button.theme_type_variation = &"BigButton"
	button.custom_minimum_size = BUTTON


## So breit, dass es neben das Bild der Klasse passt, und nur zwischen zwei Angaben umbrochen, dort ohne den Punkt: Sonst stünde „42“ über
## „min“ oder ein „·“ am Ende.
func _in_lines(text: String) -> String:
	var lines: PackedStringArray = [""]
	for part: String in text.split(" · "):
		var longer: String = part if lines[-1].is_empty() else lines[-1] + " · " + part
		if get_theme_font("font", "QuietLabel").get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1,
				get_theme_font_size("font_size", "QuietLabel")).x <= BUTTON.x - PORTRAIT - ABOUT_GAP:
			lines[-1] = longer
		else:
			lines.append(part)
	return "\n".join(lines)


## Ein Satz zwischen oder unter den Knöpfen der ersten Seite.
func _add_note(column: Control, text: String, color: Color) -> void:
	var note := Label.new()
	note.text = text
	note.theme_type_variation = &"QuietLabel"
	note.add_theme_color_override("font_color", color)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = BUTTON.x - PORTRAIT - ABOUT_GAP
	column.add_child(note)


## Welche Klasse auf welchem Grad schon gewonnen hat (Wins). Vor dem ersten Sieg steht die Tafel nicht da.
func _add_wins(corner: Control) -> void:
	var wins: Dictionary = Wins.all()
	var count: int = 0
	var table := GridContainer.new()
	table.columns = 1 + _classes.size()
	table.add_theme_constant_override("h_separation", 12)
	table.add_child(Control.new())  # die Ecke über den Graden bleibt frei
	for class_id: String in _classes:
		var picture: TextureRect = WindowFrame.image(ItemSlot.icon_of(_classes[class_id]), 40.0)
		picture.mouse_filter = Control.MOUSE_FILTER_PASS
		picture.tooltip_text = _classes[class_id]["name"]
		table.add_child(picture)
	for grade: String in _difficulties:
		var name_of := Label.new()
		name_of.text = _difficulties[grade]["name"]
		name_of.theme_type_variation = &"QuietLabel"
		table.add_child(name_of)
		for class_id: String in _classes:
			var box := Panel.new()  # wie auf der Seite „Ziele“
			box.theme_type_variation = &"Slot"
			box.custom_minimum_size = Vector2(22, 22)
			box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			table.add_child(box)
			if wins.get(class_id, []).has(grade):
				count += 1
				box.add_theme_stylebox_override("panel", get_theme_stylebox("disabled", "DoneTile"))
				var check: TextureRect = WindowFrame.image(load("res://assets/ui/check.png"), 0.0)
				box.add_child(check)
				check.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	if count == 0:
		table.free()
		return
	var card := PanelContainer.new()
	card.theme_type_variation = &"TooltipPanel"
	corner.add_child(card)
	var lines := VBoxContainer.new()
	card.add_child(lines)
	var title_of := Label.new()
	title_of.text = GameData.say("Deine Siege: %d von %d") % [count, _classes.size() * _difficulties.size()]
	title_of.add_theme_color_override("font_color", WindowFrame.GOLD)
	lines.add_child(title_of)
	lines.add_child(table)


func _add_crash_hint() -> void:
	var card := PanelContainer.new()
	card.theme_type_variation = &"TooltipPanel"
	_home.add_child(card)
	var box := VBoxContainer.new()
	card.add_child(box)
	var hint := Label.new()
	hint.text = "Das Spiel wurde beim letzten Mal nicht normal beendet (oder es läuft noch in einem zweiten Fenster).\n" \
		+ "Was zuletzt geschah, steht in einem Bericht auf deinem PC. Schick ihn mit, wenn du den Fehler meldest."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 376.0
	box.add_child(hint)
	_add_button(box, "Bericht-Ordner öffnen", _open_report.bind(hint))
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.minimum_size_changed.connect(card.reset_size)  # nach dem Klick auf den Knopf steht hier weniger


## Öffnet den Ordner im Explorer, der Bericht vom letzten Mal ist dort schon ausgewählt.
func _open_report(hint: Label) -> void:
	var file_path: String = ProjectSettings.globalize_path(Program.crash_report)
	var opened: bool = OS.shell_show_in_file_manager(file_path) == OK
	hint.text = GameData.say("Der Bericht vom letzten Mal: %s") % (file_path.get_file() if opened else file_path)


## Der Platz mit dem jüngsten Stand, der sich laden lässt; 0 = keiner.
func _newest() -> int:
	var newest: int = 0
	var latest: String = ""
	for slot: int in range(1, SaveGame.SLOTS + 1):
		if SaveGame.slot_problem(slot, _block_names, _modes).is_empty():
			var at: String = SaveGame.read_header(slot).get("saved_at", "")  # „24.12.2026 14:03“; in derselben Minute entscheidet die Datei
			at = at.substr(6, 4) + at.substr(3, 2) + at.substr(0, 2) + at.substr(11) + " %d" % FileAccess.get_modified_time(SaveGame.path(slot))
			if newest == 0 or at > latest:
				newest = slot
				latest = at
	return newest


## Der erste leere Platz, sonst dieser.
func _empty_slot(otherwise: int) -> int:
	for slot: int in range(1, SaveGame.SLOTS + 1):
		if not SaveGame.exists(slot):
			return slot
	return otherwise


## Auf dem ersten leeren Platz. Ist keiner leer, wählt der Spieler in der Liste.
func _new_game() -> void:
	var slot: int = _empty_slot(0)
	if slot > 0:
		_show_modes(slot)
	else:
		_show_slots("Alle drei Plätze sind belegt. Wähle, wohin das neue Spiel soll.")


## Beginnt eine Seite im Fenster. back: dorthin führen „Zurück“ und Esc.
func _open_page(title_text: String, back: Callable) -> void:
	_back = back
	_home.hide()
	_clear(_home)
	_clear(_page)
	_clear(_panel.actions)
	_panel.back.theme_type_variation = &"QuietButton"
	_panel.back.text = "Zurück"
	for part: Control in [_panel.back, _panel.cross]:  # siehe _add_choices
		for side: Side in [SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			part.set_focus_neighbor(side, NodePath())
		part.focus_next = NodePath()
		part.focus_previous = NodePath()
	_say("")
	_panel.show_title(title_text)
	_panel.cross.focus_mode = Control.FOCUS_ALL
	_panel.show()


func _show_slots(hint: String = "") -> void:
	_came_from = _show_slots.bind(hint)
	_open_page("Spielstände", _show_home)
	if not hint.is_empty():
		_add_line(hint)
	for slot: int in range(1, SaveGame.SLOTS + 1):
		_add_card(slot, CARD_WIDTH, "Neues Spiel" if not hint.is_empty() else "Weiterspielen")
	_focus_first(_page)


## Was auf einem Platz liegt. wanted: Aufschrift des Knopfs, der blau ist, weil der Spieler dafür hier ist; "" = eine Karte ohne Knöpfe.
func _add_card(slot: int, width: float, wanted: String = "") -> void:
	var card := SaveCard.new(_modes, _classes, _difficulties)
	card.custom_minimum_size.x = width
	_page.add_child(card)
	var problem: String = SaveGame.slot_problem(slot, _block_names, _modes)
	var which: int = SaveGame.LAST
	if not problem.is_empty() and _shows_previous(slot, _block_names, _modes):
		which = SaveGame.PREVIOUS
		# Ein heiler letzter wird sonst zum vorigen Spiel (SaveGame.take). Liegt dort schon eins, bleibt nur seine Datei.
		var gone: bool = problem != SaveGame.BROKEN \
			and SaveGame.slot_problem(slot, _block_names, _modes, SaveGame.OTHER_GAME) != SaveGame.NO_SAVE
		card.warn("%s. %s:" % [GameData.say("Der letzte Spielstand ist beschädigt oder fehlt") if problem == SaveGame.BROKEN \
			else GameData.say("Der letzte Spielstand ist nicht ladbar: %s") % GameData.say(problem),
			GameData.say("Er steht nicht mehr hier, sobald du den vorigen lädst" if gone else "Der vorige ist noch da")])
		problem = ""
	var header: Dictionary = SaveGame.read_header(slot, which)
	var other: Dictionary = SaveGame.read_header(slot, SaveGame.OTHER_GAME)
	var loads: bool = problem.is_empty()
	var row: HBoxContainer = card.add_save(GameData.say("Platz %d") % slot, header, problem, _incomplete(header, other))
	var taken: bool = SaveGame.exists(slot)
	if not taken:
		card.theme_type_variation = &"EmptyCard"
	if not wanted.is_empty():
		if taken:
			SaveCard.add_button(row, "Löschen", _show_delete.bind(slot), &"DangerButton")
		# auf einem belegten Platz leise: Neben „Weiterspielen“ darf nichts heller sein
		SaveCard.add_button(row, "Neues Spiel", _show_modes.bind(slot), &"BlueButton" if wanted == "Neues Spiel" else &"QuietButton" if taken else &"")
		if loads:
			SaveCard.add_button(row, "Weiterspielen" if which == SaveGame.LAST else "Vorigen Stand laden", _play.bind(slot, which, header),
				&"BlueButton" if wanted == "Weiterspielen" else &"QuietButton")
	problem = SaveGame.slot_problem(slot, _block_names, _modes, SaveGame.OTHER_GAME)
	if problem != SaveGame.NO_SAVE:
		row = card.add_save("Voriges Spiel", other, problem, _incomplete(other, header), true)
		if not wanted.is_empty() and problem.is_empty():
			SaveCard.add_button(row, "Voriges Spiel laden", _play.bind(slot, SaveGame.OTHER_GAME, other), &"QuietButton")


## Lädt einen Stand des Platzes, so wie er dastand (header): Ein zweites Fenster kann den Platz inzwischen geändert haben. Der vorige
## Stand und das vorige Spiel rücken dafür an die Stelle des letzten. Ohne Klasse (von früher) wird sie vorher gewählt.
func _play(slot: int, which: int, header: Dictionary) -> void:
	var unchanged: bool = SaveGame.read_header(slot, which) == header \
		and (which != SaveGame.PREVIOUS or _shows_previous(slot, _block_names, _modes))
	if not unchanged or which != SaveGame.LAST and not SaveGame.take(slot, which):
		_show_slots()
		_say(FAILED if unchanged else CHANGED)
		return
	var class_id: String = String(header.get("class", ""))
	if _classes.has(class_id):
		_start(slot, String(header["mode"]), true, class_id)
	else:
		_show_classes(slot, String(header["mode"]), true)


## Die Rückfrage vor dem Löschen, mit allem, was auf dem Platz liegt.
func _show_delete(slot: int) -> void:
	_open_page(GameData.say("Platz %d löschen?") % slot, _came_from)
	_add_card(slot, QUESTION_WIDTH)
	_add_line("Danach ist der Platz leer.").theme_type_variation = &"ColumnLabel"
	_add_line("Eine Sicherung bleibt im Spielstand-Ordner.", WindowFrame.QUIET)
	_panel.ask("Ja, löschen", "Nein, behalten").pressed.connect(_delete.bind(slot, _headers(slot)))
	_focus_first(_page)


## Räumt den Platz, wenn dort noch liegt, was bei der Rückfrage dalag (shown): Ein zweites Fenster kann gerade gespeichert haben.
func _delete(slot: int, shown: Array) -> void:
	var unchanged: bool = _headers(slot) == shown
	var worked: bool = unchanged and SaveGame.clear(slot)
	_show_slots()
	_say(GameData.say("Platz %d ist jetzt leer.") % slot if worked else FAILED if unchanged else CHANGED)


static func _headers(slot: int) -> Array:
	return [SaveGame.LAST, SaveGame.PREVIOUS, SaveGame.OTHER_GAME].map(func(which: int) -> Dictionary: return SaveGame.read_header(slot, which))


func _show_credits() -> void:
	_open_page("Mitwirkende und Lizenzen", _show_home)
	_panel.cross.focus_mode = Control.FOCUS_NONE  # sonst führt „hoch“ von „Zurück“ dorthin, statt den Text zu rollen
	var text := RichTextLabel.new()
	text.threaded = true  # es sind über 2000 Zeilen
	text.bbcode_enabled = true  # nur für die Überschriften; eckige Klammern im Wortlaut der Lizenzen bleiben Klammern
	text.text = RegEx.create_from_string("(?m)^=== (.+) ===$").sub(FileAccess.get_file_as_string(LICENSES[Options.language_of(_language)])
		.replace("[", "[lb]"), "[b]$1[/b]", true) + "\n"  # die letzte Zeile bleibt über dem Verlauf
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # der ganze Text wäre sonst ein Schlüssel
	text.custom_minimum_size = Vector2(886, 414)
	text.add_theme_font_size_override("normal_font_size", 14)
	text.add_theme_font_size_override("bold_font_size", 22)
	text.add_theme_font_override("bold_font", get_theme_font("font", "TitleLabel"))
	text.add_theme_color_override("default_color", WindowFrame.TEXT)
	var field := PanelContainer.new()  # ein dunkles Feld: In die Bretterwand dahinter kann der Verlauf unten nicht auslaufen
	field.theme_type_variation = &"SaveCard"
	field.add_child(text)
	_page.add_child(field)
	var end := TextureRect.new()  # unten läuft der Text aus, statt mitten durch eine Zeile geschnitten zu sein
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = [0.0, 0.85]  # ganz unten ist nichts mehr zu sehen, auch kein Rest einer Zeile
	fade.gradient.colors = [Color(WindowFrame.FIELD, 0.0), WindowFrame.FIELD]
	fade.fill_to = Vector2(0.0, 1.0)
	end.texture = fade
	end.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # sonst ist er so hoch wie sein Bild, und das Ende liegt unter dem Rand
	end.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(end)
	end.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	end.offset_top = -36.0
	end.offset_bottom = 2.0  # über den Rand hinaus, sonst bleibt bei 1920 darunter eine helle Bildzeile frei
	end.offset_right = -14.0  # neben dem Rollbalken
	_focus_first(_page)


## Unten links neben „Zurück“: eine Meldung oder, wenn es nichts zu melden gibt, nur dessen Taste.
func _say(text: String) -> void:
	_panel.show_help("{release_mouse}" if text.is_empty() else text, _panel.back.text)
	_panel.foot.ink = WindowFrame.QUIET if text.is_empty() else WindowFrame.TEXT


func _show_modes(slot: int) -> void:
	_open_page("Spielmodus", _came_from)
	_add_line(GameData.say("Neues Spiel auf Platz %d – wähle einen Spielmodus") % slot)
	_add_displaced(slot)
	_add_choices(_modes, MODE_PICTURE, func(id: String) -> String: return String(_modes[id].get("description", "")), "Weiter mit „%s“",
		func(id: String) -> void:
			if _has_enemy(_modes[id]):
				_show_difficulties(slot, id)
			else:
				_show_classes(slot, id, false))
	_add_number()
	_focus_first(_page)


## Aus „Welt 0483921“ wird „483921“: höchstens sechs Ziffern, vorn keine Null (eine Welt null gibt es nicht).
static func _digits(text: String) -> String:
	return "".join(Array(text.split("")).filter(func(letter: String) -> bool: return letter.is_valid_int())).lstrip("0").left(6)


## Das Feld „Zahl der Welt“ unter den Modi. Enter führt zu ihnen zurück.
func _add_number() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_page.add_child(row)
	var field := LineEdit.new()
	field.name = "WorldNumber"
	field.text = _number
	field.placeholder_text = "Zufall"
	field.select_all_on_focus = true
	field.context_menu_enabled = false
	field.custom_minimum_size.x = 110
	field.focus_entered.connect(field.edit)  # mit den Pfeiltasten angekommen gleich tippen
	field.gui_input.connect(_unhandled_input)  # Esc beendete sonst nur das Tippen
	field.gui_input.connect(func(event: InputEvent) -> void:  # hoch und runter behielte das Feld für sich, man käme nicht mehr hinaus
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			field.find_valid_focus_neighbor(SIDE_TOP if event.is_action("ui_up") else SIDE_BOTTOM).grab_focus()
			field.accept_event())
	field.text_submitted.connect(func(_text: String) -> void:
		_focus_first(_page)
		_unseen = 0)  # die Seite ist nicht neu: Das nächste Enter geht weiter
	field.text_changed.connect(func(text: String) -> void:  # ohne max_length: Das schnitte Eingefügtes ab, bevor hier die Ziffern herausgesucht sind
		_number = _digits(text)
		if _number != text:
			var before: int = _digits(text.left(field.caret_column)).length()
			field.text = _number
			field.caret_column = before)
	for text: String in ["Zahl der Welt", "Gleiche Zahl, gleiche Welt. Leer lassen: eine neue."]:
		var label := Label.new()
		label.text = text
		row.add_child(label)
	(row.get_child(1) as Label).theme_type_variation = &"QuietLabel"
	row.add_child(field)
	row.move_child(field, 1)
	for button: Control in _below:  # sonst springt „hoch“ über das Feld hinweg zu den Kacheln
		button.focus_neighbor_top = button.get_path_to(field)
	field.focus_neighbor_bottom = field.get_path_to(_below[-1])
	_below[0].focus_previous = NodePath()
	_below = [field]


## Was ein neues Spiel auf diesem Platz mit denen macht, die schon da liegen.
func _add_displaced(slot: int) -> void:
	SaveGame.remember(slot)  # von genau diesem Stand ist jetzt die Rede, vor jedem späteren fragt das Spiel beim Speichern
	var displaced: String = displaced_text(slot, {}, _block_names, _modes, _classes, _difficulties)
	if not displaced.is_empty():
		_add_line("Achtung: Auf einen Platz passen nur zwei Spiele. Sobald das neue gespeichert ist, verschwindet aus deiner Liste:", WindowFrame.MISSING)
		_add_line(displaced)
	elif [SaveGame.LAST, SaveGame.PREVIOUS, SaveGame.OTHER_GAME].any(func(which: int) -> bool: return not SaveGame.read_header(slot, which).is_empty()):
		_add_line("Das Spiel, das hier schon liegt, bleibt erhalten: Es steht dann als „voriges Spiel“ unter „Spielstände“.", WindowFrame.QUIET)


## Schwierigkeitsgrad wählen (nur in Modi mit Gegner).
func _show_difficulties(slot: int, mode_id: String) -> void:
	_open_page("Schwierigkeitsgrad", _show_modes.bind(slot))
	_add_line(GameData.say("Neues Spiel auf Platz %d, Modus „%s“ – wähle den Schwierigkeitsgrad") % [slot, String(_modes[mode_id].get("name", mode_id))])
	_add_choices(_difficulties, GRADE_PICTURE, func(id: String) -> String: return GameMode.difficulty_text(mode_id, id), "Weiter mit „%s“",
		func(id: String) -> void: _show_classes(slot, mode_id, false, id))
	_add_line(Controls.fill(GameData.say("Er ändert nur den Gegner, nicht dein eigenes Dorf. Umstellen kannst du ihn auch später im Menü ({release_mouse}).")), WindowFrame.QUIET)
	_focus_first(_page)


## Kacheln mit Bild nebeneinander, eine je Wahl. Klick oder Pfeiltaste wählt nur; weiter geht es mit dem blauen Knopf unten rechts, einem
## Doppelklick oder Enter. Unter der Reihe steht mehr über die gewählte, solange die Maus auf eine andere zeigt, über die. Gewählt ist, was es
## beim letzten Mal war (_picks), sonst die empfohlene.
## onward: Aufschrift des Knopfs, %s = der Name; action(Kennung): was er tut; chosen: anfangs gewählt, wenn keine empfohlen ist, "" = die erste;
## more: was unter dem Text je Wahl noch steht; figures: Figur auf der Bühne statt des Bilds. Ergebnis: die Kachel jeder Wahl.
func _add_choices(choices: Dictionary, picture: Vector2, description: Callable, onward: String, action: Callable, chosen: String = "",
		more: Dictionary[String, Control] = {}, figures: Dictionary[String, FigureView] = {}) -> Dictionary[String, PictureButton]:
	if choices.values().any(func(choice: Dictionary) -> bool: return choice.has("recommended")):
		_page.add_child(Control.new())  # Luft für das Fähnchen
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_page.add_child(row)
	var card := PanelContainer.new()
	card.theme_type_variation = &"SaveCard"
	_page.add_child(card)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	card.add_child(lines)
	var title_of := Label.new()
	title_of.theme_type_variation = &"ColumnLabel"
	lines.add_child(title_of)
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var width: float = choices.size() * (picture.x + 22.0) - 34.0  # Kacheln und Lücken ohne den Rand der Karte
	for id: String in choices:  # so hoch wie der längste Text: Sonst springt die Seite, wenn einer kürzer ist
		var rows: int = roundi(get_theme_font("font", "Label").get_multiline_string_size(Controls.fill(description.call(id)), HORIZONTAL_ALIGNMENT_LEFT,
			width, 17).y / get_theme_font("font", "Label").get_height(17))
		text.custom_minimum_size.y = maxf(text.custom_minimum_size.y, rows * 24.0)
	lines.add_child(text)
	for id: String in more:
		lines.add_child(more[id])
	var go: Button = _add_button(_panel.actions, "", func() -> void: action.call(_chosen))
	go.theme_type_variation = &"BlueButton"
	_below = [_panel.back, go]
	go.focus_neighbor_left = go.get_path_to(_panel.back)  # quer durch die Kacheln darf keine Pfeiltaste gehen: Sie wählte jede davon
	_panel.back.focus_neighbor_right = _panel.back.get_path_to(go)
	var tiles: Dictionary[String, PictureButton] = {}
	var explain := func(id: String) -> void:
		title_of.text = tiles[id].title.text
		text.text = Controls.fill(description.call(id))
		for other: String in more:
			more[other].visible = other == id
	var choose := func(id: String) -> void:
		_chosen = id
		_picks[_panel.title.text] = id
		go.text = GameData.say(onward) % tiles[id].title.text
		for other: String in tiles:
			tiles[other].show_chosen(other == id)
			if figures.has(other):
				figures[other].live(other == id)
			tiles[other].focus_neighbor_bottom = tiles[other].get_path_to(_below[-1])
			tiles[other].focus_next = tiles[other].get_path_to(_below[0])  # für Tab ist die Reihe ein einziger Halt, sonst wählte er jede davon
			tiles[other].focus_previous = tiles[other].get_path_to(_panel.cross)
		for part: Control in _below:
			part.focus_neighbor_top = part.get_path_to(tiles[id])
		_below[0].focus_previous = _below[0].get_path_to(tiles[id])
		_panel.cross.focus_neighbor_bottom = _panel.cross.get_path_to(tiles[id])
		_panel.cross.focus_next = _panel.cross.get_path_to(tiles[id])
		explain.call(id)
	var words: float = 76.0 if choices.size() > 3 else 58.0  # auf einer schmalen Kachel braucht der kurze Text zwei Zeilen
	for id: String in choices:
		var tile := PictureButton.new(ItemSlot.icon_of(choices[id]), String(choices[id].get("name", id)), picture + Vector2(12, words), 0.0)
		tiles[id] = tile
		tile._picture.custom_minimum_size = picture
		if figures.has(id):
			tile._picture.texture = null
			tile._picture.add_child(figures[id])
			figures[id].set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tile.title.add_theme_font_size_override("font_size", 17)
		tile.note.add_theme_font_size_override("font_size", 14)
		tile.show_note(String(choices[id].get("brief", "")))
		tile.explain(func(on: bool) -> void:
			if on and _is_fresh():  # nach einem Doppelklick liegt die Maus schon auf irgendeiner Kachel, ohne dass jemand darauf zeigt
				return
			tile.show_chosen(id == _chosen, on)
			if figures.has(id):
				figures[id].live(on or id == _chosen)
			explain.call(id if on else _chosen))
		for picked: Signal in [tile.focus_entered, tile.pressed]:
			picked.connect(choose.bind(id))
		tile.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseMotion and title_of.text != tile.title.text:
				tile.mouse_entered.emit()  # jetzt zeigt jemand darauf
			if event.is_action_pressed("ui_accept") or event is InputEventMouseButton and event.double_click and event.is_action("inventory_select"):
				tile.accept_event()
				go.pressed.emit())
		row.add_child(tile)
		go.text = GameData.say(onward) % tile.title.text
		go.custom_minimum_size.x = maxf(go.custom_minimum_size.x, go.get_minimum_size().x)  # so breit wie der längste Name, sonst springt er
		if bool(choices[id].get("recommended", false)):
			chosen = id
			var ribbon := Label.new()
			ribbon.name = "Recommended"
			ribbon.text = "Empfohlen"
			ribbon.theme_type_variation = &"Ribbon"
			tile.add_child(ribbon)
			ribbon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
			ribbon.position.y = PictureButton.INSET - RIBBON  # auf der Kante, das Bild bleibt frei
	var last: String = _picks.get(_panel.title.text, "")
	choose.call(last if tiles.has(last) else tiles.keys()[0] if chosen.is_empty() else chosen)
	return tiles


## Klasse wählen: bei einem neuen Spiel als Letztes, sonst einmalig beim Weiterspielen eines Stands ohne Klasse. again: „Noch eine Partie“,
## der Spieler sah die Seiten davor nicht.
func _show_classes(slot: int, mode_id: String, load_save: bool, difficulty_id: String = GameSession.DEFAULT_DIFFICULTY, again: bool = false) -> void:
	_open_page("Klasse", _came_from if load_save
		else _show_difficulties.bind(slot, mode_id) if _has_enemy(_modes[mode_id]) else _show_modes.bind(slot))
	_add_line("Dieser Spielstand hat noch keine Klasse. Wähle deine Klasse – sie bleibt für die ganze Partie." if load_save
		else GameData.say("Neues Spiel auf Platz %d, Modus „%s“, Gegner: %s. Wähle deine Klasse – sie bleibt für die ganze Partie.")
		% [slot, _modes[mode_id]["name"], _difficulties[difficulty_id]["name"]] if again
		else "Wähle deine Klasse – sie bleibt für die ganze Partie. Schwert und Spitzhacke stellst du dir im Spiel selbst her.")
	if again:
		_add_displaced(slot)
	var useful: Array = _classes.keys().filter(func(id: String) -> bool: return _has_enemy(_modes[mode_id]) or not bool(_classes[id].get("combat", false)))
	var abilities: Dictionary[String, Control] = {}
	var figures: Dictionary[String, FigureView] = {}
	for id: String in _classes:
		abilities[id] = _abilities_of(id)
		figures[id] = FigureView.new(String(_classes[id].get("model", "")), String(_classes[id].get("weapon", "")), _cloth, _classes[id])
	var tiles: Dictionary[String, PictureButton] = _add_choices(_classes, CLASS_PICTURE if _page.get_child_count() == 1 else CLASS_LOW, func(id: String) -> String: return String(_classes[id].get("description", "")),
		"Als %s weiterspielen" if load_save else "Als %s beginnen",
		func(id: String) -> void: _start(slot, mode_id, load_save, id, difficulty_id), useful[0], abilities, figures)
	for id: String in tiles:
		if not id in useful:
			tiles[id].show_note("Diese Klasse ist vor allem zum Kämpfen da.", true)
	_focus_first(_page)


## Die Fähigkeiten einer Klasse nebeneinander: Bild, Name, ab welcher Stufe und der kurze Satz aus dem Klassenbaum.
func _abilities_of(class_id: String) -> Control:
	var space := MarginContainer.new()
	space.add_theme_constant_override("margin_top", 8)
	space.add_theme_constant_override("margin_bottom", 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	space.add_child(row)
	for perk: Dictionary in _classes[class_id].get("tree", {}).values():
		if not perk.has("ability"):
			continue
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", int(ABOUT_GAP))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cell)
		cell.add_child(WindowFrame.image(load(AbilitySlot.ICON_DIR + String(perk["ability"]["icon"]) + ".png"), PORTRAIT))
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(words)
		var level: int = int(perk.get("level", 1))
		var title: String = perk["name"] if level == 1 else GameData.say("%s (ab Stufe %d)") % [perk["name"], level]
		for text: String in [title, perk.get("brief", "")]:
			var line := Label.new()
			line.text = text
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.theme_type_variation = &"QuietLabel" if words.get_child_count() > 0 else &""
			words.add_child(line)
	return space


static func _has_enemy(mode: Dictionary) -> bool:
	return bool(mode.get("enemy", true))


## Beim Weiterspielen (load_save) holt sich die Welt den Schwierigkeitsgrad aus dem Spielstand.
func _start(slot: int, mode_id: String, load_save: bool, class_id: String, difficulty_id: String = GameSession.DEFAULT_DIFFICULTY) -> void:
	GameSession.slot = slot
	GameSession.mode_id = mode_id
	GameSession.difficulty_id = difficulty_id
	GameSession.class_id = class_id
	GameSession.load_save = load_save
	GameSession.world_seed = int(_number) if int(_number) > 0 else randi_range(1, 999999)  # beim Laden gilt die aus dem Spielstand
	Program.crash_report = ""  # nach der Partie ist „beim letzten Mal“ eine andere
	_back = Callable()
	_clear(_home)  # Enter auf dem Knopf darf nicht noch einmal starten
	_clear(_page)
	_clear(_panel.actions)
	Program.note("Die Welt wird geladen …")
	LoadingScreen.open(self, GameMode.goal_text(_modes.get(mode_id, {}), load_save and SaveGame.read_header(slot).has("won")))
	await get_tree().process_frame  # erst das Ladebild zeigen, das Aufbauen hält das Bild kurz an
	await get_tree().process_frame
	LoadingScreen.outlive_menu()
	get_tree().change_scene_to_file(WORLD_SCENE)


## So breit wie die Seite: Wie breit die ist, sagen ihre Karten.
func _add_line(text: String, color: Color = WindowFrame.TEXT) -> Label:
	var line := Label.new()
	line.text = text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if color == WindowFrame.QUIET:
		line.theme_type_variation = &"QuietLabel"
	line.add_theme_color_override("font_color", color)
	_page.add_child(line)
	return line


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _clear(box: Control) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()
