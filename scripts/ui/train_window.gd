class_name TrainWindow
extends Control
## Gebäude-Fenster: Name, Leben oder Baufortschritt und was es bringt. In der Karte öffnet es ein Klick auf jedes Gebäude, auch auf
## Baustellen, vor Ort die Taste E dort, wo ausgebildet wird ("opens": "training", z. B. an der Kaserne). Gibt es dort nur eine oder zwei
## Einheiten (deren "trained_in" dieses Gebäude ist), hat jede eine Karte: großes Bild, wofür sie gut ist ("description" in units.json), wie
## lange es dauert, was man hat, der Preis und der Knopf „Ausbilden“. Sind es mehr, hat jede eine Kachel, und ein Klick darauf bildet aus: Darauf
## steht der Preis oder was ihr noch im Weg steht, darunter beim Zeigen, wofür sie gut ist, was fehlt, wie lange es dauert und was man hat. Unten
## steht, wer gerade ausgebildet wird, in der Fußzeile ganz links und weit weg von allem anderen Abreißen, bei einer Baustelle Bau abbrechen. Die
## Regeln selbst stehen in Building (train_problem, train, demolish_problem, demolish).
## Am Großen Portal ("opens": "portal") steht statt der Einheiten der Knopf zum Einschalten.

signal demolished(text: String)  ## Das Gebäude ist weg; text sagt dem Spieler, was er zurückbekam
signal switched_on  ## Gleich läuft das Portal: Das Fenster soll die Sicht darauf freigeben

const ANSWER: float = 124.0  ## Punkte, so breit wie „Bau abbrechen“: „Abreißen“, „Ja, abreißen“ und „Nein“ sind es auch
const FOOT_HEIGHT: float = 44.0  ## Die Fußzeile ist so hoch wie die Frage mit ihren zwei Zeilen: Das Fenster springt nicht, wenn sie erscheint
const TEXT_WIDTH: float = 660.0  ## Punkte: So passt jeder Satz aus buildings.json und units.json in eine Zeile, und der Kasten „Nächster Schritt“ daneben
const COLUMNS: int = 4
const GAP: float = 8.0  ## zwischen zwei Kacheln
## So füllen vier die Breite, und ein Grund hat zwei Zeilen Platz.
## shortcut: Zwei Reihen passen auf den kleinsten Bildschirm, ab der neunten Einheit in einem Gebäude muss das Raster rollen (Test screen meldet es).
const TILE := Vector2((TEXT_WIDTH - (COLUMNS - 1) * GAP) / COLUMNS, 140)
const PORTRAIT: float = 70.0
const PRICE: float = 24.0  ## Bild eines Rohstoffs auf der Kachel …
const STOCK: float = 20.0  ## … und in der Zeile unter den Kacheln
const WORDS: float = 66.0  ## Feld unter den Kacheln: zwei Zeilen, auch wenn nur eine dasteht, sonst springt das Fenster
const FEW: int = 2  ## bis zu so viele Einheiten bekommen eine Karte statt einer Kachel …
const LARGE: float = 132.0  ## … mit so großem Bild
const SWITCH := Vector2(240, 44)
## "opens" -> wofür es die Hände der Figur braucht: Aus der Karte geht es nicht.
const ON_SITE: Dictionary = {"stock": "Rohstoffe herausnehmen", "crafting": "Herstellen", "enchanting": "Verzaubern", "convert": "Umwandeln"}

var _village: Village
var _inventory: Inventory
var _items: Dictionary
var _units: Dictionary
var _building: Building
var _from_map: bool = false
var _frame: WindowFrame
var _state: Label  ## Leben oder Baufortschritt, rechts im Kopf
var _about: Label
var _repair: Label
var _on_site: KeyText
var _cards: VBoxContainer  ## eine Karte je Einheit, wo es wenige gibt …
var _grid: GridContainer  ## … sonst eine Kachel, darunter ein Feld für die Worte dazu
var _words: PanelContainer
var _use: Label  ## wofür die Einheit unter der Maus gut ist, sonst was zu tun ist
var _facts: HBoxContainer  ## darunter: wie lange ihre Ausbildung dauert und was man von dem hat, was sie kostet, sonst was alle kosten
var _time: Label
var _stock: CostRow
var _price: CostRow  ## nur solange auf ihrer Kachel statt des Preises steht, was ihr im Weg ist
var _reason: Label  ## rechts daneben, was zu ihr fehlt, sonst warum gerade niemand ausgebildet werden kann
var _queue: Label
var _switch: Button  ## „Einschalten“, danach steht darauf, wie lange das Portal noch stehen muss
var _switch_text: Label
var _demolish: Button  ## „Abreißen“ oder „Bau abbrechen“, ganz links. Wird nachgefragt, liegt dort nichts: Ein Doppelklick reißt also nichts ab
var _apart: Control  ## die Lücke danach
var _yes: Button
var _no: Button
var _asking: bool = false  ## „Wirklich abreißen?“ steht da
var _just_opened: bool = false  ## mit einem Klick auf das Haus in der Karte, und seither kam noch keiner
var _shown: Array = []  ## Gebäude-Art und ihr "opens" (leer: Baustelle), wofür gerade Kacheln stehen
var _tiles: Dictionary[String, PictureButton] = {}  ## Einheiten-id -> Kachel
var _card_of: Dictionary[String, ActionCard] = {}  ## Einheiten-id -> Karte
var _pointed: String = ""  ## Einheit, auf deren Kachel die Maus zeigt
var _refresh_queued: bool = false


func setup(village: Village, inventory: Inventory, items: Dictionary, units: Dictionary) -> void:
	_village = village
	_inventory = inventory
	_items = items
	_units = units
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # ein Klick daneben kommt bis zur Karte (siehe MapView._unhandled_input)
	_frame = WindowFrame.open_in(self, "")
	_state = Label.new()
	_frame.head.add_child(_state)
	var box: VBoxContainer = _frame.body
	_about = _add_text(box)
	_repair = _add_text(box)
	_on_site = KeyText.new()
	_on_site.wraps = true
	box.add_child(_on_site)
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", int(GAP))
	box.add_child(_cards)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	for direction: String in ["h_separation", "v_separation"]:
		_grid.add_theme_constant_override(direction, int(GAP))
	box.add_child(_grid)
	_words = PanelContainer.new()
	_words.theme_type_variation = &"SaveCard"
	_words.custom_minimum_size.y = WORDS
	box.add_child(_words)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	_words.add_child(lines)
	_use = _add_line(lines)
	var second := HBoxContainer.new()
	second.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(second)
	_facts = HBoxContainer.new()
	_facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_facts.add_theme_constant_override("separation", 16)
	second.add_child(_facts)
	_time = Label.new()
	_time.add_theme_font_size_override("font_size", 15)
	_stock = CostRow.new(STOCK, 15)
	_price = CostRow.new(STOCK, 15)
	for entry: Array in [["Dauer", _time], ["Du hast", _stock], ["Preis", _price]]:
		_facts.add_child(ActionCard.fact(entry[0], entry[1], false))
	_reason = _add_line(second)
	_reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reason.add_theme_color_override("font_color", WindowFrame.MISSING)
	_queue = _add_line(box)
	_switch = _add_button(box, func() -> void:
		if Combat.is_alive(_building):
			switched_on.emit()  # zuerst zu: Hinter dem offenen Fenster wartete „Das Portal läuft“ noch
			_building.portal.start())
	_switch.theme_type_variation = &"MainButton"
	_switch.custom_minimum_size = SWITCH
	_switch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_switch_text = _add_text(box)
	_switch_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frame.foot.custom_minimum_size.y = FOOT_HEIGHT
	var foot := _frame.foot.get_parent() as HBoxContainer
	_demolish = _add_button(foot, _on_demolish.bind(false))
	WindowFrame.keep_apart(foot)
	_apart = foot.get_child(-1) as Control
	for part: Control in [_demolish, _apart]:
		foot.move_child(part, _frame.foot.get_index())
	_yes = _add_button(_frame.actions, _on_demolish.bind(true))
	_yes.text = "Ja, abreißen"
	WindowFrame.keep_apart(_frame.actions)
	_no = _add_button(_frame.actions, _ask.bind(false))
	_no.text = "Nein"
	_no.theme_type_variation = &"BlueButton"
	for button: Button in [_demolish, _yes]:
		button.theme_type_variation = &"DangerButton"
	for button: Button in [_demolish, _yes, _no]:
		button.custom_minimum_size.x = ANSWER
	village.changed.connect(_queue_refresh)
	inventory.changed.connect(_queue_refresh)
	if village.research != null:
		village.research.changed.connect(_queue_refresh)


func _add_text(box: VBoxContainer) -> Label:
	var text := Label.new()
	text.custom_minimum_size.x = TEXT_WIDTH
	text.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	return text


## Eine Zeile, die auch leer ihren Platz behält: Sonst sprängen die Knöpfe darunter, sobald die Maus über eine Kachel fährt.
func _add_line(box: BoxContainer) -> Label:
	var line := Label.new()
	box.add_child(line)
	return line


func _add_button(row: Container, action: Callable) -> Button:
	var button := Button.new()
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	row.add_child(button)
	return button


## Kachel einer Einheit.
static func tile_for(unit: Dictionary) -> PictureButton:
	var tile := PictureButton.new(ItemSlot.icon_of(unit), String(unit.get("name", "?")), TILE, PORTRAIT, false, PRICE)
	tile.note.add_theme_font_size_override("font_size", 14)
	return tile


## Einheiten, die in diesem Gebäude ausgebildet werden (Reihenfolge wie in units.json).
static func units_at(building_id: String, units: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for unit_id: String in units:
		if String(units[unit_id].get("trained_in", "")) == building_id:
			result.append(unit_id)
	return result


## Wer gerade ausgebildet wird, z. B. „In Ausbildung: Keulenkämpfer – noch 9 s · 2 weitere warten“.
static func queue_text(queue: Array[String], seconds_left: float, units: Dictionary) -> String:
	if queue.is_empty():
		return "Niemand in Ausbildung"
	var text: String = GameData.say("In Ausbildung: %s – noch %d s") % [String(units.get(queue[0], {}).get("name", queue[0])), ceili(seconds_left)]
	return text if queue.size() == 1 else text + (GameData.say(" · 1 weiterer wartet") if queue.size() == 2
		else GameData.say(" · %d weitere warten") % (queue.size() - 1))


## Welches Gebäude open() zeigt. from_map: in der Karte angeklickt, statt mit der Figur davorzustehen.
func show_building(building: Building, from_map: bool = false) -> void:
	_building = building
	_from_map = from_map
	_repair.visible = false
	_frame.show_title(String(building.data.get("name", "?")), ItemSlot.icon_of(building.data))
	_about.text = Hud.about_text(building.data, _items, building.village)


## Karten oder Kacheln zum Ausbilden, eine je Einheit.
func _rebuild(trains: bool) -> void:
	for part: Control in _tiles.values() + _card_of.values():
		part.queue_free()
	_tiles.clear()
	_card_of.clear()
	_pointed = ""
	var ids: Array[String] = []
	if trains:
		ids = units_at(_building.building_id, _units)
	_cards.visible = trains and ids.size() <= FEW
	for part: Control in [_grid, _words]:
		part.visible = trains and not _cards.visible
	_queue.visible = trains
	for unit_id: String in ids:
		var button: Button
		if _cards.visible:
			var unit: Dictionary = _units[unit_id]
			var card := ActionCard.new(ItemSlot.icon_of(unit), LARGE, String(unit.get("name", unit_id)), String(unit.get("description", "")), "Ausbilden")
			_cards.add_child(card)
			_card_of[unit_id] = card
			button = card.button
		else:
			var tile: PictureButton = tile_for(_units[unit_id])
			tile.explain(func(on: bool) -> void: _point_at(unit_id if on else ""))
			_grid.add_child(tile)
			_tiles[unit_id] = tile
			button = tile
		button.pressed.connect(func() -> void:
			if is_instance_valid(_building):  # das Gebäude kann inzwischen zerstört sein
				_building.train(unit_id, _units, _items, _inventory))


func _point_at(unit_id: String) -> void:
	_pointed = unit_id
	_refresh()


## War der Klick auf das Haus ein Doppelklick, gilt auch der zweite dem Haus und nicht der Kachel, die jetzt unter der Maus liegt.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if _just_opened and visible and click != null and click.pressed:
		_just_opened = false
		if click.double_click:
			get_viewport().set_input_as_handled()


func open() -> void:
	visible = true
	_just_opened = _from_map
	_asking = false
	_frame.shade.visible = not _from_map  # dort bleibt daneben alles bedienbar, dunkel sähe es gesperrt aus
	_refresh()


func close() -> void:
	visible = false


## Wird hier ausgebildet? Nur dann bleibt der Kasten „Nächster Schritt“ daneben stehen (GuideCard).
func trains() -> bool:
	return _queue.visible


func get_button(unit_id: String) -> Button:
	return _card_of[unit_id].button if _card_of.has(unit_id) else _tiles.get(unit_id)


## Einen Bau bricht ein Klick ab, da geht nichts verloren. Bei einem fertigen Haus fragt der erste nur nach. sure: „Ja, abreißen“.
func _on_demolish(sure: bool) -> void:
	if not Combat.is_alive(_building) or not _building.demolish_problem().is_empty():
		return  # Es kann inzwischen zerstört sein oder das letzte Lager geworden
	var finished: bool = _building.is_finished()
	if finished and not sure:
		_ask(true)
		return
	var what: String = GameData.say("%s abgerissen") % _frame.title.text if finished else GameData.say("Bau abgebrochen")
	demolished.emit(GameData.say("%s: %s wieder im Vorrat") % [what, BuildMode.cost_text(_building.demolish(), _items)])


## „Wirklich abreißen?“ zeigen oder zurücknehmen. Wer mit den Pfeiltasten hier ist, steht danach auf „Nein“ und dann wieder auf „Abreißen“.
func _ask(on: bool) -> void:
	var chosen: bool = (_demolish if on else _no).has_focus()
	_asking = on
	_refresh()
	if chosen:
		(_no if on else _demolish).grab_focus()


func _process(_delta: float) -> void:
	if visible and is_instance_valid(_building):
		_state.text = GameData.say("Leben %d von %d") % [ceili(_building.health), ceili(_building.max_health)] if _building.is_finished() \
			else GameData.say("Im Bau: %d %%") % floori(_building.progress * 100.0)
		_queue.text = queue_text(_building.train_queue, _building.train_seconds_left(_units), _units)
		_repair.text = _repair_text()
		_repair.visible = _repair.visible or not _repair.text.is_empty()  # wird es heil, bleibt der Platz: Sonst sprängen die Knöpfe unter der Maus
		if _switch.visible:
			_show_portal(_building.portal.left)


## Was das Reparieren kostet oder warum es gerade nicht geht; "" = es ist heil oder noch im Bau.
func _repair_text() -> String:
	if not _building.is_damaged():
		return ""
	var problem: String = _building.repair_problem(_items)
	if not problem.is_empty():
		return problem
	if _village.units.any(func(unit: Villager) -> bool: return unit.building_site() == _building):
		return "Wird repariert."
	var cost: String = BuildMode.cost_text(_building.repair_cost(), _items)
	return GameData.say("Reparieren kostet %s. Freie Leute tun es von selbst.") % (GameData.say("nichts") if cost.is_empty() else cost)


func _queue_refresh() -> void:
	if visible and not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


## Kacheln nur neu bauen, wenn es ein anderes Gebäude ist oder die Baustelle gerade fertig wurde (ein Neubau mitten im Klick würde ihn
## verschlucken).
func _refresh() -> void:
	_refresh_queued = false
	if not visible:
		return
	var foot: String = "{release_mouse}: zurück zur Karte" if _from_map else "{interact} oder {release_mouse}: schließen"
	if is_instance_valid(_building):
		var use: String = String(_building.data.get("opens", "")) if _building.is_finished() else ""
		if _shown != [_building.building_id, use]:
			_shown = [_building.building_id, use]
			_rebuild(use == "training")
			_switch.visible = use == "portal"
			_switch_text.visible = _switch.visible
		_on_site.visible = _from_map and ON_SITE.has(use)
		_on_site.say(GameData.say("%s geht nur vor Ort: Geh mit der Figur hin und drück {interact}.") % GameData.say(ON_SITE.get(use, "")))
		var problem: String = _building.demolish_problem()
		var back: String = GameData.say("Du bekommst %s zurück.") % BuildMode.cost_text(_building.refund(), _items)
		_asking = _asking and problem.is_empty() and _building.is_finished()
		_demolish.text = "Abreißen" if _building.is_finished() else "Bau abbrechen"
		_demolish.disabled = not problem.is_empty()
		for part: Control in [_demolish, _apart]:
			part.visible = not _asking
		_frame.actions.visible = _asking
		foot = back if not _building.is_finished() else GameData.say("Wirklich abreißen? %s") % back if _asking else foot if problem.is_empty() else problem
		_refresh_cards()
		_refresh_tiles()
	_frame.foot.ink = WindowFrame.TEXT if _asking else WindowFrame.QUIET
	_frame.show_help(foot)


func _refresh_cards() -> void:
	var have: Callable = CostRow.stock_of(_village, _inventory)
	for unit_id: String in _card_of:
		var cost: Dictionary = _units[unit_id].get("cost", {})
		_card_of[unit_id].show_facts(_building.train_seconds(unit_id, _units), cost, have)
		_card_of[unit_id].show_state(cost, have, _building.train_problem(unit_id, _units, _items, _inventory))


## Fehlt ein Zeitalter oder eine Forschung, trägt die Kachel den Grund statt des Preises, der steht dann darunter. Ist kein Platz mehr, gilt das
## für alle und steht dort einmal, sonst in Worten, was zu der Einheit unter der Maus fehlt. Darüber, wofür sie gut ist, auch wenn sie noch
## gesperrt ist.
func _refresh_tiles() -> void:
	var reason: String = "" if _village.has_room_for_unit() else _village.room_problem()
	for unit_id: String in _tiles:
		var tile: PictureButton = _tiles[unit_id]
		var locked: String = "" if _village.research == null else _village.research.building_problem(_units[unit_id])
		var problem: String = _building.train_problem(unit_id, _units, _items, _inventory)
		tile.set_state(PictureButton.State.OPEN if locked.is_empty() else PictureButton.State.LOCKED)
		tile.disabled = not problem.is_empty()
		if locked.is_empty():
			tile.show_cost(_units[unit_id].get("cost", {}), CostRow.stock_of(_village, _inventory))
		else:
			var later: bool = _village.research.is_full_only(int(_units[unit_id].get("age", 1)))
			tile.show_note(locked.replace(", ", ",\n") if later else locked, not later)  # „Ab Eisenzeit,“ und darunter „im vollen Spiel“
		if unit_id == _pointed:
			reason = problem if locked.is_empty() else ""
	_use.text = String(_units.get(_pointed, {}).get("description", "Zum Ausbilden auf ein Bild klicken." if reason.is_empty() else ""))
	_use.add_theme_color_override("font_color", WindowFrame.QUIET if _pointed.is_empty() else WindowFrame.TEXT)
	_use.visible = not _use.text.is_empty()
	_reason.text = reason
	_show_facts(reason)


## Der Vorrat ist hinter dem offenen Fenster nicht zu sehen, darum steht hier, was man davon hat. Gilt ein Grund für alle, braucht er die Zeile.
func _show_facts(reason: String) -> void:
	_facts.visible = not _pointed.is_empty() or reason.is_empty()
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if _facts.visible else HORIZONTAL_ALIGNMENT_LEFT
	_time.get_parent().visible = not _pointed.is_empty()
	_time.text = GameData.say("%d s") % ceili(_building.train_seconds(_pointed, _units))
	var have: Callable = CostRow.stock_of(_village, _inventory)
	var needed: Dictionary = {}
	for unit_id: String in _tiles:
		if unit_id == _pointed or _pointed.is_empty():
			needed.merge(_units[unit_id].get("cost", {}))
	_stock.show_stock(needed.keys(), have)
	_price.show_cost(needed, have)
	_price.get_parent().visible = _tiles.has(_pointed) and _tiles[_pointed].note.visible


## Vor dem Einschalten steht da, was danach geschieht: Gefragt wird nicht mehr, und abschalten kann man es nicht.
func _show_portal(left: float) -> void:
	_switch.disabled = left != Portal.OFF
	_switch.text = "Einschalten" if left == Portal.OFF else GameData.say("Noch %s") % Portal.clock(left) if left > 0.0 else "Geschafft"
	var hunted: bool = _village.enemies.any(func(foe: Village) -> bool: return foe.main_building != null)  # besiegt schickt er niemanden mehr
	_switch_text.text = "Es stand fünf Minuten und leuchtet weiter." if left == 0.0 \
		else ("Danach muss es fünf Minuten stehen bleiben.\nDer Gegner schickt alle seine Soldaten." if hunted
			else "Danach muss es fünf Minuten stehen bleiben.") if left == Portal.OFF \
		else "So lange muss es noch stehen bleiben.\nDer Gegner schickt alle seine Soldaten." if hunted \
		else "So lange muss es noch stehen bleiben."
