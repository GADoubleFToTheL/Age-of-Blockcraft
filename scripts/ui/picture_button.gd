class_name PictureButton
extends Button
## Kachel zum Drücken: Bild, Name und darunter der Preis oder ein Satz. Stehend (Bau-Brett, Ausbilden) oder liegend (Forschung, Runentisch).
## Neu bauen nur, wenn sich ändert, welche Kacheln es gibt: Ein Neubau verschluckt den Klick. Preis, Satz und Zustand lassen sich ändern.

enum State { OPEN, LOCKED, DONE, READY }

const INSET: float = 6.0
const BADGE: float = 20.0  ## Haken oder Schloss in der Ecke
const PALE := Color(0.73, 0.73, 0.73)  ## Bild von etwas Gesperrtem: volle Farbe, nur weniger Licht. Durchsichtig würde es auf dem dunklen Grund grau
const PAST := Color(0.86, 0.86, 0.86)  ## Bild von etwas Erledigtem: Es tritt hinter das zurück, was jetzt geht
const BEHIND := Color(0.93, 0.93, 0.93)  ## Bild, wenn aus der Reihe eine andere gewählt ist: Die Wahl zeigen schon Tuch und Rand

var lines := VBoxContainer.new()  ## Name, Preis oder Satz; darunter passt noch mehr
var title := Label.new()
var cost: CostRow
var note := Label.new()  ## Grund oder Zusatz statt des Preises
var faded: Color = WindowFrame.QUIET  ## Farbe des Namens, solange es gesperrt ist (set_state)
var _picture: TextureRect
var _badge: TextureRect = WindowFrame.image(null, BADGE)
var _ink: Color = WindowFrame.QUIET  ## Farbe des Satzes


func _init(picture: Texture2D, title_text: String, tile: Vector2, picture_size: float, lying: bool = false, price_size: float = 13.0) -> void:
	cost = CostRow.new(price_size, roundi(price_size / 6.0) + 11)  # die Schrift wächst nur ein wenig mit
	theme_type_variation = &"TileButton"
	focus_mode = Control.FOCUS_NONE  # sonst schluckt die Kachel Tab und Leertaste
	custom_minimum_size = tile
	var box := BoxContainer.new()
	box.vertical = not lying
	box.add_theme_constant_override("separation", 5 if lying else 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH  # ist der Inhalt größer, fehlt auf beiden Seiten gleich viel Rand
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(INSET))
	_picture = WindowFrame.image(picture, picture_size)
	box.add_child(_picture)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 0)
	box.add_child(lines)
	title.text = title_text
	title.theme_type_variation = &"TileLabel"
	note.theme_type_variation = &"TileNote"
	for line: Control in [title, cost, note]:
		line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if lying else Control.SIZE_SHRINK_CENTER
		lines.add_child(line)
	if not lying:  # ein Grund braucht hier zwei Zeilen; Bild und Name bleiben oben, damit sie in jeder Kachel der Reihe gleich hoch stehen
		note.size_flags_horizontal = Control.SIZE_FILL
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.visible = false
	add_child(_badge)
	_badge.size = Vector2(BADGE, BADGE)
	_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 4)


## Zum Wählen auch mit den Pfeiltasten: show(true), sobald die Maus darauf zeigt oder sie gewählt ist, danach show(false).
func explain(show: Callable) -> void:
	focus_mode = Control.FOCUS_ALL
	for entered: Signal in [mouse_entered, focus_entered]:
		entered.connect(show.bind(true))
	mouse_exited.connect(show.bind(false))
	focus_exited.connect(func() -> void:
		if not is_hovered():  # nach einem Klick nimmt die Maus die Auswahl weg, zeigt aber weiter darauf
			show.call(false))


## Ein Klick auf etwas, das gerade nicht geht, klopft wie überall im Spiel. Fertiges bleibt still.
func _gui_input(event: InputEvent) -> void:
	if disabled and theme_type_variation != &"DoneTile" and event.is_action_pressed("inventory_select"):
		Sounds.ui("denied")


## Preis unter dem Namen; have und points wie bei CostRow.
func show_cost(price: Dictionary, have: Callable, points: int = 0) -> void:
	cost.show_cost(price, have, points)
	cost.fit(custom_minimum_size.x - 8.0)
	cost.visible = true
	note.visible = false


## Ein Satz statt des Preises: orange ein Grund („Ab Bronzezeit“), sonst leise ein Zusatz („Verbesserung“).
func show_note(text: String, missing: bool = false) -> void:
	note.text = text
	_ink = WindowFrame.MISSING if missing else WindowFrame.QUIET
	note.add_theme_color_override("font_color", WindowFrame.TEXT if theme_type_variation == &"ChosenTile" else _ink)
	note.visible = not text.is_empty()  # sonst rückt der Name in die obere Hälfte
	cost.visible = false


## Dunkleres Bild: Dafür fehlt noch etwas, auch wenn man die Farbe im Preis nicht sieht. Drücken lässt sie sich trotzdem.
func show_lacking(on: bool) -> void:
	_picture.modulate = PALE if on else Color.WHITE


## Eine aus der Reihe ist gewählt: Sie liegt auf blauem Tuch, die anderen treten zurück. pointed: Die Maus zeigt gerade auf diese.
func show_chosen(on: bool, pointed: bool = false) -> void:
	theme_type_variation = &"ChosenTile" if on else &"TileButton"
	note.add_theme_color_override("font_color", WindowFrame.TEXT if on else _ink)  # Leises und Orange wären auf dem Tuch nicht zu lesen
	_picture.modulate = Color.WHITE if on or pointed else BEHIND


## Zeichen in der Ecke: "check", "lock" oder "" = keins.
func show_badge(picture: String) -> void:
	_badge.texture = null if picture.is_empty() else load("res://assets/ui/%s.png" % picture)


## Haken oder Schloss auf die untere rechte Ecke des Bilds: Auf einer schmalen liegenden Kachel braucht der Name die ganze Breite.
func badge_on_picture() -> void:
	var side: float = _picture.custom_minimum_size.x
	_badge.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_badge.offset_left = INSET + side - BADGE + 3.0
	_badge.offset_top = side / 2.0 - BADGE + 3.0
	_badge.offset_right = _badge.offset_left + BADGE
	_badge.offset_bottom = _badge.offset_top + BADGE


## Gesperrt, aber zum Anklicken: dunkler, flach und mit Schloss. Für eine liegende Kachel, die sich beim Klick oder Zeigen erklärt (Rezepte).
func show_locked(on: bool) -> void:
	theme_type_variation = &"LockedTile" if on else &"TileButton"
	show_badge("lock" if on else "")
	_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE, 4)  # auf dem Bild: Oben rechts steht der Name
	show_lacking(on)
	title.add_theme_color_override("font_color", WindowFrame.QUIET if on else WindowFrame.TEXT)


## LOCKED: dunkler, mit Schloss. DONE: grüner Rand, mit Haken, etwas zurückgenommen. Beide lassen sich nicht drücken. READY: blauer Rand, das geht
## jetzt; fehlen nur Rohstoffe, setzt der Aufrufer disabled, und er bleibt blau. badge = false lässt das Zeichen weg, wenn schon über der ganzen
## Reihe eins steht.
func set_state(state: State, badge: bool = true) -> void:
	disabled = state == State.LOCKED or state == State.DONE
	theme_type_variation = &"DoneTile" if state == State.DONE else &"ReadyTile" if state == State.READY else &"TileButton"
	show_badge("check" if state == State.DONE else "lock" if state == State.LOCKED else "")
	_badge.visible = badge
	_picture.modulate = PALE if state == State.LOCKED else PAST if state == State.DONE else Color.WHITE
	ink(title, faded if state == State.LOCKED else WindowFrame.TEXT)


## Schriftfarbe eines Texts. Die Seiten fragen bei jeder Änderung im Dorf, und das Setzen ist teuer, auch wenn sie gleich bleibt.
static func ink(label: Label, color: Color) -> void:
	if label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)
