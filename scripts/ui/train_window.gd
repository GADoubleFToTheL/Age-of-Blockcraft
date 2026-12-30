class_name TrainWindow
extends Control
## Gebäude-Fenster: Name, Leben oder Baufortschritt und was es bringt. In der Karte öffnet es ein Klick auf jedes Gebäude, auch auf
## Baustellen, vor Ort die Taste E dort, wo ausgebildet wird ("opens": "training", z. B. an der Kaserne). Gibt es dort nur eine oder zwei
## Einheiten (deren "trained_in" dieses Gebäude ist), hat jede eine Karte: großes Bild, wofür sie gut ist ("description" in units.json),
## Preis und Knopf „Ausbilden“. Sind es mehr, hat jede eine Kachel, und ein Klick darauf bildet aus: Darauf steht der Preis oder was ihr noch
## im Weg steht, darunter beim Zeigen, wofür sie gut ist und was fehlt. Unten steht, wer gerade ausgebildet wird, in der Fußzeile Abreißen, bei
## einer Baustelle Bau abbrechen. Die Regeln selbst stehen in Building (train_problem, train, demolish_problem, demolish).
## Am Großen Portal ("opens": "portal") steht statt der Einheiten der Knopf zum Einschalten.

signal demolished(text: String)  ## Das Gebäude ist weg; text sagt dem Spieler, was er zurückbekam
signal switched_on  ## Das Portal läuft: Das Fenster soll die Sicht darauf freigeben

const DEMOLISH_WIDTH: float = 124.0  ## Punkte, so breit wie „Bau abbrechen“: „Nein“ liegt überall, wo eben noch „Abreißen“ stand …
const FOOT_HEIGHT: float = 44.0  ## … und die Fußzeile ist so hoch wie die Frage mit ihren zwei Zeilen: Das Fenster springt nicht, wenn sie erscheint
const TEXT_WIDTH: float = 660.0  ## Punkte: So passt jeder Satz aus buildings.json und units.json in eine Zeile, und der Kasten „Nächster Schritt“ daneben
const COLUMNS: int = 4
const GAP: float = 8.0  ## zwischen zwei Kacheln
const TILE := Vector2((TEXT_WIDTH - (COLUMNS - 1) * GAP) / COLUMNS, 130)  ## So füllen vier die Breite, und ein Grund hat zwei Zeilen Platz
const PORTRAIT: float = 64.0
const FEW: int = 2  ## bis zu so viele Einheiten bekommen eine Karte statt einer Kachel …
const LARGE: float = 132.0  ## … mit so großem Bild
const TRAIN := Vector2(168, 40)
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
var _on_site: Label
var _cards: VBoxContainer  ## eine Karte je Einheit, wo es wenige gibt …
var _grid: GridContainer  ## … sonst eine Kachel
var _use: Label  ## wofür die Einheit unter der Maus gut ist, sonst was zu tun ist
var _reason: Label  ## warum gerade niemand ausgebildet werden kann, sonst was zu der Einheit unter der Maus fehlt
var _queue: Label
var _switch: Button  ## „Einschalten“, danach steht darauf, wie lange das Portal noch stehen muss
var _switch_text: Label
var _demolish: Button  ## „Abreißen“ oder „Bau abbrechen“. Wird nachgefragt, steht hier „Nein“: Ein Doppelklick reißt also nichts ab
var _yes: Button
var _asking: bool = false  ## „Wirklich abreißen?“ steht da
var _shown: Array = []  ## Gebäude-Art und ihr "opens" (leer: Baustelle), wofür gerade Kacheln stehen
var _tiles: Dictionary[String, PictureButton] = {}  ## Einheiten-id -> Kachel
var _card_of: Dictionary[String, Card] = {}  ## Einheiten-id -> Karte
var _pointed: String = ""  ## Einheit, auf deren Kachel die Maus zeigt
var _refresh_queued: bool = false


## Eine Einheit mit großem Bild und eigenem Knopf.
class Card extends PanelContainer:
	var picture: TextureRect
	var cost := CostRow.new(24.0, 17, true)
	var reason := Label.new()  ## warum es gerade nicht geht
	var button := Button.new()

	func _init(unit: Dictionary) -> void:
		theme_type_variation = &"Slot"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		add_child(row)
		picture = WindowFrame.image(ItemSlot.icon_of(unit), LARGE)
		row.add_child(picture)
		var lines := VBoxContainer.new()
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lines)
		row.add_child(Control.new())  # leer: Vom Knopf bis zum Rand bleibt derselbe Abstand wie beim Bild
		var title := Label.new()
		title.theme_type_variation = &"ColumnLabel"
		title.text = String(unit.get("name", "?"))
		var use := Label.new()
		use.text = String(unit.get("description", ""))
		var price := HBoxContainer.new()
		reason.add_theme_color_override("font_color", WindowFrame.MISSING)
		for part: Control in [title, use, price]:
			lines.add_child(part)
		for text: Label in [use, reason]:
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		price.add_theme_constant_override("separation", 12)
		price.custom_minimum_size.y = 46.0  # zwei Zeilen Grund: Das Fenster springt nicht, wenn er kommt oder geht
		price.add_child(cost)
		reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		price.add_child(reason)
		button.text = "Ausbilden"
		button.theme_type_variation = &"MainButton"
		button.custom_minimum_size = TRAIN
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		price.add_child(button)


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
	_on_site = _add_text(box)
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", int(GAP))
	box.add_child(_cards)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	for direction: String in ["h_separation", "v_separation"]:
		_grid.add_theme_constant_override(direction, int(GAP))
	box.add_child(_grid)
	_use = _add_line(box)
	_reason = _add_line(box)
	_reason.add_theme_color_override("font_color", WindowFrame.MISSING)
	_queue = _add_line(box)
	_switch = _add_button(box, func() -> void:
		if Combat.is_alive(_building):
			_building.portal.start()
			switched_on.emit())
	_switch.theme_type_variation = &"MainButton"
	_switch.custom_minimum_size = SWITCH
	_switch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_switch_text = _add_text(box)
	_switch_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frame.foot.custom_minimum_size.y = FOOT_HEIGHT
	_yes = _add_button(_frame.actions, _on_demolish.bind(true))
	_yes.text = "Ja, abreißen"
	_demolish = _add_button(_frame.actions, _on_demolish.bind(false))
	_demolish.custom_minimum_size.x = DEMOLISH_WIDTH
	_yes.theme_type_variation = &"DangerButton"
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
func _add_line(box: VBoxContainer) -> Label:
	var line := Label.new()
	box.add_child(line)
	return line


func _add_button(row: Container, action: Callable) -> Button:
	var button := Button.new()
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	row.add_child(button)
	return button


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
	for part: Control in [_grid, _use, _reason]:
		part.visible = trains and not _cards.visible
	_queue.visible = trains
	for unit_id: String in ids:
		var button: Button
		if _cards.visible:
			_card_of[unit_id] = Card.new(_units[unit_id])
			_cards.add_child(_card_of[unit_id])
			button = _card_of[unit_id].button
		else:
			var tile := PictureButton.new(ItemSlot.icon_of(_units[unit_id]), String(_units[unit_id].get("name", unit_id)), TILE, PORTRAIT)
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


func open() -> void:
	visible = true
	_asking = false
	_frame.shade.visible = not _from_map  # dort bleibt daneben alles bedienbar, dunkel sähe es gesperrt aus
	_refresh()


func close() -> void:
	visible = false


func get_button(unit_id: String) -> Button:
	return _card_of[unit_id].button if _card_of.has(unit_id) else _tiles.get(unit_id)


## Einen Bau bricht ein Klick ab, da geht nichts verloren. Bei einem fertigen Haus fragt der erste nur nach (oder nimmt die Frage zurück).
## sure: „Ja, abreißen“.
func _on_demolish(sure: bool) -> void:
	if not Combat.is_alive(_building) or not _building.demolish_problem().is_empty():
		return  # Es kann inzwischen zerstört sein oder das letzte Lager geworden
	var finished: bool = _building.is_finished()
	if finished and not sure:
		_asking = not _asking
		_refresh()
		return
	var what: String = GameData.say("%s abgerissen") % _frame.title.text if finished else GameData.say("Bau abgebrochen")
	demolished.emit(GameData.say("%s: %s wieder im Vorrat") % [what, BuildMode.cost_text(_building.demolish(), _items)])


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
		_on_site.text = Controls.fill(GameData.say("%s geht nur vor Ort: Geh mit der Figur hin und drück {interact}.") % GameData.say(ON_SITE.get(use, "")))
		var problem: String = _building.demolish_problem()
		var back: String = GameData.say("Du bekommst %s zurück.") % BuildMode.cost_text(_building.refund(), _items)
		_asking = _asking and problem.is_empty() and _building.is_finished()
		_demolish.text = "Bau abbrechen" if not _building.is_finished() else "Nein" if _asking else "Abreißen"
		_demolish.theme_type_variation = &"TileButton" if _asking else &"DangerButton"
		_demolish.disabled = not problem.is_empty()
		_yes.visible = _asking
		foot = back if not _building.is_finished() else GameData.say("Wirklich abreißen? %s") % back if _asking else foot if problem.is_empty() else problem
		_refresh_cards()
		_refresh_tiles()
	_frame.foot.ink = WindowFrame.TEXT if _asking else WindowFrame.QUIET
	_frame.show_help(foot)


func _refresh_cards() -> void:
	for unit_id: String in _card_of:
		var card: Card = _card_of[unit_id]
		card.reason.text = _building.train_problem(unit_id, _units, _items, _inventory)
		card.button.disabled = not card.reason.text.is_empty()
		card.picture.modulate.a = PictureButton.PALE if card.button.disabled else 1.0
		card.cost.show_cost(_units[unit_id].get("cost", {}), CostRow.stock_of(_village, _inventory))


## Fehlt ein Zeitalter oder eine Forschung, trägt die Kachel den Grund statt des Preises. Ist kein Platz mehr, gilt das für alle und steht
## einmal darunter, sonst steht dort in Worten, was zu der Einheit unter der Maus fehlt. Darüber, wofür sie gut ist, auch wenn sie noch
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
			tile.show_note(locked, true)
		if unit_id == _pointed and locked.is_empty():
			reason = problem
	_use.text = String(_units.get(_pointed, {}).get("description", "Zum Ausbilden auf ein Bild klicken." if reason.is_empty() else ""))
	_use.add_theme_color_override("font_color", WindowFrame.QUIET if _pointed.is_empty() else WindowFrame.TEXT)
	_reason.text = reason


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
