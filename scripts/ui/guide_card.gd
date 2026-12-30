class_name GuideCard
extends VBoxContainer
## Kasten „Nächster Schritt“ oben rechts. Welcher Schritt dran ist, weiß Guide, Texte und Sekunden stehen in data/guide.json.
## Klicks gehen hindurch. Neben einem Fenster steht er nur, wenn man den Schritt darin ausführt (stays_beside), nach dem letzten ist er für immer weg.

const AREA := Vector2(236, 260)  ## so groß wird er höchstens (test_guide)
const TOP: float = 12.0
const MARGIN: float = 12.0
const FADE: float = 0.4
const GROUP: StringName = &"guide_card"  ## so findet ihn WindowFrame und rückt zur Seite

var _guide: Guide
var _on: bool  ## Einstellungen, „Nächsten Schritt anzeigen“
var _shown: int = -1  ## dieser Schritt steht da, steps.size() = die Zeile am Ende; -1 = noch keiner
var _praising: bool = false  ## statt seines Textes steht „Geschafft!“ da
var _wait: float  ## Pause am Anfang: So lange liest man unten das Ziel
var _left: float = 0.0  ## so lange stehen „Geschafft!“ und die Zeile am Ende noch da
var _update_in: float = 0.0  ## Sekunden, bis neu gerechnet wird
var _panel := PanelContainer.new()  ## so hoch wie sein Text; der Behälter darum würde nur wachsen
var _number := Label.new()
var _name := Label.new()
var _text := KeyText.new()
var _status := Label.new()


func setup(guide: Guide, village: Village, inventory: Inventory) -> void:
	_guide = guide
	_wait = float(guide.data["seconds"]["before"])
	process_mode = Node.PROCESS_MODE_ALWAYS  # sonst bliebe er über dem Esc-Menü stehen
	z_index = 1  # über dem Dunkel, das ein Fenster um sich legt
	add_to_group(GROUP)
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -MARGIN - AREA.x
	offset_right = -MARGIN
	offset_top = TOP
	_panel.theme_type_variation = &"HudBoard"
	add_child(_panel)
	var box := VBoxContainer.new()
	_panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = guide.data["title"]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label: Label in [title, _number]:
		label.theme_type_variation = &"QuietLabel"
		head.add_child(label)
	_name.theme_type_variation = &"ColumnLabel"
	_name.add_theme_color_override("font_color", WindowFrame.GOLD)
	_text.max_width = AREA.x - WindowFrame.look().get_stylebox(&"panel", &"HudBoard").get_minimum_size().x
	for part: Control in [_name, _text, _status]:
		box.add_child(part)
	for label: Label in [_name, _status]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for part: Control in [self, _panel, box, head]:  # Schrift lässt Klicks von selbst durch
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for source: Signal in [village.changed, inventory.changed, village.research.changed]:
		source.connect(func() -> void: _update_in = 0.0)  # erst im nächsten Bild: Eine Baustelle ist bezahlt, bevor sie im Dorf steht
	_apply_options(GameData.load_game(GameData.SETTINGS_PATH))
	Options.start(get_tree()).changed.connect(_apply_options)


func _apply_options(settings: Dictionary) -> void:
	_on = settings["display"]["guide"]
	_update_in = 0.0  # auch die Tasten können andere sein


## Bleibt er neben diesem Fenster stehen? Dann macht es ihm Platz (WindowFrame). Herstellen, ausbilden, Rohstoffe holen: Das steht in den Schritten.
func stays_beside(window: Node) -> bool:
	return _on and _wait <= 0.0 and not get_tree().paused and (window is InventoryWindow or window is StockWindow \
		or (window is TrainWindow and (window as TrainWindow).trains()))


func area() -> Rect2:
	return Rect2(global_position, AREA)


func _process(delta: float) -> void:
	_update_in -= delta
	var stale: bool = _update_in <= 0.0
	if stale:
		_update_in = 1.0
		_guide.update()
	var paused: bool = get_tree().paused
	if not (paused or _is_covered()):  # käme er, während ein Fenster offen ist, rückte es unter der Maus weg
		_wait -= delta
	var idle: bool = not _on or _wait > 0.0
	visible = not (idle or paused or _is_covered())
	if idle:  # danach steht gleich der offene Schritt da, ohne „Geschafft!“ für den davor
		_shown = -1
		_praising = false
		_left = 0.0
	elif visible:
		_left -= delta
	var last: int = _guide.steps.size()
	if _guide.done and (idle or _guide.open < last or (_shown == last and _left <= 0.0)):
		queue_free()
	elif not idle:
		if _left <= 0.0 and (_praising or _shown != _guide.open):
			_praising = not _praising and _shown >= 0 and _shown < _guide.open  # zurück, weil etwas zerstört wurde, geht es ohne Lob
			if not _praising:
				_shown = _guide.open
				modulate.a = 0.0
				create_tween().tween_property(self, "modulate:a", 1.0, FADE)
			_left = float(_guide.data["seconds"]["done" if _praising else "end"]) if _praising or _shown == last else 0.0
			stale = true
		if stale:
			_write()


func _write() -> void:
	var ended: bool = _shown == _guide.steps.size()
	_number.text = "" if ended else "%d/%d" % [_shown + 1, _guide.steps.size()]
	_name.text = _guide.line(_shown, "name")
	_text.ink = WindowFrame.DONE if _praising else WindowFrame.TEXT
	_text.say(String(_guide.data["done"]) if _praising else _guide.line(_shown, "text"))
	_status.text = "" if _praising or ended else _guide.status()
	var is_note: bool = not ended and _status.text == _guide.steps[_shown].get("status", "")  # sagt nur, wie es geht: Nichts fehlt
	_status.add_theme_color_override("font_color",
		WindowFrame.DONE if _status.text == _guide.data["ready"] else WindowFrame.QUIET if is_note else WindowFrame.MISSING)
	_status.visible = not _status.text.is_empty()


## Jedes andere Fenster räumt ihn weg, und auch eins, das trotz Rücken bis in seine Ecke reicht.
func _is_covered() -> bool:
	return get_tree().get_nodes_in_group(WindowFrame.GROUP).any(func(frame: WindowFrame) -> bool:
		return frame.is_visible_in_tree() and not (stays_beside(frame.window()) and not frame.get_global_rect().intersects(area())))
