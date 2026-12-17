class_name Inventory
extends RefCounted
## Gegenstände der Figur. Die ersten Felder sind die Schnellleiste, danach kommt das Inventar.
## Ein Feld ist leer ({}) oder {"item": "<id aus items.json>", "count": <Anzahl>}, bei Ausrüstung evtl. mit
## "enchantments": {id: Stufe}. Dazu kommt das Rüstungsfeld (armor), das nicht zu den normalen Feldern zählt.

signal changed

const ARMOR: int = -2  ## Nummer des Rüstungsfelds für slot_at und set_enchantment (die normalen Felder zählen ab 0)

var hotbar_size: int
var selected: int = 0  ## gewähltes Feld der Schnellleiste
## Rüstungsfeld; liegt außerhalb der normalen Felder, damit add, count und remove_item es nie benutzen
## (keine abgebauten Blöcke darin, und die Rüstung wird nie zum Bezahlen genommen).
var armor: Dictionary = {}

var _items: Dictionary
var _slots: Array[Dictionary] = []


func _init(items: Dictionary, hotbar_slots: int, inventory_slots: int) -> void:
	_items = items
	hotbar_size = hotbar_slots
	for i: int in hotbar_slots + inventory_slots:
		_slots.append({})  # jedes Feld ein eigenes leeres Dictionary, nicht alle dasselbe


## Für den Spielstand: alle Felder, das Rüstungsfeld und das gewählte Feld.
func save_state() -> Dictionary:
	return {"slots": _slots.duplicate(true), "armor": armor.duplicate(true), "selected": selected}


## Gegenstände, die es in items.json nicht mehr gibt, bleiben weg (leeres Feld).
func load_state(state: Dictionary) -> void:
	var slots: Array = state.get("slots", [])
	for i: int in _slots.size():
		_slots[i] = _known(slots[i]) if i < slots.size() else {}
	armor = _known(state.get("armor", {}))
	selected = posmod(int(state.get("selected", 0)), hotbar_size)
	changed.emit()


func _known(slot: Variant) -> Dictionary:
	return (slot as Dictionary).duplicate(true) if slot is Dictionary and _items.has(slot.get("item", "")) else {}


func size() -> int:
	return _slots.size()


func get_slot(index: int) -> Dictionary:
	return _slots[index]


## Feld nach Nummer, auch das Rüstungsfeld (ARMOR).
func slot_at(index: int) -> Dictionary:
	return armor if index == ARMOR else _slots[index]


## Setzt die Stufe einer Verzauberung auf dem Gegenstand in diesem Feld (auch im Rüstungsfeld).
func set_enchantment(index: int, enchantment_id: String, level: int) -> void:
	var slot: Dictionary = slot_at(index).duplicate(true)
	if slot.is_empty():
		return
	var on_item: Dictionary = slot.get("enchantments", {})
	on_item[enchantment_id] = level
	slot["enchantments"] = on_item
	if index == ARMOR:
		armor = slot
	else:
		_slots[index] = slot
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


## Leert alle Felder außer Ausrüstung (Werkzeug, Waffe, Rüstung). Das Rüstungsfeld bleibt, wie es ist.
func drop_resources() -> void:
	for i: int in _slots.size():
		if not _slots[i].is_empty() and not (_items.get(_slots[i]["item"], {}) as Dictionary).has("equipment"):
			_slots[i] = {}
	changed.emit()


func select(index: int) -> void:
	selected = posmod(index, hotbar_size)
	changed.emit()


func _stack_size(item_id: String) -> int:
	return maxi(1, int(_items.get(item_id, {}).get("stack_size", 1)))
