class_name Inventory
extends RefCounted
## Gegenstände der Figur. Die ersten Felder sind die Schnellleiste, danach kommt das Inventar.
## Ein Feld ist leer ({}) oder {"item": "<id aus items.json>", "count": <Anzahl>}, bei Ausrüstung evtl. mit
## "enchantments": {id: Stufe} und "durability" (wie oft es noch benutzt werden kann; fehlt = wie neu). Dazu kommt das Rüstungsfeld (armor), das nicht zu den normalen Feldern zählt.
## Nur bei offenem Inventar-Fenster gebraucht: das Raster zum Herstellen (grid) und der Stapel am Mauszeiger (hand).

signal changed

const ARMOR: int = -2  ## Nummer des Rüstungsfelds für slot_at und set_enchantment (die normalen Felder zählen ab 0)
const GRID: int = 100  ## Nummern der Raster-Felder: GRID … GRID + 8 (zeilenweise, Crafting.SIZE breit)

var hotbar_size: int
var selected: int = 0  ## gewähltes Feld der Schnellleiste
## Rüstungsfeld; liegt außerhalb der normalen Felder, damit add, count und remove_item es nie benutzen
## (keine abgebauten Blöcke darin, und die Rüstung wird nie zum Bezahlen genommen).
var armor: Dictionary = {}
## Raster zum Herstellen und Stapel am Mauszeiger. Beide zählen nicht zum Inventar: add, count und remove_item
## lassen sie in Ruhe; beim Schließen des Fensters wandert ihr Inhalt zurück in die Felder (stow).
var grid: Array[Dictionary] = []
var hand: Dictionary = {}

var _items: Dictionary
var _slots: Array[Dictionary] = []


func _init(items: Dictionary, hotbar_slots: int, inventory_slots: int) -> void:
	_items = items
	hotbar_size = hotbar_slots
	for i: int in hotbar_slots + inventory_slots:
		_slots.append({})  # jedes Feld ein eigenes leeres Dictionary, nicht alle dasselbe
	for i: int in Crafting.SIZE * Crafting.SIZE:
		grid.append({})


## Für den Spielstand: alle Felder, das Rüstungsfeld, das gewählte Feld, Raster und Hand.
func save_state() -> Dictionary:
	return {"slots": _slots.duplicate(true), "armor": armor.duplicate(true), "selected": selected,
		"grid": grid.duplicate(true), "hand": hand.duplicate(true)}


## Gegenstände, die es in items.json nicht mehr gibt, bleiben weg (leeres Feld).
func load_state(state: Dictionary) -> void:
	var slots: Array = state.get("slots", [])
	for i: int in _slots.size():
		_slots[i] = _known(slots[i]) if i < slots.size() else {}
	armor = _known(state.get("armor", {}))
	var cells: Array = state.get("grid", [])  # fehlt in älteren Spielständen: leer
	for i: int in grid.size():
		grid[i] = _known(cells[i]) if i < cells.size() else {}
	hand = _known(state.get("hand", {}))
	selected = posmod(int(state.get("selected", 0)), hotbar_size)
	stow()  # das Fenster ist nach dem Laden zu: was in Hand oder Raster lag, kommt zurück in die Felder (meldet "changed")


func _known(slot: Variant) -> Dictionary:
	return (slot as Dictionary).duplicate(true) if slot is Dictionary and _items.has(slot.get("item", "")) else {}


func size() -> int:
	return _slots.size()


func get_slot(index: int) -> Dictionary:
	return _slots[index]


## Feld nach Nummer, auch das Rüstungsfeld (ARMOR) und die Raster-Felder (ab GRID).
func slot_at(index: int) -> Dictionary:
	if index == ARMOR:
		return armor
	return grid[index - GRID] if index >= GRID else _slots[index]


func _put(index: int, slot: Dictionary) -> void:
	if index == ARMOR:
		armor = slot
	elif index >= GRID:
		grid[index - GRID] = slot
	else:
		_slots[index] = slot


## Klick auf ein Feld bei offenem Inventar-Fenster.
## Ganzer Klick: mit leerer Hand den Stapel aufnehmen; sonst ablegen, einen gleichen Stapel auffüllen oder tauschen.
## one = true: nur ein Stück ablegen; mit leerer Hand die Hälfte aufnehmen.
## Das Rüstungsfeld nimmt nur Rüstung an.
func click(index: int, one: bool = false) -> void:
	var slot: Dictionary = slot_at(index)
	if hand.is_empty():
		if slot.is_empty():
			return
		var taken: int = ceili(int(slot["count"]) / 2.0) if one else int(slot["count"])
		hand = _part(slot, taken)
		_put(index, _part(slot, int(slot["count"]) - taken))
	elif index == ARMOR and String(_items.get(hand["item"], {}).get("equipment", {}).get("slot", "")) != "armor":
		return
	elif slot.is_empty() or _stacks(slot, hand):
		var count: int = 0 if slot.is_empty() else int(slot["count"])
		var moved: int = mini(1 if one else int(hand["count"]), _stack_size(hand["item"]) - count)
		if moved <= 0:
			return
		_put(index, _part(hand, count + moved))
		hand = _part(hand, int(hand["count"]) - moved)
	else:
		_put(index, hand)
		hand = slot
	changed.emit()


## Dasselbe Feld mit anderer Anzahl (0 = leer). Verzauberungen und Haltbarkeit bleiben dran.
static func _part(slot: Dictionary, count: int) -> Dictionary:
	if count <= 0:
		return {}
	var copy: Dictionary = slot.duplicate(true)
	copy["count"] = count
	return copy


## Dürfen die beiden auf einen Stapel? Nur schlichte Gegenstände (ohne Verzauberung oder Haltbarkeit) derselben Art.
static func _stacks(a: Dictionary, b: Dictionary) -> bool:
	return a["item"] == b["item"] and a.size() == 2 and b.size() == 2


## Was in den Raster-Feldern liegt, als Gegenstand-ids ("" = leer) – so, wie Crafting.find es braucht.
func grid_items() -> Array:
	return grid.map(func(cell: Dictionary) -> String: return String(cell.get("item", "")))


## Nach dem Herstellen: aus jedem belegten Raster-Feld ein Stück weg.
func use_grid() -> void:
	for i: int in grid.size():
		if not grid[i].is_empty():
			grid[i] = _part(grid[i], int(grid[i]["count"]) - 1)
	changed.emit()


## Nimmt hergestellte Gegenstände in die Hand. false = die Hand hält etwas anderes oder der Stapel würde zu groß.
func take_to_hand(item_id: String, amount: int) -> bool:
	var fresh: Dictionary = {"item": item_id, "count": amount}
	if not hand.is_empty() and (not _stacks(hand, fresh) or int(hand["count"]) + amount > _stack_size(item_id)):
		return false
	fresh["count"] = amount + (0 if hand.is_empty() else int(hand["count"]))
	hand = fresh
	changed.emit()
	return true


## Fenster zu: Hand und Raster wandern zurück in die Felder. Was nicht mehr hineinpasst, bleibt liegen
## (und ist beim nächsten Öffnen wieder da). Gibt true zurück, wenn alles untergebracht ist.
func stow() -> bool:
	hand = _stowed(hand)
	var done: bool = hand.is_empty()
	for i: int in grid.size():
		grid[i] = _stowed(grid[i])
		done = done and grid[i].is_empty()
	changed.emit()
	return done


## Räumt nur das Raster zurück in die Felder. false = nicht alles passt hinein, dann bleibt alles, wie es ist.
func clear_grid() -> bool:
	var before: Array = [_slots.duplicate(), grid.duplicate()]
	for i: int in grid.size():
		grid[i] = _stowed(grid[i])
	var done: bool = grid.all(func(cell: Dictionary) -> bool: return cell.is_empty())
	if not done:
		_slots.assign(before[0])
		grid.assign(before[1])
	changed.emit()
	return done


## Legt ein ganzes Feld ins Inventar zurück; gibt den Rest zurück, der keinen Platz fand.
func _stowed(slot: Dictionary) -> Dictionary:
	if slot.is_empty():
		return {}
	if slot.size() == 2:
		return _part(slot, add(String(slot["item"]), int(slot["count"])))
	var free: int = _slots.find({})  # Ausrüstung mit Verzauberung oder Haltbarkeit: als Ganzes in ein leeres Feld
	if free == -1:
		return slot
	_slots[free] = slot
	return {}


## Setzt die Stufe einer Verzauberung auf dem Gegenstand in diesem Feld (auch im Rüstungsfeld).
func set_enchantment(index: int, enchantment_id: String, level: int) -> void:
	var slot: Dictionary = slot_at(index).duplicate(true)
	if slot.is_empty():
		return
	var on_item: Dictionary = slot.get("enchantments", {})
	on_item[enchantment_id] = level
	slot["enchantments"] = on_item
	_put(index, slot)
	changed.emit()


func get_selected() -> Dictionary:
	return _slots[selected]


## Wie viele Stück dieses Gegenstands noch Platz haben.
func free_space_for(item_id: String) -> int:
	var stack: int = _stack_size(item_id)
	var space: int = 0
	for slot: Dictionary in _slots:
		if slot.is_empty():
			space += stack
		elif slot["item"] == item_id:
			space += stack - int(slot["count"])
	return space


## Legt Gegenstände ab: erst auf passende Stapel, dann in leere Felder (Schnellleiste zuerst).
## Gibt zurück, wie viele nicht mehr hineingepasst haben.
func add(item_id: String, amount: int) -> int:
	var stack: int = _stack_size(item_id)
	for pass_empty: bool in [false, true]:
		for i: int in _slots.size():
			if amount <= 0:
				break
			var slot: Dictionary = _slots[i]
			if pass_empty != slot.is_empty() or (not slot.is_empty() and slot["item"] != item_id):
				continue
			var count: int = 0 if slot.is_empty() else int(slot["count"])
			var moved: int = mini(stack - count, amount)
			if moved > 0:
				_slots[i] = {"item": item_id, "count": count + moved}
				amount -= moved
	changed.emit()
	return amount


func remove_from_slot(index: int, amount: int = 1) -> void:
	var slot: Dictionary = _slots[index]
	if slot.is_empty():
		return
	var rest: int = int(slot["count"]) - amount
	_slots[index] = {} if rest <= 0 else {"item": slot["item"], "count": rest}
	changed.emit()


## Wie viele Stück dieses Gegenstands insgesamt im Inventar sind.
func count(item_id: String) -> int:
	var total: int = 0
	for slot: Dictionary in _slots:
		if not slot.is_empty() and slot["item"] == item_id:
			total += int(slot["count"])
	return total


## Nimmt Gegenstände aus beliebigen Feldern (hinten zuerst, damit die Schnellleiste möglichst bleibt).
## Gibt zurück, wie viele tatsächlich entnommen wurden.
func remove_item(item_id: String, amount: int) -> int:
	var removed: int = 0
	for i: int in range(_slots.size() - 1, -1, -1):
		var slot: Dictionary = _slots[i]
		if removed >= amount or slot.is_empty() or slot["item"] != item_id:
			continue
		var taken: int = mini(int(slot["count"]), amount - removed)
		var rest: int = int(slot["count"]) - taken
		_slots[i] = {} if rest <= 0 else {"item": item_id, "count": rest}
		removed += taken
	changed.emit()
	return removed


## Nutzt das gewählte Stück einmal ab – nur Gegenstände mit "durability" in items.json ("equipment").
## Gibt true zurück, wenn es dabei zerbricht (das Feld ist dann leer).
func wear_selected() -> bool:
	var slot: Dictionary = get_selected()
	var full: int = Equipment.durability_of(slot, _items)
	if full <= 0:
		return false
	var worn: Dictionary = slot.duplicate(true)
	worn["durability"] = int(slot.get("durability", full)) - 1
	_slots[selected] = {} if worn["durability"] <= 0 else worn
	changed.emit()
	return worn["durability"] <= 0


func swap(a: int, b: int) -> void:
	var temp: Dictionary = _slots[a]
	_slots[a] = _slots[b]
	_slots[b] = temp
	changed.emit()


## Tauscht das Rüstungsfeld mit einem Feld. Angenommen wird nur Rüstung (equipment.slot "armor") oder ein leeres Feld.
## Gibt false zurück, wenn der Gegenstand keine Rüstung ist.
func swap_armor(index: int) -> bool:
	var slot: Dictionary = _slots[index]
	if not slot.is_empty() and String(_items.get(slot["item"], {}).get("equipment", {}).get("slot", "")) != "armor":
		return false
	_slots[index] = armor
	armor = slot
	changed.emit()
	return true


## Leert alle Felder außer Ausrüstung (Werkzeug, Waffe, Rüstung) – auch Raster und Hand. Das Rüstungsfeld bleibt, wie es ist.
func drop_resources() -> void:
	for slots: Array[Dictionary] in [_slots, grid]:
		for i: int in slots.size():
			if not _is_equipment(slots[i]):
				slots[i] = {}
	if not _is_equipment(hand):
		hand = {}
	changed.emit()


func _is_equipment(slot: Dictionary) -> bool:
	return not slot.is_empty() and (_items.get(slot["item"], {}) as Dictionary).has("equipment")


func select(index: int) -> void:
	selected = posmod(index, hotbar_size)
	changed.emit()


## Leere Hand: das erste leere Feld der Schnellleiste. Ist keins frei, bleibt es, wie es war.
func select_empty() -> void:
	var free: int = _slots.find({})
	if free >= 0 and free < hotbar_size:
		select(free)


func _stack_size(item_id: String) -> int:
	return maxi(1, int(_items.get(item_id, {}).get("stack_size", 1)))
